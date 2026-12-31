"""SQLite storage. Money is stored as integer minor units (tiyin/cents) to avoid float drift."""
import os
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone

TZ = timezone(timedelta(hours=5))  # Uzbekistan, no DST


@contextmanager
def connect():
    conn = sqlite3.connect(os.getenv("DB_PATH", "sarf.db"))
    conn.row_factory = sqlite3.Row
    try:
        with conn:  # commit on success, rollback on error
            yield conn
    finally:
        conn.close()


def init_db():
    with connect() as c:
        c.execute("""CREATE TABLE IF NOT EXISTS expenses (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            amount INTEGER NOT NULL CHECK (amount > 0),
            currency TEXT NOT NULL,
            category TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            source TEXT NOT NULL,
            created_at TEXT NOT NULL)""")
        c.execute("CREATE INDEX IF NOT EXISTS ix_created ON expenses(created_at)")


def _row(r):
    d = dict(r)
    d["amount"] = d["amount"] / 100
    return d


def now_iso():
    return datetime.now(TZ).isoformat(timespec="seconds")


def month_range(month):
    """'2026-12' -> ('2026-12', '2027-01'); ISO strings compare correctly as text."""
    start = datetime.strptime(month, "%Y-%m")
    end = (start + timedelta(days=32)).replace(day=1)
    return start.strftime("%Y-%m"), end.strftime("%Y-%m")


def add_expenses(items):
    """Insert all items in one transaction and return the saved rows."""
    with connect() as c:
        ids = [c.execute(
            "INSERT INTO expenses (amount,currency,category,note,source,created_at) VALUES (?,?,?,?,?,?)",
            (round(i["amount"] * 100), i["currency"], i["category"], i["note"],
             i["source"], i.get("created_at") or now_iso())).lastrowid for i in items]
        return [_row(c.execute("SELECT * FROM expenses WHERE id=?", (x,)).fetchone()) for x in ids]


def list_expenses(month=None, limit=100, offset=0):
    where, args = "", []
    if month:
        where, args = "WHERE created_at >= ? AND created_at < ?", list(month_range(month))
    with connect() as c:
        rows = c.execute(f"SELECT * FROM expenses {where} ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?",
                         (*args, limit, offset)).fetchall()
    return [_row(r) for r in rows]


def update_expense(expense_id, fields):
    """Keys of `fields` come from the validated Pydantic model, never raw user input."""
    if "amount" in fields:
        fields["amount"] = round(fields["amount"] * 100)
    with connect() as c:
        if fields:
            sets = ", ".join(f"{k}=?" for k in fields)
            c.execute(f"UPDATE expenses SET {sets} WHERE id=?", (*fields.values(), expense_id))
        r = c.execute("SELECT * FROM expenses WHERE id=?", (expense_id,)).fetchone()
    return _row(r) if r else None


def delete_expense(expense_id):
    with connect() as c:
        return c.execute("DELETE FROM expenses WHERE id=?", (expense_id,)).rowcount > 0


def monthly_stats(month):
    """Totals per currency, so UZS and USD are never summed together."""
    with connect() as c:
        rows = c.execute(
            """SELECT currency, category, SUM(amount) AS total, COUNT(*) AS n FROM expenses
               WHERE created_at >= ? AND created_at < ?
               GROUP BY currency, category ORDER BY total DESC""", month_range(month)).fetchall()
    out = {}
    for r in rows:
        cur = out.setdefault(r["currency"], {"total": 0, "count": 0, "categories": []})
        cur["total"] += r["total"] / 100
        cur["count"] += r["n"]
        cur["categories"].append({"category": r["category"], "total": r["total"] / 100, "count": r["n"]})
    return {"month": month, "currencies": out}
