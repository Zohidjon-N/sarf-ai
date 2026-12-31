"""Offline smoke test (Gemini is faked). Run: python test_api.py"""
import os
import tempfile

os.environ.update(DB_PATH=os.path.join(tempfile.mkdtemp(), "t.db"), APP_TOKEN="t")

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
print("All checks passed")
