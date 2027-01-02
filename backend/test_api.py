"""Offline smoke test (Gemini is faked). Run: python test_api.py"""
import os
import tempfile

os.environ.update(DB_PATH=os.path.join(tempfile.mkdtemp(), "t.db"), APP_TOKEN="t", GOOGLE_CLIENT_ID="")

from fastapi.testclient import TestClient

import ai_service
from main import app

fake = ai_service._clean(ai_service.AIExpense(amount=45000, currency="UZS", category="Oziq-ovqat",
                                              note="meva 8600 1234 5678 9012", date=None), "text")
ai_service.parse_text = lambda text: [fake]
ai_service.parse_image = lambda data, mime: [fake]

with TestClient(app, headers={"X-App-Token": "t"}) as c:
    assert c.get("/api/expenses", headers={"X-App-Token": "no"}).status_code == 401
    drafts = c.post("/api/parse-text", json={"text": "meva 45 ming"}).json()["expenses"]
    assert "8600" not in drafts[0]["note"] and c.get("/api/expenses").json() == []
    saved = c.post("/api/expenses", json={"expenses": drafts}).json()[0]
    url = f"/api/expenses/{saved['id']}"
    assert c.put(url, json={"amount": 50000}).json()["amount"] == 50000
    assert c.put(url, json={"amount": None}).status_code == 422
    assert c.get("/api/stats/monthly").json()["currencies"]["UZS"]["total"] == 50000
    assert c.post("/api/parse-image", files={"file": ("a.jpg", b"x")}).status_code == 200
    assert c.post("/api/parse-voice", files={"file": ("a.txt", b"x")}).status_code == 415
    assert c.delete(url).status_code == 204 and c.delete(url).status_code == 404

# --- ownership ---
import sqlite3

import auth
import database as db

DEV_A, DEV_B = {"X-Device-Id": "a" * 32}, {"X-Device-Id": "b" * 32}
BODY = {"expenses": [{"amount": 10, "category": "Boshqa"}]}


def verify(token, request, audience, clock_skew_in_seconds=0):
    if token not in ("ann", "bob"):
        raise ValueError("bad token")
    return {"sub": token, "email": f"{token}@x.uz", "name": token}


auth.id_token.verify_oauth2_token = verify
bearer = lambda who: {"Authorization": f"Bearer {who}"}

# a v0.1 database is upgraded, and its rows go to the first install
os.environ["DB_PATH"] = os.path.join(tempfile.mkdtemp(), "old.db")
old = sqlite3.connect(os.environ["DB_PATH"])
old.execute("""CREATE TABLE expenses (id INTEGER PRIMARY KEY AUTOINCREMENT, amount INTEGER NOT NULL,
    currency TEXT NOT NULL, category TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', source TEXT NOT NULL,
    created_at TEXT NOT NULL)""")
old.execute("INSERT INTO expenses VALUES (1,500,'UZS','Boshqa','','text',?)", (db.now_iso(),))
old.commit()
old.close()

with TestClient(app, headers={"X-App-Token": "t"}) as c:
    count = lambda h: len(c.get("/api/expenses", headers=h).json())
    assert count(DEV_A) == 1 and count(DEV_B) == 0
    # guest-only server ignores a bearer token
    assert count({**DEV_A, **bearer("junk")}) == 1
    assert c.get("/api/me", headers=bearer("ann")).json() == {"auth_enabled": False, "user": None}

    os.environ["GOOGLE_CLIENT_ID"] = "test-client"
    ann, bob = {**DEV_A, **bearer("ann")}, bearer("bob")
    assert c.get("/api/expenses", headers=ann).status_code == 401  # not registered yet
    assert c.get("/api/me", headers=ann).status_code == 200
    assert c.get("/api/me", headers=bob).status_code == 200
    assert c.get("/api/expenses", headers=bearer("junk")).status_code == 401
    assert count(ann) == 0
    assert c.post("/api/account/claim", headers=DEV_A).status_code == 401
    assert c.post("/api/account/claim", headers=ann).json() == {"moved": 1}
    assert count(ann) == 1 and count(DEV_A) == 0
    url = "/api/expenses/1"
    for other in (bob, DEV_A, DEV_B):
        assert c.put(url, json={"amount": 9}, headers=other).status_code == 404
        assert c.delete(url, headers=other).status_code == 404
        assert c.get("/api/stats/monthly", headers=other).json()["currencies"] == {}
    assert c.post("/api/expenses", json=BODY, headers=bob).status_code == 201
    assert count(bob) == 1 and count(ann) == 1
    assert c.delete(url, headers=ann).status_code == 204
    # budgets belong to accounts only
    limits = {"budgets": {"UZS": {"monthly": 5000000}}}
    assert c.put("/api/budgets", json=limits, headers=DEV_A).status_code == 401
    assert c.get("/api/budgets", headers=ann).json() == {"budgets": None}
    assert c.put("/api/budgets", json=limits, headers=ann).status_code == 200
    assert c.get("/api/budgets", headers=ann).json() == limits
    assert c.get("/api/budgets", headers=bob).json() == {"budgets": None}
    bad = {"budgets": {"UZS": {"daily": -1}}}
    assert c.put("/api/budgets", json=bad, headers=ann).status_code == 422
    today = db.now_iso()[:10]
    url = f"/api/stats/spent?day={today}&year={today[:4]}"
    assert c.get(url, headers=bob).json() == {"day": {"UZS": 10}, "year": {"UZS": 10}}
    assert c.get(url, headers=DEV_B).json() == {"day": {}, "year": {}}

    # deleting an account removes only that user's data
    assert c.post("/api/expenses", json=BODY, headers=ann).status_code == 201
    assert c.put("/api/budgets", json=limits, headers=bob).status_code == 200
    assert c.post("/api/expenses", json=BODY, headers=DEV_B).status_code == 201

    def rows(table):
        with db.connect() as conn:
            return [tuple(r) for r in conn.execute(f"SELECT * FROM {table} ORDER BY 1")]

    bob_id = db.find_user("bob")
    keep = {"expenses": [], "budgets": [], "users": []}
    ann_id = db.find_user("ann")
    for table in keep:
        column = {"expenses": 7, "budgets": 0, "users": 0}[table]
        keep[table] = [r for r in rows(table) if r[column] != ann_id]
    assert c.delete("/api/me", headers=DEV_A).status_code == 401
    assert c.delete("/api/me", headers=ann).json() == {"deleted": True}
    assert {table: rows(table) for table in keep} == keep
    assert db.find_user("ann") is None and db.find_user("bob") == bob_id
    assert count(bob) == 1 and count(DEV_B) == 1
    assert c.get("/api/expenses", headers=ann).status_code == 401
    assert c.delete("/api/me", headers=ann).status_code == 200  # a retry is harmless
print("All checks passed")
