"""Haircutting backend — FastAPI + SQLite.

Simple, student-style code. Only stdlib + fastapi + uvicorn.
Run:  uvicorn main:app --reload --port 8000   (from the server/ folder)
"""
import base64
import hashlib
import hmac
import json
import os
import secrets
import sqlite3
import time
from datetime import date

from fastapi import FastAPI, Header, HTTPException

# --- settings ---------------------------------------------------------------
# Secret for signing owner tokens. Dev default only — set a real random
# secret in production:  JWT_SECRET="long-random-string" uvicorn main:app
JWT_SECRET = os.environ.get("JWT_SECRET", "dev-only-change-me")
DB_PATH = os.environ.get("HAIRCUTTING_DB", os.path.join(os.path.dirname(__file__), "haircutting.db"))

app = FastAPI(title="Haircutting API")

# --- sample data (same 6 salons as app/lib/data.dart) -----------------------
# Marked sample data: replace with real salons when the app goes live.
SAMPLE_SALONS = [
    {
        "id": "royal-look", "name": "Royal Look Salon", "area": "Station Road",
        "distance_km": 0.4, "rating": 4.6, "review_count": 212,
        "phone": "+91 98765 43210", "is_open": True, "current_number": 7, "last_token": 11,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Ramesh Kumar", "Arjun Singh", "Vikram Yadav"],
        "services": [
            {"name": "Haircut", "price": 150, "minutes": 20},
            {"name": "Beard Trim", "price": 80, "minutes": 10},
            {"name": "Haircut + Beard", "price": 200, "minutes": 30},
            {"name": "Hair Colour", "price": 499, "minutes": 45},
        ],
    },
    {
        "id": "style-point", "name": "Style Point", "area": "Main Market",
        "distance_km": 0.8, "rating": 4.3, "review_count": 148,
        "phone": "+91 98765 43211", "is_open": True, "current_number": 3, "last_token": 5,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Suresh Prasad", "Amit Verma"],
        "services": [
            {"name": "Haircut", "price": 120, "minutes": 20},
            {"name": "Beard Trim", "price": 60, "minutes": 10},
            {"name": "Facial", "price": 399, "minutes": 40},
        ],
    },
    {
        "id": "new-fashion", "name": "New Fashion Hair Dresser", "area": "Bus Stand Road",
        "distance_km": 1.2, "rating": 4.1, "review_count": 96,
        "phone": "+91 98765 43212", "is_open": True, "current_number": 12, "last_token": 12,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Manoj Gupta", "Rohit Sharma", "Deepak Singh"],
        "services": [
            {"name": "Haircut", "price": 100, "minutes": 15},
            {"name": "Beard Trim", "price": 50, "minutes": 10},
            {"name": "Head Massage", "price": 150, "minutes": 20},
        ],
    },
    {
        "id": "classic-cuts", "name": "Classic Cuts", "area": "College Road",
        "distance_km": 1.6, "rating": 4.8, "review_count": 324,
        "phone": "+91 98765 43213", "is_open": False, "current_number": 0, "last_token": 0,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Rajesh Kumar", "Sunil Yadav"],
        "services": [
            {"name": "Haircut", "price": 180, "minutes": 25},
            {"name": "Beard Trim", "price": 100, "minutes": 10},
            {"name": "Hair Spa", "price": 599, "minutes": 50},
        ],
    },
    {
        "id": "smart-look", "name": "Smart Look Salon", "area": "Cinema Road",
        "distance_km": 2.1, "rating": 4.4, "review_count": 187,
        "phone": "+91 98765 43214", "is_open": True, "current_number": 5, "last_token": 9,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Karan Patel", "Nikhil Jain", "Sanjay Mishra"],
        "services": [
            {"name": "Haircut", "price": 140, "minutes": 20},
            {"name": "Beard Trim", "price": 70, "minutes": 10},
            {"name": "Haircut + Beard", "price": 190, "minutes": 30},
        ],
    },
    {
        "id": "golden-scissors", "name": "Golden Scissors", "area": "Old Town",
        "distance_km": 2.8, "rating": 3.9, "review_count": 74,
        "phone": "+91 98765 43215", "is_open": False, "current_number": 0, "last_token": 0,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Anil Kumar", "Pawan Singh"],
        "services": [
            {"name": "Haircut", "price": 90, "minutes": 15},
            {"name": "Beard Trim", "price": 50, "minutes": 10},
        ],
    },
]

# Demo-only owner logins. Username = salon id, password = "demo1234".
# Change these before any real use — they exist only so the demo can be tried.
DEMO_PASSWORD = "demo1234"


# --- database ---------------------------------------------------------------
def connect():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db():
    conn = connect()
    conn.executescript("""
        CREATE TABLE IF NOT EXISTS salons (
            id TEXT PRIMARY KEY, name TEXT, area TEXT, distance_km REAL,
            rating REAL, review_count INTEGER, phone TEXT, is_open INTEGER,
            current_number INTEGER, last_token INTEGER,
            opening_time TEXT, closing_time TEXT,
            services TEXT, barbers TEXT, photo_url TEXT, upi_id TEXT
        );
        CREATE TABLE IF NOT EXISTS owners (
            username TEXT PRIMARY KEY, salon_id TEXT, salt TEXT, pw_hash TEXT
        );
        CREATE TABLE IF NOT EXISTS bookings (
            id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
            token_number INTEGER, service_name TEXT, barber TEXT,
            customer_name TEXT, customer_phone TEXT, time_slot TEXT,
            status TEXT, created_date TEXT
        );
        CREATE TABLE IF NOT EXISTS reviews (
            id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
            stars INTEGER, text TEXT, name TEXT, created_date TEXT
        );
    """)
    # Seed sample salons + demo owners only on first run (empty table).
    count = conn.execute("SELECT COUNT(*) FROM salons").fetchone()[0]
    if count == 0:
        for s in SAMPLE_SALONS:
            conn.execute(
                "INSERT INTO salons VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (s["id"], s["name"], s["area"], s["distance_km"], s["rating"],
                 s["review_count"], s["phone"], 1 if s["is_open"] else 0,
                 s["current_number"], s["last_token"], s["opening_time"],
                 s["closing_time"], json.dumps(s["services"]),
                 json.dumps(s["barbers"]), None, None),
            )
            salt = secrets.token_hex(16)
            pw_hash = hash_password(DEMO_PASSWORD, salt)
            conn.execute("INSERT INTO owners VALUES (?,?,?,?)",
                         (s["id"], s["id"], salt, pw_hash))
    conn.commit()
    conn.close()


def salon_to_dict(row):
    d = dict(row)
    d["is_open"] = bool(d["is_open"])
    d["services"] = json.loads(d["services"])
    d["barbers"] = json.loads(d["barbers"])
    return d


def get_salon_or_404(salon_id):
    conn = connect()
    row = conn.execute("SELECT * FROM salons WHERE id = ?", (salon_id,)).fetchone()
    conn.close()
    if row is None:
        raise HTTPException(404, "salon not found")
    return row


# --- passwords + tokens (stdlib only) ---------------------------------------
def hash_password(password, salt):
    # PBKDF2 with 100k rounds — no extra dependency needed.
    return hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 100_000).hex()


def make_token(salon_id):
    # Simple signed token: base64(payload) + "." + hmac signature.
    payload = json.dumps({"salon_id": salon_id, "exp": int(time.time()) + 86400})
    body = base64.urlsafe_b64encode(payload.encode()).decode()
    sig = hmac.new(JWT_SECRET.encode(), body.encode(), hashlib.sha256).hexdigest()
    return body + "." + sig


def check_token(authorization):
    # Returns the salon_id of the logged-in owner, or raises 401/403.
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(401, "login required")
    token = authorization[7:]
    try:
        body, sig = token.rsplit(".", 1)
    except ValueError:
        raise HTTPException(401, "bad token")
    good = hmac.new(JWT_SECRET.encode(), body.encode(), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(good, sig):
        raise HTTPException(401, "bad token")
    payload = json.loads(base64.urlsafe_b64decode(body.encode()).decode())
    if payload["exp"] < time.time():
        raise HTTPException(401, "token expired")
    return payload["salon_id"]


def require_owner(salon_id, authorization):
    # Owner of THIS salon only — one salon cannot touch another's queue.
    owner_salon = check_token(authorization)
    if owner_salon != salon_id:
        raise HTTPException(403, "not the owner of this salon")


# --- app --------------------------------------------------------------------
@app.on_event("startup")
def startup():
    init_db()


@app.get("/api/health")
def health():
    return {"status": "ok"}


# --- salons -----------------------------------------------------------------
@app.get("/api/salons")
def list_salons():
    init_db()
    conn = connect()
    rows = conn.execute("SELECT * FROM salons ORDER BY distance_km").fetchall()
    conn.close()
    return [salon_to_dict(r) for r in rows]


@app.get("/api/salons/{salon_id}")
def get_salon(salon_id: str):
    init_db()
    return salon_to_dict(get_salon_or_404(salon_id))


@app.put("/api/salons/{salon_id}")
def update_salon(salon_id: str, body: dict, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    row = get_salon_or_404(salon_id)
    salon = salon_to_dict(row)
    # Only these fields can be edited by the owner.
    for field in ("is_open", "opening_time", "closing_time", "upi_id", "photo_url"):
        if field in body:
            salon[field] = body[field]
    if "services" in body:
        salon["services"] = body["services"]  # list of {name, price, minutes}
    conn = connect()
    conn.execute(
        "UPDATE salons SET is_open=?, opening_time=?, closing_time=?, "
        "upi_id=?, photo_url=?, services=? WHERE id=?",
        (1 if salon["is_open"] else 0, salon["opening_time"], salon["closing_time"],
         salon["upi_id"], salon["photo_url"], json.dumps(salon["services"]), salon_id),
    )
    conn.commit()
    conn.close()
    return salon


# --- bookings ---------------------------------------------------------------
@app.post("/api/bookings")
def create_booking(body: dict):
    init_db()
    salon_id = (body.get("salon_id") or "").strip()
    service_name = (body.get("service_name") or "").strip()
    barber = (body.get("barber") or "").strip()
    customer_name = (body.get("customer_name") or "").strip()
    customer_phone = (body.get("customer_phone") or "").strip()
    time_slot = (body.get("time_slot") or "").strip()  # e.g. "10:00 AM"
    if not all([salon_id, service_name, customer_name, customer_phone, time_slot]):
        raise HTTPException(400, "salon_id, service_name, customer_name, "
                                 "customer_phone and time_slot are all required")
    row = get_salon_or_404(salon_id)
    salon = salon_to_dict(row)
    if not salon["is_open"]:
        raise HTTPException(400, "salon is closed right now")
    if service_name not in [s["name"] for s in salon["services"]]:
        raise HTTPException(400, "no such service at this salon")
    if barber and barber not in salon["barbers"]:
        raise HTTPException(400, "no such barber at this salon")

    conn = connect()
    token = salon["last_token"] + 1
    cur = conn.execute(
        "INSERT INTO bookings (salon_id, token_number, service_name, barber,"
        " customer_name, customer_phone, time_slot, status, created_date)"
        " VALUES (?,?,?,?,?,?,?,?,?)",
        (salon_id, token, service_name, barber or None, customer_name,
         customer_phone, time_slot, "waiting", date.today().isoformat()),
    )
    conn.execute("UPDATE salons SET last_token=? WHERE id=?", (token, salon_id))
    conn.commit()
    booking = conn.execute("SELECT * FROM bookings WHERE id=?", (cur.lastrowid,)).fetchone()
    conn.close()
    return booking_to_dict(booking)


def booking_to_dict(row):
    """Bookings carry both 'token' (what the app/website read) and
    'token_number' (the DB column name)."""
    d = dict(row)
    d["token"] = d["token_number"]
    return d


@app.get("/api/bookings/{booking_id}")
def get_booking(booking_id: int):
    init_db()
    conn = connect()
    row = conn.execute("SELECT * FROM bookings WHERE id=?", (booking_id,)).fetchone()
    conn.close()
    if row is None:
        raise HTTPException(404, "booking not found")
    return booking_to_dict(row)


@app.get("/api/salons/{salon_id}/bookings")
def salon_bookings(salon_id: str, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    get_salon_or_404(salon_id)
    conn = connect()
    rows = conn.execute(
        "SELECT * FROM bookings WHERE salon_id=? AND created_date=? "
        "ORDER BY token_number",
        (salon_id, date.today().isoformat()),
    ).fetchall()
    conn.close()
    return [booking_to_dict(r) for r in rows]


def _advance(salon_id, new_status):
    """Move current_number forward by one; mark the current booking."""
    row = get_salon_or_404(salon_id)
    salon = salon_to_dict(row)
    current = salon["current_number"]
    conn = connect()
    conn.execute(
        "UPDATE bookings SET status=? WHERE salon_id=? AND token_number=? "
        "AND created_date=? AND status='waiting'",
        (new_status, salon_id, current, date.today().isoformat()),
    )
    conn.execute("UPDATE salons SET current_number=? WHERE id=?", (current + 1, salon_id))
    conn.commit()
    conn.close()
    return {"salon_id": salon_id, "previous_number": current,
            "current_number": current + 1}


@app.post("/api/salons/{salon_id}/next")
def next_token(salon_id: str, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    return _advance(salon_id, "served")


@app.post("/api/salons/{salon_id}/skip")
def skip_token(salon_id: str, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    return _advance(salon_id, "skipped")


@app.post("/api/salons/{salon_id}/no-show")
def no_show_token(salon_id: str, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    return _advance(salon_id, "no-show")


# --- reviews ----------------------------------------------------------------
@app.get("/api/salons/{salon_id}/reviews")
def list_reviews(salon_id: str):
    init_db()
    get_salon_or_404(salon_id)
    conn = connect()
    rows = conn.execute(
        "SELECT * FROM reviews WHERE salon_id=? ORDER BY id DESC", (salon_id,)
    ).fetchall()
    conn.close()
    return [dict(r) for r in rows]


@app.post("/api/salons/{salon_id}/reviews")
def add_review(salon_id: str, body: dict):
    init_db()
    row = get_salon_or_404(salon_id)
    salon = salon_to_dict(row)
    stars = body.get("stars")
    text = (body.get("text") or "").strip()
    name = (body.get("name") or "").strip() or "Anonymous"
    if not isinstance(stars, int) or stars < 1 or stars > 5:
        raise HTTPException(400, "stars must be 1 to 5")
    if not text:
        raise HTTPException(400, "review text is required")
    conn = connect()
    cur = conn.execute(
        "INSERT INTO reviews (salon_id, stars, text, name, created_date)"
        " VALUES (?,?,?,?,?)",
        (salon_id, stars, text, name, date.today().isoformat()),
    )
    # Fold the new review into the salon's average rating.
    total = salon["rating"] * salon["review_count"] + stars
    count = salon["review_count"] + 1
    conn.execute("UPDATE salons SET rating=?, review_count=? WHERE id=?",
                 (round(total / count, 1), count, salon_id))
    conn.commit()
    review = conn.execute("SELECT * FROM reviews WHERE id=?", (cur.lastrowid,)).fetchone()
    conn.close()
    return dict(review)


# --- auth -------------------------------------------------------------------
@app.post("/api/auth/login")
def login(body: dict):
    init_db()
    username = (body.get("username") or "").strip()
    password = body.get("password") or ""
    conn = connect()
    row = conn.execute("SELECT * FROM owners WHERE username=?", (username,)).fetchone()
    conn.close()
    if row is None or hash_password(password, row["salt"]) != row["pw_hash"]:
        raise HTTPException(401, "wrong username or password")
    return {"token": make_token(row["salon_id"]), "salon_id": row["salon_id"]}
