"""Smoke test for the Haircutting backend.

Starts the server on a FRESH temp database, then checks: health, salon
list + barber_queues, salon registration, owner login, booking rules
(phone validation, duplicate 409, closed salon, rate limit 429), cancel,
barber-wise next/skip/no-show, reviews (only after done, once per
booking), owner report numbers, salon edit, login rate limit, CORS,
latitude/longitude (sample coords, register/PUT validation, nearby
haversine sort, customer location not in access log), old-DB
migration (no lat/lng columns -> columns added, data preserved),
parallel booking/register/next (token duplicate nahi), cancel ke baad
next (cancelled token skip), barber-wise alag queue, report exact
numbers + price snapshot, duplicate phone/username, galat lat/lng
har type se, aur badi/galat input (5000-char naam, lamba phone, galat
type, khaali/galat JSON, bada body) par 4xx — 500 kabhi nahi,
barber auto-assign (any/empty/missing -> sabse khaali barber,
auto_assigned flag, bina-barber salon, parallel balance) aur salon
photo upload (data URI jpeg/png/webp, exactly 200 KB accept, oversize/
galat type/galat base64 reject, https URL, empty = photo hatao) aur
city/area + search (q/search se city/area/naam match, no-match khaali
list, register/edit city save, galat type/lambi city 400, search +
lat/lng nearby sort, purani DB me city column + sample backfill).
Prints PASS/FAIL for each step and a final verdict.

Run from the server/ folder:  python smoke_test.py
"""
import base64
import json
import os
from concurrent.futures import ThreadPoolExecutor
import sqlite3
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone

IST = timezone(timedelta(hours=5, minutes=30))  # server uses IST for 'today'

PORT = 8001
BASE = f"http://127.0.0.1:{PORT}"
# Test-only owner password, passed to the server via env (the seeded
# sample owners get this password in the temp DB).
TEST_OWNER_PASSWORD = "smoke-test-owner-pass"

results = []


def check(name, ok, detail=""):
    results.append((name, ok))
    print(("PASS" if ok else "FAIL"), "-", name, ("| " + str(detail) if detail else ""))


def call(method, path, body=None, token=None, headers=None, base=BASE):
    req = urllib.request.Request(base + path, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    for key, value in (headers or {}).items():
        req.add_header(key, value)
    data = json.dumps(body).encode() if body is not None else None
    try:
        with urllib.request.urlopen(req, data=data, timeout=10) as r:
            raw = r.read()
            try:
                return r.status, json.loads(raw or b"{}"), r.headers
            except Exception:
                return r.status, {}, r.headers
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read() or b"{}"), e.headers
        except Exception:
            return e.code, {}, e.headers


def call_raw(method, path, raw_bytes, token=None):
    """Raw body bhejo (khaali/galat JSON/bada body test ke liye)."""
    req = urllib.request.Request(base_url(path), method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, data=raw_bytes, timeout=10) as r:
            return r.status
    except urllib.error.HTTPError as e:
        e.read()
        return e.code


def base_url(path):
    return BASE + path


def wait_for_server(proc, timeout=20, base=BASE):
    for _ in range(timeout * 2):
        if proc.poll() is not None:
            return False
        try:
            status, _, _ = call("GET", "/api/health", base=base)
            if status == 200:
                return True
        except Exception:
            pass
        time.sleep(0.5)
    return False


def book(salon_id, phone, barber, service="Haircut", name="Customer"):
    return call("POST", "/api/bookings", {
        "salon_id": salon_id, "service": service, "barber": barber,
        "customer_name": name, "customer_phone": phone,
    })


def main():
    # Fresh temp DB — the real haircutting.db is never touched.
    tmp = tempfile.NamedTemporaryFile(suffix=".db", delete=False)
    tmp.close()
    os.unlink(tmp.name)
    env = dict(os.environ, HAIRCUTTING_DB=tmp.name,
               HAIRCUTTING_OWNER_PASSWORD=TEST_OWNER_PASSWORD,
               HAIRCUTTING_JWT_SECRET="smoke-test-secret")
    log_file = tempfile.NamedTemporaryFile(
        suffix=".log", delete=False, mode="w+")
    proc = subprocess.Popen(
        [sys.executable, "-m", "uvicorn", "main:app", "--port", str(PORT)],
        cwd=os.path.dirname(os.path.abspath(__file__)), env=env,
        stdout=log_file, stderr=log_file,
    )
    try:
        if not wait_for_server(proc):
            print("FAIL - server did not start")
            return 1
        check("health check", True)

        # CORS preflight from a website origin.
        status, _, headers = call(
            "OPTIONS", "/api/salons",
            headers={"Origin": "http://example.com",
                     "Access-Control-Request-Method": "GET"})
        check("CORS allows other origins",
              status == 200 and headers.get("Access-Control-Allow-Origin") == "*",
              f"status={status} acao={headers.get('Access-Control-Allow-Origin')}")

        # 1. Sample salons + barber_queues field.
        status, salons, _ = call("GET", "/api/salons")
        check("list salons (6 sample salons)", status == 200 and len(salons) == 6,
              f"got {len(salons) if isinstance(salons, list) else salons}")
        royal = next((s for s in salons if s["id"] == "royal-look"), None)
        check("salon dict has barber_queues",
              royal is not None and len(royal.get("barber_queues", [])) == 3
              and set(royal["barber_queues"][0])
              == {"barber", "now_serving", "waiting", "next_token"},
              f"{royal.get('barber_queues') if royal else None}")

        # Sample salons carry the app's Aurangabad sample coordinates.
        expected_coords = {
            "royal-look": (24.7521, 84.3743), "style-point": (24.7502, 84.3711),
            "new-fashion": (24.7550, 84.3780), "classic-cuts": (24.7480, 84.3690),
            "smart-look": (24.7530, 84.3800), "golden-scissors": (24.7460, 84.3660),
        }
        check("sample salons have latitude/longitude (app wale coords)",
              all((s.get("latitude"), s.get("longitude")) == expected_coords[s["id"]]
                  for s in salons if s["id"] in expected_coords)
              and len(salons) == 6,
              f"{[(s['id'], s.get('latitude'), s.get('longitude')) for s in salons]}")

        # 2. Register a new salon -> 201 {salon, token}, slug id.
        status, reg, _ = call("POST", "/api/salons/register", {
            "name": "Test Cut Salon", "area": "MG Road", "phone": "+91 98111 11111",
            "password": "owner-pass-1", "opening_time": "9:00 AM",
            "closing_time": "9:00 PM", "upi_id": "testcut@upi",
            "barbers": ["Ali", "Bablu"],
            "services": [{"name": "Haircut", "price": 200, "minutes": 20},
                         {"name": "Beard Trim", "price": 100, "minutes": 10}],
        })
        salon_id = (reg.get("salon") or {}).get("id")
        token = reg.get("token")
        check("register salon -> 201 + slug + token",
              status == 201 and salon_id == "test-cut-salon" and bool(token),
              f"status={status} id={salon_id}")
        status, reg2, _ = call("POST", "/api/salons/register", {
            "name": "Test Cut Salon", "area": "Other Road", "phone": "9822222222",
            "password": "owner-pass-2"})
        check("same name again -> unique slug",
              status == 201 and reg2["salon"]["id"] == "test-cut-salon-2",
              f"id={(reg2.get('salon') or {}).get('id')}")

        # 3. Owner login with the registered password; wrong one fails.
        status, auth, _ = call("POST", "/api/auth/login",
                               {"username": salon_id, "password": "owner-pass-1"})
        check("owner login after register",
              status == 200 and auth.get("salon_id") == salon_id, f"status={status}")
        token = auth.get("token") or token
        status, _, _ = call("POST", "/api/auth/login",
                            {"username": salon_id, "password": "wrong-pass"})
        check("wrong owner password -> 401", status == 401, f"status={status}")

        # 4. Bookings: Ali gets phone1 + phone3, Bablu gets phone2.
        status, b1, _ = book(salon_id, "+91 90000 00001", "Ali", name="Phone One")
        check("booking 1 (token 1, waiting, phone normalized)",
              status == 200 and b1.get("token") == 1 and b1.get("status") == "waiting"
              and b1.get("customer_phone") == "9000000001"
              and b1.get("service") == "Haircut", f"status={status} b={b1}")
        status, _, _ = book(salon_id, "9000000001", "Bablu")
        check("duplicate active booking same phone+salon -> 409",
              status == 409, f"status={status}")
        status, _, _ = book(salon_id, "12345", "Ali")
        check("galat phone -> 400", status == 400, f"status={status}")
        status, b2, _ = book(salon_id, "9000000002", "Bablu",
                             service="Beard Trim", name="Phone Two")
        status3, b3, _ = book(salon_id, "9000000003", "Ali", name="Phone Three")
        check("bookings 2+3 (tokens 2,3 salon-wise)",
              status == 200 and b2.get("token") == 2
              and status3 == 200 and b3.get("token") == 3,
              f"t2={b2.get('token')} t3={b3.get('token')}")

        # Closed salon booking reject.
        status, _, _ = book("classic-cuts", "9000000009", "Rajesh Kumar")
        check("closed salon booking rejected (400)", status == 400, f"status={status}")

        # 5. Cancel: wrong phone 403, right phone cancels + queue shrinks.
        status, _, _ = call("POST", f"/api/bookings/{b3['id']}/cancel",
                            {"phone": "9000000099"})
        check("cancel with wrong phone -> 403", status == 403, f"status={status}")
        status, cancelled, _ = call("POST", f"/api/bookings/{b3['id']}/cancel",
                                    {"phone": "+91 90000 00003"})
        check("cancel with right phone -> cancelled",
              status == 200 and cancelled.get("status") == "cancelled",
              f"status={status}")
        status, salon, _ = call("GET", f"/api/salons/{salon_id}")
        ali_q = next(q for q in salon["barber_queues"] if q["barber"] == "Ali")
        check("cancelled booking leaves barber queue (Ali waiting=1)",
              ali_q["waiting"] == 1 and ali_q["next_token"] == 1, f"{ali_q}")

        # 6. Reviews before done are rejected.
        status, _, _ = call("POST", f"/api/salons/{salon_id}/reviews",
                            {"stars": 5, "text": "no booking"})
        check("review without booking_id -> 400", status == 400, f"status={status}")
        status, _, _ = call("POST", f"/api/salons/{salon_id}/reviews",
                            {"booking_id": b1["id"], "phone": "9000000001",
                             "stars": 5, "text": "too early"})
        check("review before done -> 409", status == 409, f"status={status}")

        # 7. Barber-wise next: Ali calls token 1, then finishes it.
        status, nxt, _ = call("POST", f"/api/salons/{salon_id}/next",
                              {"barber": "Ali"}, token=token)
        check("next (Ali) -> token 1 serving",
              status == 200 and nxt.get("now_serving") == 1
              and (nxt.get("serving") or {}).get("status") == "serving", f"{nxt}")
        status, nxt, _ = call("POST", f"/api/salons/{salon_id}/next",
                              {"barber": "Ali"}, token=token)
        check("next (Ali) again -> token 1 done, nobody waiting",
              status == 200 and nxt.get("finished_token") == 1
              and (nxt.get("finished") or {}).get("status") == "done"
              and nxt.get("now_serving") is None, f"{nxt}")
        status, _, _ = call("POST", f"/api/bookings/{b1['id']}/cancel",
                            {"phone": "9000000001"})
        check("done booking cancel -> 409", status == 409, f"status={status}")

        # Review now: wrong phone 403, right phone ok, duplicate 409.
        status, _, _ = call("POST", f"/api/salons/{salon_id}/reviews",
                            {"booking_id": b1["id"], "phone": "9000000099",
                             "stars": 5, "text": "not mine"})
        check("review with wrong phone -> 403", status == 403, f"status={status}")
        status, review, _ = call("POST", f"/api/salons/{salon_id}/reviews",
                                 {"booking_id": b1["id"], "phone": "9000000001",
                                  "stars": 5, "text": "Great haircut!"})
        check("review after done -> ok",
              status == 200 and review.get("stars") == 5
              and review.get("booking_id") == b1["id"], f"status={status}")
        status, _, _ = call("POST", f"/api/salons/{salon_id}/reviews",
                            {"booking_id": b1["id"], "phone": "9000000001",
                             "stars": 4, "text": "again"})
        check("duplicate review -> 409", status == 409, f"status={status}")

        # Bablu finishes token 2 (Beard Trim, Rs 100).
        call("POST", f"/api/salons/{salon_id}/next", {"barber": "Bablu"}, token=token)
        status, nxt, _ = call("POST", f"/api/salons/{salon_id}/next",
                              {"barber": "Bablu"}, token=token)
        check("next (Bablu) x2 -> token 2 done",
              (nxt.get("finished") or {}).get("status") == "done", f"{nxt}")

        # 8. Skip + no-show, barber-wise.
        _, b4, _ = book(salon_id, "9000000004", "Ali", name="Phone Four")
        _, b5, _ = book(salon_id, "9000000005", "Ali", name="Phone Five")
        call("POST", f"/api/salons/{salon_id}/next", {"barber": "Ali"}, token=token)
        status, nxt, _ = call("POST", f"/api/salons/{salon_id}/no-show",
                              {"barber": "Ali"}, token=token)
        check("no-show (Ali) -> token 4 no_show, token 5 serving",
              (nxt.get("finished") or {}).get("status") == "no_show"
              and nxt.get("now_serving") == 5, f"{nxt}")
        status, nxt, _ = call("POST", f"/api/salons/{salon_id}/skip",
                              {"barber": "Ali"}, token=token)
        check("skip (Ali) -> token 5 skipped",
              (nxt.get("finished") or {}).get("status") == "skipped", f"{nxt}")

        # 9. Booking rate limit: 5 attempts/hour per phone, 6th -> 429.
        statuses = []
        for _ in range(6):
            s, _, _ = book(salon_id, "9000000006", "Ali", name="Phone Six")
            statuses.append(s)
        check("booking rate limit (1 ok, duplicates 409, 6th 429)",
              statuses == [200, 409, 409, 409, 409, 429], f"{statuses}")

        # 10. Old history straight in the DB: phone1 visited 10 days ago
        # (repeat customer today), an old customer 30 days ago (reminder).
        conn = sqlite3.connect(tmp.name)
        for phone, name, days in (("9000000001", "Phone One", 10),
                                  ("9000000007", "Old Customer", 30)):
            visit = datetime.now(IST).date() - timedelta(days=days)
            conn.execute(
                "INSERT INTO bookings (salon_id, token_number, service_name,"
                " barber, customer_name, customer_phone, time_slot, status,"
                " created_date, created_at) VALUES (?,?,?,?,?,?,?,?,?,?)",
                (salon_id, 900 + days, "Haircut", "Ali", name, phone, None,
                 "done", visit.isoformat(), visit.isoformat() + "T10:00:00"))
        conn.commit()
        conn.close()

        # 11. Report numbers. Today: b1 done, b2 done, b3 cancelled,
        # b4 no_show, b5 skipped, b6 waiting = total 6, earnings 200+100.
        hour_before = datetime.now(IST).hour
        status, report, _ = call("GET", f"/api/salons/{salon_id}/report", token=token)
        today = report.get("today") or {}
        check("report today numbers",
              status == 200 and today.get("total") == 6 and today.get("done") == 2
              and today.get("no_show") == 1 and today.get("cancelled") == 1
              and today.get("estimated_earnings") == 300
              and today.get("repeat_customers") == 1
              and today.get("busiest_hour") in (hour_before, datetime.now(IST).hour),
              f"{today}")
        reminders = report.get("repeat_reminders") or []
        check("report repeat reminder (30 din purana customer)",
              len(reminders) == 1 and reminders[0]["phone"] == "9000000007"
              and reminders[0]["days_ago"] == 30, f"{reminders}")
        status, _, _ = call("GET", f"/api/salons/{salon_id}/report")
        check("report without owner token -> 401", status == 401, f"status={status}")

        # 12. Owner edit (PUT): upi + area change, galat phone reject.
        status, edited, _ = call("PUT", f"/api/salons/{salon_id}",
                                 {"area": "New MG Road", "upi_id": "newcut@upi",
                                  "photo_url": "http://example.com/p.jpg"},
                                 token=token)
        check("PUT salon edit (area/upi/photo)",
              status == 200 and edited.get("area") == "New MG Road"
              and edited.get("upi_id") == "newcut@upi"
              and "barber_queues" in edited, f"status={status}")
        status, _, _ = call("PUT", f"/api/salons/{salon_id}",
                            {"phone": "123"}, token=token)
        check("PUT galat phone -> 400", status == 400, f"status={status}")

        # 13. Purana salon-wise next (no barber, no body): royal-look 7 -> 8.
        status, auth, _ = call("POST", "/api/auth/login",
                               {"username": "royal-look",
                                "password": TEST_OWNER_PASSWORD})
        royal_token = auth.get("token")
        check("sample salon owner login via env password",
              status == 200 and bool(royal_token), f"status={status}")
        status, nxt, _ = call("POST", "/api/salons/royal-look/next", None,
                              token=royal_token)
        check("salon-wise next, no body (7 -> 8)",
              status == 200 and nxt.get("current_number") == 8, f"{nxt}")
        status, _, _ = call("POST", "/api/salons/royal-look/next", {})
        check("owner endpoint without login -> 401", status == 401, f"status={status}")

        # 14. Latitude/longitude: register with coords, galat coords reject.
        status, reg3, _ = call("POST", "/api/salons/register", {
            "name": "Location Test Salon", "area": "Patna", "phone": "9833333333",
            "password": "owner-pass-3",
            "latitude": 25.5941, "longitude": 85.1376})
        check("register with latitude/longitude -> saved",
              status == 201
              and reg3["salon"].get("latitude") == 25.5941
              and reg3["salon"].get("longitude") == 85.1376,
              f"status={status} salon={reg3.get('salon')}")
        bad_statuses = []
        for bad in ({"latitude": 91, "longitude": 84.37},
                    {"latitude": 24.75, "longitude": -181},
                    {"latitude": "abc", "longitude": 84.37}):
            st, _, _ = call("POST", "/api/salons/register", {
                "name": "Bad Location Salon", "area": "X",
                "phone": "9844444444", "password": "owner-pass-4", **bad})
            bad_statuses.append(st)
        check("register galat latitude/longitude -> 400",
              bad_statuses == [400, 400, 400], f"{bad_statuses}")

        # PUT se location update (owner apni marzi se deta hai), galat -> 400.
        status, edited, _ = call("PUT", f"/api/salons/{salon_id}",
                                 {"latitude": 24.7525, "longitude": 84.3750},
                                 token=token)
        check("PUT latitude/longitude update",
              status == 200 and edited.get("latitude") == 24.7525
              and edited.get("longitude") == 84.3750, f"status={status}")
        status, _, _ = call("PUT", f"/api/salons/{salon_id}",
                            {"latitude": -91}, token=token)
        _, after_bad, _ = call("GET", f"/api/salons/{salon_id}")
        check("PUT galat latitude -> 400, purani location bachi",
              status == 400 and after_bad.get("latitude") == 24.7525,
              f"status={status} lat={after_bad.get('latitude')}")

        # Nearby: customer royal-look par khada hai -> wahi sabse paas (0 km),
        # phir PUT-wala test salon (~0.08 km), phir sample salons distance
        # order me, Patna wala door, bina-coords wala (test-cut-salon-2) last.
        status, nearby, _ = call(
            "GET", "/api/salons?lat=24.7521&lng=84.3743")
        ids = [s["id"] for s in nearby] if isinstance(nearby, list) else []
        dist = {s["id"]: s["distance_km"] for s in nearby} \
            if isinstance(nearby, list) else {}
        located_ids = [i for i in ids if i != "test-cut-salon-2"]
        located_dist = [dist[i] for i in located_ids]
        check("nearby sort nearest-first (haversine distance)",
              status == 200
              and ids[:3] == ["royal-look", salon_id, "style-point"]
              and ids[-2:] == ["location-test-salon", "test-cut-salon-2"]
              and located_dist == sorted(located_dist)
              and dist.get("royal-look") == 0
              and 0.05 <= dist.get(salon_id, 99) <= 0.12
              and 0.30 <= dist.get("style-point", 99) <= 0.45
              and 1.0 <= dist.get("golden-scissors", 0) <= 1.15
              and dist.get("location-test-salon", 0) > 100,
              f"ids={ids} dist={dist}")
        # Bina lat/lng purana behaviour: stored distance_km order.
        status, plain, _ = call("GET", "/api/salons")
        plain_ids = [s["id"] for s in plain] if isinstance(plain, list) else []
        plain_dist = {s["id"]: s["distance_km"] for s in plain} \
            if isinstance(plain, list) else {}
        check("bina lat/lng purana order (stored distance_km)",
              status == 200
              and plain_dist.get("royal-look") == 0.4
              and plain_ids.index("royal-look") < plain_ids.index("golden-scissors")
              and [plain_dist[i] for i in plain_ids]
                  == sorted(plain_dist[i] for i in plain_ids),
              f"{plain_ids} {plain_dist}")
        bad_statuses = []
        for query in ("lat=91&lng=84.37", "lat=abc&lng=84.37",
                      "lat=24.75", "lng=84.37", "lat=24.75&lng=181"):
            st, _, _ = call("GET", f"/api/salons?{query}")
            bad_statuses.append(st)
        check("nearby galat/adhoora lat/lng -> 400",
              bad_statuses == [400] * 5, f"{bad_statuses}")

        # Privacy: customer ki location access log me nahi aani chahiye.
        time.sleep(0.5)
        log_file.flush()
        log_file.seek(0)
        server_log = log_file.read()
        check("customer lat/lng access log me nahi (redacted)",
              "24.7521" not in server_log and "84.3743" not in server_log
              and "lat=REDACTED" in server_log,
              "log me location mili!" if "24.7521" in server_log else "ok")

        # 15. Purani DB migration: bina latitude/longitude column wali DB
        # bana ke server start karo — column jud jayein, data bacha rahe,
        # sample salon ke coords backfill ho jayein.
        old_tmp = tempfile.NamedTemporaryFile(suffix=".db", delete=False)
        old_tmp.close()
        os.unlink(old_tmp.name)
        conn = sqlite3.connect(old_tmp.name)
        conn.executescript("""
            CREATE TABLE salons (
                id TEXT PRIMARY KEY, name TEXT, area TEXT, distance_km REAL,
                rating REAL, review_count INTEGER, phone TEXT, is_open INTEGER,
                current_number INTEGER, last_token INTEGER,
                opening_time TEXT, closing_time TEXT,
                services TEXT, barbers TEXT, photo_url TEXT, upi_id TEXT
            );
            CREATE TABLE owners (
                username TEXT PRIMARY KEY, salon_id TEXT, salt TEXT, pw_hash TEXT
            );
            CREATE TABLE bookings (
                id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
                token_number INTEGER, service_name TEXT, barber TEXT,
                customer_name TEXT, customer_phone TEXT, time_slot TEXT,
                status TEXT, created_date TEXT, created_at TEXT
            );
            CREATE TABLE reviews (
                id INTEGER PRIMARY KEY AUTOINCREMENT, salon_id TEXT,
                stars INTEGER, text TEXT, name TEXT, created_date TEXT,
                booking_id INTEGER
            );
        """)
        conn.execute(
            "INSERT INTO salons VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            ("royal-look", "Royal Look Salon", "Station Road", 0.4, 4.6, 212,
             "+91 98765 43210", 1, 7, 11, "9:00 AM", "9:00 PM",
             json.dumps([{"name": "Haircut", "price": 150, "minutes": 20}]),
             json.dumps(["Ramesh Kumar"]), None, None))
        conn.execute(
            "INSERT INTO salons VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            ("purana-salon", "Purana Salon", "Old Area", 1.0, 4.9, 55,
             "9855555555", 1, 2, 3, "9:00 AM", "9:00 PM",
             json.dumps([{"name": "Haircut", "price": 111, "minutes": 20}]),
             json.dumps(["Purana Barber"]), None, "purana@upi"))
        conn.commit()
        conn.close()
        old_base = "http://127.0.0.1:8002"
        old_env = dict(env, HAIRCUTTING_DB=old_tmp.name)
        old_proc = subprocess.Popen(
            [sys.executable, "-m", "uvicorn", "main:app", "--port", "8002"],
            cwd=os.path.dirname(os.path.abspath(__file__)), env=old_env,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            started = wait_for_server(old_proc, base=old_base)
            status, migrated, _ = (call("GET", "/api/salons", base=old_base)
                                   if started else (0, [], None))
            by_id = {s["id"]: s for s in migrated} \
                if isinstance(migrated, list) else {}
            purana = by_id.get("purana-salon") or {}
            royal_old = by_id.get("royal-look") or {}
            conn = sqlite3.connect(old_tmp.name)
            columns = {row[1] for row in
                       conn.execute("PRAGMA table_info(salons)")}
            conn.close()
            check("purani DB migration (columns jude, data bacha, "
                  "sample coords + city backfill)",
                  started and status == 200 and len(migrated) == 2
                  and {"latitude", "longitude", "city"} <= columns
                  and royal_old.get("city") == "Aurangabad"
                  and purana.get("city") == ""
                  and purana.get("name") == "Purana Salon"
                  and purana.get("rating") == 4.9
                  and purana.get("upi_id") == "purana@upi"
                  and purana.get("latitude") is None
                  and royal_old.get("latitude") == 24.7521
                  and royal_old.get("longitude") == 84.3743,
                  f"started={started} status={status} purana={purana} "
                  f"royal_lat={royal_old.get('latitude')}")
        finally:
            old_proc.terminate()
            try:
                old_proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                old_proc.kill()
            for suffix in ("", "-wal", "-shm"):
                if os.path.exists(old_tmp.name + suffix):
                    os.unlink(old_tmp.name + suffix)

        # 16. Parallel booking: 20 ek saath, token sab alag, koi 500 nahi.
        _, regp, _ = call("POST", "/api/salons/register", {
            "name": "Parallel Salon", "area": "Race Road",
            "phone": "9500000001", "password": "owner-pass-p",
            "barbers": ["P1", "P2"],
            "services": [{"name": "Haircut", "price": 150, "minutes": 20}]})
        parallel_id = regp["salon"]["id"]
        parallel_token = regp["token"]
        with ThreadPoolExecutor(max_workers=20) as pool:
            parallel_results = list(pool.map(
                lambda i: book(parallel_id, f"92000000{i:02d}",
                               "P1" if i % 2 else "P2", name=f"Para {i}"),
                range(1, 21)))
        parallel_tokens = sorted(b.get("token") for _, b, _ in parallel_results)
        check("20 parallel booking -> sab 200, token 1-20 alag-alag",
              all(s == 200 for s, _, _ in parallel_results)
              and parallel_tokens == list(range(1, 21)),
              f"statuses={[s for s, _, _ in parallel_results]} "
              f"tokens={parallel_tokens}")
        # Parallel duplicate: ek hi phone 5 baar ek saath -> sirf 1 booking.
        with ThreadPoolExecutor(max_workers=5) as pool:
            dup_results = list(pool.map(
                lambda i: book(parallel_id, "9200000099", "P2", name="Dup"),
                range(5)))
        dup_statuses = sorted(s for s, _, _ in dup_results)
        check("parallel duplicate phone -> 1 ok, baaki 409, koi 500 nahi",
              dup_statuses == [200, 409, 409, 409, 409], f"{dup_statuses}")
        # Parallel register same naam -> slug sab alag, koi crash nahi.
        with ThreadPoolExecutor(max_workers=5) as pool:
            race_results = list(pool.map(
                lambda i: call("POST", "/api/salons/register", {
                    "name": "Race Salon", "area": "Race Road",
                    "phone": f"960000000{i}", "password": "owner-pass-r"}),
                range(1, 6)))
        race_ids = sorted(r["salon"]["id"] for _, r, _ in race_results)
        check("5 parallel register same naam -> 201, slug sab alag",
              all(s == 201 for s, _, _ in race_results)
              and race_ids == ["race-salon", "race-salon-2", "race-salon-3",
                               "race-salon-4", "race-salon-5"],
              f"{race_ids}")
        # Parallel next (P1): do ek saath -> ek serving, ek done, do serving nahi.
        with ThreadPoolExecutor(max_workers=2) as pool:
            next_results = list(pool.map(
                lambda i: call("POST", f"/api/salons/{parallel_id}/next",
                               {"barber": "P1"}, token=parallel_token),
                range(2)))
        _, parallel_bookings, _ = call(
            "GET", f"/api/salons/{parallel_id}/bookings", token=parallel_token)
        p1_statuses = [b["status"] for b in parallel_bookings
                       if b["barber"] == "P1"]
        check("2 parallel next (P1) -> sirf 1 serving, 1 done",
              all(s == 200 for s, _, _ in next_results)
              and p1_statuses.count("serving") == 1
              and p1_statuses.count("done") == 1,
              f"p1={p1_statuses}")

        # 17. Cancel ke baad next + barber queue alag-alag + report exact.
        _, regq, _ = call("POST", "/api/salons/register", {
            "name": "Queue Salon", "area": "Queue Road",
            "phone": "9500000002", "password": "owner-pass-q",
            "barbers": ["Chotu", "Motu"],
            "services": [{"name": "Haircut", "price": 200, "minutes": 20},
                         {"name": "Beard Trim", "price": 100, "minutes": 10}]})
        queue_id, queue_token = regq["salon"]["id"], regq["token"]
        _, q1, _ = book(queue_id, "9300000001", "Chotu", name="Q One")
        _, q2, _ = book(queue_id, "9300000002", "Chotu", name="Q Two")
        _, q3, _ = book(queue_id, "9300000003", "Chotu", name="Q Three")
        _, q4, _ = book(queue_id, "9300000004", "Motu",
                        service="Beard Trim", name="Q Four")
        _, q5, _ = book(queue_id, "9300000005", "Motu",
                        service="Beard Trim", name="Q Five")
        call("POST", f"/api/bookings/{q2['id']}/cancel",
             {"phone": "9300000002"})
        _, queue_salon, _ = call("GET", f"/api/salons/{queue_id}")
        queues = {q["barber"]: q for q in queue_salon["barber_queues"]}
        check("cancelled token queue me nahi (Chotu waiting=2, Motu=2)",
              queues["Chotu"]["waiting"] == 2
              and queues["Chotu"]["next_token"] == 1
              and queues["Motu"]["waiting"] == 2
              and queues["Motu"]["next_token"] == 4, f"{queues}")
        _, nxt, _ = call("POST", f"/api/salons/{queue_id}/next",
                         {"barber": "Chotu"}, token=queue_token)
        queues = {q["barber"]: q for q in nxt["barber_queues"]}
        check("Chotu next -> token 1 serving, Motu queue untouched",
              nxt.get("now_serving") == 1
              and queues["Motu"]["now_serving"] is None
              and queues["Motu"]["waiting"] == 2, f"{nxt}")
        _, nxt, _ = call("POST", f"/api/salons/{queue_id}/next",
                         {"barber": "Motu"}, token=queue_token)
        queues = {q["barber"]: q for q in nxt["barber_queues"]}
        check("Motu next -> token 4 serving, Chotu ab bhi token 1",
              nxt.get("now_serving") == 4
              and queues["Chotu"]["now_serving"] == 1, f"{nxt}")
        _, nxt, _ = call("POST", f"/api/salons/{queue_id}/next",
                         {"barber": "Chotu"}, token=queue_token)
        check("cancel ke baad next: token 1 done, cancelled 2 skip, 3 serving",
              nxt.get("finished_token") == 1
              and nxt.get("now_serving") == 3, f"{nxt}")
        call("POST", f"/api/bookings/{q4['id']}/cancel",
             {"phone": "9300000004"})
        _, nxt, _ = call("POST", f"/api/salons/{queue_id}/next",
                         {"barber": "Motu"}, token=queue_token)
        check("serving cancel ke baad next -> token 5 serving, 4 done nahi",
              nxt.get("now_serving") == 5
              and nxt.get("finished_token") is None, f"{nxt}")
        call("POST", f"/api/salons/{queue_id}/next",
             {"barber": "Chotu"}, token=queue_token)   # token 3 done
        call("POST", f"/api/salons/{queue_id}/next",
             {"barber": "Motu"}, token=queue_token)    # token 5 done
        book(queue_id, "9300000006", "Chotu", name="Q Six")
        call("POST", f"/api/salons/{queue_id}/no-show",
             {"barber": "Chotu"}, token=queue_token)   # token 6 no_show
        book(queue_id, "9300000007", "Chotu", name="Q Seven")
        call("POST", f"/api/salons/{queue_id}/skip",
             {"barber": "Chotu"}, token=queue_token)   # token 7 skipped
        _, report, _ = call("GET", f"/api/salons/{queue_id}/report",
                            token=queue_token)
        today = report.get("today") or {}
        check("report exact (total7 done3 no_show1 cancelled2 kamai500)",
              today.get("total") == 7 and today.get("done") == 3
              and today.get("no_show") == 1 and today.get("cancelled") == 2
              and today.get("estimated_earnings") == 500
              and today.get("repeat_customers") == 0, f"{today}")

        # Price snapshot: booking ke baad price badle toh kamai purani wali.
        _, regpr, _ = call("POST", "/api/salons/register", {
            "name": "Price Salon", "area": "Price Road",
            "phone": "9500000003", "password": "owner-pass-pr",
            "barbers": ["Solo"],
            "services": [{"name": "Haircut", "price": 200, "minutes": 20}]})
        price_id, price_token = regpr["salon"]["id"], regpr["token"]
        book(price_id, "9300000010", "Solo", name="Price One")
        call("POST", f"/api/salons/{price_id}/next",
             {"barber": "Solo"}, token=price_token)
        call("POST", f"/api/salons/{price_id}/next",
             {"barber": "Solo"}, token=price_token)
        call("PUT", f"/api/salons/{price_id}",
             {"services": [{"name": "Haircut", "price": 999, "minutes": 20}]},
             token=price_token)
        _, report, _ = call("GET", f"/api/salons/{price_id}/report",
                            token=price_token)
        check("report kamai booking-time price se (200, naya 999 nahi)",
              (report.get("today") or {}).get("estimated_earnings") == 200,
              f"{report.get('today')}")

        # 18. Duplicate phone/username register.
        status, dup_phone, _ = call("POST", "/api/salons/register", {
            "name": "Phone Dup Salon", "area": "Dup Road",
            "phone": "9811111111", "password": "owner-pass-d"})
        check("duplicate phone register -> 201 alag salon (crash nahi)",
              status == 201
              and dup_phone["salon"]["id"] == "phone-dup-salon",
              f"status={status} id={(dup_phone.get('salon') or {}).get('id')}")
        status, _, _ = call("POST", "/api/salons/register", {
            "name": "Username Dup Salon", "area": "Dup Road",
            "phone": "9500000012", "password": "owner-pass-d",
            "username": "test-cut-salon"})
        check("duplicate username register -> 409 saaf error",
              status == 409, f"status={status}")
        status, regu, _ = call("POST", "/api/salons/register", {
            "name": "Mera Salon", "area": "Meri Road",
            "phone": "9500000011", "password": "owner-pass-u",
            "username": "mera-salon-x"})
        status_login, authu, _ = call("POST", "/api/auth/login", {
            "username": "mera-salon-x", "password": "owner-pass-u"})
        check("chosen username register + usi se login",
              status == 201 and regu["salon"]["id"] == "mera-salon-x"
              and status_login == 200
              and authu.get("salon_id") == "mera-salon-x",
              f"status={status} login={status_login}")

        # 19. Galat latitude/longitude har type se -> 400, sahi boundary save.
        bad_statuses = []
        for bad in ({"latitude": 999, "longitude": 84.37},
                    {"latitude": -999, "longitude": 84.37},
                    {"latitude": 24.75, "longitude": 999},
                    {"latitude": "24.75", "longitude": 84.37},
                    {"latitude": None, "longitude": 84.37},
                    {"latitude": [24.75], "longitude": 84.37},
                    {"latitude": True, "longitude": 84.37}):
            st, _, _ = call("POST", "/api/salons/register", {
                "name": "Bad Coord Salon", "area": "X",
                "phone": "9500000013", "password": "owner-pass-b", **bad})
            bad_statuses.append(st)
        check("register galat lat/lng (999/-999/string/null/list/bool) -> 400",
              bad_statuses == [400] * 7, f"{bad_statuses}")
        status, _, _ = call("POST", "/api/salons/register", {
            "name": "Half Coord Salon", "area": "X", "phone": "9500000014",
            "password": "owner-pass-b", "latitude": 24.75})
        check("register sirf latitude (longitude nahi) -> 400",
              status == 400, f"status={status}")
        status, regedge, _ = call("POST", "/api/salons/register", {
            "name": "Edge Coord Salon", "area": "X", "phone": "9500000010",
            "password": "owner-pass-e",
            "latitude": -90, "longitude": 180})
        check("register boundary lat/lng (-90, 180) save+return",
              status == 201
              and regedge["salon"].get("latitude") == -90
              and regedge["salon"].get("longitude") == 180,
              f"status={status} salon={regedge.get('salon')}")
        bad_statuses = []
        for bad in ({"longitude": "84.37"}, {"latitude": None},
                    {"longitude": -999}, {"latitude": [24.75]}):
            st, _, _ = call("PUT", f"/api/salons/{salon_id}", bad, token=token)
            bad_statuses.append(st)
        _, after_bad, _ = call("GET", f"/api/salons/{salon_id}")
        check("PUT galat lat/lng -> 400, purani location bachi",
              bad_statuses == [400] * 4
              and after_bad.get("latitude") == 24.7525
              and after_bad.get("longitude") == 84.3750,
              f"{bad_statuses} lat={after_bad.get('latitude')}")

        # 20. Badi/galat input -> 4xx, 500 kabhi nahi.
        status_name, _, _ = call("POST", "/api/salons/register", {
            "name": "A" * 5000, "area": "X", "phone": "9500000015",
            "password": "owner-pass-b"})
        status_cust, _, _ = book(salon_id, "9700000003", "Ali",
                                 name="B" * 5000)
        check("5000-char naam (register + booking) -> 400",
              status_name == 400 and status_cust == 400,
              f"register={status_name} booking={status_cust}")
        status_reg, _, _ = call("POST", "/api/salons/register", {
            "name": "Long Phone Salon", "area": "X", "phone": "9" * 30,
            "password": "owner-pass-b"})
        status_book, _, _ = book(salon_id, "9" * 30, "Ali")
        check("bahut lamba phone (register + booking) -> 400",
              status_reg == 400 and status_book == 400,
              f"register={status_reg} booking={status_book}")
        bad_statuses = []
        for bad_body in (
                {"name": ["List Naam"], "phone": "9500000016",
                 "password": "owner-pass-b"},
                {"name": "Type Salon", "phone": "9500000016",
                 "password": ["list", "pass", "word", "x"]},
                {"name": "Type Salon", "phone": "9500000016",
                 "password": "owner-pass-b",
                 "services": [{"name": "Haircut", "price": [200],
                               "minutes": 20}]},
                {"name": "Type Salon", "phone": "9500000016",
                 "password": "owner-pass-b", "barbers": [{"name": "Ali"}]},
                {"name": "Type Salon", "phone": ["9500000016"],
                 "password": "owner-pass-b"}):
            st, _, _ = call("POST", "/api/salons/register", bad_body)
            bad_statuses.append(st)
        check("register galat type (list/dict field) -> 400",
              bad_statuses == [400] * 5, f"{bad_statuses}")
        st1, _, _ = call("POST", "/api/bookings", {
            "salon_id": salon_id, "service": "Haircut", "barber": "Ali",
            "customer_name": ["List"], "customer_phone": "9700000004"})
        st2, _, _ = call("POST", "/api/bookings", {
            "salon_id": salon_id, "service": ["Haircut"], "barber": "Ali",
            "customer_name": "Type", "customer_phone": "9700000005"})
        st3, _, _ = call("POST", f"/api/salons/{salon_id}/reviews", {
            "booking_id": [b1["id"]], "phone": "9000000001", "stars": 5})
        st4, _, _ = call("POST", "/api/auth/login", {
            "username": salon_id, "password": ["list", "pass"]})
        st5, _, _ = call("POST", f"/api/bookings/{b1['id']}/cancel",
                         {"phone": ["9000000001"]})
        check("booking/review/login/cancel galat type -> 4xx",
              (st1, st2, st3, st4) == (400, 400, 400, 400)
              and st5 in (400, 403),
              f"{(st1, st2, st3, st4, st5)}")
        raw_statuses = [
            call_raw("POST", "/api/salons/register", b""),
            call_raw("POST", "/api/salons/register", b"{galat json"),
            call_raw("POST", "/api/salons/register", b"[1, 2, 3]"),
            call_raw("POST", "/api/bookings", b""),
            call_raw("POST", "/api/auth/login", b'"sirf string"'),
        ]
        check("khaali body / galat JSON / list body -> 4xx",
              all(400 <= s < 500 for s in raw_statuses), f"{raw_statuses}")
        big_body = json.dumps({
            "name": "Big Body Salon", "phone": "9500000017",
            "password": "owner-pass-b", "padding": "x" * 300000}).encode()
        status_big = call_raw("POST", "/api/salons/register", big_body)
        check("bada JSON body (300KB) -> 413", status_big == 413,
              f"status={status_big}")
        bad_statuses = []
        for bad_services in (
                [{"name": f"S{i}", "price": 100, "minutes": 10}
                 for i in range(51)],
                [{"name": "Haircut", "price": -5, "minutes": 10}],
                [{"name": "Haircut", "price": 10 ** 9, "minutes": 10}],
                [{"name": "Haircut", "price": "abc", "minutes": 10}],
                [{"name": "Haircut", "price": 100, "minutes": 99999}],
                []):
            st, _, _ = call("POST", "/api/salons/register", {
                "name": "Service Type Salon", "area": "X",
                "phone": "9500000018", "password": "owner-pass-b",
                "services": bad_services})
            bad_statuses.append(st)
        st, _, _ = call("POST", "/api/salons/register", {
            "name": "Barber Type Salon", "area": "X", "phone": "9500000018",
            "password": "owner-pass-b",
            "barbers": [f"B{i}" for i in range(51)]})
        bad_statuses.append(st)
        check("galat/badi services+barbers list -> 400",
              bad_statuses == [400] * 7, f"{bad_statuses}")
        bad_statuses = []
        for bad_put in ({"name": ["List"]}, {"is_open": "yes"},
                        {"services": []}, {"area": "A" * 5000},
                        {"upi_id": {"x": 1}}):
            st, _, _ = call("PUT", f"/api/salons/{salon_id}", bad_put,
                            token=token)
            bad_statuses.append(st)
        _, after_bad, _ = call("GET", f"/api/salons/{salon_id}")
        check("PUT galat type/badi value -> 400, salon naam unchanged",
              bad_statuses == [400] * 5
              and after_bad.get("name") == "Test Cut Salon",
              f"{bad_statuses} name={after_bad.get('name')}")
        bad_statuses = []
        for bad_stars in (0, 6, "5", 4.5, True):
            st, _, _ = call("POST", f"/api/salons/{salon_id}/reviews", {
                "booking_id": b1["id"], "phone": "9000000001",
                "stars": bad_stars, "text": "x"})
            bad_statuses.append(st)
        check("review galat stars (0/6/string/float/bool) -> 400",
              bad_statuses == [400] * 5, f"{bad_statuses}")

        # 21. Galat salon/service/barber/booking id.
        st_book, _, _ = book("koi-salon-nahi", "9700000006", "Ali")
        st_get, _, _ = call("GET", "/api/salons/koi-salon-nahi")
        st_review, _, _ = call("POST", "/api/salons/koi-salon-nahi/reviews",
                               {"booking_id": 1, "phone": "9700000006",
                                "stars": 5})
        st_cancel, _, _ = call("POST", "/api/bookings/999999/cancel",
                               {"phone": "9700000006"})
        check("galat salon/booking id -> 404",
              (st_book, st_get, st_review, st_cancel) == (404, 404, 404, 404),
              f"{(st_book, st_get, st_review, st_cancel)}")
        st_service, _, _ = book(salon_id, "9700000001", "Ali",
                                service="Massage")
        st_barber, _, _ = book(salon_id, "9700000002", "Nobody")
        check("galat service/barber booking -> 400",
              (st_service, st_barber) == (400, 400),
              f"{(st_service, st_barber)}")

        # 22. Salon-wise (bina barber) next cancelled token skip kare:
        # smart-look current 5, last 9; naye token 10 (cancel), 11.
        _, auth, _ = call("POST", "/api/auth/login",
                          {"username": "smart-look",
                           "password": TEST_OWNER_PASSWORD})
        smart_token = auth.get("token")
        _, s10, _ = book("smart-look", "9400000001", "Karan Patel",
                         name="Smart Ten")
        _, s11, _ = book("smart-look", "9400000002", "Karan Patel",
                         name="Smart Eleven")
        call("POST", f"/api/bookings/{s10['id']}/cancel",
             {"phone": "9400000001"})
        nxt = {}
        for _ in range(5):  # 5->6->7->8->9->(10 cancelled skip)->11
            _, nxt, _ = call("POST", "/api/salons/smart-look/next", {},
                             token=smart_token)
        check("salon-wise next cancelled token 10 skip, 11 serving",
              s10.get("token") == 10 and s11.get("token") == 11
              and nxt.get("now_serving") == 11
              and (nxt.get("serving") or {}).get("token") == 11, f"{nxt}")
        _, nxt, _ = call("POST", "/api/salons/smart-look/next", {},
                         token=smart_token)
        check("queue khatam -> token 11 done, now_serving None",
              nxt.get("finished_token") == 11
              and nxt.get("now_serving") is None
              and nxt.get("current_number") == 11, f"{nxt}")

        # 23. Login rate limit: 10 fails in 10 min, 11th -> 429.
        statuses = []
        for _ in range(11):
            s, _, _ = call("POST", "/api/auth/login",
                           {"username": "style-point", "password": "wrong-pass"})
            statuses.append(s)
        check("login rate limit (10x 401, 11th 429)",
              statuses == [401] * 10 + [429], f"{statuses}")

        # 24. Barber auto-assign: any/empty/missing -> sabse khaali barber.
        _, rega, _ = call("POST", "/api/salons/register", {
            "name": "Auto Assign Salon", "area": "Auto Road",
            "phone": "9100000099", "password": "owner-pass-a",
            "barbers": ["Pehla", "Doosra", "Teesra"],
            "services": [{"name": "Haircut", "price": 150, "minutes": 20}]})
        auto_id, auto_token = rega["salon"]["id"], rega["token"]
        status, ba, _ = book(auto_id, "9100000001", "Pehla", name="Auto One")
        check("explicit barber -> wahi barber, auto_assigned false",
              status == 200 and ba.get("barber") == "Pehla"
              and ba.get("auto_assigned") is False, f"{ba}")
        # Pehla par 1 active hai -> "any" sabse khaali (tie me pehle) Doosra ko.
        status, bb, _ = book(auto_id, "9100000002", "any", name="Auto Two")
        check("barber any -> sabse khaali barber, auto_assigned true",
              status == 200 and bb.get("barber") == "Doosra"
              and bb.get("auto_assigned") is True, f"{bb}")
        # ANY (bade akshar) -> Teesra; missing -> tie par Pehla;
        # "  any  " (space) -> Doosra; "" -> Teesra. Counts: 2,2,2.
        _, bc, _ = book(auto_id, "9100000003", "ANY", name="Auto Three")
        _, bd, _ = call("POST", "/api/bookings", {
            "salon_id": auto_id, "service": "Haircut",
            "customer_name": "Auto Four", "customer_phone": "9100000004"})
        _, be, _ = book(auto_id, "9100000005", "  any  ", name="Auto Five")
        _, bf, _ = book(auto_id, "9100000006", "", name="Auto Six")
        check("ANY/missing/space-any/empty -> auto-assign sahi order me",
              [bc.get("barber"), bd.get("barber"),
               be.get("barber"), bf.get("barber")]
              == ["Teesra", "Pehla", "Doosra", "Teesra"]
              and all(b.get("auto_assigned") is True
                      for b in (bc, bd, be, bf)),
              f"{[b.get('barber') for b in (bc, bd, be, bf)]}")
        _, auto_salon, _ = call("GET", f"/api/salons/{auto_id}")
        queues = {q["barber"]: q["waiting"]
                  for q in auto_salon["barber_queues"]}
        _, owner_bookings, _ = call(
            "GET", f"/api/salons/{auto_id}/bookings", token=auto_token)
        check("auto-assign ke baad barber_queues + owner list sahi",
              queues == {"Pehla": 2, "Doosra": 2, "Teesra": 2}
              and len(owner_bookings) == 6
              and owner_bookings[0].get("auto_assigned") is False
              and all(b.get("auto_assigned") is True
                      for b in owner_bookings[1:]),
              f"queues={queues}")
        # Cancelled booking active count me nahi: Teesra ki ek cancel ->
        # agli "any" booking phir Teesra ko hi jayegi.
        call("POST", f"/api/bookings/{bf['id']}/cancel",
             {"phone": "9100000006"})
        status, bg, _ = book(auto_id, "9100000007", "any", name="Auto Seven")
        check("cancel ke baad any -> wahi barber phir sabse khaali",
              status == 200 and bg.get("barber") == "Teesra"
              and bg.get("auto_assigned") is True, f"{bg}")
        # Salon ke paas barber hi nahi: any/missing par bhi booking bane,
        # barber khaali, auto_assigned false (purana behaviour).
        _, regn, _ = call("POST", "/api/salons/register", {
            "name": "No Barber Salon", "area": "Solo Road",
            "phone": "9100000098", "password": "owner-pass-n",
            "services": [{"name": "Haircut", "price": 150, "minutes": 20}]})
        nobarber_id = regn["salon"]["id"]
        st1, bn1, _ = book(nobarber_id, "9100000021", "any", name="No Barber 1")
        st2, bn2, _ = call("POST", "/api/bookings", {
            "salon_id": nobarber_id, "service": "Haircut",
            "customer_name": "No Barber 2", "customer_phone": "9100000022"})
        check("bina barber salon me any/missing -> booking, auto false",
              st1 == 200 and st2 == 200
              and bn1.get("barber") in (None, "")
              and bn2.get("barber") in (None, "")
              and bn1.get("auto_assigned") is False
              and bn2.get("auto_assigned") is False,
              f"{st1} {bn1} / {st2} {bn2}")
        # Parallel "any" bookings bhi balance hon (transaction ke andar
        # ginati): 4 booking, 2 barber -> 2-2.
        _, regpar, _ = call("POST", "/api/salons/register", {
            "name": "Auto Parallel Salon", "area": "Auto Road",
            "phone": "9100000097", "password": "owner-pass-ap",
            "barbers": ["Left", "Right"],
            "services": [{"name": "Haircut", "price": 150, "minutes": 20}]})
        autopar_id = regpar["salon"]["id"]
        with ThreadPoolExecutor(max_workers=4) as pool:
            par_results = list(pool.map(
                lambda i: book(autopar_id, f"910000001{i}", "any",
                               name=f"Auto Par {i}"),
                range(1, 5)))
        par_barbers = sorted(b.get("barber") for _, b, _ in par_results)
        check("4 parallel any booking -> 2-2 balance, sab auto_assigned",
              all(s == 200 for s, _, _ in par_results)
              and par_barbers == ["Left", "Left", "Right", "Right"]
              and all(b.get("auto_assigned") is True
                      for _, b, _ in par_results),
              f"{par_barbers}")

        # Serving booking bhi active count me hai: A ke paas 1 serving +
        # 1 waiting (=2), B ke paas 1 waiting -> "any" B ko jaye. Serving
        # ginna bhool jayein toh tie par galti se A chuna jata.
        _, regs, _ = call("POST", "/api/salons/register", {
            "name": "Serving Count Salon", "area": "Auto Road",
            "phone": "9100000096", "password": "owner-pass-s",
            "barbers": ["Aaa", "Bbb"],
            "services": [{"name": "Haircut", "price": 150, "minutes": 20}]})
        serving_id, serving_token = regs["salon"]["id"], regs["token"]
        book(serving_id, "9100000031", "Aaa", name="Serving One")
        book(serving_id, "9100000032", "Aaa", name="Serving Two")
        book(serving_id, "9100000033", "Bbb", name="Serving Three")
        call("POST", f"/api/salons/{serving_id}/next",
             {"barber": "Aaa"}, token=serving_token)
        status, bs, _ = book(serving_id, "9100000034", "any",
                             name="Serving Four")
        check("serving+waiting dono gin ke any -> Bbb (Aaa busy hai)",
              status == 200 and bs.get("barber") == "Bbb"
              and bs.get("auto_assigned") is True, f"{bs}")

        # 25. Salon photo upload: data URI accept, limit + type validation.
        png_1x1 = ("data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAAB"
                   "CAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5C"
                   "YII=")
        status, edited, _ = call("PUT", f"/api/salons/{auto_id}",
                                 {"photo_url": png_1x1}, token=auto_token)
        _, fetched, _ = call("GET", f"/api/salons/{auto_id}")
        check("photo data URI (png) PUT accept + GET me wapas",
              status == 200 and edited.get("photo_url") == png_1x1
              and fetched.get("photo_url") == png_1x1, f"status={status}")
        jpeg_small = "data:image/jpeg;base64," + base64.b64encode(
            b"\xff\xd8\xff\xe0" + b"jpeg-data").decode()
        webp_small = "data:image/webp;base64," + base64.b64encode(
            b"RIFF\x10\x00\x00\x00WEBP" + b"webp-data").decode()
        st_j, ed_j, _ = call("PUT", f"/api/salons/{auto_id}",
                             {"photo_url": jpeg_small}, token=auto_token)
        st_w, ed_w, _ = call("PUT", f"/api/salons/{auto_id}",
                             {"photo_url": webp_small}, token=auto_token)
        # Bade akshar wala DATA URI bhi chale, save canonical chhote me ho.
        st_u, ed_u, _ = call(
            "PUT", f"/api/salons/{auto_id}",
            {"photo_url": "DATA:IMAGE/PNG;BASE64,"
                          + png_1x1.split(",", 1)[1]}, token=auto_token)
        check("photo data URI jpeg + webp + uppercase DATA accept",
              st_j == 200 and ed_j.get("photo_url") == jpeg_small
              and st_w == 200 and ed_w.get("photo_url") == webp_small
              and st_u == 200 and ed_u.get("photo_url") == png_1x1,
              f"jpeg={st_j} webp={st_w} upper={st_u}")
        # Exactly 200 KB decoded accept (base64 ~273 KB, body limit se
        # upar hai — PUT route ki badi limit yahi test karti hai).
        exact_photo = "data:image/jpeg;base64," + base64.b64encode(
            b"\xff\xd8\xff" + b"x" * (200 * 1024 - 3)).decode()
        status, edited, _ = call("PUT", f"/api/salons/{auto_id}",
                                 {"photo_url": exact_photo}, token=auto_token)
        _, fetched, _ = call("GET", f"/api/salons/{auto_id}")
        check("photo exactly 200 KB accept + GET me poori wapas",
              status == 200 and edited.get("photo_url") == exact_photo
              and fetched.get("photo_url") == exact_photo,
              f"status={status}")
        oversize_photo = "data:image/jpeg;base64," + base64.b64encode(
            b"x" * (200 * 1024 + 1)).decode()
        status, _, _ = call("PUT", f"/api/salons/{auto_id}",
                            {"photo_url": oversize_photo}, token=auto_token)
        _, fetched, _ = call("GET", f"/api/salons/{auto_id}")
        check("photo 200 KB se badi -> 400, purani photo bachi",
              status == 400 and fetched.get("photo_url") == exact_photo,
              f"status={status}")
        bad_statuses = []
        for bad_photo in (
                "data:image/gif;base64,R0lGODlhAQABAAAAADs=",
                "data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==",
                "data:image/png;base64,!!!not-base64!!!",
                "data:image/png;base64,abc",        # galat padding
                "data:image/png,iVBORw0KGgo=",      # ;base64 gayab
                "javascript:alert(1)"):
            st, _, _ = call("PUT", f"/api/salons/{auto_id}",
                            {"photo_url": bad_photo}, token=auto_token)
            bad_statuses.append(st)
        check("photo galat type/base64/scheme -> 400",
              bad_statuses == [400] * 6, f"{bad_statuses}")
        status, edited, _ = call(
            "PUT", f"/api/salons/{auto_id}",
            {"photo_url": "https://example.com/salon.jpg"}, token=auto_token)
        _, fetched, _ = call("GET", f"/api/salons/{auto_id}")
        check("photo https URL pehle jaisa accept + GET me wapas",
              status == 200
              and fetched.get("photo_url") == "https://example.com/salon.jpg",
              f"status={status}")
        status, edited, _ = call("PUT", f"/api/salons/{auto_id}",
                                 {"photo_url": ""}, token=auto_token)
        _, fetched, _ = call("GET", f"/api/salons/{auto_id}")
        st_space, ed_space, _ = call("PUT", f"/api/salons/{auto_id}",
                                     {"photo_url": "   "}, token=auto_token)
        st_null, ed_null, _ = call("PUT", f"/api/salons/{auto_id}",
                                   {"photo_url": None}, token=auto_token)
        check("photo_url empty/space/null -> photo hatao (null)",
              status == 200 and edited.get("photo_url") is None
              and fetched.get("photo_url") is None
              and st_space == 200 and ed_space.get("photo_url") is None
              and st_null == 200 and ed_null.get("photo_url") is None,
              f"status={status} space={st_space} null={st_null}")
        bad_statuses = []
        for bad_photo in ("https://example.com/" + "a" * 5000,
                          "data:image/png;base64," + "A" * 400000,
                          ["data:image/png;base64,abc"], 12345):
            st, _, _ = call("PUT", f"/api/salons/{auto_id}",
                            {"photo_url": bad_photo}, token=auto_token)
            bad_statuses.append(st)
        check("photo bahut lambi string / galat type -> 400",
              bad_statuses == [400] * 4, f"{bad_statuses}")

        # 20. City/area + search (q/search): city, area, naam match;
        # no-match par khaali list; search + lat/lng nearby sort.
        status, found, _ = call("GET", "/api/salons?q=AURANGABAD")
        found_ids = [x["id"] for x in found] if isinstance(found, list) else []
        check("city search match (q=AURANGABAD -> 6 sample, city field)",
              status == 200
              and set(found_ids) == {"royal-look", "style-point", "new-fashion",
                                     "classic-cuts", "smart-look",
                                     "golden-scissors"}
              and all(x.get("city") == "Aurangabad" and x.get("area")
                      for x in found),
              f"status={status} ids={found_ids}")
        status, found, _ = call("GET", "/api/salons?search=royal%20look")
        check("naam search match (search=royal look)",
              status == 200 and [x["id"] for x in found] == ["royal-look"],
              f"status={status} found={found}")
        status, found, _ = call("GET", "/api/salons?q=station%20road")
        check("area search match (q=station road)",
              status == 200
              and "royal-look" in [x["id"] for x in found]
              and all("station road" in (x.get("area") or "").lower()
                      or "station road" in (x.get("name") or "").lower()
                      or "station road" in (x.get("city") or "").lower()
                      for x in found),
              f"status={status} ids={[x['id'] for x in found]}")
        status, found, _ = call("GET", "/api/salons?q=zzzz-no-such-place")
        check("search no-match -> khaali list (200)",
              status == 200 and found == [], f"status={status} found={found}")
        # Search + lat/lng: sirf match wale, doori ke order me, distance_km ke saath.
        status, found, _ = call(
            "GET", "/api/salons?q=aurangabad&lat=24.7521&lng=84.3743")
        found_dist = [x["distance_km"] for x in found] \
            if isinstance(found, list) else []
        check("search + lat/lng nearby sort (distance_km order me)",
              status == 200 and len(found) == 6
              and found[0]["id"] == "royal-look"
              and found_dist == sorted(found_dist)
              and found_dist[0] == 0,
              f"status={status} ids={[x['id'] for x in found]} dist={found_dist}")

        # Register me city save + search se mile; edit me city badle.
        status, reg_city, _ = call("POST", "/api/salons/register", {
            "name": "City Test Salon", "area": "Station Road", "city": "Gaya",
            "phone": "9866666666", "password": "owner-pass-city",
            "latitude": 24.7914, "longitude": 85.0002})
        city_salon = reg_city.get("salon") or {}
        city_token = reg_city.get("token")
        check("register city save (city/area response me)",
              status == 201 and city_salon.get("city") == "Gaya"
              and city_salon.get("area") == "Station Road",
              f"status={status} salon={city_salon}")
        status, found, _ = call("GET", "/api/salons?q=gaya")
        check("register ke baad city search se salon mile",
              status == 200
              and city_salon.get("id") in [x["id"] for x in found],
              f"status={status} ids={[x['id'] for x in found]}")
        status, edited, _ = call(
            "PUT", f"/api/salons/{city_salon.get('id')}",
            {"city": "Patna", "area": "Boring Road"}, token=city_token)
        _, fetched, _ = call("GET", f"/api/salons/{city_salon.get('id')}")
        check("edit city/area save (PUT + GET)",
              status == 200 and edited.get("city") == "Patna"
              and edited.get("area") == "Boring Road"
              and fetched.get("city") == "Patna",
              f"status={status} edited_city={edited.get('city')}")

        # Galat type / bahut lambi city -> 400 (register + PUT), purani bachi.
        bad_statuses = []
        for bad_city in (123, ["Gaya"], {"city": "Gaya"}, "x" * 101):
            st, _, _ = call("POST", "/api/salons/register", {
                "name": "Bad City Salon", "area": "X", "city": bad_city,
                "phone": "9877777777", "password": "owner-pass-bad"})
            bad_statuses.append(st)
        st_put, _, _ = call("PUT", f"/api/salons/{city_salon.get('id')}",
                            {"city": 123}, token=city_token)
        _, after_bad, _ = call("GET", f"/api/salons/{city_salon.get('id')}")
        check("galat type/lambi city -> 400, purani city bachi",
              bad_statuses == [400] * 4 and st_put == 400
              and after_bad.get("city") == "Patna",
              f"register={bad_statuses} put={st_put} "
              f"city={after_bad.get('city')}")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
        log_file.close()
        if os.path.exists(log_file.name):
            os.unlink(log_file.name)
        for suffix in ("", "-wal", "-shm"):
            if os.path.exists(tmp.name + suffix):
                os.unlink(tmp.name + suffix)

    failed = [n for n, ok in results if not ok]
    print()
    print(f"{len(results) - len(failed)}/{len(results)} checks passed")
    print("SMOKE TEST: " + ("ALL PASS" if not failed else "FAILED: " + ", ".join(failed)))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
