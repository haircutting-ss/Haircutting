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
import threading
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


# Input size limits — badi/galat input par 4xx, kabhi 500 nahi.
MAX_BODY_BYTES = 256 * 1024
# Salon photo data URI: decoded photo max 200 KB. Base64 me woh ~273 KB
# banta hai, isliye sirf PUT /api/salons/{id} (photo upload wala route)
# ke liye body limit badi hai — baaki sab par 256 KB hi rahega. Isse
# oversize photo bhi validation tak pahunchegi aur saaf 400 milega,
# sirf bahut hi badi body par 413.
MAX_PHOTO_BYTES = 200 * 1024
MAX_PHOTO_BODY_BYTES = 2 * 1024 * 1024
MAX_NAME = 100          # salon / customer / barber naam
MAX_AREA = 200
MAX_CITY = 100
MAX_SEARCH = 200
MAX_SERVICE_NAME = 80
MAX_USERNAME = 60
MAX_PASSWORD = 128
MAX_PHONE_RAW = 25
MAX_TIME = 30           # opening/closing time, time_slot
MAX_UPI = 100
MAX_PHOTO_URL = 500
MAX_REVIEW_TEXT = 1000
MAX_SERVICES = 50
MAX_BARBERS = 50
MAX_SERVICE_PRICE = 1_000_000
MAX_SERVICE_MINUTES = 1440
# Cycle-1 salon profile fields.
MAX_GALLERY = 5
MAX_AMENITIES = 12
MAX_AMENITY_LEN = 60
MAX_LANGUAGES = 6
MAX_LANGUAGE_LEN = 30
MAX_OFFER_TITLE = 80
MAX_HOLIDAYS = 30
MAX_BOOKING_SERVICES = 10
MAX_NOTE = 300
MAX_STYLE_LINK = 500
MAX_CANCEL_REASON = 200
MAX_REPORT_REASON = 500
MAX_OWNER_REPLY = 500

app = FastAPI(title="Haircutting API")

# The website/app are served from other origins, so allow all for now.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


class BodyLimitMiddleware:
    """Bahut bada JSON body server ko phansa sakta hai — pehle hi 413.
    Sirf salon PUT/register (photo/gallery data URI) ko badi limit
    milti hai, upar dekho.

    Sirf Content-Length header par bharosa nahi: chunked encoding me
    header hota hi nahi aur purana check bypass ho jata tha (300 KB
    chunked body accept ho gayi thi). Isliye asal body gin ke rokte
    hain — limit se zyada aate hi 413, baaki body waisi ki waisi
    aage replay ho jati hai."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope.get("type") != "http" \
                or scope.get("method") not in ("POST", "PUT", "PATCH"):
            await self.app(scope, receive, send)
            return
        limit = MAX_BODY_BYTES
        # Gallery (max 5 photo) register/PUT dono me aa sakti hai.
        if (scope["method"] == "PUT"
                and re.fullmatch(r"/api/salons/[^/]+", scope["path"])) \
                or (scope["method"] == "POST"
                    and scope["path"] == "/api/salons/register"):
            limit = MAX_PHOTO_BODY_BYTES
        messages = []
        total = 0
        while True:
            message = await receive()
            messages.append(message)
            if message["type"] == "http.request":
                total += len(message.get("body") or b"")
                if total > limit:
                    response = JSONResponse(
                        status_code=413,
                        content={"detail": "request body too large"})
                    await response(scope, receive, send)
                    return
                if not message.get("more_body"):
                    break
            elif message["type"] == "http.disconnect":
                break
        replay = iter(messages)

        async def replay_receive():
            try:
                return next(replay)
            except StopIteration:
                return await receive()

        await self.app(scope, replay_receive, send)


app.add_middleware(BodyLimitMiddleware)

# --- sample data (same 6 salons as app/lib/data.dart) -----------------------
# Marked sample data: replace with real salons when the app goes live.
# latitude/longitude are the same approximate Aurangabad, Bihar sample
# coordinates as app/lib/data.dart, so app/website/backend agree.
SAMPLE_SALONS = [
    {
        "id": "royal-look", "name": "Royal Look Salon", "area": "Station Road", "city": "Aurangabad",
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
        "id": "style-point", "name": "Style Point", "area": "Main Market", "city": "Aurangabad",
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
        "id": "new-fashion", "name": "New Fashion Hair Dresser", "area": "Bus Stand Road", "city": "Aurangabad",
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
        "id": "classic-cuts", "name": "Classic Cuts", "area": "College Road", "city": "Aurangabad",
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
        "id": "smart-look", "name": "Smart Look Salon", "area": "Cinema Road", "city": "Aurangabad",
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
        "id": "golden-scissors", "name": "Golden Scissors", "area": "Old Town", "city": "Aurangabad",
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
    # List/dict/bool jaisi galat type ya bahut lamba phone -> invalid.
    if isinstance(raw, bool) or not isinstance(raw, (str, int)):
        return None
    if len(str(raw)) > MAX_PHONE_RAW:
        return None
    # Sirf ASCII digit aur +/space/dash/bracket chalega. Pehle \D se
    # sab non-digit hat jata tha, isliye "call9813333333now" aur
    # Arabic-Indic/fullwidth digit wala number bhi valid ban jata tha
    # (Python ka \d unicode digit bhi pakadta hai) — woh asal Indian
    # mobile nahi hai, history/cancel me bhi ajeeb behave karega.
    if not re.fullmatch(r"[0-9+\s\-()]+", str(raw).strip()):
        return None
    digits = re.sub(r"[^0-9]", "", str(raw))
    if len(digits) == 12 and digits.startswith("91"):
        digits = digits[2:]
    elif len(digits) == 11 and digits.startswith("0"):
        digits = digits[1:]
    if len(digits) == 10 and digits[0] != "0":
        return digits
    return None


# X-Forwarded-For par bharosa sirf tab, jab server ek trusted proxy
# (Render / Oracle par Caddy-nginx) ke peeche ho aur operator ne ye
# env set kiya ho. Bina iske header koi bhi bhej sakta hai — pehle
# har request me naya XFF bhej kar login/booking rate limit poori
# tarah bypass ho jata tha. Proxy ke peeche ho toh HAIRCUTTING_
# TRUST_PROXY=1 set karo (README dekho); tab XFF ki AAKHRI entry
# asal client hai (proxy use append/set karta hai, client apni
# entry usse pehle jod sakta hai, baad me nahi).
TRUST_PROXY = os.environ.get("HAIRCUTTING_TRUST_PROXY", "").strip().lower() \
    in ("1", "true", "yes")


def client_ip(request):
    forwarded = request.headers.get("x-forwarded-for") if request else None
    if forwarded:
        if TRUST_PROXY:
            return forwarded.split(",")[-1].strip()
        # Bharosa nahi hai toh header ko pehchan mat bano — sab
        # XFF-wali request ek hi bucket me ginno. Sirf header ignore
        # karna kaafi nahi tha: uvicorn loopback peer (Caddy usi VM
        # par) ka XFF maan kar scope client hi badal deta hai, isliye
        # ghumaya hua XFF phir bhi nayi pehchan ban jata tha. Asli
        # browser XFF bhejta hi nahi; proxy ke peeche ho toh
        # HAIRCUTTING_TRUST_PROXY=1 set karo, warna rate limit
        # sabke liye saajha rahega (surakshit, bas sakht).
        return "untrusted-forwarded-for"
    return request.client.host if request and request.client else "unknown"


# In-memory rate limits: key -> list of attempt timestamps (seconds).
# Fine for a single-process server; resets on restart.
_booking_attempts = {}
_login_failures = {}
_change_failures = {}
_history_attempts = {}
_proof_attempts = {}
_phone_proof_attempts = {}
_register_attempts = {}
_report_attempts = {}
_reset_attempts = {}
_recovery_attempts = {}
_account_login_failures = {}
_account_register_attempts = {}
_rate_lock = threading.Lock()
_auth_seq = 0

# Register spam rok: ek IP se ek ghante me itne hi naye salon.
# Har register 2 baar PBKDF2 (password + recovery code) chalata hai
# aur DB me salon+owner jodta hai — bina limit ke ek script hazaaron
# nakli salon bana kar list bhar sakti thi aur CPU bhi kha sakti thi.
# Shared NAT/hostel se kai asal owner bhi aa sakte hain, isliye limit
# dheeli rakhi hai; zaroorat ho toh env se badhao.
try:
    REGISTER_LIMIT_PER_HOUR = max(
        1, int(os.environ.get("HAIRCUTTING_REGISTER_LIMIT_PER_HOUR", "30")))
except ValueError:
    REGISTER_LIMIT_PER_HOUR = 30

# Rate-limit store ki size hadd. Key attacker ke haath me hai
# (username/phone ghuma-ghuma kar nayi key), isliye store bina hadd
# ke badhta rehta tha — purani expired entries kabhi saaf hi nahi
# hoti thi (auth store me toh cleanup tha hi nahi). Hadd paar ho toh
# pehle expired, phir sabse purane last-hit wale hatao; memory
# surakshit rahegi, haan bahut purani key ka count bhool sakta hai.
_MAX_RATE_KEYS = 10000


def _prune_rate_store(store, now, window_seconds):
    """Caller _rate_lock ke andar ho. Entries float timestamps ya
    (timestamp, seq) tuples dono ho sakti hain."""
    if len(store) <= _MAX_RATE_KEYS:
        return

    def last_hit(entries):
        if not entries:
            return 0
        entry = entries[-1]
        return entry[0] if isinstance(entry, tuple) else entry

    for key in [k for k, v in store.items()
                if now - last_hit(v) >= window_seconds]:
        del store[key]
    if len(store) > _MAX_RATE_KEYS:
        excess = len(store) - (_MAX_RATE_KEYS - 1000)
        oldest = sorted(store.items(),
                        key=lambda item: last_hit(item[1]))[:excess]
        for key, _ in oldest:
            del store[key]


def _auth_attempt_reserve(store, key, limit, window_seconds):
    """Password-check se PEHLE ek slot gin lo, taaki parallel brute
    force me limit sach me lage. Pehle check-then-append tha: 20
    parallel galat login me 17 ko 401 mila, limit 10 ki thi.
    Returns seq (attempt ka number) ya None agar limit paar hai.
    Sahi password par _auth_attempt_clear, galat par
    _auth_attempt_failed bulao."""
    global _auth_seq
    now = time.time()
    with _rate_lock:
        _prune_rate_store(store, now, window_seconds)
        entries = [e for e in store.get(key, [])
                   if now - e[0] < window_seconds]
        if len(entries) >= limit:
            store[key] = entries
            return None
        _auth_seq += 1
        entries.append((now, _auth_seq))
        store[key] = entries
        return _auth_seq


def _auth_attempt_clear(store, key):
    """Sahi password: is key ki purani failures saaf."""
    with _rate_lock:
        store.pop(key, None)


def _auth_attempt_failed(store, key, seq):
    """Galat password: slot gina hua rahe. Beech me kisi sahi login
    ne key saaf kar di ho toh apna slot wapas jod do, warna parallel
    galat attempts sahi login ki aad me maaf ho jayenge."""
    with _rate_lock:
        entries = store.setdefault(key, [])
        if seq not in [e[1] for e in entries]:
            entries.append((time.time(), seq))


def _rate_limited(store, key, limit, window_seconds):
    """Record one attempt; True if this attempt is over the limit.
    Parallel requests me bhi count sahi rahe, isliye lock."""
    now = time.time()
    with _rate_lock:
        _prune_rate_store(store, now, window_seconds)
        hits = [t for t in store.get(key, []) if now - t < window_seconds]
        hits.append(now)
        store[key] = hits
        return len(hits) > limit


def clean_str(value, field, max_len, required=False):
    """Ek text field check karo: string hi ho (list/dict/number nahi),
    length limit ke andar. None/missing -> '' (required ho toh 400)."""
    if value is None:
        if required:
            raise HTTPException(400, f"{field} is required")
        return ""
    if not isinstance(value, str):
        raise HTTPException(400, f"{field} must be text")
    # Null byte / control character naam-note me save ho jata tha;
    # woh data kharab karta hai (DB/JSON/UI sab jagah ajeeb). Newline
    # aur tab chalega (review/note me ho sakta hai).
    if any(ord(ch) < 32 and ch not in "\n\t" or ord(ch) == 127
           for ch in value):
        raise HTTPException(400, f"{field} has invalid characters")
    value = value.strip()
    if len(value) > max_len:
        raise HTTPException(400, f"{field} is too long (max {max_len} characters)")
    if required and not value:
        raise HTTPException(400, f"{field} is required")
    return value


def validate_services(raw):
    if not isinstance(raw, list) or not raw:
        raise HTTPException(400, "services must be a non-empty list")
    if len(raw) > MAX_SERVICES:
        raise HTTPException(400, f"too many services (max {MAX_SERVICES})")
    services = []
    seen_names = set()
    for item in raw:
        if not isinstance(item, dict):
            raise HTTPException(400, "each service needs a name")
        name = clean_str(item.get("name"), "service name",
                         MAX_SERVICE_NAME, required=True)
        # Ek hi naam ki do service (Haircut 100 + Haircut 200) pehle
        # accept ho jati thi aur booking chup-chaap aakhri wali price
        # charge karti thi — customer ko dikhne wala daam alag, kata
        # alag. Naam case-insensitive unique rakho.
        if name.lower() in seen_names:
            raise HTTPException(
                400, f"duplicate service name '{name}'")
        seen_names.add(name.lower())
        price_raw = item.get("price", 0)
        # duration_min naya naam hai; purana minutes bhi chalta hai.
        # Dono na hon toh default 30.
        if item.get("duration_min") is not None:
            minutes_raw, explicit = item["duration_min"], True
        elif item.get("minutes") is not None:
            minutes_raw, explicit = item["minutes"], True
        else:
            minutes_raw, explicit = 30, False
        if isinstance(price_raw, bool) or isinstance(minutes_raw, bool) \
                or not isinstance(price_raw, (int, float, str)) \
                or not isinstance(minutes_raw, (int, float, str)):
            raise HTTPException(400, "service price/minutes must be numbers")
        try:
            price = float(price_raw)
            minutes_float = float(minutes_raw)
            minutes = int(minutes_float)
        except (TypeError, ValueError, OverflowError):
            raise HTTPException(400, "service price/minutes must be numbers")
        if not math.isfinite(price) or price < 0 or price > MAX_SERVICE_PRICE:
            raise HTTPException(400, "service price/minutes out of range")
        if explicit and (not math.isfinite(minutes_float)
                         or minutes_float != minutes
                         or minutes < 5 or minutes > 480):
            raise HTTPException(
                400, "service duration_min must be between 5 and 480")
        active_raw = item.get("active", True)
        if isinstance(active_raw, bool):
            active = active_raw
        elif active_raw in (0, 1):
            active = bool(active_raw)
        else:
            raise HTTPException(400, "service active must be true or false")
        services.append({
            "name": name,
            "price": int(price) if price == int(price) else price,
            "minutes": minutes,
            "duration_min": minutes,
            "active": active,
        })
    return services


def normalize_service(service):
    """Purani stored service ko naye shape me lao (duration_min/active)."""
    if not isinstance(service, dict):
        return service
    out = dict(service)
    duration = out.get("duration_min", out.get("minutes"))
    try:
        duration = int(float(duration)) if duration is not None else 30
    except (TypeError, ValueError, OverflowError):
        duration = 30
    if duration < 5:
        duration = 30 if duration <= 0 else 5
    if duration > 480:
        duration = 480
    out["duration_min"] = duration
    out["minutes"] = duration
    out["active"] = bool(out.get("active", True))
    return out


def validate_barbers(raw):
    if not isinstance(raw, list):
        raise HTTPException(400, "barbers must be a list of names")
    if len(raw) > MAX_BARBERS:
        raise HTTPException(400, f"too many barbers (max {MAX_BARBERS})")
    barbers = []
    for name in raw:
        name = clean_str(name, "barber name", MAX_NAME)
        if name and name not in barbers:
            barbers.append(name)
    return barbers


def validate_photo_url(value):
    """Salon photo: http(s) URL (purana behaviour) ya image data URI
    (data:image/jpeg|png|webp;base64,... — owner photo upload).
    Empty/whitespace/null -> None (photo hatao). Galat type, galat
    base64, ya decoded photo 200 KB se badi -> 400 saaf message."""
    if value is None:
        return None
    if not isinstance(value, str):
        raise HTTPException(400, "photo_url must be text")
    value = value.strip()
    if not value:
        return None
    if value.lower().startswith("data:"):
        match = re.fullmatch(
            r"data:image/(jpeg|png|webp);base64,([A-Za-z0-9+/]+={0,2})",
            value, re.IGNORECASE)
        if not match:
            raise HTTPException(
                400, "photo_url data URI must be data:image/jpeg, "
                     "data:image/png or data:image/webp with base64 data")
        image_type, encoded = match.group(1).lower(), match.group(2)
        # Decode karne se pehle length se hi oversize rok do (badi string
        # par memory/time barbaad nahi hoga).
        if len(encoded) > ((MAX_PHOTO_BYTES + 2) // 3) * 4:
            raise HTTPException(
                400, f"photo is too large (max {MAX_PHOTO_BYTES // 1024} KB)")
        try:
            decoded = base64.b64decode(encoded, validate=True)
        except ValueError:  # binascii.Error bhi ValueError hi hai
            raise HTTPException(400, "photo_url base64 data is invalid")
        if not decoded:
            raise HTTPException(400, "photo_url base64 data is invalid")
        if len(decoded) > MAX_PHOTO_BYTES:
            raise HTTPException(
                400, f"photo is too large (max {MAX_PHOTO_BYTES // 1024} KB)")
        # Canonical roop me save karo (mime chhota, baaki jaisa bheja).
        return f"data:image/{image_type};base64,{encoded}"
    if len(value) > MAX_PHOTO_URL:
        raise HTTPException(
            400, f"photo_url is too long (max {MAX_PHOTO_URL} characters)")
    scheme = re.match(r"^([A-Za-z][A-Za-z0-9+.-]*):", value)
    if scheme and scheme.group(1).lower() not in ("http", "https"):
        raise HTTPException(
            400, "photo_url must be an http(s) URL or an image data URI")
    # Quote/angle-bracket wala URL save ho jata tha
    # (https://x/a"onerror="...) — frontend esc karta hai, phir bhi
    # aisa URL asal photo link hota hi nahi, backend par hi rok do.
    if any(ch.isspace() or ch in "<>\"'" for ch in value):
        raise HTTPException(
            400, "photo_url must not contain spaces or quotes")
    return value


def validate_gallery(raw):
    if not isinstance(raw, list):
        raise HTTPException(400, "gallery must be a list of photos")
    if len(raw) > MAX_GALLERY:
        raise HTTPException(400, f"too many gallery photos (max {MAX_GALLERY})")
    gallery = []
    for photo in raw:
        # Har photo wahi validation jo photo_url ki hai; khaali item galat.
        cleaned = validate_photo_url(photo)
        if cleaned is None:
            raise HTTPException(400, "gallery photos must not be empty")
        gallery.append(cleaned)
    return gallery


def _validate_str_list(raw, field, max_items, max_len):
    if not isinstance(raw, list):
        raise HTTPException(400, f"{field} must be a list")
    if len(raw) > max_items:
        raise HTTPException(400, f"too many {field} (max {max_items})")
    items = []
    for value in raw:
        value = clean_str(value, field, max_len)
        if value and value not in items:
            items.append(value)
    return items


def validate_offer(raw):
    if raw is None:
        return None
    if not isinstance(raw, dict):
        raise HTTPException(400, "offer must be an object or null")
    # Offer sirf {title, percent} hai — flat/min_bill/expiry jaisa
    # field backend me hai hi nahi. Pehle woh chup-chaap ignore ho
    # jata tha: owner ko lagta discount cap/expiry lagi hai, asal me
    # percent har booking par lagta rehta tha. Ajnabi field par saaf
    # 400 do taaki galat ummeed hi na bane.
    unknown = set(raw) - {"title", "percent"}
    if unknown:
        raise HTTPException(
            400, "offer me sirf title aur percent hota hai; "
                 f"ye field nahi chalte: {', '.join(sorted(unknown))}")
    title = clean_str(raw.get("title"), "offer title",
                      MAX_OFFER_TITLE, required=True)
    percent_raw = raw.get("percent")
    if isinstance(percent_raw, bool) \
            or not isinstance(percent_raw, (int, float, str)):
        raise HTTPException(400, "offer percent must be a number 0 to 90")
    try:
        percent = float(percent_raw)
    except (TypeError, ValueError, OverflowError):
        raise HTTPException(400, "offer percent must be a number 0 to 90")
    if not math.isfinite(percent) or percent < 0 or percent > 90:
        raise HTTPException(400, "offer percent must be between 0 and 90")
    return {"title": title,
            "percent": int(percent) if percent == int(percent) else percent}


WEEK_DAYS = ("mon", "tue", "wed", "thu", "fri", "sat", "sun")


def _parse_hhmm(value, field, allow_24=False):
    """'HH:MM' (24h) -> minutes since midnight. Close me 24:00 bhi chalega."""
    if not isinstance(value, str):
        raise HTTPException(400, f"{field} must be HH:MM")
    match = re.fullmatch(r"(\d{1,2}):(\d{2})", value.strip())
    if not match:
        raise HTTPException(400, f"{field} must be HH:MM")
    hour, minute = int(match.group(1)), int(match.group(2))
    if minute > 59 or hour > 23 and not (allow_24 and hour == 24 and minute == 0):
        raise HTTPException(400, f"{field} must be HH:MM")
    return hour * 60 + minute


def _hhmm(minutes):
    return f"{minutes // 60:02d}:{minutes % 60:02d}"


def validate_weekly_hours(raw):
    if raw is None:
        return None
    if not isinstance(raw, dict) or not raw:
        raise HTTPException(400, "weekly_hours must be an object or null")
    unknown = set(raw) - set(WEEK_DAYS)
    if unknown:
        raise HTTPException(
            400, "weekly_hours days must be mon, tue, wed, thu, fri, sat, sun")
    hours = {}
    for day in WEEK_DAYS:
        entry = raw.get(day)
        if entry is None:
            # Din nahi bheja -> default 09:00-21:00 khula (contract me
            # saare 7 din bhejna hai; band din closed:true se batao).
            hours[day] = {"open": "09:00", "close": "21:00", "closed": False}
            continue
        if not isinstance(entry, dict):
            raise HTTPException(400, f"weekly_hours.{day} must be an object")
        closed_raw = entry.get("closed", False)
        if isinstance(closed_raw, bool):
            closed = closed_raw
        elif closed_raw in (0, 1):
            closed = bool(closed_raw)
        else:
            raise HTTPException(
                400, f"weekly_hours.{day}.closed must be true or false")
        open_min = _parse_hhmm(entry.get("open", "09:00"),
                               f"weekly_hours.{day}.open")
        close_min = _parse_hhmm(entry.get("close", "21:00"),
                                f"weekly_hours.{day}.close", allow_24=True)
        # Overnight chalega: close open se chhota = agle din subah band
        # (18:00-02:00). close == open matlab saaf nahi (0 ghante ya
        # 24 ghante?) — woh reject, 24 ghante ke liye 00:00-24:00 do.
        if not closed and close_min == open_min:
            raise HTTPException(
                400, f"weekly_hours.{day}.close must not equal open "
                     "(overnight ke liye close chhota rakho, "
                     "jaise open 18:00 close 02:00)")
        hours[day] = {"open": _hhmm(open_min), "close": _hhmm(close_min),
                      "closed": closed}
    return hours


def validate_holidays(raw):
    if not isinstance(raw, list):
        raise HTTPException(400, "holidays must be a list of YYYY-MM-DD dates")
    if len(raw) > MAX_HOLIDAYS:
        raise HTTPException(400, f"too many holidays (max {MAX_HOLIDAYS})")
    holidays = []
    for value in raw:
        if not isinstance(value, str) \
                or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", value.strip()):
            raise HTTPException(400, "holidays must be YYYY-MM-DD dates")
        value = value.strip()
        try:
            date.fromisoformat(value)
        except ValueError:
            raise HTTPException(400, "holidays must be valid YYYY-MM-DD dates")
        if value not in holidays:
            holidays.append(value)
    return sorted(holidays)


def validate_bool_field(value, field):
    if isinstance(value, bool):
        return value
    if value in (0, 1):
        return bool(value)
    raise HTTPException(400, f"{field} must be true or false")


def validate_whatsapp(body):
    """Register/PUT ka whatsapp field. Field hi na aaya ho toh None
    (purana value rakho); khaali/null aaya toh '' (hatao); warna
    10-digit Indian number (+91/91/0 prefix chalega) -> 10 digit save.
    Galat number par saaf 400. 'whatsapp_number' alias bhi chalta hai."""
    if "whatsapp" in body:
        raw = body["whatsapp"]
    elif "whatsapp_number" in body:
        raw = body["whatsapp_number"]
    else:
        return None
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return ""
    number = normalize_phone(raw)
    if number is None:
        raise HTTPException(
            400, "whatsapp must be a valid 10-digit Indian number")
    return number


def salon_profile_fields(body, existing=None):
    """Register/PUT ke naye profile fields. existing ho toh sirf bheje
    gaye field badlo; na ho toh defaults. 'verified' owner khud set
    nahi kar sakta — bheja bhi jaye toh ignore (reject nahi)."""
    profile = dict(existing) if existing else {
        "gallery": [], "amenities": [], "languages": [], "offer": None,
        "weekly_hours": None, "holidays": [], "queue_paused": False,
        "verified": False,
    }
    if "gallery" in body:
        profile["gallery"] = validate_gallery(body["gallery"])
    if "amenities" in body:
        profile["amenities"] = _validate_str_list(
            body["amenities"], "amenities", MAX_AMENITIES, MAX_AMENITY_LEN)
    if "languages" in body:
        profile["languages"] = _validate_str_list(
            body["languages"], "languages", MAX_LANGUAGES, MAX_LANGUAGE_LEN)
    if "offer" in body:
        profile["offer"] = validate_offer(body["offer"])
    if "weekly_hours" in body:
        profile["weekly_hours"] = validate_weekly_hours(body["weekly_hours"])
    if "holidays" in body:
        profile["holidays"] = validate_holidays(body["holidays"])
    if "queue_paused" in body:
        profile["queue_paused"] = validate_bool_field(
            body["queue_paused"], "queue_paused")
    return profile


def effective_open(manual_open, holidays, weekly_hours, moment=None):
    """is_open effective: manual open AND aaj holiday nahi AND
    weekly_hours ho toh abhi (IST) us din ke time range me.
    Overnight (18:00-02:00): shaam wala hissa aaj ke entry se, aadhi
    raat ke baad wala hissa KAL ke entry se chalta hai — kal khula tha
    toh aaj holiday/band-din hone par bhi chalti session 02:00 tak
    khuli rahegi, 00:00 par achanak band nahi hogi.
    queue_paused isme nahi hai — woh alag field hai."""
    if not manual_open:
        return False
    moment = moment or now_local()
    holidays = holidays or []
    now_min = moment.hour * 60 + moment.minute
    if weekly_hours:
        # Kal ki overnight session abhi chal rahi hai kya?
        yesterday = moment - timedelta(days=1)
        y_entry = weekly_hours.get(WEEK_DAYS[yesterday.weekday()])
        if y_entry and not y_entry.get("closed") \
                and yesterday.date().isoformat() not in holidays:
            try:
                y_open = _parse_hhmm(y_entry.get("open", "09:00"), "open")
                y_close = _parse_hhmm(y_entry.get("close", "21:00"),
                                      "close", allow_24=True)
            except HTTPException:
                y_open = y_close = None  # purana kharab data: spill nahi
            if y_close is not None and y_close < y_open \
                    and now_min < y_close:
                return True
    if moment.date().isoformat() in holidays:
        return False
    if weekly_hours:
        entry = weekly_hours.get(WEEK_DAYS[moment.weekday()])
        if entry:
            if entry.get("closed"):
                return False
            try:
                open_min = _parse_hhmm(entry.get("open", "09:00"), "open")
                close_min = _parse_hhmm(entry.get("close", "21:00"), "close",
                                        allow_24=True)
            except HTTPException:
                return True  # purana kharab data salon band na kare
            if close_min > open_min:
                if not open_min <= now_min < close_min:
                    return False
            elif now_min < open_min:
                # Overnight entry ka aaj wala hissa sirf shaam se hai;
                # subah wala hissa kal ke entry se upar check ho gaya.
                return False
    return True


def slugify(name):
    slug = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
    return slug or "salon"


def parse_coordinate(value, field, low, high, from_query=False):
    """One latitude/longitude value -> float.
    Galat value (null, string, list, bool, NaN/inf, out of range) -> 400.
    Sirf query string (?lat=..) me value hamesha string hoti hai, isliye
    wahan numeric string chalti hai; JSON body me number hi chahiye."""
    if isinstance(value, bool) or value is None \
            or (isinstance(value, str) and not from_query) \
            or not isinstance(value, (int, float, str)):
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
    accepted). Field bheja hai toh sahi number hona chahiye — null/string/
    galat range par 400. Returns (latitude, longitude, sent_fields)."""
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
    r"([?&](?:lat|lng|latitude|longitude|phone|proof_code|code)=)"
    r"[^&\s\"']+", re.IGNORECASE)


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
    # timeout + busy_timeout: parallel requests me "database is locked"
    # 500 na aaye, writer thoda wait kar le.
    conn = sqlite3.connect(DB_PATH, timeout=30)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA busy_timeout=30000")
    conn.execute("PRAGMA synchronous=NORMAL")
    return conn


# Anchor connection: ek connection hamesha khula rakho. WAL me aakhri
# connection band hote hi SQLite checkpoint karke -wal/-shm file hata
# deta hai, aur agla connection unhe phir banata/recover karta hai.
# Har request apna connection khol-band karti hai, isliye bina anchor
# ke parallel requests me ye churn baar-baar hota tha (load test:
# 50 parallel salon-list 1.2-1.8s, anchor ke saath 0.4-0.6s).
# Ye connection kabhi query ke liye use nahi hota, sirf khula rehta hai.
_anchor_conn = None
_anchor_for = None


def _open_anchor():
    global _anchor_conn, _anchor_for
    if _anchor_for == DB_PATH and _anchor_conn is not None:
        return
    if _anchor_conn is not None:
        try:
            _anchor_conn.close()
        except sqlite3.Error:
            pass
    _anchor_conn = sqlite3.connect(DB_PATH, timeout=30,
                                   check_same_thread=False)
    # Pehli read se -wal/-shm ban jayein aur bane rahein.
    _anchor_conn.execute("SELECT COUNT(*) FROM salons").fetchone()
    _anchor_for = DB_PATH


def _ensure_columns(conn, table, columns):
    """Safe migration: add missing columns to an old DB, keep all data."""
    existing = {row[1] for row in conn.execute(f"PRAGMA table_info({table})")}
    for name, kind in columns.items():
        if name not in existing:
            conn.execute(f"ALTER TABLE {table} ADD COLUMN {name} {kind}")


_init_lock = threading.Lock()
_initialized_for = None


def init_db():
    """DB taiyaar karo — process me ek baar hi (har request par chalane se
    parallel requests ek dusre ko lock karti thi). DB path badle toh
    phir se chalega."""
    global _initialized_for
    if _initialized_for == DB_PATH:
        return
    with _init_lock:
        if _initialized_for == DB_PATH:
            return
        _init_db_once()
        _open_anchor()
        _initialized_for = DB_PATH


def _init_db_once():
    conn = connect()
    # WAL: readers aur ek writer saath chal sakte hain, locking kam.
    conn.execute("PRAGMA journal_mode=WAL")
    conn.executescript("""
        CREATE TABLE IF NOT EXISTS salons (
            id TEXT PRIMARY KEY, name TEXT, area TEXT, city TEXT, distance_km REAL,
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
            status TEXT, created_date TEXT, created_at TEXT, price NUMERIC,
            auto_assigned INTEGER DEFAULT 0
        );
        CREATE TABLE IF NOT EXISTS reviews (
            id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
            stars INTEGER, text TEXT, name TEXT, created_date TEXT,
            booking_id INTEGER
        );
        CREATE TABLE IF NOT EXISTS reports (
            id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
            reason TEXT, phone TEXT, created_date TEXT, created_at TEXT
        );
        CREATE TABLE IF NOT EXISTS accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT,
            phone TEXT UNIQUE, salt TEXT, pw_hash TEXT,
            token_version INTEGER DEFAULT 0,
            favourites TEXT DEFAULT '[]', created_at TEXT
        );
    """)
    # Migrate a DB created by an older version (no data is lost).
    _ensure_columns(conn, "salons", {"photo_url": "TEXT", "upi_id": "TEXT",
                                     "latitude": "REAL", "longitude": "REAL",
                                     "city": "TEXT",
                                     "gallery": "TEXT", "amenities": "TEXT",
                                     "languages": "TEXT", "offer": "TEXT",
                                     "weekly_hours": "TEXT",
                                     "holidays": "TEXT",
                                     "queue_paused": "INTEGER DEFAULT 0",
                                     "verified": "INTEGER DEFAULT 0",
                                     "account_id": "INTEGER",
                                     "whatsapp": "TEXT",
                                     # Owner aakhri baar kab active tha
                                     # (login/queue/edit) — stale salon
                                     # pehchanne ke liye public field.
                                     "owner_last_active_at": "TEXT",
                                     # token_date: current/last_token kis
                                     # IST din ke hain (roz reset).
                                     "token_date": "TEXT"})
    # Recovery code DB me sirf salt+hash; asal code ek baar dikhta hai.
    # token_version: recovery-code reset par badhta hai, taaki reset
    # se pehle ke owner token (chori hue bhi) turant invalid ho jayein.
    _ensure_columns(conn, "owners", {"recovery_salt": "TEXT",
                                     "recovery_hash": "TEXT",
                                     "token_version": "INTEGER DEFAULT 0"})
    # price = booking ke time ka service price (report ki kamai sahi rahe
    # agar owner baad me price badal de). Purani rows me NULL -> report
    # current price use karega.
    _ensure_columns(conn, "bookings", {"created_at": "TEXT", "created_date": "TEXT",
                                       "price": "NUMERIC",
                                       "auto_assigned": "INTEGER DEFAULT 0",
                                       "note": "TEXT", "style_link": "TEXT",
                                       "services": "TEXT",
                                       "total_price": "NUMERIC",
                                       "est_minutes": "INTEGER",
                                       "proof_code": "TEXT",
                                       "source": "TEXT DEFAULT 'online'",
                                       "cancel_reason": "TEXT",
                                       "account_id": "INTEGER"})
    _ensure_columns(conn, "reviews", {"booking_id": "INTEGER",
                                      "barber_rating": "INTEGER",
                                      "owner_reply": "TEXT",
                                      # Review kis barber ke kaam par tha
                                      # (booking se snapshot).
                                      "barber": "TEXT"})
    # Purane reviews me barber booking se bhar do (ek baar ka backfill).
    conn.execute(
        "UPDATE reviews SET barber=(SELECT barber FROM bookings "
        "WHERE bookings.id=reviews.booking_id) "
        "WHERE barber IS NULL AND booking_id IS NOT NULL")
    # Duplicate token / duplicate review DB level par bhi ruke. Purani DB
    # me pehle se duplicates hon toh index nahi banega — app phir bhi
    # chale, isliye error ignore (nayi bookings transaction se safe hain).
    for index_sql in (
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_booking_token "
            "ON bookings(salon_id, created_date, token_number)",
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_review_booking "
            "ON reviews(booking_id) WHERE booking_id IS NOT NULL",
            # Queue/duplicate/report queries ke liye (load test ke baad).
            "CREATE INDEX IF NOT EXISTS idx_bookings_queue "
            "ON bookings(salon_id, created_date, status, token_number)",
            "CREATE INDEX IF NOT EXISTS idx_reviews_salon "
            "ON reviews(salon_id)",
            "CREATE INDEX IF NOT EXISTS idx_bookings_phone "
            "ON bookings(customer_phone, id)",
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_booking_proof "
            "ON bookings(proof_code) WHERE proof_code IS NOT NULL",
            "CREATE INDEX IF NOT EXISTS idx_reports_salon "
            "ON reports(salon_id)",
            "CREATE INDEX IF NOT EXISTS idx_bookings_account "
            "ON bookings(account_id, id)",
            # Ek account = ek salon, DB level par bhi.
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_salons_account "
            "ON salons(account_id) WHERE account_id IS NOT NULL"):
        try:
            conn.execute(index_sql)
        except sqlite3.IntegrityError:
            pass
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
    # Migrated old DB: sample salons seeded before city existed get
    # city="Aurangabad" backfilled (their area is already in the row).
    # Sirf khaali city par — owner ki apni city kabhi overwrite nahi hogi.
    for s in SAMPLE_SALONS:
        conn.execute(
            "UPDATE salons SET city=? WHERE id=? "
            "AND (city IS NULL OR city='')",
            (s["city"], s["id"]))
    # Seed sample salons + owners only on first run (empty table), and
    # only when allowed: production deploy sets HAIRCUTTING_SEED_SAMPLE=0
    # so no fake salon is ever bookable on the real server.
    count = conn.execute("SELECT COUNT(*) FROM salons").fetchone()[0]
    if count == 0 and os.environ.get("HAIRCUTTING_SEED_SAMPLE", "1") != "0":
        for s in SAMPLE_SALONS:
            conn.execute(
                "INSERT INTO salons (id, name, area, city, distance_km, rating,"
                " review_count, phone, is_open, current_number, last_token,"
                " opening_time, closing_time, services, barbers, photo_url,"
                " upi_id, latitude, longitude, whatsapp, token_date)"
                " VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (s["id"], s["name"], s["area"], s["city"], s["distance_km"],
                 s["rating"],
                 s["review_count"], s["phone"], 1 if s["is_open"] else 0,
                 s["current_number"], s["last_token"], s["opening_time"],
                 s["closing_time"], json.dumps(s["services"]),
                 json.dumps(s["barbers"]), None, None,
                 s["latitude"], s["longitude"],
                 normalize_phone(s["phone"]) or "",
                 # Sample queue number aaj ke hain; kal se roz reset.
                 today_local().isoformat()),
            )
            salt = secrets.token_hex(16)
            pw_hash = hash_password(OWNER_SEED_PASSWORD, salt)
            conn.execute(
                "INSERT INTO owners (username, salon_id, salt, pw_hash) "
                "VALUES (?,?,?,?)", (s["id"], s["id"], salt, pw_hash))
    conn.commit()
    conn.close()


def _row_est_minutes(row):
    """Booking ka est_minutes; purani row me NULL/galat ho toh 30
    (service duration ka default bhi 30 hi hai)."""
    try:
        value = row["est_minutes"]
    except (KeyError, IndexError, TypeError):
        value = None
    try:
        minutes = int(float(value)) if value is not None else 30
    except (TypeError, ValueError, OverflowError):
        minutes = 30
    return minutes if minutes > 0 else 30


def _eta_range(rows):
    """Queue rows (waiting/serving) ke peeche khade naye customer ka
    wait range [min, max] minute me. Waiting walo ka poora est dono
    me gina jata hai; serving wala kabhi bhi khatam ho sakta hai
    (kitna hua, backend ko nahi pata) isliye uska est sirf max me.
    Khaali queue -> [0, 0]."""
    waiting = sum(_row_est_minutes(r) for r in rows
                  if r["status"] == "waiting")
    serving = sum(_row_est_minutes(r) for r in rows
                  if r["status"] == "serving")
    return [waiting, waiting + serving]


def _queues_from_rows(barbers, rows):
    """Queue hisaab pehle se laayi hui booking rows se (rows token order
    me hon). Salon list me sab salon ki rows ek hi query se aati hain,
    isliye hisaab alag rakha hai."""
    names = list(barbers)
    for r in rows:  # a barber removed from the list still shows while busy
        if r["barber"] and r["barber"] not in names:
            names.append(r["barber"])
    queues = []
    for name in names:
        mine = [r for r in rows if r["barber"] == name]
        serving = [r["token_number"] for r in mine if r["status"] == "serving"]
        waiting = [r["token_number"] for r in mine if r["status"] == "waiting"]
        eta = _eta_range(mine)
        queues.append({
            "barber": name,
            "now_serving": serving[0] if serving else None,
            "waiting": len(waiting),
            "next_token": waiting[0] if waiting else None,
            # Is barber ki queue me abhi judne par wait range.
            "eta_min_minutes": eta[0],
            "eta_max_minutes": eta[1],
            "eta_range_minutes": eta,
        })
    return queues


def barber_queues(salon_id, barbers, conn):
    """Barber-wise queue hisaab for today:
    [{barber, now_serving, waiting, next_token}] — tokens are salon-wise,
    now_serving/next_token are token numbers (or None)."""
    rows = conn.execute(
        "SELECT barber, token_number, status, est_minutes FROM bookings "
        "WHERE salon_id=? AND created_date=? AND status IN ('waiting','serving') "
        "ORDER BY token_number",
        (salon_id, today_local().isoformat()),
    ).fetchall()
    return _queues_from_rows(barbers, rows)


def _json_loads(raw, default):
    try:
        value = json.loads(raw) if isinstance(raw, str) else raw
    except (TypeError, ValueError):
        return default
    return default if value is None else value


def salon_to_dict(row, conn=None, queue_rows=None):
    d = dict(row)
    d.setdefault("latitude", None)   # very old rows / pre-migration safety
    d["city"] = d.get("city") or ""  # purani row / bina city wala salon
    d["area"] = d.get("area") or ""
    d.setdefault("longitude", None)
    # Manual switch alag rakho; is_open effective hai (holiday/hours ke
    # saath). PUT manual value raw row se leta hai, yahan se nahi.
    manual_open = bool(d.get("is_open"))
    d["manual_is_open"] = manual_open
    services = _json_loads(d.get("services"), [])
    d["services"] = [normalize_service(s) for s in services] \
        if isinstance(services, list) else []
    barbers = _json_loads(d.get("barbers"), [])
    d["barbers"] = barbers if isinstance(barbers, list) else []
    for field in ("gallery", "amenities", "languages", "holidays"):
        value = _json_loads(d.get(field), [])
        d[field] = value if isinstance(value, list) else []
    offer = _json_loads(d.get("offer"), None)
    d["offer"] = offer if isinstance(offer, dict) else None
    weekly = _json_loads(d.get("weekly_hours"), None)
    d["weekly_hours"] = weekly if isinstance(weekly, dict) else None
    d["queue_paused"] = bool(d.get("queue_paused"))
    d["verified"] = bool(d.get("verified"))
    d["whatsapp"] = d.get("whatsapp") or ""
    # Token roz reset: current/last_token kal ke hain toh aaj queue
    # khaali dikhe (asal reset pehli booking/next par DB me bhi hota
    # hai — _rollover_token_day). token_date na ho (purani DB) toh
    # purana number hi dikhao, pehli booking use sahi kar degi.
    if d.get("token_date") and d["token_date"] != today_local().isoformat():
        d["current_number"] = 0
        d["last_token"] = 0
    d.pop("token_date", None)  # andar ka hisaab hai, response me nahi
    d.pop("account_id", None)  # malik account ka id public nahi
    d["is_open"] = effective_open(manual_open, d["holidays"],
                                  d["weekly_hours"])
    # Card layout ke liye taiyaar field: sabse sasti active service ka
    # daam (offer katkar, booking wala hi hisaab) — "₹X se shuru".
    # Active service hi na ho toh None.
    prices = []
    for service in d["services"]:
        if not isinstance(service, dict) or not service.get("active", True):
            continue
        try:
            price = float(service.get("price"))
        except (TypeError, ValueError):
            continue
        if math.isfinite(price) and price >= 0:
            prices.append(price)
    d["price_from"] = _apply_offer(min(prices), d["offer"]) if prices else None
    if queue_rows is not None:
        # Caller ne sab salon ki queue rows ek query se la di hain.
        rows = queue_rows
        d["barber_queues"] = _queues_from_rows(d["barbers"], rows)
    else:
        own_conn = conn is None
        if own_conn:
            conn = connect()
        try:
            rows = conn.execute(
                "SELECT barber, token_number, status, est_minutes "
                "FROM bookings WHERE salon_id=? AND created_date=? "
                "AND status IN ('waiting','serving') "
                "ORDER BY token_number",
                (d["id"], today_local().isoformat())).fetchall()
            d["barber_queues"] = _queues_from_rows(d["barbers"], rows)
        finally:
            if own_conn:
                conn.close()
    # Kul waiting (sab barber jodkar) — card par ek number dikhane ke
    # liye; barber-wise hisaab barber_queues me pehle jaisa hi hai.
    # Bina-barber salon ki queue barber_queues me aati hi nahi, isliye
    # waiting rows se seedha ginno (dono haal me sahi).
    d["waiting_count"] = sum(1 for r in rows if r["status"] == "waiting")
    # ETA range: abhi judne wale ko sabse khaali barber ki queue ka
    # wait [min, max] minute. Bina barber -> poori salon queue ek hi.
    # Band / queue-paused salon par ETA ka matlab nahi -> null, taaki
    # frontend galti se "0 minute" na dikha de.
    if not d["is_open"] or d["queue_paused"]:
        d["eta_min_minutes"] = None
        d["eta_max_minutes"] = None
        d["eta_range_minutes"] = None
    elif d["barber_queues"]:
        eta = min((q["eta_range_minutes"] for q in d["barber_queues"]),
                  key=lambda e: (e[1], e[0]))
        d["eta_min_minutes"], d["eta_max_minutes"] = eta
        d["eta_range_minutes"] = eta
    else:
        eta = _eta_range(rows)
        d["eta_min_minutes"], d["eta_max_minutes"] = eta
        d["eta_range_minutes"] = eta
    # Owner stale haal: aakhri owner activity (login / queue badalna /
    # walk-in / salon edit / owner panel khula hona). Kabhi active hi
    # nahi (sample/purana salon) -> teeno null/False, frontend
    # "owner ne haal me queue nahi dekhi" jaisa dikha sakta hai.
    last_active = d.get("owner_last_active_at") or None
    d["owner_last_active_at"] = last_active
    minutes_ago = None
    if last_active:
        try:
            seen = datetime.fromisoformat(str(last_active))
            if seen.tzinfo is None:
                seen = seen.replace(tzinfo=IST)
            minutes_ago = max(
                0, int((now_local() - seen).total_seconds() // 60))
        except ValueError:
            d["owner_last_active_at"] = None
    d["owner_last_active_minutes_ago"] = minutes_ago
    d["owner_recently_active"] = bool(
        minutes_ago is not None and minutes_ago <= 30)
    return d


def get_salon_or_404(salon_id):
    conn = connect()
    row = conn.execute("SELECT * FROM salons WHERE id = ?", (salon_id,)).fetchone()
    conn.close()
    if row is None:
        raise HTTPException(404, "salon not found")
    return row


WALK_IN_PHONE_PREFIX = "walkin-"

# SQLite INTEGER 64-bit hai; isse bada id query me bind karte hi
# OverflowError -> 500 aata tha (GET/cancel/review/reply sab par).
# Aisa id exist hi nahi kar sakta, seedha 404 do.
MAX_SQLITE_ID = 9223372036854775807


def _id_exists_possible(value):
    return isinstance(value, int) and not isinstance(value, bool) \
        and 1 <= value <= MAX_SQLITE_ID


def booking_to_dict(row):
    """Bookings carry 'token' + 'service' (what the app/website read) and
    'token_number' + 'service_name' (the DB column names)."""
    d = dict(row)
    d["token"] = d["token_number"]
    d["service"] = d["service_name"]
    # Barber backend ne khud chuna tha ya customer ne? Purani rows me
    # column NULL/0 hai -> False.
    d["auto_assigned"] = bool(d.get("auto_assigned"))
    # Walk-in bina phone: DB me dummy unique internal phone hai, woh
    # kabhi bahar nahi dikhega — phone null aayega.
    phone = d.get("customer_phone")
    if isinstance(phone, str) and phone.startswith(WALK_IN_PHONE_PREFIX):
        phone = None
    d["customer_phone"] = phone
    d["phone"] = phone
    services = _json_loads(d.get("services"), None)
    if not isinstance(services, list) or not services:
        services = [d["service_name"]] if d.get("service_name") else []
    d["services"] = services
    if d.get("total_price") is None:
        d["total_price"] = d.get("price")
    d.setdefault("est_minutes", None)
    d.setdefault("proof_code", None)
    d["source"] = d.get("source") or "online"
    d["note"] = d.get("note") or ""
    d["style_link"] = d.get("style_link") or ""
    d["cancel_reason"] = d.get("cancel_reason") or ""
    # My Bookings card ke liye: booking chal rahi hai ya khatam.
    d["is_active"] = d.get("status") in ("waiting", "serving")
    d.setdefault("account_id", None)
    d.setdefault("eta_min_minutes", None)
    d.setdefault("eta_max_minutes", None)
    d.setdefault("eta_range_minutes", None)
    return d


def enrich_bookings(conn, bookings):
    """History/detail card ke liye salon ki public jaankari jodo:
    salon_name/area/city/photo_url, salon ka abhi ka number
    (now_serving) aur is booking se aage kitne log (people_ahead,
    sirf aaj ki active booking par; warna None). Ye sab public salon/
    queue jaankari hai — customer ka personal data isse nahi badhta,
    mask wala niyam jaisa tha waisa hi hai. Saath me ETA range
    (eta_min/max/range_minutes): aage walo ke est_minutes se wait
    [min, max]; serving booking ka wait [0, 0]; khatam/purani
    booking par null."""
    if not bookings:
        return bookings
    salon_ids = sorted({b["salon_id"] for b in bookings if b.get("salon_id")})
    salons = {}
    if salon_ids:
        marks = ",".join("?" * len(salon_ids))
        for row in conn.execute(
                f"SELECT id, name, area, city, photo_url, current_number,"
                f" token_date FROM salons WHERE id IN ({marks})",
                salon_ids):
            salons[row["id"]] = row
    today = today_local().isoformat()
    for booking in bookings:
        salon = salons.get(booking.get("salon_id"))
        booking["salon_name"] = salon["name"] if salon else ""
        booking["salon_area"] = (salon["area"] or "") if salon else ""
        booking["salon_city"] = (salon["city"] or "") if salon else ""
        booking["salon_photo_url"] = salon["photo_url"] if salon else None
        # Token roz reset: kal ka current_number aaj ka nahi hai.
        booking["now_serving"] = (
            (salon["current_number"] or 0)
            if salon and salon["token_date"] == today else 0)
        booking["people_ahead"] = None
        booking["eta_min_minutes"] = None
        booking["eta_max_minutes"] = None
        booking["eta_range_minutes"] = None
        if booking.get("is_active") and booking.get("created_date") == today:
            if booking.get("status") == "serving":
                booking["people_ahead"] = 0
                booking["eta_min_minutes"] = 0
                booking["eta_max_minutes"] = 0
                booking["eta_range_minutes"] = [0, 0]
            else:
                # Apne barber ki queue me aage wale; barber na ho toh
                # poore salon ki queue.
                barber = booking.get("barber") or ""
                if barber:
                    ahead = conn.execute(
                        "SELECT status, est_minutes FROM bookings"
                        " WHERE salon_id=? AND created_date=? AND barber=?"
                        " AND status IN ('waiting','serving')"
                        " AND token_number < ?",
                        (booking["salon_id"], today, barber,
                         booking["token_number"])).fetchall()
                else:
                    ahead = conn.execute(
                        "SELECT status, est_minutes FROM bookings"
                        " WHERE salon_id=? AND created_date=?"
                        " AND status IN ('waiting','serving')"
                        " AND token_number < ?",
                        (booking["salon_id"], today,
                         booking["token_number"])).fetchall()
                booking["people_ahead"] = len(ahead)
                eta = _eta_range(ahead)
                booking["eta_min_minutes"], booking["eta_max_minutes"] = eta
                booking["eta_range_minutes"] = eta
    return bookings


def review_to_dict(row):
    d = dict(row)
    d.setdefault("barber_rating", None)
    d["owner_reply"] = d.get("owner_reply") or ""
    # Kis barber ke kaam par review tha (booking se snapshot; purane
    # review me backfill, na mile toh khaali).
    d["barber"] = d.get("barber") or ""
    d["barber_name"] = d["barber"]
    return d


# --- passwords + tokens (stdlib only) ---------------------------------------
def hash_password(password, salt):
    # PBKDF2 with 100k rounds — no extra dependency needed.
    return hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 100_000).hex()


def _dummy_hash(secret):
    """Account na mile tab bhi utna hi PBKDF2 chalao. Pehle unknown
    username par jawab ~2ms me aur asal username par galat password
    ~45ms me aata tha — sirf time dekh kar pata chal jata tha ki
    salon/username exist karta hai ya nahi (enumeration)."""
    hash_password(secret, "dummy-salt-not-a-real-account")


# Recovery code: XXXX-XXXX, confusing akshar (0/O/1/I) nahi. DB me sirf
# salt+PBKDF2 hash; asal code sirf ek baar response me dikhta hai.
_RECOVERY_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def make_recovery_code():
    part = lambda: "".join(secrets.choice(_RECOVERY_ALPHABET)
                           for _ in range(4))
    return f"{part()}-{part()}"


def _normalize_recovery_code(raw):
    if not isinstance(raw, str) or len(raw) > 20:
        return None
    code = re.sub(r"[^A-Za-z0-9]", "", raw).upper()
    return code or None


def store_recovery_code(conn, salon_id):
    """Naya recovery code banao, hash save karo (purana invalid), code do."""
    code = make_recovery_code()
    salt = secrets.token_hex(16)
    conn.execute(
        "UPDATE owners SET recovery_salt=?, recovery_hash=? WHERE salon_id=?",
        (salt, hash_password(_normalize_recovery_code(code), salt), salon_id))
    return code


def make_proof_code(conn):
    """6-char uppercase alphanum proof code, DB me pehle se na ho."""
    for _ in range(20):
        code = "".join(secrets.choice(_RECOVERY_ALPHABET) for _ in range(6))
        if not conn.execute("SELECT 1 FROM bookings WHERE proof_code=?",
                            (code,)).fetchone():
            return code
    return "".join(secrets.choice(_RECOVERY_ALPHABET) for _ in range(6))


def make_token(salon_id, token_version=0):
    # Simple signed token: base64(payload) + "." + hmac signature.
    # tv = owners.token_version us samay ka; reset ke baad purane
    # token ka tv peeche reh jata hai aur woh invalid ho jata hai.
    payload = json.dumps({"salon_id": salon_id,
                          "exp": int(time.time()) + 86400,
                          "tv": token_version or 0})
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
    if not isinstance(payload, dict) \
            or not isinstance(payload.get("salon_id"), str) \
            or not isinstance(payload.get("exp"), (int, float)):
        raise HTTPException(401, "bad token")
    if payload["exp"] < time.time():
        raise HTTPException(401, "token expired")
    # Purane token me tv nahi hai -> 0 (deploy se pehle ke token reset
    # hone tak chalte rahenge, phir invalid).
    tv = payload.get("tv", 0)
    if isinstance(tv, bool) or not isinstance(tv, int):
        raise HTTPException(401, "bad token")
    return payload["salon_id"], tv


def _touch_owner_active(conn, salon_id, current_value="__read__"):
    """Owner activity ka samay salon par likho (stale pehchan ke
    liye). Har owner-panel poll par DB write na ho, isliye 60 second
    se taaza value par chhod do. Caller commit karega (ya yahi conn
    band hone se pehle commit karna uski zimmedari hai)."""
    if current_value == "__read__":
        row = conn.execute(
            "SELECT owner_last_active_at FROM salons WHERE id=?",
            (salon_id,)).fetchone()
        current_value = row["owner_last_active_at"] if row else None
    if current_value:
        try:
            seen = datetime.fromisoformat(str(current_value))
            if seen.tzinfo is None:
                seen = seen.replace(tzinfo=IST)
            if (now_local() - seen).total_seconds() < 60:
                return
        except ValueError:
            pass
    conn.execute(
        "UPDATE salons SET owner_last_active_at=? WHERE id=?",
        (now_local().isoformat(timespec="seconds"), salon_id))


def require_owner(salon_id, authorization):
    # Owner of THIS salon only — one salon cannot touch another's queue.
    owner_salon, tv = check_token(authorization)
    if owner_salon != salon_id:
        raise HTTPException(403, "not the owner of this salon")
    # Recovery-code reset ke baad ke purane token yahan rukte hain.
    conn = connect()
    row = conn.execute(
        "SELECT o.token_version, s.owner_last_active_at FROM owners o"
        " LEFT JOIN salons s ON s.id=o.salon_id WHERE o.salon_id=?",
        (salon_id,)).fetchone()
    if row is None or (row["token_version"] or 0) != tv:
        conn.close()
        raise HTTPException(401, "login again")
    # Sahi owner action = owner active hai (queue/edit/walk-in/panel).
    # Galat token par upar hi ruk gaya, activity nahi banti.
    _touch_owner_active(conn, salon_id, row["owner_last_active_at"])
    conn.commit()
    conn.close()


# --- customer accounts -------------------------------------------------------
# Mobile + password account (Google/OTP nahi hai). Guest browse/booking
# bina account ke bhi chalta hai; account ho toh booking/favourite/
# apna salon usi se judte hain. Token owner token jaisa hi signed hai
# par payload me kind="account" hai — owner token account endpoint par
# aur account token owner endpoint par nahi chalega (dono 401).
def make_account_token(account_id, token_version=0):
    payload = json.dumps({"kind": "account", "account_id": account_id,
                          "exp": int(time.time()) + 86400 * 30,
                          "tv": token_version or 0})
    body = base64.urlsafe_b64encode(payload.encode()).decode()
    sig = hmac.new(JWT_SECRET.encode(), body.encode(),
                   hashlib.sha256).hexdigest()
    return body + "." + sig


def account_to_dict(row):
    return {"id": row["id"], "name": row["name"], "phone": row["phone"]}


def require_account(authorization):
    """Authorization Bearer account-token -> account row, warna 401.
    Logout token_version badha deta hai, isliye purane saare token
    (sab device) turant band ho jate hain."""
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(401, "login required")
    token = authorization[7:]
    try:
        body, sig = token.rsplit(".", 1)
        payload = json.loads(
            base64.urlsafe_b64decode(body.encode()).decode())
    except Exception:
        raise HTTPException(401, "bad token")
    good = hmac.new(JWT_SECRET.encode(), body.encode(),
                    hashlib.sha256).hexdigest()
    if not hmac.compare_digest(good, sig):
        raise HTTPException(401, "bad token")
    if not isinstance(payload, dict) \
            or payload.get("kind") != "account" \
            or not isinstance(payload.get("account_id"), int) \
            or isinstance(payload.get("account_id"), bool) \
            or not isinstance(payload.get("exp"), (int, float)):
        raise HTTPException(401, "bad token")
    if payload["exp"] < time.time():
        raise HTTPException(401, "token expired")
    tv = payload.get("tv", 0)
    if isinstance(tv, bool) or not isinstance(tv, int):
        raise HTTPException(401, "bad token")
    conn = connect()
    row = conn.execute("SELECT * FROM accounts WHERE id=?",
                       (payload["account_id"],)).fetchone()
    conn.close()
    if row is None or (row["token_version"] or 0) != tv:
        raise HTTPException(401, "login again")
    return row


def optional_account(authorization):
    """Booking/salon-register par Authorization aaya ho toh valid
    account hona hi chahiye (galat/expire token par chup-chaap guest
    nahi banenge — booking account me dikhegi hi nahi, user confuse
    hoga). Header hi na ho toh guest (None)."""
    if not authorization:
        return None
    return require_account(authorization)


# --- app --------------------------------------------------------------------
@app.on_event("startup")
async def startup():
    _install_location_log_redaction()
    if JWT_SECRET_IS_DEFAULT:
        print("WARNING: HAIRCUTTING_JWT_SECRET is not set — using the dev "
              "default secret. Set a long random secret in production.")
    # Sync endpoints threadpool me chalte hain (default 40 thread).
    # SQLite ek hi writer leta hai aur chhoti VM par 40 thread sirf
    # busy-wait/GIL contention badhate hain — load test me 8 thread par
    # 200 parallel booking aur 50 parallel salon-list dono tez hue.
    # Badi machine ho toh HAIRCUTTING_THREADPOOL badha sakte ho.
    try:
        import anyio
        limiter = anyio.to_thread.current_default_thread_limiter()
        limiter.total_tokens = max(
            1, int(os.environ.get("HAIRCUTTING_THREADPOOL", "8")))
    except Exception:
        pass  # limiter na lage toh bhi server chale (default 40)
    init_db()


@app.get("/api/health")
def health():
    return {"status": "ok"}


# --- accounts ----------------------------------------------------------------
MAX_FAVOURITES = 100


@app.post("/api/accounts/register", status_code=201)
def account_register(body: dict, request: Request):
    """Customer account: {name, phone, password} -> 201
    {token, account:{id,name,phone}}. Phone unique (10-digit Indian,
    +91 chalega, normalized save hota hai); password PBKDF2 hash,
    kam se kam 6 akshar. Rate limit 30/hour per IP."""
    init_db()
    if _rate_limited(_account_register_attempts, client_ip(request),
                     REGISTER_LIMIT_PER_HOUR, 3600):
        raise HTTPException(429, "too many registrations, try again later")
    name = clean_str(body.get("name"), "name", MAX_NAME, required=True)
    phone = normalize_phone(body.get("phone"))
    if phone is None:
        raise HTTPException(
            400, "phone must be a valid 10-digit Indian number")
    password = body.get("password")
    if not isinstance(password, str) or len(password) < 6:
        raise HTTPException(400, "password must be at least 6 characters")
    if len(password) > MAX_PASSWORD:
        raise HTTPException(
            400, f"password is too long (max {MAX_PASSWORD} characters)")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        if conn.execute("SELECT 1 FROM accounts WHERE phone=?",
                        (phone,)).fetchone():
            raise HTTPException(
                409, "this phone already has an account, please login")
        salt = secrets.token_hex(16)
        cur = conn.execute(
            "INSERT INTO accounts (name, phone, salt, pw_hash,"
            " token_version, favourites, created_at)"
            " VALUES (?,?,?,?,0,'[]',?)",
            (name, phone, salt, hash_password(password, salt),
             now_local().isoformat(timespec="seconds")))
        conn.commit()
        row = conn.execute("SELECT * FROM accounts WHERE id=?",
                           (cur.lastrowid,)).fetchone()
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()
    return JSONResponse(status_code=201, content={
        "token": make_account_token(row["id"], row["token_version"]),
        "account": account_to_dict(row)})


@app.post("/api/accounts/login")
def account_login(body: dict, request: Request):
    """{phone, password} -> {token, account}. Galat phone/password
    dono par ek hi saaf 401; account na mile tab bhi dummy PBKDF2
    chalta hai (time se pata nahi chalta ki number registered hai).
    Brute limit: 10 galat / 10 minute per IP+phone -> 429."""
    init_db()
    password = body.get("password")
    if not isinstance(password, str) or len(password) > MAX_PASSWORD:
        raise HTTPException(400, "password must be text")
    phone = normalize_phone(body.get("phone"))
    key = (client_ip(request), phone or str(body.get("phone"))[:MAX_PHONE_RAW])
    seq = _auth_attempt_reserve(_account_login_failures, key, 10, 600)
    if seq is None:
        raise HTTPException(429, "too many failed logins, try again later")
    row = None
    if phone is not None:
        conn = connect()
        row = conn.execute("SELECT * FROM accounts WHERE phone=?",
                           (phone,)).fetchone()
        conn.close()
    if row is None:
        _dummy_hash(password)
        _auth_attempt_failed(_account_login_failures, key, seq)
        raise HTTPException(401, "wrong phone or password")
    if not hmac.compare_digest(
            hash_password(password, row["salt"]), row["pw_hash"]):
        _auth_attempt_failed(_account_login_failures, key, seq)
        raise HTTPException(401, "wrong phone or password")
    _auth_attempt_clear(_account_login_failures, key)
    return {"token": make_account_token(row["id"], row["token_version"]),
            "account": account_to_dict(row)}


@app.get("/api/accounts/me")
def account_me(authorization: str = Header(None)):
    init_db()
    return {"account": account_to_dict(require_account(authorization))}


@app.post("/api/accounts/logout")
def account_logout(authorization: str = Header(None)):
    """Token band: token_version badh jata hai, is account ke purane
    saare token (sab device) turant invalid. Phir login karna hoga."""
    init_db()
    account = require_account(authorization)
    conn = connect()
    conn.execute(
        "UPDATE accounts SET token_version=COALESCE(token_version,0)+1"
        " WHERE id=?", (account["id"],))
    conn.commit()
    conn.close()
    return {"ok": True}


@app.get("/api/accounts/me/favourites")
def account_favourites(authorization: str = Header(None)):
    init_db()
    account = require_account(authorization)
    ids = _json_loads(account["favourites"], [])
    return {"salon_ids": ids if isinstance(ids, list) else []}


@app.put("/api/accounts/me/favourites")
def account_favourites_put(body: dict,
                           authorization: str = Header(None)):
    """{salon_ids:[...]} poori list badal deta hai; wahi list wapas.
    Duplicate hata diye jate hain, order bana rehta hai."""
    init_db()
    account = require_account(authorization)
    raw = body.get("salon_ids")
    if not isinstance(raw, list):
        raise HTTPException(400, "salon_ids must be a list")
    if len(raw) > MAX_FAVOURITES:
        raise HTTPException(
            400, f"too many favourites (max {MAX_FAVOURITES})")
    salon_ids = []
    for value in raw:
        value = clean_str(value, "salon_id", MAX_USERNAME + 20,
                          required=True)
        if value not in salon_ids:
            salon_ids.append(value)
    conn = connect()
    conn.execute("UPDATE accounts SET favourites=? WHERE id=?",
                 (json.dumps(salon_ids), account["id"]))
    conn.commit()
    conn.close()
    return {"salon_ids": salon_ids}


@app.get("/api/accounts/me/bookings")
def account_bookings(authorization: str = Header(None)):
    """Account se judi bookings, nayi pehle, max 50 — salon
    naam/area/city/photo, status, token_number, barber, services,
    people_ahead, is_active aur proof_code (sirf malik ko, kyunki
    token se hi khulta hai). Bina token 401; dusre ki booking kabhi
    nahi milti."""
    init_db()
    account = require_account(authorization)
    conn = connect()
    rows = conn.execute(
        "SELECT * FROM bookings WHERE account_id=?"
        " ORDER BY created_at DESC, id DESC LIMIT 50",
        (account["id"],)).fetchall()
    result = enrich_bookings(conn, [booking_to_dict(r) for r in rows])
    conn.close()
    return result


@app.get("/api/accounts/me/salon")
def account_salon(authorization: str = Header(None)):
    """Account se juda apna salon (poora salon object), na ho toh
    404 {detail}. Ek account ka ek hi salon hota hai."""
    init_db()
    account = require_account(authorization)
    conn = connect()
    row = conn.execute("SELECT * FROM salons WHERE account_id=?",
                       (account["id"],)).fetchone()
    if row is None:
        conn.close()
        raise HTTPException(404, "no salon linked to this account")
    salon = salon_to_dict(row, conn)
    conn.close()
    return salon


# --- salons -----------------------------------------------------------------
@app.get("/api/salons")
def list_salons(lat: str = None, lng: str = None,
                latitude: str = None, longitude: str = None,
                q: str = None, search: str = None):
    """All salons. ?q= (ya ?search=) se city/area/naam/address me
    case-insensitive text match — sirf match wale salon aate hain
    (no match -> khaali list). With ?lat=&lng= (customer's location): distance_km is
    calculated for real (haversine) and salons come nearest-first;
    salons without coordinates go last with their stored distance_km.
    Without lat/lng: purana behaviour (stored distance_km order).
    The customer's location is used only for this calculation — it is
    not stored anywhere and is redacted from the access log."""
    init_db()
    needle = (q if q is not None else search) or ""
    needle = needle.strip().lower()
    if len(needle) > MAX_SEARCH:
        raise HTTPException(400, f"search is too long (max {MAX_SEARCH} characters)")
    raw_lat = lat if lat is not None else latitude
    raw_lng = lng if lng is not None else longitude
    # Khaali ?lat=&lng= (frontend location na mile toh bhej sakta hai)
    # matlab location nahi hai — 400 ki jagah normal list do.
    if raw_lat is not None and not raw_lat.strip():
        raw_lat = None
    if raw_lng is not None and not raw_lng.strip():
        raw_lng = None
    if (raw_lat is None) != (raw_lng is None):
        raise HTTPException(400, "lat and lng must be given together")
    user_lat = user_lng = None
    if raw_lat is not None:
        user_lat = parse_coordinate(raw_lat, "lat", -90, 90, from_query=True)
        user_lng = parse_coordinate(raw_lng, "lng", -180, 180, from_query=True)
    conn = connect()
    rows = conn.execute("SELECT * FROM salons ORDER BY distance_km").fetchall()
    # Sab salon ki aaj ki active queue rows EK query me (pehle har salon
    # ke liye alag query chalti thi — salon badhne par list slow hoti).
    queue_rows = conn.execute(
        "SELECT salon_id, barber, token_number, status, est_minutes "
        "FROM bookings "
        "WHERE created_date=? AND status IN ('waiting','serving') "
        "ORDER BY token_number",
        (today_local().isoformat(),),
    ).fetchall()
    conn.close()
    by_salon = {}
    for r in queue_rows:
        by_salon.setdefault(r["salon_id"], []).append(r)
    salons = [salon_to_dict(r, queue_rows=by_salon.get(r["id"], []))
              for r in rows]
    if needle:
        # City/area/naam/address — jo field hai usi me match (address
        # column abhi nahi hai, area hi address jaisa kaam karta hai).
        salons = [salon for salon in salons
                  if needle in (salon.get("name") or "").lower()
                  or needle in (salon.get("city") or "").lower()
                  or needle in (salon.get("area") or "").lower()
                  or needle in (salon.get("address") or "").lower()]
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
def register_salon(body: dict, request: Request,
                   authorization: str = Header(None)):
    """A real salon owner registers: salon + owner login in one step.
    Returns 201 {salon, token} — owner username is the salon id and the
    password is the one given here. Rate limit: REGISTER_LIMIT_PER_HOUR
    (default 30) attempts/hour per IP — nakli salon spam rokne ke liye.
    SAVE=ACCOUNT GATE: salon list/save ke liye account token zaroori
    hai — bina account token 401 (frontend login page dikhayega).
    Salon account se jud jata hai aur turant live hota hai (approval
    nahi); ek account ka dusra salon -> 409 (badlav owner panel se
    karo). Owner login (username+password) purana wala bhi banta hai
    aur chalta hai. Guest sirf browse/booking kar sakta hai, save
    nahi."""
    init_db()
    account = require_account(authorization)
    if _rate_limited(_register_attempts, client_ip(request),
                     REGISTER_LIMIT_PER_HOUR, 3600):
        raise HTTPException(429, "too many registrations, try again later")
    name = clean_str(body.get("name"), "name", MAX_NAME, required=True)
    area = clean_str(body.get("area"), "area", MAX_AREA)
    city = clean_str(body.get("city"), "city", MAX_CITY)
    phone = normalize_phone(body.get("phone"))
    password = body.get("password")
    if phone is None:
        raise HTTPException(400, "phone must be a valid 10-digit Indian number")
    if not isinstance(password, str) or len(password) < 4:
        raise HTTPException(400, "password must be at least 4 characters")
    if len(password) > MAX_PASSWORD:
        raise HTTPException(400, f"password is too long (max {MAX_PASSWORD} characters)")
    opening_time = clean_str(body.get("opening_time"), "opening_time",
                             MAX_TIME) or "9:00 AM"
    closing_time = clean_str(body.get("closing_time"), "closing_time",
                             MAX_TIME) or "9:00 PM"
    services = validate_services(body["services"]) if body.get("services") is not None \
        else [{"name": "Haircut", "price": 150, "minutes": 20,
               "duration_min": 20, "active": True}]
    barbers = validate_barbers(body["barbers"]) if body.get("barbers") is not None else []
    profile = salon_profile_fields(body)
    manual_open = validate_bool_field(body["is_open"], "is_open") \
        if "is_open" in body else True
    photo_url = validate_photo_url(body["photo_url"]) \
        if "photo_url" in body else None
    upi_id = clean_str(body.get("upi_id"), "upi_id", MAX_UPI) or None
    whatsapp = validate_whatsapp(body) or ""
    latitude, longitude, sent = body_coordinates(body)
    if len(sent) == 1:
        raise HTTPException(400, "latitude and longitude must be given together")
    # App may send a chosen username — use it as the salon id/owner login.
    chosen = body.get("username") if body.get("username") is not None \
        else body.get("id")
    if chosen is not None:
        chosen = clean_str(chosen, "username", MAX_USERNAME, required=True)
        if not re.search(r"[a-z0-9]", chosen.lower()):
            raise HTTPException(400, "username must have letters or digits")

    conn = connect()
    try:
        # BEGIN IMMEDIATE: parallel register me slug race / duplicate
        # username par crash nahi, ek-ek karke saaf faisla hoga.
        conn.execute("BEGIN IMMEDIATE")
        if account is not None and conn.execute(
                "SELECT 1 FROM salons WHERE account_id=?",
                (account["id"],)).fetchone():
            raise HTTPException(
                409, "this account already has a salon; "
                     "edit it from the owner panel")
        if chosen is not None:
            salon_id = slugify(chosen)
            if conn.execute("SELECT 1 FROM salons WHERE id=?",
                            (salon_id,)).fetchone() or \
                    conn.execute("SELECT 1 FROM owners WHERE username=?",
                                 (salon_id,)).fetchone():
                raise HTTPException(409, "this username is already taken")
        else:
            # Same naam ka dusra salon -> slug-2, slug-3 ... (crash nahi).
            # Same phone se dusra salon bhi chalega (ek owner, do salon).
            base_slug = slugify(name)[:MAX_USERNAME]
            salon_id, suffix = base_slug, 2
            while conn.execute("SELECT 1 FROM salons WHERE id=?",
                               (salon_id,)).fetchone() or \
                    conn.execute("SELECT 1 FROM owners WHERE username=?",
                                 (salon_id,)).fetchone():
                salon_id = f"{base_slug}-{suffix}"
                suffix += 1
        conn.execute(
            "INSERT INTO salons (id, name, area, city, distance_km, rating,"
            " review_count, phone, is_open, current_number, last_token,"
            " opening_time, closing_time, services, barbers, photo_url,"
            " upi_id, latitude, longitude, gallery, amenities, languages,"
            " offer, weekly_hours, holidays, queue_paused, verified,"
            " whatsapp, token_date, account_id, owner_last_active_at)"
            " VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            (salon_id, name, area, city, 0, 0, 0, phone,
             1 if manual_open else 0, 0, 0,
             opening_time, closing_time, json.dumps(services),
             json.dumps(barbers), photo_url, upi_id, latitude, longitude,
             json.dumps(profile["gallery"]), json.dumps(profile["amenities"]),
             json.dumps(profile["languages"]),
             json.dumps(profile["offer"]) if profile["offer"] else None,
             json.dumps(profile["weekly_hours"])
             if profile["weekly_hours"] else None,
             json.dumps(profile["holidays"]),
             1 if profile["queue_paused"] else 0, 0, whatsapp,
             today_local().isoformat(),
             account["id"],
             now_local().isoformat(timespec="seconds")),
        )
        salt = secrets.token_hex(16)
        conn.execute(
            "INSERT INTO owners (username, salon_id, salt, pw_hash) "
            "VALUES (?,?,?,?)",
            (salon_id, salon_id, salt, hash_password(password, salt)))
        # Recovery code ek hi baar response me; DB me sirf hash gaya.
        recovery_code = store_recovery_code(conn, salon_id)
        conn.commit()
        row = conn.execute("SELECT * FROM salons WHERE id=?", (salon_id,)).fetchone()
        salon = salon_to_dict(row, conn)
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()
    return JSONResponse(status_code=201,
                        content={"salon": salon, "token": make_token(salon_id),
                                 "recovery_code": recovery_code})


@app.put("/api/salons/{salon_id}")
def update_salon(salon_id: str, body: dict, authorization: str = Header(None)):
    init_db()
    require_owner(salon_id, authorization)
    salon = salon_to_dict(get_salon_or_404(salon_id))
    # Only the fields that arrive are updated.
    limits = {"name": MAX_NAME, "area": MAX_AREA,
              "opening_time": MAX_TIME, "closing_time": MAX_TIME}
    for field, max_len in limits.items():
        if field in body:
            salon[field] = clean_str(body[field], field, max_len, required=True)
    if "city" in body:
        salon["city"] = clean_str(body["city"], "city", MAX_CITY)
    if "phone" in body:
        phone = normalize_phone(body["phone"])
        if phone is None:
            raise HTTPException(400, "phone must be a valid 10-digit Indian number")
        salon["phone"] = phone
    if "barbers" in body:
        salon["barbers"] = validate_barbers(body["barbers"])
    if "services" in body:
        salon["services"] = validate_services(body["services"])
    # Manual switch: body me aaya toh wahi, warna purana manual value
    # (effective is_open holiday/hours se false ho sakta hai, woh manual
    # ko overwrite nahi karega).
    manual_open = salon["manual_is_open"]
    if "is_open" in body:
        manual_open = validate_bool_field(body["is_open"], "is_open")
    profile = salon_profile_fields(body, existing={
        field: salon[field] for field in
        ("gallery", "amenities", "languages", "offer", "weekly_hours",
         "holidays", "queue_paused", "verified")})
    if "upi_id" in body:
        salon["upi_id"] = clean_str(body["upi_id"], "upi_id", MAX_UPI) or None
    whatsapp = validate_whatsapp(body)
    if whatsapp is not None:
        salon["whatsapp"] = whatsapp
    if "photo_url" in body:
        # http(s) URL ya image data URI (photo upload, max 200 KB decoded);
        # empty string/null = photo hatao.
        salon["photo_url"] = validate_photo_url(body["photo_url"])
    latitude, longitude, sent = body_coordinates(body)
    if "latitude" in sent:
        salon["latitude"] = latitude
    if "longitude" in sent:
        salon["longitude"] = longitude
    if sent and (salon.get("latitude") is None) != (salon.get("longitude") is None):
        raise HTTPException(400, "latitude and longitude must be given together")
    conn = connect()
    conn.execute(
        "UPDATE salons SET name=?, area=?, city=?, phone=?, is_open=?, "
        "opening_time=?, closing_time=?, upi_id=?, photo_url=?, services=?, "
        "barbers=?, latitude=?, longitude=?, gallery=?, amenities=?, "
        "languages=?, offer=?, weekly_hours=?, holidays=?, queue_paused=?, "
        "whatsapp=? "
        "WHERE id=?",
        (salon["name"], salon["area"], salon.get("city") or "", salon["phone"],
         1 if manual_open else 0, salon["opening_time"], salon["closing_time"],
         salon["upi_id"], salon["photo_url"], json.dumps(salon["services"]),
         json.dumps(salon["barbers"]), salon.get("latitude"),
         salon.get("longitude"), json.dumps(profile["gallery"]),
         json.dumps(profile["amenities"]), json.dumps(profile["languages"]),
         json.dumps(profile["offer"]) if profile["offer"] else None,
         json.dumps(profile["weekly_hours"])
         if profile["weekly_hours"] else None,
         json.dumps(profile["holidays"]),
         1 if profile["queue_paused"] else 0,
         salon.get("whatsapp") or "", salon_id),
    )
    conn.commit()
    row = conn.execute("SELECT * FROM salons WHERE id=?", (salon_id,)).fetchone()
    updated = salon_to_dict(row, conn)
    conn.close()
    return updated


# --- bookings ---------------------------------------------------------------
def _closed_reason(row):
    """Salon abhi band hai toh saaf wajah, warna None. queue_paused
    isme nahi hai (woh alag hai, salon open dikh sakta hai)."""
    if not row["is_open"]:
        return "salon is closed right now"
    holidays = _json_loads(row["holidays"] if "holidays" in row.keys()
                           else None, [])
    weekly = _json_loads(row["weekly_hours"] if "weekly_hours" in row.keys()
                         else None, None)
    moment = now_local()
    # effective_open overnight spill bhi dekhta hai (kal 18:00-02:00
    # khula tha toh aaj 01:00 booking chalegi, holiday ho tab bhi).
    if effective_open(True, holidays, weekly, moment):
        return None
    if moment.date().isoformat() in (holidays or []):
        return "salon is closed today (holiday)"
    return "salon is closed right now (outside opening hours)"


def _parse_service_names(body):
    """services list (names ya {name} objects) ya purana service string.
    Returns list of names, ya None agar kuch bheja hi nahi."""
    raw = body.get("services")
    if isinstance(raw, list) and not raw:
        # Khaali list ke saath service string bhi aaya ho toh use lo;
        # akeli khaali list matlab service bheja hi nahi.
        raw = None
    if raw is not None:
        if not isinstance(raw, list):
            raise HTTPException(400, "services must be a non-empty list")
        if len(raw) > MAX_BOOKING_SERVICES:
            raise HTTPException(
                400, f"too many services (max {MAX_BOOKING_SERVICES})")
        names = []
        for item in raw:
            if isinstance(item, dict):
                item = item.get("name")
            name = clean_str(item, "service", MAX_SERVICE_NAME, required=True)
            if name not in names:
                names.append(name)
        return names
    service_raw = body.get("service") if body.get("service") is not None \
        else body.get("service_name")
    if service_raw is None:
        return None
    name = clean_str(service_raw, "service", MAX_SERVICE_NAME)
    return [name] if name else None


def _resolve_booking_services(salon_services, names):
    """Names -> (total_price_before_offer, est_minutes). Unknown ya
    inactive service -> 400. Salon ke paas service list hi na ho toh
    purana behaviour: naam chalega, price 0, 30 minute."""
    if not salon_services:
        return 0, 30 * len(names)
    by_name = {s["name"]: normalize_service(s) for s in salon_services
               if isinstance(s, dict) and s.get("name")}
    total, minutes = 0, 0
    for name in names:
        service = by_name.get(name)
        if service is None:
            raise HTTPException(400, "no such service at this salon")
        if not service["active"]:
            raise HTTPException(
                400, f"service '{name}' is not available right now")
        total += service.get("price") or 0
        minutes += service["duration_min"]
    return total, minutes


def _apply_offer(total, offer):
    percent = (offer or {}).get("percent") or 0
    try:
        percent = float(percent)
    except (TypeError, ValueError):
        percent = 0
    if percent <= 0:
        # Paisa 2 decimal tak saaf rakho: 10.1 + 20.2 float me
        # 30.299999999999997 banta tha, woh total/customer ko dikhta tha.
        total = round(float(total), 2)
        return int(total) if total == int(total) else total
    discounted = total * (100 - percent) / 100
    return int(math.floor(discounted + 0.5))  # round half up


def _assign_barber(conn, salon_id, today, barbers, barber):
    """Barber empty/missing/'any' -> aaj ke active bookings gin ke sabse
    khaali barber (tie par barbers order me pehla). Transaction ke andar
    chalao taaki parallel booking balance rahe."""
    if not barber or barber.lower() == "any":
        if not barbers:
            return "", False
        rows = conn.execute(
            "SELECT barber, COUNT(*) AS n FROM bookings "
            "WHERE salon_id=? AND created_date=? "
            "AND status IN ('waiting','serving') GROUP BY barber",
            (salon_id, today)).fetchall()
        counts = {r["barber"]: r["n"] for r in rows}
        return min(barbers, key=lambda name: counts.get(name, 0)), True
    if barber not in barbers:
        raise HTTPException(400, "no such barber at this salon")
    return barber, False


def _rollover_token_day(conn, row, today):
    """Token roz reset (IST): naya din = current/last_token 0 se,
    pehli booking ko token 1. Returns (current_number, last_token)
    aaj ke hisaab se; DB me bhi wahi likh deta hai. BEGIN IMMEDIATE
    transaction ke andar chalao taaki parallel booking me duplicate
    token na bane (unique index salon+date+token bhi peeche hai).
    Purani booking history ko kuch nahi hota — woh created_date se
    alag padi hai, sirf aaj ka number reset hota hai."""
    token_date = row["token_date"] if "token_date" in row.keys() else None
    current = row["current_number"] or 0
    last = row["last_token"] or 0
    max_today = conn.execute(
        "SELECT COALESCE(MAX(token_number), 0) FROM bookings "
        "WHERE salon_id=? AND created_date=?",
        (row["id"], today)).fetchone()[0]
    if token_date == today:
        # Aaj ka din chal raha hai; last_token kisi wajah se peeche ho
        # toh aaj ki sabse badi booking se aage rakho (duplicate na ho).
        last = max(last, max_today)
        return current, last
    if max_today:
        # Aaj ki booking pehle se hai par token_date purana/miss hai
        # (purani DB) — number wahi se aage, peeche kabhi nahi.
        last = max(last, max_today)
    elif token_date is not None:
        current, last = 0, 0  # naya din, token 1 se shuru
    else:
        # Purani DB, token_date kabhi set hi nahi hua.
        ever = conn.execute(
            "SELECT 1 FROM bookings WHERE salon_id=? LIMIT 1",
            (row["id"],)).fetchone()
        if ever:
            current, last = 0, 0  # aakhri booking kal/purani thi
        # Warna sample salon ka phantom queue number bana rahe
        # (bina booking row wale demo token), aaj ke liye stamp kar do.
    conn.execute(
        "UPDATE salons SET current_number=?, last_token=?, token_date=? "
        "WHERE id=?", (current, last, today, row["id"]))
    return current, last


def _insert_booking(conn, row, *, customer_name, phone, names, barber,
                    auto_assigned, time_slot, note, style_link, source,
                    account_id=None):
    """Token + proof_code ke saath booking insert (transaction ke andar,
    commit caller karega). price column = total_price snapshot, report
    ki kamai isi se banti hai."""
    salon_id = row["id"]
    services = _json_loads(row["services"], [])
    services = services if isinstance(services, list) else []
    offer = _json_loads(row["offer"] if "offer" in row.keys() else None, None)
    subtotal, est_minutes = _resolve_booking_services(services, names)
    total_price = _apply_offer(subtotal, offer if isinstance(offer, dict)
                               else None)
    today = today_local().isoformat()
    # Naya din (IST) ho toh token 1 se; transaction ke andar hai,
    # parallel booking me duplicate nahi hoga.
    _, last_token = _rollover_token_day(conn, row, today)
    token = last_token + 1
    proof_code = make_proof_code(conn)
    now = now_local()
    service_name = ", ".join(names)
    cur = conn.execute(
        "INSERT INTO bookings (salon_id, token_number, service_name, barber,"
        " customer_name, customer_phone, time_slot, status, created_date,"
        " created_at, price, auto_assigned, note, style_link, services,"
        " total_price, est_minutes, proof_code, source, cancel_reason,"
        " account_id)"
        " VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
        (salon_id, token, service_name, barber or None, customer_name,
         phone, time_slot or None, "waiting", today,
         now.isoformat(timespec="seconds"), total_price,
         1 if auto_assigned else 0, note or "", style_link or "",
         json.dumps(names), total_price, est_minutes, proof_code, source,
         None, account_id),
    )
    conn.execute("UPDATE salons SET last_token=?, token_date=? WHERE id=?",
                 (token, today, salon_id))
    return booking_to_dict({
        "id": cur.lastrowid, "salon_id": salon_id, "token_number": token,
        "service_name": service_name, "barber": barber or None,
        "customer_name": customer_name, "customer_phone": phone,
        "time_slot": time_slot or None, "status": "waiting",
        "created_date": today,
        "created_at": now.isoformat(timespec="seconds"),
        "price": total_price, "auto_assigned": 1 if auto_assigned else 0,
        "note": note or "", "style_link": style_link or "",
        "services": names, "total_price": total_price,
        "est_minutes": est_minutes, "proof_code": proof_code,
        "source": source, "cancel_reason": None,
        "account_id": account_id,
    })


def _validate_style_link(raw):
    link = clean_str(raw, "style_link", MAX_STYLE_LINK)
    if not link:
        return ""
    if not re.fullmatch(r"https?://[^\s/<>\"']+[^\s<>\"']*",
                        link, re.IGNORECASE):
        raise HTTPException(
            400, "style_link must be an http(s) link or empty")
    return link


@app.post("/api/bookings")
def create_booking(body: dict, request: Request,
                   authorization: str = Header(None)):
    """Guest booking bhi chalta hai; account token ho toh booking
    account se jud jati hai (My Bookings me dikhegi). Galat/expire
    token bheja toh 401 — chup-chaap guest nahi banenge."""
    init_db()
    account = optional_account(authorization)
    salon_id = clean_str(body.get("salon_id"), "salon_id", MAX_USERNAME + 20)
    names = _parse_service_names(body)
    barber = clean_str(body.get("barber"), "barber", MAX_NAME)
    customer_name = clean_str(body.get("customer_name"), "customer_name", MAX_NAME)
    raw_phone = body.get("customer_phone")
    if raw_phone is None:
        raw_phone = body.get("phone")
    time_slot = clean_str(body.get("time_slot"), "time_slot", MAX_TIME)
    note = clean_str(body.get("note"), "note", MAX_NOTE)
    style_link = _validate_style_link(body.get("style_link"))
    phone = normalize_phone(raw_phone)

    # Rate limit: max 5 booking attempts per phone (and per phone+IP pair)
    # in one hour. Counted before validation so spam attempts also count.
    ip = client_ip(request)
    phone_key = phone or str(raw_phone)[:MAX_PHONE_RAW]
    over_phone = _rate_limited(_booking_attempts, ("phone", phone_key), 5, 3600)
    over_pair = _rate_limited(_booking_attempts, ("phone+ip", phone_key, ip), 5, 3600)
    if over_phone or over_pair:
        raise HTTPException(429, "too many booking attempts, try again later")

    if not salon_id or not names or not customer_name or raw_phone is None \
            or (isinstance(raw_phone, str) and not raw_phone.strip()):
        raise HTTPException(400, "salon_id, service, customer_name and "
                                 "customer_phone are all required")
    if phone is None:
        raise HTTPException(400, "customer_phone must be a valid 10-digit Indian number")

    conn = connect()
    try:
        # BEGIN IMMEDIATE: token number salon row se isi transaction me
        # banta hai — parallel booking me token duplicate nahi hoga aur
        # duplicate-phone check bhi race nahi karega.
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM salons WHERE id=?",
                           (salon_id,)).fetchone()
        if row is None:
            raise HTTPException(404, "salon not found")
        # Band (manual/holiday/hours) ya queue paused -> 409 saaf error.
        reason = _closed_reason(row)
        if reason:
            raise HTTPException(409, reason)
        if row["queue_paused"]:
            raise HTTPException(
                409, "queue is paused, new bookings are not being "
                     "accepted right now")
        barbers = _json_loads(row["barbers"], [])
        barbers = barbers if isinstance(barbers, list) else []
        today = today_local().isoformat()
        barber, auto_assigned = _assign_barber(
            conn, salon_id, today, barbers, barber)
        # One active (waiting/serving) booking per phone/account per
        # salon — account se dusre phone par bhi dusri active booking
        # nahi banegi.
        active = conn.execute(
            "SELECT customer_phone, account_id FROM bookings"
            " WHERE salon_id=? AND created_date=?"
            " AND status IN ('waiting','serving')",
            (salon_id, today)).fetchall()
        if any(normalize_phone(r["customer_phone"]) == phone
               or (account is not None
                   and r["account_id"] == account["id"])
               for r in active):
            raise HTTPException(
                409, "you already have an active booking at this salon")
        booking = _insert_booking(
            conn, row, customer_name=customer_name, phone=phone, names=names,
            barber=barber, auto_assigned=auto_assigned,
            time_slot=time_slot, note=note, style_link=style_link,
            source="online",
            account_id=account["id"] if account is not None else None)
        conn.commit()
        # Jawab me hi ETA range + salon card fields (people_ahead
        # samet) — frontend ko turant dusri call nahi karni padegi.
        return enrich_bookings(conn, [booking])[0]
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


@app.get("/api/bookings/history")
def booking_history(request: Request, phone: str = None,
                    proof_code: str = None):
    """Us phone ki bookings, nayi pehle, max 50. Phone hi saboot hai
    (poora number jaane bina kisi ki history nahi milti); validate +
    rate limit (20/hour per IP+phone); phone log me redacted hai.
    Phone yaad na ho toh ?proof_code=<booking par mila code> se sirf
    woh ek booking milegi; galat code par 404."""
    init_db()
    if phone is None and proof_code is not None:
        if _rate_limited(_history_attempts,
                         (client_ip(request), "proof_code"), 20, 3600):
            raise HTTPException(429, "too many history requests, "
                                     "try again later")
        given = re.sub(r"[^A-Za-z0-9]", "", str(proof_code)).upper()
        conn = connect()
        row = conn.execute(
            "SELECT * FROM bookings WHERE UPPER(proof_code)=?",
            (given,)).fetchone() if given else None
        if row is None:
            conn.close()
            raise HTTPException(404, "booking not found")
        result = enrich_bookings(conn, [booking_to_dict(row)])
        conn.close()
        return result
    normalized = normalize_phone(phone)
    if normalized is None:
        raise HTTPException(400, "phone must be a valid 10-digit Indian number")
    if _rate_limited(_history_attempts, (client_ip(request), normalized),
                     20, 3600):
        raise HTTPException(429, "too many history requests, try again later")
    conn = connect()
    rows = conn.execute(
        "SELECT * FROM bookings WHERE customer_phone=? "
        "ORDER BY created_at DESC, id DESC LIMIT 50",
        (normalized,)).fetchall()
    # Purani rows me phone +91 format me ho sakta hai — woh bhi milein.
    if len(rows) < 50:
        extra = conn.execute(
            "SELECT * FROM bookings WHERE customer_phone LIKE ? "
            "ORDER BY created_at DESC, id DESC LIMIT 50",
            ("%" + normalized,)).fetchall()
        seen = {r["id"] for r in rows}
        rows = list(rows) + [r for r in extra
                             if r["id"] not in seen
                             and normalize_phone(r["customer_phone"])
                             == normalized]
        rows.sort(key=lambda r: (r["created_at"] or "", r["id"]),
                  reverse=True)
        rows = rows[:50]
    result = enrich_bookings(conn, [booking_to_dict(r) for r in rows])
    conn.close()
    return result


@app.post("/api/salons/{salon_id}/walk-in")
def walk_in_booking(salon_id: str, body: dict,
                    authorization: str = Header(None)):
    """Owner dukaan par aaye customer ko queue me jode. Phone optional:
    na ho toh dummy unique internal phone (response me phone null).
    Owner khud jod raha hai, isliye closed/queue_paused online booking
    rokta hai, walk-in nahi. Barber na do toh auto-assign. Phone diya
    ho aur usi phone ka active token pehle se ho -> 409 (ek phone ek
    active token, online+walk-in ek hi queue)."""
    init_db()
    require_owner(salon_id, authorization)
    customer_name = clean_str(body.get("customer_name"), "customer_name",
                              MAX_NAME, required=True)
    names = _parse_service_names(body)
    if not names:
        raise HTTPException(400, "service is required")
    barber = clean_str(body.get("barber"), "barber", MAX_NAME)
    note = clean_str(body.get("note"), "note", MAX_NOTE)
    raw_phone = body.get("phone")
    if raw_phone is None:
        raw_phone = body.get("customer_phone")
    if raw_phone is None or (isinstance(raw_phone, str)
                             and not raw_phone.strip()):
        phone = WALK_IN_PHONE_PREFIX + secrets.token_hex(8)
    else:
        phone = normalize_phone(raw_phone)
        if phone is None:
            raise HTTPException(
                400, "phone must be a valid 10-digit Indian number")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM salons WHERE id=?",
                           (salon_id,)).fetchone()
        if row is None:
            raise HTTPException(404, "salon not found")
        barbers = _json_loads(row["barbers"], [])
        barbers = barbers if isinstance(barbers, list) else []
        barber, auto_assigned = _assign_barber(
            conn, salon_id, today_local().isoformat(), barbers, barber)
        # Ek phone = ek active token, walk-in par bhi: online booking
        # wala phone walk-in se dusra token nahi lega (bina phone
        # wale walk-in par ye check nahi — dummy phone hai).
        if not phone.startswith(WALK_IN_PHONE_PREFIX):
            active = conn.execute(
                "SELECT customer_phone FROM bookings WHERE salon_id=?"
                " AND created_date=? AND status IN ('waiting','serving')",
                (salon_id, today_local().isoformat())).fetchall()
            if any(normalize_phone(r["customer_phone"]) == phone
                   for r in active):
                raise HTTPException(
                    409, "this phone already has an active booking "
                         "at this salon")
        booking = _insert_booking(
            conn, row, customer_name=customer_name, phone=phone, names=names,
            barber=barber, auto_assigned=auto_assigned, time_slot=None,
            note=note, style_link="", source="walk_in")
        conn.commit()
        return enrich_bookings(conn, [booking])[0]
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


def _mask_booking(booking):
    """Bina saboot ke booking detail: token/status/service/barber/
    salon/price dikhega (app ka status polling chalta rahe), par
    naam mask, phone/proof_code/note/style_link/cancel_reason nahi.
    Pehle sirf booking id ghuma-ghuma kar har customer ka naam+phone
    +proof_code mil jata tha."""
    name = booking.get("customer_name") or ""
    booking["customer_name"] = (name[0] + "***") if name else ""
    booking["customer_phone"] = None
    booking["phone"] = None
    booking["proof_code"] = None
    booking["note"] = ""
    booking["style_link"] = ""
    booking["cancel_reason"] = ""
    booking["account_id"] = None
    booking["masked"] = True
    return booking


def _proof_matches(row, phone_raw, proof_raw):
    """Saboot sahi hai kya: booking wala phone YA booking par mila
    proof_code (case/dash/space ka farak nahi)."""
    if phone_raw is not None:
        phone = normalize_phone(phone_raw)
        if phone is not None \
                and phone == normalize_phone(row["customer_phone"]):
            return True
    if proof_raw is not None and row["proof_code"]:
        given = re.sub(r"[^A-Za-z0-9]", "", str(proof_raw)).upper()
        if given and hmac.compare_digest(
                given, str(row["proof_code"]).upper()):
            return True
    return False


@app.get("/api/bookings/{booking_id}")
def get_booking(booking_id: int, request: Request, phone: str = None,
                proof_code: str = None, code: str = None):
    """Booking detail. Bina saboot: masked (naam/phone/proof nahi,
    sirf token/status waghera — purana app polling toote nahi).
    ?phone=<booking wala number> ya ?proof_code=<booking par mila
    code> sahi ho toh poori detail. Saboot diya par galat ho toh
    403; galat saboot baar-baar try karne par rate limit 429
    (10 galat / 10 minute per IP+booking)."""
    init_db()
    if not _id_exists_possible(booking_id):
        raise HTTPException(404, "booking not found")
    conn = connect()
    row = conn.execute("SELECT * FROM bookings WHERE id=?", (booking_id,)).fetchone()
    if row is None:
        conn.close()
        raise HTTPException(404, "booking not found")
    if phone is None and proof_code is None and code is None:
        # Mask pehle, phir public salon/queue jaankari — personal
        # data bina saboot ke phir bhi nahi milta.
        masked = enrich_bookings(
            conn, [_mask_booking(booking_to_dict(row))])[0]
        conn.close()
        return masked
    key = (client_ip(request), booking_id)
    seq = _auth_attempt_reserve(_proof_attempts, key, 10, 600)
    if seq is None:
        conn.close()
        raise HTTPException(429, "too many wrong proof attempts, "
                                 "try again later")
    if not _proof_matches(row, phone,
                          proof_code if proof_code is not None else code):
        _auth_attempt_failed(_proof_attempts, key, seq)
        conn.close()
        raise HTTPException(
            403, "phone/proof_code does not match this booking")
    _auth_attempt_clear(_proof_attempts, key)
    booking = enrich_bookings(conn, [booking_to_dict(row)])[0]
    conn.close()
    booking["masked"] = False
    return booking


@app.post("/api/bookings/{booking_id}/cancel")
def cancel_booking(booking_id: int, body: dict, request: Request):
    """Customer cancels their own booking — phone must match.
    reason optional (max 200), booking me cancel_reason save hota hai.
    Galat phone baar-baar guess karne par rate limit (10 galat /
    10 minute per IP+booking -> 429) — pehle booking id jaan kar
    phone unlimited guess karke kisi ki booking cancel ho sakti thi,
    jabki booking-detail proof par limit pehle se thi."""
    init_db()
    phone = normalize_phone(body.get("phone"))
    reason_raw = body.get("reason") if body.get("reason") is not None \
        else body.get("cancel_reason")
    cancel_reason = clean_str(reason_raw, "reason", MAX_CANCEL_REASON)
    if not _id_exists_possible(booking_id):
        raise HTTPException(404, "booking not found")
    key = ("cancel", client_ip(request), booking_id)
    seq = _auth_attempt_reserve(_phone_proof_attempts, key, 10, 600)
    if seq is None:
        raise HTTPException(429, "too many wrong phone attempts, "
                                 "try again later")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM bookings WHERE id=?",
                           (booking_id,)).fetchone()
        if row is None:
            _auth_attempt_failed(_phone_proof_attempts, key, seq)
            raise HTTPException(404, "booking not found")
        if phone is None or normalize_phone(row["customer_phone"]) != phone:
            _auth_attempt_failed(_phone_proof_attempts, key, seq)
            raise HTTPException(403, "phone does not match this booking")
        _auth_attempt_clear(_phone_proof_attempts, key)
        if row["status"] not in ("waiting", "serving"):
            raise HTTPException(409, f"a {row['status']} booking cannot be cancelled")
        conn.execute(
            "UPDATE bookings SET status='cancelled', cancel_reason=? "
            "WHERE id=?", (cancel_reason or None, booking_id))
        conn.commit()
        updated = conn.execute("SELECT * FROM bookings WHERE id=?",
                               (booking_id,)).fetchone()
        return booking_to_dict(updated)
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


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
    # Exception aaye toh bhi transaction rollback + connection band,
    # warna BEGIN IMMEDIATE ka write lock leak hokar baaki sab
    # writers ko busy_timeout tak roke rakhta hai.
    conn = connect()
    try:
        # Ek hi transaction: do parallel "next" ek hi customer ko do baar
        # done/serving nahi kar sakte.
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM salons WHERE id=?", (salon_id,)).fetchone()
        # Yahan conn.close() karke raise MAT karo: except wala
        # conn.rollback() band connection par ProgrammingError deta
        # tha aur saaf 400/404 ki jagah 500 aata tha. Rollback+close
        # except/finally ka kaam hai.
        if row is None:
            raise HTTPException(404, "salon not found")
        # Booking ki tarah yahan bhi write lock ke andar salon_to_dict
        # (extra queue query) nahi — sirf barbers/current/last chahiye.
        barbers = json.loads(row["barbers"] or "[]")
        today = today_local().isoformat()
        if barber and barber not in barbers:
            # Barber list se hataya gaya ho par uske customer abhi
            # queue me hon (barber_queues me woh dikhta bhi hai) toh
            # owner uski queue aage badha sake — warna woh customer
            # hamesha ke liye atke rahenge. Bina active booking wala
            # ajnabi barber -> 400.
            busy = conn.execute(
                "SELECT 1 FROM bookings WHERE salon_id=? AND created_date=? "
                "AND barber=? AND status IN ('waiting','serving') LIMIT 1",
                (salon_id, today, barber)).fetchone()
            if not busy:
                raise HTTPException(400, "no such barber at this salon")
        # Naya din ho toh kal ke number phantom gin-gin kar aage na
        # badhein — current/last aaj ke hisaab se (roz reset).
        previous, last_token = _rollover_token_day(conn, row, today)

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
        # Salon-wise, koi serving nahi, par waiting hai: queue asal
        # bookings se chal rahi hai ya sample salon ke phantom number
        # (bina booking row wale token) beech me hain? Phantom gap na
        # ho toh booking-driven chalao — warna serving cancel ke baad
        # "skip" dabane par head skip hone ki jagah serving ban jata
        # tha, aur agle din subah current_number kal ke number se
        # phantom gin-gin kar aage badhta tha. Phantom gap ho (sample
        # salon) toh purana number-wala behaviour hi sahi hai.
        booking_driven = bool(barber or serving or previous == 0)
        if not booking_driven and pick("waiting", None):
            known = conn.execute(
                "SELECT COUNT(DISTINCT token_number) FROM bookings "
                "WHERE salon_id=? AND token_number>? AND token_number<=?",
                (salon_id, previous, last_token)).fetchone()[0]
            booking_driven = known >= last_token - previous
        if booking_driven:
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
            # Cancelled/done/skipped/no-show token par now-serving kabhi
            # nahi rukega — use skip karke aage badho.
            row = conn.execute(
                "SELECT * FROM bookings WHERE salon_id=? AND token_number=? "
                "AND created_date=? AND status IN ('waiting','serving')",
                (salon_id, previous, today)).fetchone()
            if row:
                finished = row
                conn.execute("UPDATE bookings SET status=? WHERE id=?",
                             (new_status, row["id"]))
            current = previous + 1
            while current <= last_token:
                dead = conn.execute(
                    "SELECT 1 FROM bookings WHERE salon_id=? AND token_number=? "
                    "AND created_date=? AND status IN "
                    "('cancelled','done','skipped','no_show')",
                    (salon_id, current, today)).fetchone()
                if not dead:
                    break
                current += 1
            if current > last_token:
                # Queue khatam — koi token serve nahi ho raha.
                current = max(previous, last_token)
                now_serving = None
            else:
                nxt = conn.execute(
                    "SELECT * FROM bookings WHERE salon_id=? AND token_number=? "
                    "AND created_date=? AND status='waiting'",
                    (salon_id, current, today)).fetchone()
                if nxt:
                    promoted = nxt
                    conn.execute("UPDATE bookings SET status='serving' WHERE id=?",
                                 (nxt["id"],))
                now_serving = current
            conn.execute("UPDATE salons SET current_number=? WHERE id=?",
                         (current, salon_id))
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
            "barber_queues": barber_queues(salon_id, barbers, conn),
        }
        conn.close()
        return result
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


def _advance_endpoint(salon_id, new_status, body, authorization):
    init_db()
    require_owner(salon_id, authorization)
    barber = clean_str((body or {}).get("barber"), "barber", MAX_NAME) or None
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
    today = today_local()
    today_iso = today.isoformat()
    conn = connect()
    # Pehle salon ki SAARI purani bookings memory me aati thi — saalon
    # ke data par report bina hadd slow/bada hota. Ab sirf aaj ki rows
    # poori, baaki hisaab distinct phone / last-visit aggregate se.
    todays = conn.execute(
        "SELECT * FROM bookings WHERE salon_id=? AND created_date=?",
        (salon_id, today_iso)).fetchall()
    prior_rows = conn.execute(
        "SELECT DISTINCT customer_phone FROM bookings "
        "WHERE salon_id=? AND created_date<?",
        (salon_id, today_iso)).fetchall()
    # Har phone ki aakhri done visit (naam usi row ka). +91/plain
    # format alag group bante hain, neeche normalize karke merge hote
    # hain — isliye rows customer-ginti jitni hi aati hain.
    last_done_rows = conn.execute(
        "SELECT b.customer_phone, b.customer_name, b.created_date "
        "FROM bookings b JOIN ("
        "  SELECT customer_phone, MAX(created_date) AS last_date "
        "  FROM bookings WHERE salon_id=? AND status='done' "
        "  GROUP BY customer_phone) m "
        "ON b.customer_phone=m.customer_phone "
        "AND b.created_date=m.last_date "
        "WHERE b.salon_id=? AND b.status='done'",
        (salon_id, salon_id)).fetchall()
    conn.close()
    prices = {s["name"]: s["price"] for s in salon["services"]}
    # Kamai booking-time price se (snapshot); purani rows me price NULL
    # hai toh current service price.
    def booking_price(r):
        snapshot = r["price"] if "price" in r.keys() else None
        return snapshot if snapshot is not None \
            else prices.get(r["service_name"], 0)
    # Float jod ka kachra (30.299999...) report me na dikhe.
    earnings = round(sum(booking_price(r) for r in todays
                         if r["status"] == "done"), 2)
    hours = []
    for r in todays:
        try:
            hours.append(datetime.fromisoformat(r["created_at"]).hour)
        except (TypeError, ValueError):
            pass  # old rows without created_at do not vote
    busiest_hour = Counter(hours).most_common(1)[0][0] if hours else None
    today_phones = {normalize_phone(r["customer_phone"]) for r in todays} - {None}
    prior_phones = {normalize_phone(r["customer_phone"])
                    for r in prior_rows} - {None}
    # Repeat reminders: last done visit 25+ days ago, max 20.
    last_done = {}
    for r in last_done_rows:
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
    # Naye pehle, max 200 — saalon ke review ek saath bhejne se list
    # bina hadd badi/slow hoti thi (history par bhi max 50 hai).
    rows = conn.execute(
        "SELECT * FROM reviews WHERE salon_id=? ORDER BY id DESC LIMIT 200",
        (salon_id,)
    ).fetchall()
    conn.close()
    return [review_to_dict(r) for r in rows]


@app.post("/api/salons/{salon_id}/reviews")
def add_review(salon_id: str, body: dict, request: Request):
    """Only a customer whose booking is done can review, once per booking.
    Galat phone guess par cancel jaisa rate limit (10 galat / 10 minute
    per IP+booking -> 429), warna phone guess karke nakli review lag
    sakta tha."""
    init_db()
    get_salon_or_404(salon_id)
    booking_id = body.get("booking_id")
    if booking_id is None:
        raise HTTPException(400, "booking_id is required to post a review")
    if not isinstance(booking_id, int) or isinstance(booking_id, bool):
        raise HTTPException(400, "booking_id must be a number")
    if not _id_exists_possible(booking_id):
        raise HTTPException(404, "booking not found at this salon")
    stars = body.get("stars")
    if not isinstance(stars, int) or isinstance(stars, bool) or stars < 1 or stars > 5:
        raise HTTPException(400, "stars must be 1 to 5")
    text = clean_str(body.get("text"), "text", MAX_REVIEW_TEXT)
    barber_rating = body.get("barber_rating")
    if barber_rating is not None and (
            not isinstance(barber_rating, int)
            or isinstance(barber_rating, bool)
            or barber_rating < 1 or barber_rating > 5):
        raise HTTPException(400, "barber_rating must be 1 to 5")
    phone = normalize_phone(body.get("phone"))
    key = ("review", client_ip(request), booking_id)
    seq = _auth_attempt_reserve(_phone_proof_attempts, key, 10, 600)
    if seq is None:
        raise HTTPException(429, "too many wrong phone attempts, "
                                 "try again later")
    conn = connect()
    try:
        # Transaction: parallel duplicate review / rating race na ho.
        conn.execute("BEGIN IMMEDIATE")
        booking = conn.execute("SELECT * FROM bookings WHERE id=?",
                               (booking_id,)).fetchone()
        if booking is None or booking["salon_id"] != salon_id:
            _auth_attempt_failed(_phone_proof_attempts, key, seq)
            raise HTTPException(404, "booking not found at this salon")
        if phone is None or normalize_phone(booking["customer_phone"]) != phone:
            _auth_attempt_failed(_phone_proof_attempts, key, seq)
            raise HTTPException(403, "phone does not match this booking")
        _auth_attempt_clear(_phone_proof_attempts, key)
        if booking["status"] != "done":
            raise HTTPException(409, "review is allowed only after the booking is done")
        if conn.execute("SELECT 1 FROM reviews WHERE booking_id=?",
                        (booking_id,)).fetchone():
            raise HTTPException(409, "this booking already has a review")
        cur = conn.execute(
            "INSERT INTO reviews (salon_id, stars, text, name, created_date,"
            " booking_id, barber_rating, owner_reply, barber)"
            " VALUES (?,?,?,?,?,?,?,?,?)",
            (salon_id, stars, text, booking["customer_name"],
             today_local().isoformat(), booking_id, barber_rating, None,
             booking["barber"] or ""),
        )
        # Fold the new review into the salon's average rating (fresh row,
        # transaction ke andar — purana rating overwrite nahi hoga).
        salon = conn.execute("SELECT rating, review_count FROM salons "
                             "WHERE id=?", (salon_id,)).fetchone()
        total = salon["rating"] * salon["review_count"] + stars
        count = salon["review_count"] + 1
        conn.execute("UPDATE salons SET rating=?, review_count=? WHERE id=?",
                     (round(total / count, 1), count, salon_id))
        conn.commit()
        review = conn.execute("SELECT * FROM reviews WHERE id=?",
                              (cur.lastrowid,)).fetchone()
        return review_to_dict(review)
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


@app.put("/api/salons/{salon_id}/reviews/{review_id}/reply")
def reply_review(salon_id: str, review_id: int, body: dict,
                 authorization: str = Header(None)):
    """Owner review ka jawab de (reply max 500; khaali = jawab hatao)."""
    init_db()
    require_owner(salon_id, authorization)
    reply = clean_str(body.get("reply"), "reply", MAX_OWNER_REPLY)
    if not _id_exists_possible(review_id):
        raise HTTPException(404, "review not found at this salon")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute(
            "SELECT * FROM reviews WHERE id=? AND salon_id=?",
            (review_id, salon_id)).fetchone()
        if row is None:
            raise HTTPException(404, "review not found at this salon")
        conn.execute("UPDATE reviews SET owner_reply=? WHERE id=?",
                     (reply or None, review_id))
        conn.commit()
        updated = conn.execute("SELECT * FROM reviews WHERE id=?",
                               (review_id,)).fetchone()
        return review_to_dict(updated)
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


@app.post("/api/salons/{salon_id}/report")
def report_salon(salon_id: str, body: dict, request: Request):
    """Customer salon ki shikayat kare. Reports table me save hoti hai;
    owner ko report list nahi milti (koi list endpoint hi nahi hai).
    Rate limit: 5/hour per IP+salon."""
    init_db()
    get_salon_or_404(salon_id)
    if _rate_limited(_report_attempts, (client_ip(request), salon_id),
                     5, 3600):
        raise HTTPException(429, "too many reports, try again later")
    reason = clean_str(body.get("reason"), "reason", MAX_REPORT_REASON,
                       required=True)
    phone = None
    if body.get("phone") is not None and str(body["phone"]).strip():
        phone = normalize_phone(body["phone"])
        if phone is None:
            raise HTTPException(
                400, "phone must be a valid 10-digit Indian number")
    conn = connect()
    conn.execute(
        "INSERT INTO reports (salon_id, reason, phone, created_date,"
        " created_at) VALUES (?,?,?,?,?)",
        (salon_id, reason, phone, today_local().isoformat(),
         now_local().isoformat(timespec="seconds")))
    conn.commit()
    conn.close()
    return {"ok": True}


# --- auth -------------------------------------------------------------------
@app.post("/api/auth/login")
def login(body: dict, request: Request):
    init_db()
    username = clean_str(body.get("username"), "username", MAX_USERNAME + 20)
    password = body.get("password")
    if not isinstance(password, str) or len(password) > MAX_PASSWORD:
        raise HTTPException(400, "password must be text")
    # Username salon id hai, jo hamesha slug (chhote akshar) banta
    # hai. Register par "CycleProbe" chunne wala owner login par wahi
    # case likhe toh pehle 401 milta tha — slug karke dekho.
    if re.search(r"[a-z0-9]", username.lower()):
        username = slugify(username)
    # Rate limit: 10 failed logins per IP+username in 10 minutes -> 429.
    # Slot password-check se pehle gina jata hai (parallel brute force
    # me bhi limit lage), sahi password par saaf ho jata hai.
    key = (client_ip(request), username)
    seq = _auth_attempt_reserve(_login_failures, key, 10, 600)
    if seq is None:
        raise HTTPException(429, "too many failed logins, try again later")
    conn = connect()
    row = conn.execute("SELECT * FROM owners WHERE username=?", (username,)).fetchone()
    conn.close()
    if row is None:
        _dummy_hash(password)  # time se username enumeration na ho
        _auth_attempt_failed(_login_failures, key, seq)
        raise HTTPException(401, "wrong username or password")
    if not hmac.compare_digest(
            hash_password(password, row["salt"]), row["pw_hash"]):
        _auth_attempt_failed(_login_failures, key, seq)
        raise HTTPException(401, "wrong username or password")
    _auth_attempt_clear(_login_failures, key)
    conn = connect()
    _touch_owner_active(conn, row["salon_id"])
    conn.commit()
    conn.close()
    return {"token": make_token(row["salon_id"], row["token_version"]),
            "salon_id": row["salon_id"]}


def _validate_new_password(password):
    if not isinstance(password, str) or len(password) < 4:
        raise HTTPException(400, "password must be at least 4 characters")
    if len(password) > MAX_PASSWORD:
        raise HTTPException(
            400, f"password is too long (max {MAX_PASSWORD} characters)")
    return password


def _set_owner_password(conn, salon_id, new_password, kill_tokens=False):
    salt = secrets.token_hex(16)
    if kill_tokens:
        # Recovery reset: purane saare owner token invalid (chori hua
        # token reset ke baad bhi 24 ghante chalta tha pehle).
        conn.execute(
            "UPDATE owners SET salt=?, pw_hash=?, "
            "token_version=COALESCE(token_version, 0) + 1 "
            "WHERE salon_id=?",
            (salt, hash_password(new_password, salt), salon_id))
    else:
        # Login hote hue change-password: session chalta rahe
        # (website/app token nahi badalte), isliye version wahi.
        conn.execute("UPDATE owners SET salt=?, pw_hash=? WHERE salon_id=?",
                     (salt, hash_password(new_password, salt), salon_id))


@app.post("/api/auth/recovery-code")
def new_recovery_code(body: dict, request: Request,
                      authorization: str = Header(None)):
    """Owner naya recovery code banaye — purana turant invalid.
    Code sirf is response me dikhta hai, DB me hash hai.
    Rate limit: 10/hour per IP+salon (token chori ho toh bhi code
    baar-baar ghuma kar owner ko pareshan na kare)."""
    init_db()
    salon_id = clean_str(body.get("salon_id"), "salon_id",
                         MAX_USERNAME + 20, required=True)
    require_owner(salon_id, authorization)
    if _rate_limited(_recovery_attempts, (client_ip(request), salon_id),
                     10, 3600):
        raise HTTPException(429, "too many recovery codes, try again later")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        if not conn.execute("SELECT 1 FROM owners WHERE salon_id=?",
                            (salon_id,)).fetchone():
            raise HTTPException(404, "salon not found")
        code = store_recovery_code(conn, salon_id)
        conn.commit()
        return {"recovery_code": code, "salon_id": salon_id}
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


@app.post("/api/auth/reset-password")
def reset_password(body: dict, request: Request):
    """Recovery code se password badlo. Sahi code ek baar chalta hai
    (use ke baad invalid). Rate limit: 10 attempts/hour per IP+salon.
    Galat salon/code dono par ek hi 401 (enumeration na ho)."""
    init_db()
    salon_id = clean_str(body.get("salon_id"), "salon_id",
                         MAX_USERNAME + 20, required=True)
    new_password = _validate_new_password(body.get("new_password"))
    code = _normalize_recovery_code(body.get("recovery_code"))
    if _rate_limited(_reset_attempts, (client_ip(request), salon_id),
                     10, 3600):
        raise HTTPException(429, "too many reset attempts, try again later")
    if code is None:
        raise HTTPException(401, "invalid recovery code")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM owners WHERE salon_id=?",
                           (salon_id,)).fetchone()
        if row is None or not row["recovery_hash"] \
                or not row["recovery_salt"]:
            _dummy_hash(code)  # time se salon enumeration na ho
            raise HTTPException(401, "invalid recovery code")
        if not hmac.compare_digest(
                hash_password(code, row["recovery_salt"]),
                row["recovery_hash"]):
            raise HTTPException(401, "invalid recovery code")
        _set_owner_password(conn, salon_id, new_password, kill_tokens=True)
        conn.execute(
            "UPDATE owners SET recovery_salt=NULL, recovery_hash=NULL "
            "WHERE salon_id=?", (salon_id,))
        conn.commit()
        return {"ok": True, "salon_id": salon_id}
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()


@app.post("/api/auth/change-password")
def change_password(body: dict, request: Request,
                    authorization: str = Header(None)):
    """Owner login hote hue password badle (current password chahiye).
    Galat current password par login jaisa rate limit (10 fails /
    10 min per IP+salon) — pehle token haath lag jaye toh current
    password unlimited guess ho sakta tha."""
    init_db()
    salon_id = clean_str(body.get("salon_id"), "salon_id",
                         MAX_USERNAME + 20, required=True)
    require_owner(salon_id, authorization)
    current = body.get("current_password")
    if not isinstance(current, str) or len(current) > MAX_PASSWORD:
        raise HTTPException(400, "current_password must be text")
    new_password = _validate_new_password(body.get("new_password"))
    key = (client_ip(request), salon_id)
    seq = _auth_attempt_reserve(_change_failures, key, 10, 600)
    if seq is None:
        raise HTTPException(
            429, "too many wrong current-password attempts, "
                 "try again later")
    conn = connect()
    try:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM owners WHERE salon_id=?",
                           (salon_id,)).fetchone()
        if row is None:
            raise HTTPException(404, "salon not found")
        if not hmac.compare_digest(hash_password(current, row["salt"]),
                                   row["pw_hash"]):
            _auth_attempt_failed(_change_failures, key, seq)
            raise HTTPException(401, "current password is wrong")
        _set_owner_password(conn, salon_id, new_password)
        conn.commit()
        _auth_attempt_clear(_change_failures, key)
        return {"ok": True, "salon_id": salon_id}
    except BaseException:
        conn.rollback()
        raise
    finally:
        conn.close()
