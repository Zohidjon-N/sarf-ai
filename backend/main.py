"""Sarf AI API. Parse endpoints return drafts; nothing is stored until POST /api/expenses."""
import os
import secrets
from contextlib import asynccontextmanager
from datetime import datetime
from pathlib import Path
from typing import Literal, Optional

from dotenv import load_dotenv
from fastapi import APIRouter, Depends, FastAPI, File, Header, HTTPException, Query, UploadFile
from fastapi.responses import JSONResponse
from pydantic import AwareDatetime, BaseModel, Field

import ai_service
import database as db
from auth import Owner, auth_enabled, current_owner, registering_owner

load_dotenv()
MAX_BYTES = 10 * 1024 * 1024
MONTH = r"^20\d\d-(0[1-9]|1[0-2])$"
AUDIO = {".m4a": "audio/mp4", ".mp4": "audio/mp4", ".aac": "audio/aac", ".mp3": "audio/mpeg",
         ".wav": "audio/wav", ".ogg": "audio/ogg", ".flac": "audio/flac"}
IMAGES = {".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png",
          ".webp": "image/webp", ".heic": "image/heic"}


@asynccontextmanager
async def lifespan(_):
    db.init_db()
    yield


def check_token(x_app_token: str = Header(default="")):
    token = os.getenv("APP_TOKEN")
    if token and not secrets.compare_digest(x_app_token.encode(), token.encode()):
        raise HTTPException(401, "Invalid app token")


app = FastAPI(title="Sarf AI", version="1.1.0", lifespan=lifespan)
api = APIRouter(prefix="/api", dependencies=[Depends(check_token)])


@app.exception_handler(ai_service.AIError)
def ai_error(_, exc):
    return JSONResponse({"detail": str(exc)}, status_code=502)


class TextIn(BaseModel):
    text: str = Field(min_length=1, max_length=2000)


class ExpenseIn(BaseModel):
    amount: float = Field(ge=0.01, lt=1e12)
    currency: ai_service.Currency = "UZS"
    category: ai_service.Category
    note: str = Field("", max_length=200)
    source: Literal["text", "voice", "image", "manual"] = "manual"
    created_at: Optional[AwareDatetime] = None


class ExpenseBatch(BaseModel):
    expenses: list[ExpenseIn] = Field(min_length=1, max_length=50)


class ExpensePatch(BaseModel):
    amount: float = Field(None, ge=0.01, lt=1e12)
    currency: ai_service.Currency = None
    category: ai_service.Category = None
    note: str = Field(None, max_length=200)
    created_at: AwareDatetime = None


def to_local(value: datetime) -> str:
    return value.astimezone(db.TZ).isoformat(timespec="seconds")


def read_upload(file: UploadFile, allowed: dict):
    """Type is taken from the extension, since mobile clients often send octet-stream.
    The upload is only held for this request and is never saved by this app."""
    mime = allowed.get(Path(file.filename or "").suffix.lower())
    if not mime:
        raise HTTPException(415, f"Allowed file types: {', '.join(allowed)}")
    data = file.file.read(MAX_BYTES + 1)
    if not data:
        raise HTTPException(400, "Empty file")
    if len(data) > MAX_BYTES:
        raise HTTPException(413, "File is larger than 10 MB")
    return data, mime


# Plain `def` endpoints run in a thread pool, so blocking Gemini calls do not stall the server.
@api.post("/parse-text")
def parse_text(body: TextIn):
    return {"expenses": ai_service.parse_text(body.text)}


@api.post("/parse-voice")
def parse_voice(file: UploadFile = File(...)):
    return {"expenses": ai_service.parse_voice(*read_upload(file, AUDIO))}


@api.post("/parse-image")
def parse_image(file: UploadFile = File(...)):
    return {"expenses": ai_service.parse_image(*read_upload(file, IMAGES))}


@api.post("/expenses", status_code=201)
def create_expenses(body: ExpenseBatch, owner: Owner = Depends(current_owner)):
    items = [e.model_dump() for e in body.expenses]
    for i in items:
        i["created_at"] = to_local(i["created_at"]) if i["created_at"] else None
    return db.add_expenses(owner, items)


@api.get("/expenses")
def get_expenses(month: Optional[str] = Query(None, pattern=MONTH),
                 limit: int = Query(100, ge=1, le=500), offset: int = Query(0, ge=0),
                 owner: Owner = Depends(current_owner)):
    return db.list_expenses(owner, month, limit, offset)


@api.put("/expenses/{expense_id}")
def edit_expense(expense_id: int, body: ExpensePatch, owner: Owner = Depends(current_owner)):
    fields = body.model_dump(exclude_unset=True)
    if "created_at" in fields:
        fields["created_at"] = to_local(fields["created_at"])
    row = db.update_expense(owner, expense_id, fields)
    if not row:
        raise HTTPException(404, "Expense not found")
    return row


@api.delete("/expenses/{expense_id}", status_code=204)
def remove_expense(expense_id: int, owner: Owner = Depends(current_owner)):
    if not db.delete_expense(owner, expense_id):
        raise HTTPException(404, "Expense not found")


@api.get("/stats/monthly")
def stats(month: Optional[str] = Query(None, pattern=MONTH), owner: Owner = Depends(current_owner)):
    return db.monthly_stats(owner, month or db.now_iso()[:7])


class BudgetLimits(BaseModel):
    daily: Optional[float] = Field(None, ge=0.01, lt=1e12)
    monthly: Optional[float] = Field(None, ge=0.01, lt=1e12)
    yearly: Optional[float] = Field(None, ge=0.01, lt=1e12)


class BudgetsIn(BaseModel):
    budgets: dict[ai_service.Currency, BudgetLimits]


def signed_in(owner: Owner = Depends(current_owner)) -> Owner:
    if owner.user_id is None:
        raise HTTPException(401, "Invalid Google token")
    return owner


@api.get("/budgets")
def get_budgets(owner: Owner = Depends(signed_in)):
    return {"budgets": db.get_budgets(owner.user_id)}


@api.put("/budgets")
def put_budgets(body: BudgetsIn, owner: Owner = Depends(signed_in)):
    data = body.model_dump(exclude_none=True)["budgets"]
    db.save_budgets(owner.user_id, data)
    return {"budgets": data}


@api.get("/stats/spent")
def spent(day: str = Query(pattern=r"^20\d\d-\d\d-\d\d$"), year: int = Query(ge=2000, le=2099),
          owner: Owner = Depends(current_owner)):
    return db.spent(owner, day, str(year))


@api.get("/me")
def me(owner: Owner = Depends(registering_owner)):
    user = {"email": owner.email, "name": owner.name} if owner.user_id is not None else None
    return {"auth_enabled": auth_enabled(), "user": user}


@api.delete("/me")
def delete_me(owner: Owner = Depends(registering_owner)):
    # Registering first makes a retry after a lost reply succeed instead of failing.
    if owner.user_id is None:
        raise HTTPException(401, "Invalid Google token")
    db.delete_account(owner.user_id)
    return {"deleted": True}


@api.post("/account/claim")
def claim(owner: Owner = Depends(current_owner)):
    if owner.user_id is None:
        raise HTTPException(401, "Invalid Google token")
    return {"moved": db.claim_guest(owner.user_id, owner.guest_id) if owner.guest_id else 0}


app.include_router(api)
