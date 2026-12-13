"""Haircutting backend — FastAPI + SQLite.

Simple, student-style code. Only stdlib + fastapi + uvicorn.
Run:  uvicorn main:app --reload --port 8000   (from the server/ folder)

Environment variables (see README.md):
  HAIRCUTTING_JWT_SECRET     secret for signing owner tokens (JWT_SECRET
                             is also accepted, the old name)
  HAIRCUTTING_OWNER_PASSWORD password for the seeded sample-salon owners
  HAIRCUTTING_DB             SQLite file path
"""
import base64
import hashlib
import hmac
import json
import logging
import math
import os
import re
import secrets
import sqlite3
import time
from collections import Counter
from datetime import date, datetime, timedelta, timezone

from fastapi import Body, FastAPI, Header, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

# --- settings ---------------------------------------------------------------
# Secret for signing owner tokens. The dev default is only for trying the
# app locally — set a real random secret in production.
JWT_SECRET = (os.environ.get("HAIRCUTTING_JWT_SECRET")
              or os.environ.get("JWT_SECRET")
              or "dev-only-change-me")
JWT_SECRET_IS_DEFAULT = JWT_SECRET == "dev-only-change-me"
DB_PATH = os.environ.get("HAIRCUTTING_DB", os.path.join(os.path.dirname(__file__), "haircutting.db"))

# Salons are in India, so "today" and booking hours use IST even when the
# server itself runs in UTC (Render/Oracle). India has no DST.
IST = timezone(timedelta(hours=5, minutes=30))


def now_local():
    return datetime.now(IST)


def today_local():
    return now_local().date()


app = FastAPI(title="Haircutting API")

# The website/app are served from other origins, so allow all for now.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# --- sample data (same 6 salons as app/lib/data.dart) -----------------------
# Marked sample data: replace with real salons when the app goes live.
# latitude/longitude are the same approximate Aurangabad, Bihar sample
# coordinates as app/lib/data.dart, so app/website/backend agree.
SAMPLE_SALONS = [
    {
        "id": "royal-look", "name": "Royal Look Salon", "area": "Station Road",
        "distance_km": 0.4,
        "latitude": 24.7521, "longitude": 84.3743, "rating": 4.6, "review_count": 212,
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
        "distance_km": 0.8,
        "latitude": 24.7502, "longitude": 84.3711, "rating": 4.3, "review_count": 148,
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
        "distance_km": 1.2,
        "latitude": 24.755, "longitude": 84.378, "rating": 4.1, "review_count": 96,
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
        "distance_km": 1.6,
        "latitude": 24.748, "longitude": 84.369, "rating": 4.8, "review_count": 324,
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
        "distance_km": 2.1,
        "latitude": 24.753, "longitude": 84.38, "rating": 4.4, "review_count": 187,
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
        "distance_km": 2.8,
        "latitude": 24.746, "longitude": 84.366, "rating": 3.9, "review_count": 74,
        "phone": "+91 98765 43215", "is_open": False, "current_number": 0, "last_token": 0,
        "opening_time": "9:00 AM", "closing_time": "9:00 PM",
        "barbers": ["Anil Kumar", "Pawan Singh"],
        "services": [
            {"name": "Haircut", "price": 90, "minutes": 15},
            {"name": "Beard Trim", "price": 50, "minutes": 10},
        ],
    },
]

# Password for the seeded sample-salon owners. Set
# HAIRCUTTING_OWNER_PASSWORD in production; without it the old demo seed
# behaviour stays so the demo can be tried locally. Never printed/logged.
DEMO_PASSWORD = "demo1234"
OWNER_SEED_PASSWORD = os.environ.get("HAIRCUTTING_OWNER_PASSWORD") or DEMO_PASSWORD


# --- small helpers ----------------------------------------------------------
def normalize_phone(raw):
    """Indian mobile -> plain 10 digits, or None if not valid.
    Accepts +91 / 91 / 0 prefix and spaces/dashes."""
    digits = re.sub(r"\D", "", str(raw or ""))
    if len(digits) == 12 and digits.startswith("91"):
        digits = digits[2:]
    elif len(digits) == 11 and digits.startswith("0"):
        digits = digits[1:]
    if len(digits) == 10 and digits[0] != "0":
        return digits
    return None


def client_ip(request):
    # Behind a proxy (Render/Oracle + Caddy) the real IP is in X-Forwarded-For.
    forwarded = request.headers.get("x-forwarded-for") if request else None
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request and request.client else "unknown"


# In-memory rate limits: key -> list of attempt timestamps (seconds).
# Fine for a single-process server; resets on restart.
_booking_attempts = {}
_login_failures = {}


def _rate_limited(store, key, limit, window_seconds):
    """Record one attempt; True if this attempt is over the limit."""
    now = time.time()
    hits = [t for t in store.get(key, []) if now - t < window_seconds]
    hits.append(now)
    store[key] = hits
    return len(hits) > limit


def validate_services(raw):
    if not isinstance(raw, list):
        raise HTTPException(400, "services must be a list")
    services = []
    for item in raw:
        if not isinstance(item, dict) or not str(item.get("name") or "").strip():
            raise HTTPException(400, "each service needs a name")
        try:
            price = float(item.get("price", 0))
            minutes = int(item.get("minutes", 0))
        except (TypeError, ValueError):
            raise HTTPException(400, "service price/minutes must be numbers")
        if price < 0 or minutes < 0:
            raise HTTPException(400, "service price/minutes cannot be negative")
        services.append({
            "name": str(item["name"]).strip(),
            "price": int(price) if price == int(price) else price,
            "minutes": minutes,
        })
    return services


def validate_barbers(raw):
    if not isinstance(raw, list):
        raise HTTPException(400, "barbers must be a list of names")
    barbers = []
    for name in raw:
        name = str(name or "").strip()
        if name and name not in barbers:
            barbers.append(name)
    return barbers


def slugify(name):
    slug = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
    return slug or "salon"


def parse_coordinate(value, field, low, high):
    """One latitude/longitude value -> float, or None if not given.
    Galat value (non-number, bool, NaN/inf, out of range) -> 400."""
    if value is None or value == "":
        return None
    if isinstance(value, bool):
        raise HTTPException(400, f"{field} must be a number between {low} and {high}")
    try:
        number = float(value)
    except (TypeError, ValueError):
        raise HTTPException(400, f"{field} must be a number between {low} and {high}")
    if not math.isfinite(number) or number < low or number > high:
        raise HTTPException(400, f"{field} must be between {low} and {high}")
    return number


def body_coordinates(body):
    """Optional latitude/longitude from a request body ('lat'/'lng' also
    accepted). Returns (latitude, longitude, sent_fields) where a field
    sent as null means 'clear it'."""
    sent = set()
    values = {}
    for field, alias, low, high in (("latitude", "lat", -90, 90),
                                    ("longitude", "lng", -180, 180)):
        if field in body or alias in body:
            sent.add(field)
            values[field] = parse_coordinate(
                body[field] if field in body else body[alias], field, low, high)
    return values.get("latitude"), values.get("longitude"), sent


def haversine_km(lat1, lng1, lat2, lng2):
    """Great-circle distance in km (stdlib math only)."""
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlmb = math.radians(lng2 - lng1)
    a = (math.sin(dphi / 2) ** 2
         + math.cos(phi1) * math.cos(phi2) * math.sin(dlmb / 2) ** 2)
    return 6371.0088 * 2 * math.asin(min(1.0, math.sqrt(a)))


# Privacy: a customer's lat/lng arrives only to compute distances. It is
# never stored, and this filter keeps it out of uvicorn's access log too
# (which would otherwise log the full query string).
_LOCATION_IN_LOG = re.compile(
    r"([?&](?:lat|lng|latitude|longitude)=)[^&\s\"']+", re.IGNORECASE)


class _RedactLocationFilter(logging.Filter):
    def filter(self, record):
        for attr in ("request_line", "msg"):
            value = getattr(record, attr, None)
            if isinstance(value, str):
                setattr(record, attr, _LOCATION_IN_LOG.sub(r"\1REDACTED", value))
        if isinstance(record.args, tuple):
            record.args = tuple(
                _LOCATION_IN_LOG.sub(r"\1REDACTED", a) if isinstance(a, str) else a
                for a in record.args)
        return True


def _install_location_log_redaction():
    logger = logging.getLogger("uvicorn.access")
    if not any(isinstance(f, _RedactLocationFilter) for f in logger.filters):
        logger.addFilter(_RedactLocationFilter())


_install_location_log_redaction()


# --- database ---------------------------------------------------------------
def connect():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def _ensure_columns(conn, table, columns):
    """Safe migration: add missing columns to an old DB, keep all data."""
    existing = {row[1] for row in conn.execute(f"PRAGMA table_info({table})")}
    for name, kind in columns.items():
        if name not in existing:
            conn.execute(f"ALTER TABLE {table} ADD COLUMN {name} {kind}")


def init_db():
    conn = connect()
    conn.executescript("""
        CREATE TABLE IF NOT EXISTS salons (
            id TEXT PRIMARY KEY, name TEXT, area TEXT, distance_km REAL,
            rating REAL, review_count INTEGER, phone TEXT, is_open INTEGER,
            current_number INTEGER, last_token INTEGER,
            opening_time TEXT, closing_time TEXT,
            services TEXT, barbers TEXT, photo_url TEXT, upi_id TEXT,
            latitude REAL, longitude REAL
        );
        CREATE TABLE IF NOT EXISTS owners (
            username TEXT PRIMARY KEY, salon_id TEXT, salt TEXT, pw_hash TEXT
        );
        CREATE TABLE IF NOT EXISTS bookings (
            id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
            token_number INTEGER, service_name TEXT, barber TEXT,
            customer_name TEXT, customer_phone TEXT, time_slot TEXT,
            status TEXT, created_date TEXT, created_at TEXT
        );
        CREATE TABLE IF NOT EXISTS reviews (
            id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
            stars INTEGER, text TEXT, name TEXT, created_date TEXT,
            booking_id INTEGER
        );
    """)
    # Migrate a DB created by an older version (no data is lost).
    _ensure_columns(conn, "salons", {"photo_url": "TEXT", "upi_id": "TEXT",
                                     "latitude": "REAL", "longitude": "REAL"})
    _ensure_columns(conn, "bookings", {"created_at": "TEXT", "created_date": "TEXT"})
    _ensure_columns(conn, "reviews", {"booking_id": "INTEGER"})
    # Old status names -> current ones (waiting/serving/done/skipped/
    # no_show/cancelled).
    conn.execute("UPDATE bookings SET status='done' WHERE status='served'")
    conn.execute("UPDATE bookings SET status='no_show' WHERE status='no-show'")
    # Migrated old DB: sample salons seeded before latitude/longitude
    # existed get their sample coordinates backfilled (only when both are
    # missing, so an owner's own edited location is never overwritten).
    for s in SAMPLE_SALONS:
        conn.execute(
            "UPDATE salons SET latitude=?, longitude=? WHERE id=? "
            "AND latitude IS NULL AND longitude IS NULL",
            (s["latitude"], s["longitude"], s["id"]))
    # Seed sample salons + owners only on first run (empty table).
    count = conn.execute("SELECT COUNT(*) FROM salons").fetchone()[0]
    if count == 0:
        for s in SAMPLE_SALONS:
            conn.execute(
                "INSERT INTO salons VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (s["id"], s["name"], s["area"], s["distance_km"], s["rating"],
                 s["review_count"], s["phone"], 1 if s["is_open"] else 0,
                 s["current_number"], s["last_token"], s["opening_time"],
                 s["closing_time"], json.dumps(s["services"]),
                 json.dumps(s["barbers"]), None, None,
                 s["latitude"], s["longitude"]),
            )
            salt = secrets.token_hex(16)
            pw_hash = hash_password(OWNER_SEED_PASSWORD, salt)
            conn.execute("INSERT INTO owners VALUES (?,?,?,?)",
                         (s["id"], s["id"], salt, pw_hash))
    conn.commit()
    conn.close()


def barber_queues(salon_id, barbers, conn):
    """Barber-wise queue hisaab for today:
    [{barber, now_serving, waiting, next_token}] — tokens are salon-wise,
    now_serving/next_token are token numbers (or None)."""
    rows = conn.execute(
        "SELECT barber, token_number, status FROM bookings "
        "WHERE salon_id=? AND created_date=? AND status IN ('waiting','serving') "
        "ORDER BY token_number",
        (salon_id, today_local().isoformat()),
    ).fetchall()
    names = list(barbers)
    for r in rows:  # a barber removed from the list still shows while busy
        if r["barber"] and r["barber"] not in names:
            names.append(r["barber"])
    queues = []
    for name in names:
        mine = [r for r in rows if r["barber"] == name]
        serving = [r["token_number"] for r in mine if r["status"] == "serving"]
        waiting = [r["token_number"] for r in mine if r["status"] == "waiting"]
        queues.append({
            "barber": name,
            "now_serving": serving[0] if serving else None,
            "waiting": len(waiting),
            "next_token": waiting[0] if waiting else None,
        })
    return queues


def salon_to_dict(row, conn=None):
    d = dict(row)
    d.setdefault("latitude", None)   # very old rows / pre-migration safety
    d.setdefault("longitude", None)
    d["is_open"] = bool(d["is_open"])
    d["services"] = json.loads(d["services"] or "[]")
    d["barbers"] = json.loads(d["barbers"] or "[]")
    own_conn = conn is None
    if own_conn:
        conn = connect()
    try:
        d["barber_queues"] = barber_queues(d["id"], d["barbers"], conn)
    finally:
        if own_conn:
            conn.close()
    return d


def get_salon_or_404(salon_id):
    conn = connect()
    row = conn.execute("SELECT * FROM salons WHERE id = ?", (salon_id,)).fetchone()
    conn.close()
    if row is None:
        raise HTTPException(404, "salon not found")
    return row


def booking_to_dict(row):
    """Bookings carry 'token' + 'service' (what the app/website read) and
    'token_number' + 'service_name' (the DB column names)."""
    d = dict(row)
    d["token"] = d["token_number"]
    d["service"] = d["service_name"]
    return d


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
        payload = json.loads(base64.urlsafe_b64decode(body.encode()).decode())
    except Exception:
        raise HTTPException(401, "bad token")
    good = hmac.new(JWT_SECRET.encode(), body.encode(), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(good, sig):
        raise HTTPException(401, "bad token")
    if payload.get("exp", 0) < time.time():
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
    _install_location_log_redaction()
    if JWT_SECRET_IS_DEFAULT:
        print("WARNING: HAIRCUTTING_JWT_SECRET is not set — using the dev "
              "default secret. Set a long random secret in production.")
    init_db()


@app.get("/api/health")
def health():
    return {"status": "ok"}


# --- salons -----------------------------------------------------------------
@app.get("/api/salons")
def list_salons(lat: str = None, lng: str = None,
                latitude: str = None, longitude: str = None):
    """All salons. With ?lat=&lng= (customer's location): distance_km is
    calculated for real (haversine) and salons come nearest-first;
    salons without coordinates go last with their stored distance_km.
    Without lat/lng: purana behaviour (stored distance_km order).
    The customer's location is used only for this calculation — it is
    not stored anywhere and is redacted from the access log."""
    init_db()
    raw_lat = lat if lat is not None else latitude
    raw_lng = lng if lng is not None else longitude
    if (raw_lat is None) != (raw_lng is None):
        raise HTTPException(400, "lat and lng must be given together")
    user_lat = user_lng = None
    if raw_lat is not None:
        user_lat = parse_coordinate(raw_lat, "lat", -90, 90)
        user_lng = parse_coordinate(raw_lng, "lng", -180, 180)
        if user_lat is None or user_lng is None:
            raise HTTPException(400, "lat and lng must be given together")
    conn = connect()
    rows = conn.execute("SELECT * FROM salons ORDER BY distance_km").fetchall()
    salons = [salon_to_dict(r, conn) for r in rows]
    conn.close()
    if user_lat is None:
        return salons
    located, unlocated = [], []
    for salon in salons:
        if salon.get("latitude") is not None and salon.get("longitude") is not None:
            distance = haversine_km(user_lat, user_lng,
                                    salon["latitude"], salon["longitude"])
            salon["distance_km"] = round(distance, 2)
            located.append((distance, salon))
        else:
            unlocated.append(salon)
    located.sort(key=lambda item: item[0])
    return [salon for _, salon in located] + unlocated


@app.get("/api/salons/{salon_id}")
def get_salon(salon_id: str):
    init_db()
    return salon_to_dict(get_salon_or_404(salon_id))


@app.post("/api/salons/register", status_code=201)
def register_salon(body: dict):
    """A real salon owner registers: salon + owner login in one step.
    Returns 201 {salon, token} — owner username is the salon id and the
    password is the one given here."""
    init_db()
    name = str(body.get("name") or "").strip()
    area = str(body.get("area") or "").strip()
    phone = normalize_phone(body.get("phone"))
    password = body.get("password") or ""
    if not name:
        raise HTTPException(400, "name is required")
    if phone is None:
        raise HTTPException(400, "phone must be a valid 10-digit Indian number")
    if len(password) < 4:
        raise HTTPException(400, "password must be at least 4 characters")
    opening_time = str(body.get("opening_time") or "9:00 AM").strip()
    closing_time = str(body.get("closing_time") or "9:00 PM").strip()
    services = validate_services(body["services"]) if body.get("services") is not None \
        else [{"name": "Haircut", "price": 150, "minutes": 20}]
    barbers = validate_barbers(body["barbers"]) if body.get("barbers") is not None else []
    upi_id = str(body["upi_id"]).strip() if body.get("upi_id") else None
    latitude, longitude, _ = body_coordinates(body)

    conn = connect()
    # App may send a chosen username — use it as the salon id/owner login.
    base_slug = slugify(str(body.get("username") or body.get("id") or name))
    salon_id, suffix = base_slug, 2
    while conn.execute("SELECT 1 FROM salons WHERE id=?", (salon_id,)).fetchone():
        salon_id = f"{base_slug}-{suffix}"
        suffix += 1
    conn.execute(
        "INSERT INTO salons VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
        (salon_id, name, area, 0, 0, 0, phone, 1, 0, 0,
         opening_time, closing_time, json.dumps(services),
         json.dumps(barbers), None, upi_id, latitude, longitude),
    )
    salt = secrets.token_hex(16)
    conn.execute("INSERT INTO owners VALUES (?,?,?,?)",
                 (salon_id, salon_id, salt, hash_password(password, salt)))
    conn.commit()
    row = conn.execute("SELECT * FROM salons WHERE id=?", (salon_id,)).fetchone()
    salon = salon_to_dict(row, conn)
    conn.close()
    return JSONResponse(status_code=201,
                        content={"salon": salon, "token": make_token(salon_id)})


@app.put("/api/salons/{salon_id}")
def update_salon(salon_id: str, body: dict, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    salon = salon_to_dict(get_salon_or_404(salon_id))
    # Only the fields that arrive are updated.
    for field in ("name", "area", "opening_time", "closing_time"):
        if field in body:
            value = str(body[field] or "").strip()
            if not value:
                raise HTTPException(400, f"{field} cannot be empty")
            salon[field] = value
    if "phone" in body:
        phone = normalize_phone(body["phone"])
        if phone is None:
            raise HTTPException(400, "phone must be a valid 10-digit Indian number")
        salon["phone"] = phone
    if "barbers" in body:
        salon["barbers"] = validate_barbers(body["barbers"])
    if "services" in body:
        salon["services"] = validate_services(body["services"])
    if "is_open" in body:
        if not isinstance(body["is_open"], (bool, int)):
            raise HTTPException(400, "is_open must be true or false")
        salon["is_open"] = bool(body["is_open"])
    for field in ("upi_id", "photo_url"):
        if field in body:
            salon[field] = str(body[field]).strip() if body[field] else None
    latitude, longitude, sent = body_coordinates(body)
    if "latitude" in sent:
        salon["latitude"] = latitude      # null clears the location
    if "longitude" in sent:
        salon["longitude"] = longitude
    conn = connect()
    conn.execute(
        "UPDATE salons SET name=?, area=?, phone=?, is_open=?, opening_time=?, "
        "closing_time=?, upi_id=?, photo_url=?, services=?, barbers=?, "
        "latitude=?, longitude=? WHERE id=?",
        (salon["name"], salon["area"], salon["phone"],
         1 if salon["is_open"] else 0, salon["opening_time"], salon["closing_time"],
         salon["upi_id"], salon["photo_url"], json.dumps(salon["services"]),
         json.dumps(salon["barbers"]), salon.get("latitude"),
         salon.get("longitude"), salon_id),
    )
    conn.commit()
    row = conn.execute("SELECT * FROM salons WHERE id=?", (salon_id,)).fetchone()
    updated = salon_to_dict(row, conn)
    conn.close()
    return updated


# --- bookings ---------------------------------------------------------------
@app.post("/api/bookings")
def create_booking(body: dict, request: Request):
    init_db()
    salon_id = str(body.get("salon_id") or "").strip()
    # 'service' is the contract name; 'service_name' (old clients) also works.
    service_name = str(body.get("service") or body.get("service_name") or "").strip()
    barber = str(body.get("barber") or "").strip()
    customer_name = str(body.get("customer_name") or "").strip()
    raw_phone = str(body.get("customer_phone") or "").strip()
    time_slot = str(body.get("time_slot") or "").strip()  # optional, e.g. "10:00 AM"
    phone = normalize_phone(raw_phone)

    # Rate limit: max 5 booking attempts per phone (and per phone+IP pair)
    # in one hour. Counted before validation so spam attempts also count.
    ip = client_ip(request)
    phone_key = phone or raw_phone
    over_phone = _rate_limited(_booking_attempts, ("phone", phone_key), 5, 3600)
    over_pair = _rate_limited(_booking_attempts, ("phone+ip", phone_key, ip), 5, 3600)
    if over_phone or over_pair:
        raise HTTPException(429, "too many booking attempts, try again later")

    if not all([salon_id, service_name, customer_name, raw_phone]):
        raise HTTPException(400, "salon_id, service, customer_name and "
                                 "customer_phone are all required")
    if phone is None:
        raise HTTPException(400, "customer_phone must be a valid 10-digit Indian number")
    salon = salon_to_dict(get_salon_or_404(salon_id))
    if not salon["is_open"]:
        raise HTTPException(400, "salon is closed right now")
    if salon["services"] and service_name not in [s["name"] for s in salon["services"]]:
        raise HTTPException(400, "no such service at this salon")
    if barber and salon["barbers"] and barber not in salon["barbers"]:
        raise HTTPException(400, "no such barber at this salon")

    conn = connect()
    today = today_local().isoformat()
    # One active (waiting/serving) booking per phone per salon.
    active = conn.execute(
        "SELECT customer_phone FROM bookings WHERE salon_id=? AND created_date=? "
        "AND status IN ('waiting','serving')", (salon_id, today)).fetchall()
    if any(normalize_phone(r["customer_phone"]) == phone for r in active):
        conn.close()
        raise HTTPException(409, "this phone already has an active booking at this salon")
    token = salon["last_token"] + 1
    now = now_local()
    cur = conn.execute(
        "INSERT INTO bookings (salon_id, token_number, service_name, barber,"
        " customer_name, customer_phone, time_slot, status, created_date, created_at)"
        " VALUES (?,?,?,?,?,?,?,?,?,?)",
        (salon_id, token, service_name, barber or None, customer_name,
         phone, time_slot or None, "waiting", today, now.isoformat(timespec="seconds")),
    )
    conn.execute("UPDATE salons SET last_token=? WHERE id=?", (token, salon_id))
    conn.commit()
    booking = conn.execute("SELECT * FROM bookings WHERE id=?", (cur.lastrowid,)).fetchone()
    conn.close()
    return booking_to_dict(booking)


@app.get("/api/bookings/{booking_id}")
def get_booking(booking_id: int):
    init_db()
    conn = connect()
    row = conn.execute("SELECT * FROM bookings WHERE id=?", (booking_id,)).fetchone()
    conn.close()
    if row is None:
        raise HTTPException(404, "booking not found")
    return booking_to_dict(row)


@app.post("/api/bookings/{booking_id}/cancel")
def cancel_booking(booking_id: int, body: dict):
    """Customer cancels their own booking — phone must match."""
    init_db()
    phone = normalize_phone(body.get("phone"))
    conn = connect()
    row = conn.execute("SELECT * FROM bookings WHERE id=?", (booking_id,)).fetchone()
    if row is None:
        conn.close()
        raise HTTPException(404, "booking not found")
    if phone is None or normalize_phone(row["customer_phone"]) != phone:
        conn.close()
        raise HTTPException(403, "phone does not match this booking")
    if row["status"] not in ("waiting", "serving"):
        conn.close()
        raise HTTPException(409, f"a {row['status']} booking cannot be cancelled")
    conn.execute("UPDATE bookings SET status='cancelled' WHERE id=?", (booking_id,))
    conn.commit()
    updated = conn.execute("SELECT * FROM bookings WHERE id=?", (booking_id,)).fetchone()
    conn.close()
    return booking_to_dict(updated)


@app.get("/api/salons/{salon_id}/bookings")
def salon_bookings(salon_id: str, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    get_salon_or_404(salon_id)
    conn = connect()
    rows = conn.execute(
        "SELECT * FROM bookings WHERE salon_id=? AND created_date=? "
        "ORDER BY token_number",
        (salon_id, today_local().isoformat()),
    ).fetchall()
    conn.close()
    return [booking_to_dict(r) for r in rows]


def _advance(salon_id, new_status, barber=None):
    """Owner moves the queue.

    With a barber: that barber's current serving customer gets new_status
    (done/skipped/no_show) and their next waiting customer starts serving.
    Skip/no-show with nobody serving marks the head of that queue instead.
    Without a barber: the old salon-wise behaviour — current_number moves
    forward by one (finishing/promoting real bookings when they exist).
    Tokens stay salon-wise either way.
    """
    salon = salon_to_dict(get_salon_or_404(salon_id))
    if barber and salon["barbers"] and barber not in salon["barbers"]:
        raise HTTPException(400, "no such barber at this salon")
    today = today_local().isoformat()
    previous = salon["current_number"]
    conn = connect()

    def pick(status, only_barber):
        sql = ("SELECT * FROM bookings WHERE salon_id=? AND created_date=? "
               "AND status=?")
        args = [salon_id, today, status]
        if only_barber:
            sql += " AND barber=?"
            args.append(only_barber)
        return conn.execute(sql + " ORDER BY token_number LIMIT 1", args).fetchone()

    serving = pick("serving", barber)
    finished = None
    promoted = None
    if barber or serving or previous == 0:
        # Booking-driven flow (barber-wise, or a fresh salon whose queue
        # has not started / is already serving someone).
        if serving:
            finished = serving
        elif new_status in ("skipped", "no_show"):
            finished = pick("waiting", barber)  # head of queue is absent
        if finished:
            conn.execute("UPDATE bookings SET status=? WHERE id=?",
                         (new_status, finished["id"]))
        promoted = pick("waiting", barber)
        if promoted:
            conn.execute("UPDATE bookings SET status='serving' WHERE id=?",
                         (promoted["id"],))
            current = promoted["token_number"]
        elif finished:
            current = finished["token_number"]
        else:
            current = previous
        conn.execute("UPDATE salons SET current_number=? WHERE id=?",
                     (current, salon_id))
        now_serving = promoted["token_number"] if promoted else None
    else:
        # Purana salon-wise behaviour (sample salons carry queue numbers
        # without booking rows): mark the current token, move up by one,
        # and start serving whoever holds the new current token.
        current = previous + 1
        row = conn.execute(
            "SELECT * FROM bookings WHERE salon_id=? AND token_number=? "
            "AND created_date=? AND status IN ('waiting','serving')",
            (salon_id, previous, today)).fetchone()
        if row:
            finished = row
            conn.execute("UPDATE bookings SET status=? WHERE id=?",
                         (new_status, row["id"]))
        nxt = conn.execute(
            "SELECT * FROM bookings WHERE salon_id=? AND token_number=? "
            "AND created_date=? AND status='waiting'",
            (salon_id, current, today)).fetchone()
        if nxt:
            promoted = nxt
            conn.execute("UPDATE bookings SET status='serving' WHERE id=?",
                         (nxt["id"],))
        conn.execute("UPDATE salons SET current_number=? WHERE id=?",
                     (current, salon_id))
        now_serving = current
    conn.commit()
    result = {
        "salon_id": salon_id,
        "barber": barber,
        "previous_number": previous,
        "current_number": current,
        "now_serving": now_serving,
        "finished_token": finished["token_number"] if finished else None,
        "finished": booking_to_dict(conn.execute(
            "SELECT * FROM bookings WHERE id=?", (finished["id"],)).fetchone())
            if finished else None,
        "serving": booking_to_dict(conn.execute(
            "SELECT * FROM bookings WHERE id=?", (promoted["id"],)).fetchone())
            if promoted else None,
        "barber_queues": barber_queues(salon_id, salon["barbers"], conn),
    }
    conn.close()
    return result


def _advance_endpoint(salon_id, new_status, body, authorization):
    init_db()
    require_owner(salon_id, authorization)
    barber = str((body or {}).get("barber") or "").strip() or None
    return _advance(salon_id, new_status, barber)


@app.post("/api/salons/{salon_id}/next")
def next_token(salon_id: str, body: dict = Body(None),
               authorization: str = Header(None)):
    return _advance_endpoint(salon_id, "done", body, authorization)


@app.post("/api/salons/{salon_id}/skip")
def skip_token(salon_id: str, body: dict = Body(None),
               authorization: str = Header(None)):
    return _advance_endpoint(salon_id, "skipped", body, authorization)


@app.post("/api/salons/{salon_id}/no-show")
def no_show_token(salon_id: str, body: dict = Body(None),
                  authorization: str = Header(None)):
    return _advance_endpoint(salon_id, "no_show", body, authorization)


# --- owner report -------------------------------------------------------------
@app.get("/api/salons/{salon_id}/report")
def salon_report(salon_id: str, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    salon = salon_to_dict(get_salon_or_404(salon_id))
    conn = connect()
    rows = conn.execute("SELECT * FROM bookings WHERE salon_id=?",
                        (salon_id,)).fetchall()
    conn.close()
    today = today_local()
    today_iso = today.isoformat()
    todays = [r for r in rows if r["created_date"] == today_iso]
    prices = {s["name"]: s["price"] for s in salon["services"]}
    earnings = sum(prices.get(r["service_name"], 0)
                   for r in todays if r["status"] == "done")
    hours = []
    for r in todays:
        try:
            hours.append(datetime.fromisoformat(r["created_at"]).hour)
        except (TypeError, ValueError):
            pass  # old rows without created_at do not vote
    busiest_hour = Counter(hours).most_common(1)[0][0] if hours else None
    today_phones = {normalize_phone(r["customer_phone"]) for r in todays} - {None}
    prior_phones = {normalize_phone(r["customer_phone"]) for r in rows
                    if (r["created_date"] or "") < today_iso} - {None}
    # Repeat reminders: last done visit 25+ days ago, max 20.
    last_done = {}
    for r in rows:
        if r["status"] != "done":
            continue
        phone = normalize_phone(r["customer_phone"])
        try:
            visit = date.fromisoformat(r["created_date"])
        except (TypeError, ValueError):
            continue
        if phone and (phone not in last_done or visit > last_done[phone][0]):
            last_done[phone] = (visit, r["customer_name"])
    reminders = [
        {"name": name, "phone": phone, "last_visit": visit.isoformat(),
         "days_ago": (today - visit).days}
        for phone, (visit, name) in last_done.items()
        if (today - visit).days >= 25
    ]
    reminders.sort(key=lambda item: -item["days_ago"])
    return {
        "today": {
            "total": len(todays),
            "done": sum(1 for r in todays if r["status"] == "done"),
            "no_show": sum(1 for r in todays if r["status"] == "no_show"),
            "cancelled": sum(1 for r in todays if r["status"] == "cancelled"),
            "estimated_earnings": int(earnings) if earnings == int(earnings) else earnings,
            "busiest_hour": busiest_hour,
            "repeat_customers": len(today_phones & prior_phones),
        },
        "repeat_reminders": reminders[:20],
    }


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
    """Only a customer whose booking is done can review, once per booking."""
    init_db()
    salon = salon_to_dict(get_salon_or_404(salon_id))
    booking_id = body.get("booking_id")
    if booking_id is None:
        raise HTTPException(400, "booking_id is required to post a review")
    stars = body.get("stars")
    if not isinstance(stars, int) or isinstance(stars, bool) or stars < 1 or stars > 5:
        raise HTTPException(400, "stars must be 1 to 5")
    text = str(body.get("text") or "").strip()
    phone = normalize_phone(body.get("phone"))
    conn = connect()
    booking = conn.execute("SELECT * FROM bookings WHERE id=?",
                           (booking_id,)).fetchone()
    if booking is None or booking["salon_id"] != salon_id:
        conn.close()
        raise HTTPException(404, "booking not found at this salon")
    if phone is None or normalize_phone(booking["customer_phone"]) != phone:
        conn.close()
        raise HTTPException(403, "phone does not match this booking")
    if booking["status"] != "done":
        conn.close()
        raise HTTPException(409, "review is allowed only after the booking is done")
    if conn.execute("SELECT 1 FROM reviews WHERE booking_id=?",
                    (booking_id,)).fetchone():
        conn.close()
        raise HTTPException(409, "this booking already has a review")
    cur = conn.execute(
        "INSERT INTO reviews (salon_id, stars, text, name, created_date, booking_id)"
        " VALUES (?,?,?,?,?,?)",
        (salon_id, stars, text, booking["customer_name"],
         today_local().isoformat(), booking_id),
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
def login(body: dict, request: Request):
    init_db()
    username = str(body.get("username") or "").strip()
    password = body.get("password") or ""
    # Rate limit: 10 failed logins per IP+username in 10 minutes -> 429.
    key = (client_ip(request), username)
    now = time.time()
    failures = [t for t in _login_failures.get(key, []) if now - t < 600]
    _login_failures[key] = failures
    if len(failures) >= 10:
        raise HTTPException(429, "too many failed logins, try again later")
    conn = connect()
    row = conn.execute("SELECT * FROM owners WHERE username=?", (username,)).fetchone()
    conn.close()
    if row is None or not hmac.compare_digest(
            hash_password(password, row["salt"]), row["pw_hash"]):
        failures.append(now)
        _login_failures[key] = failures
        raise HTTPException(401, "wrong username or password")
    _login_failures.pop(key, None)
    return {"token": make_token(row["salon_id"]), "salon_id": row["salon_id"]}
