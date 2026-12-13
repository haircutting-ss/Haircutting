"""Smoke test for the Haircutting backend.

Starts the server on a FRESH temp database, then checks: health, salon
list + barber_queues, salon registration, owner login, booking rules
(phone validation, duplicate 409, closed salon, rate limit 429), cancel,
barber-wise next/skip/no-show, reviews (only after done, once per
booking), owner report numbers, salon edit, login rate limit, CORS,
latitude/longitude (sample coords, register/PUT validation, nearby
haversine sort, customer location not in access log) and old-DB
migration (no lat/lng columns -> columns added, data preserved).
Prints PASS/FAIL for each step and a final verdict.

Run from the server/ folder:  python smoke_test.py
"""
import json
import os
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
                  "sample coords backfill)",
                  started and status == 200 and len(migrated) == 2
                  and {"latitude", "longitude"} <= columns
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
            if os.path.exists(old_tmp.name):
                os.unlink(old_tmp.name)

        # 16. Login rate limit: 10 fails in 10 min, 11th -> 429.
        statuses = []
        for _ in range(11):
            s, _, _ = call("POST", "/api/auth/login",
                           {"username": "style-point", "password": "wrong-pass"})
            statuses.append(s)
        check("login rate limit (10x 401, 11th 429)",
              statuses == [401] * 10 + [429], f"{statuses}")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
        log_file.close()
        if os.path.exists(log_file.name):
            os.unlink(log_file.name)
        if os.path.exists(tmp.name):
            os.unlink(tmp.name)

    failed = [n for n, ok in results if not ok]
    print()
    print(f"{len(results) - len(failed)}/{len(results)} checks passed")
    print("SMOKE TEST: " + ("ALL PASS" if not failed else "FAILED: " + ", ".join(failed)))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
