"""SQLite (local) & PostgreSQL (Neon) storage.
Money is stored as integer minor units (tiyin/cents) to avoid float drift.
"""
import json
import os
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone

TZ = timezone(timedelta(hours=5))  # Uzbekistan, no DST


def _pg_url():
    url = os.getenv("DATABASE_URL", "").strip()
    if url.startswith("postgres://"):
        url = "postgresql://" + url[len("postgres://"):]
    return url or None


IS_PG = _pg_url() is not None


class _Conn:
    """Thin wrapper so the same '?' queries work on both SQLite and PostgreSQL."""

    def __init__(self, raw, is_pg):
        self._raw = raw
        self._is_pg = is_pg

    def _sql(self, sql):
        return sql.replace("?", "%s") if self._is_pg else sql

    def execute(self, sql, params=()):
        cur = self._raw.cursor()
        cur.execute(self._sql(sql), params)
        return cur


@contextmanager
def connect():
    url = _pg_url()
    if url:
        import psycopg
        from psycopg.rows import dict_row

        raw = psycopg.connect(url, row_factory=dict_row)
        try:
            with raw:
                yield _Conn(raw, True)
        finally:
            raw.close()
    else:
        raw = sqlite3.connect(os.getenv("DB_PATH", "sarf.db"))
        raw.row_factory = sqlite3.Row
        try:
            with raw:  # commit on success, rollback on error
                yield _Conn(raw, False)
        finally:
            raw.close()


def init_db():
    pk = "SERIAL PRIMARY KEY" if IS_PG else "INTEGER PRIMARY KEY AUTOINCREMENT"
    with connect() as c:
        c.execute(f"""CREATE TABLE IF NOT EXISTS users (
            id {pk},
            google_sub TEXT NOT NULL UNIQUE,
            email TEXT NOT NULL,
            name TEXT NOT NULL)""")
        c.execute(f"""CREATE TABLE IF NOT EXISTS expenses (
            id {pk},
            amount INTEGER NOT NULL CHECK (amount > 0),
            currency TEXT NOT NULL,
            category TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            source TEXT NOT NULL,
            created_at TEXT NOT NULL,
            user_id INTEGER REFERENCES users(id),
            guest_id TEXT NOT NULL DEFAULT '')""")
        c.execute("CREATE INDEX IF NOT EXISTS ix_created ON expenses(created_at)")
        c.execute("""CREATE TABLE IF NOT EXISTS budgets (
            user_id INTEGER PRIMARY KEY REFERENCES users(id),
            data TEXT NOT NULL)""")
        if not IS_PG:
            columns = {r["name"] for r in c.execute("PRAGMA table_info(expenses)")}
            if "user_id" not in columns:  # upgrade a v0.1 SQLite database
                c.execute("ALTER TABLE expenses ADD COLUMN user_id INTEGER REFERENCES users(id)")
                c.execute("ALTER TABLE expenses ADD COLUMN guest_id TEXT NOT NULL DEFAULT ''")
                c.execute("UPDATE expenses SET guest_id = 'legacy'")
        c.execute("CREATE INDEX IF NOT EXISTS ix_owner ON expenses(user_id, guest_id, created_at)")


def upsert_user(sub, email, name):
    with connect() as c:
        c.execute("""INSERT INTO users (google_sub,email,name) VALUES (?,?,?)
                     ON CONFLICT(google_sub) DO UPDATE SET email=excluded.email, name=excluded.name""",
                  (sub, email, name))
        return c.execute("SELECT id FROM users WHERE google_sub=?", (sub,)).fetchone()["id"]


def find_user(sub):
    with connect() as c:
        r = c.execute("SELECT id FROM users WHERE google_sub=?", (sub,)).fetchone()
    return r["id"] if r else None


def delete_account(user_id):
    """Removes everything the account owns in one transaction: all of it or nothing."""
    with connect() as c:
        if not IS_PG:
            c.execute("PRAGMA secure_delete = ON")  # overwrite freed pages
        c.execute("DELETE FROM expenses WHERE user_id=?", (user_id,))
        c.execute("DELETE FROM budgets WHERE user_id=?", (user_id,))
        c.execute("DELETE FROM users WHERE id=?", (user_id,))


def adopt_legacy(guest_id):
    """Rows saved before v1.1 go to the first app install that connects."""
    with connect() as c:
        if c.execute("SELECT 1 FROM expenses WHERE user_id IS NULL AND guest_id='legacy'").fetchone():
            c.execute("UPDATE expenses SET guest_id=? WHERE user_id IS NULL AND guest_id='legacy'", (guest_id,))


def claim_guest(user_id, guest_id):
    """Move one install's guest expenses into an account."""
    with connect() as c:
        return c.execute("UPDATE expenses SET user_id=?, guest_id='' WHERE user_id IS NULL AND guest_id=?",
                         (user_id, guest_id)).rowcount


def _scope(owner):
    """SQL condition that limits every query to the caller's own rows."""
    if owner.user_id is not None:
        return "user_id = ?", [owner.user_id]
    return "user_id IS NULL AND guest_id = ?", [owner.guest_id]


def _row(r):
    d = dict(r)
    d["amount"] = d["amount"] / 100
    del d["user_id"], d["guest_id"]
    return d


def now_iso():
    return datetime.now(TZ).isoformat(timespec="seconds")


def month_range(month):
    """'2026-12' -> ('2026-12', '2027-01'); ISO strings compare correctly as text."""
    start = datetime.strptime(month, "%Y-%m")
    end = (start + timedelta(days=32)).replace(day=1)
    return start.strftime("%Y-%m"), end.strftime("%Y-%m")


def add_expenses(owner, items):
    """Insert all items in one transaction and return the saved rows."""
    out = []
    with connect() as c:
        for i in items:
            params = (
                round(i["amount"] * 100), i["currency"], i["category"], i["note"],
                i["source"], i.get("created_at") or now_iso(), owner.user_id,
                "" if owner.user_id is not None else owner.guest_id,
            )
            if IS_PG:
                row = c.execute(
                    """INSERT INTO expenses (amount,currency,category,note,source,created_at,user_id,guest_id)
                       VALUES (?,?,?,?,?,?,?,?) RETURNING *""",
                    params,
                ).fetchone()
                out.append(_row(row))
            else:
                new_id = c.execute(
                    """INSERT INTO expenses (amount,currency,category,note,source,created_at,user_id,guest_id)
                       VALUES (?,?,?,?,?,?,?,?)""",
                    params,
                ).lastrowid
                out.append(_row(c.execute("SELECT * FROM expenses WHERE id=?", (new_id,)).fetchone()))
    return out


def list_expenses(owner, month=None, limit=100, offset=0):
    where, args = _scope(owner)
    if month:
        where += " AND created_at >= ? AND created_at < ?"
        args += month_range(month)
    with connect() as c:
        rows = c.execute(f"SELECT * FROM expenses WHERE {where} ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?",
                         (*args, limit, offset)).fetchall()
    return [_row(r) for r in rows]


def update_expense(owner, expense_id, fields):
    """Keys of `fields` come from the validated Pydantic model, never raw user input."""
    if "amount" in fields:
        fields["amount"] = round(fields["amount"] * 100)
    where, args = _scope(owner)
    with connect() as c:
        if fields:
            sets = ", ".join(f"{k}=?" for k in fields)
            c.execute(f"UPDATE expenses SET {sets} WHERE id=? AND {where}", (*fields.values(), expense_id, *args))
        r = c.execute(f"SELECT * FROM expenses WHERE id=? AND {where}", (expense_id, *args)).fetchone()
    return _row(r) if r else None


def delete_expense(owner, expense_id):
    where, args = _scope(owner)
    with connect() as c:
        return c.execute(f"DELETE FROM expenses WHERE id=? AND {where}", (expense_id, *args)).rowcount > 0


def monthly_stats(owner, month):
    """Totals per currency, so UZS and USD are never summed together."""
    where, args = _scope(owner)
    with connect() as c:
        rows = c.execute(
            f"""SELECT currency, category, SUM(amount) AS total, COUNT(*) AS n FROM expenses
               WHERE {where} AND created_at >= ? AND created_at < ?
               GROUP BY currency, category ORDER BY total DESC""", (*args, *month_range(month))).fetchall()
    out = {}
    for r in rows:
        cur = out.setdefault(r["currency"], {"total": 0, "count": 0, "categories": []})
        cur["total"] += r["total"] / 100
        cur["count"] += r["n"]
        cur["categories"].append({"category": r["category"], "total": r["total"] / 100, "count": r["n"]})
    return {"month": month, "currencies": out}


def get_budgets(user_id):
    """None means the account has never saved limits."""
    with connect() as c:
        r = c.execute("SELECT data FROM budgets WHERE user_id=?", (user_id,)).fetchone()
    return json.loads(r["data"]) if r else None


def save_budgets(user_id, data):
    with connect() as c:
        c.execute("""INSERT INTO budgets (user_id,data) VALUES (?,?)
                     ON CONFLICT(user_id) DO UPDATE SET data=excluded.data""", (user_id, json.dumps(data)))


def spent(owner, day, year):
    """Totals per currency for one day and one year."""
    where, args = _scope(owner)
    out = {}
    with connect() as c:
        for key, length, value in (("day", 10, day), ("year", 4, year)):
            rows = c.execute(f"""SELECT currency, SUM(amount) AS total FROM expenses
                                 WHERE {where} AND substr(created_at, 1, {length}) = ? GROUP BY currency""",
                             (*args, value)).fetchall()
            out[key] = {r["currency"]: r["total"] / 100 for r in rows}
    return out


if __name__ == "__main__":
    # For deletion requests received by email: python database.py delete-account someone@gmail.com
    import sys

    if len(sys.argv) != 3 or sys.argv[1] != "delete-account":
        sys.exit("Usage: python database.py delete-account EMAIL")
    init_db()
    with connect() as conn:
        ids = [r["id"] for r in conn.execute("SELECT id FROM users WHERE lower(email)=lower(?)", (sys.argv[2],))]
    for user_id in ids:
        delete_account(user_id)
    print(f"Deleted {len(ids)} account(s)")
