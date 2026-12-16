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
lat/lng nearby sort, purani DB me city column + sample backfill) aur
cycle-1 (gallery/amenities/languages/offer/weekly_hours/holidays/
queue_paused/verified-ignore, duration_min/active, services-list
booking + note/style_link/total/est/proof, closed/paused 409, walk-in,
history, cancel reason, barber_rating/owner reply, salon report,
recovery code/reset/change password) aur cycle-3 edge cases (offer
round/flat-min-expiry reject/report snapshot, paused/holiday token
gap, parallel same-phone/walk-in+online/cancel/reset, deleted
barber, salon-wise skip, history privacy, bada id/chunked body/
unicode phone/duplicate service/float paisa, layout fields
(price_from/waiting_count, history salon_name/is_active/people_ahead,
masked detail me personal data nahi), login/change/recovery
brute force, XFF spoof + trust-proxy mode, reset ke baad purana
token invalid) aur cycle-4 (booking detail mask/proof + brute limit, token roz reset + parallel, overnight hours hisaab, salon whatsapp, review me barber naam) aur cycle-5 audit (cancel/review galat-phone brute limit, register spam limit, unknown login/reset timing dummy hash, rate-limit store prune, reviews list cap 200, quote wala photo/style URL reject) aur account system (mobile+password register/login/me/logout, favourites/My Bookings bina token 401, guest booking account me save nahi, ek account = ek salon + edit rasta, salon save=account gate, account login/register rate limit) aur ETA range (salon/barber/booking, band salon par null) + owner last-active (stale dikhe, owner action par refresh) + walk-in duplicate phone 409.
Prints PASS/FAIL for each step and a final verdict.

Run from the server/ folder:  python smoke_test.py
"""
import base64
import http.client
import json
import os
import re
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


_auto_account_counter = [0]
_auto_account_lock = __import__("threading").Lock()


def call(method, path, body=None, token=None, headers=None, base=BASE,
         auto_account=True):
    # SAVE=ACCOUNT GATE: salon register ke liye account token zaroori
    # hai. Purane smoke checks salon register par focus karte hain,
    # isliye token na diya ho toh pehle ek taaza test account bana kar
    # uska token lagta hai (ek account = ek salon). Gate ka explicit
    # test auto_account=False se bina token bhejta hai.
    if auto_account and method == "POST" \
            and path == "/api/salons/register" and not token:
        with _auto_account_lock:
            _auto_account_counter[0] += 1
            n = _auto_account_counter[0]
        st, acc, _ = call("POST", "/api/accounts/register", {
            "name": f"Smoke Owner {n}", "phone": f"985{n:07d}",
            "password": "smoke-account-pass"}, base=base,
            auto_account=False)
        if st != 201:
            # Account hi nahi bana (jaise register spam limit) — wahi
            # status aage ka jawab hai.
            return st, acc, {}
        token = acc["token"]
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
               HAIRCUTTING_REGISTER_LIMIT_PER_HOUR='10000',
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
              == {"barber", "now_serving", "waiting", "next_token",
                  "eta_min_minutes", "eta_max_minutes",
                  "eta_range_minutes"},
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
        check("closed salon booking rejected (409)", status == 409, f"status={status}")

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
                  and {"latitude", "longitude", "city", "gallery",
                       "amenities", "languages", "offer", "weekly_hours",
                       "holidays", "queue_paused", "verified"} <= columns
                  and purana.get("gallery") == []
                  and purana.get("amenities") == []
                  and purana.get("languages") == []
                  and purana.get("offer") is None
                  and purana.get("weekly_hours") is None
                  and purana.get("holidays") == []
                  and purana.get("queue_paused") is False
                  and purana.get("verified") is False
                  and purana["services"][0].get("duration_min") == 20
                  and purana["services"][0].get("active") is True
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
        # Register ko gallery photo ke liye 2 MB tak chhoot hai, usse
        # bada body phir bhi 413.
        big_body = json.dumps({
            "name": "Big Body Salon", "phone": "9500000017",
            "password": "owner-pass-b", "padding": "x" * 2100000}).encode()
        status_big = call_raw("POST", "/api/salons/register", big_body)
        check("bada JSON body (2.1MB) -> 413", status_big == 413,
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
        # 26. Cycle-1: salon profile fields, offer, weekly hours, holidays.
        all_open_hours = {day: {"open": "00:00", "close": "24:00",
                                "closed": False}
                          for day in ("mon", "tue", "wed", "thu", "fri",
                                      "sat", "sun")}
        today_key = ("mon", "tue", "wed", "thu", "fri", "sat", "sun")[
            datetime.now(IST).weekday()]
        today_iso = datetime.now(IST).date().isoformat()
        status, regc, _ = call("POST", "/api/salons/register", {
            "name": "Cycle Salon", "area": "Cycle Road", "city": "Gaya",
            "phone": "9810000099", "password": "owner-pass-cycle",
            "barbers": ["C1", "C2"],
            "services": [
                {"name": "Haircut", "price": 200, "duration_min": 30},
                {"name": "Beard", "price": 101, "duration_min": 15},
                {"name": "Facial", "price": 500, "duration_min": 60,
                 "active": False}],
            "gallery": ["https://example.com/g1.jpg"],
            "amenities": ["AC", "WiFi"], "languages": ["Hindi", "English"],
            "offer": {"title": "Festive", "percent": 10},
            "weekly_hours": all_open_hours, "holidays": ["2099-01-01"],
            "verified": True})
        cycle = regc.get("salon") or {}
        cycle_id, cycle_token = cycle.get("id"), regc.get("token")
        check("cycle register: profile fields + verified owner set nahi kar sakta",
              status == 201 and cycle.get("gallery")
              == ["https://example.com/g1.jpg"]
              and cycle.get("amenities") == ["AC", "WiFi"]
              and cycle.get("languages") == ["Hindi", "English"]
              and cycle.get("offer") == {"title": "Festive", "percent": 10}
              and cycle.get("weekly_hours") == all_open_hours
              and cycle.get("holidays") == ["2099-01-01"]
              and cycle.get("queue_paused") is False
              and cycle.get("verified") is False
              and cycle.get("is_open") is True
              and bool(re.fullmatch(r"[A-Z0-9]{4}-[A-Z0-9]{4}",
                                    regc.get("recovery_code") or "")),
              f"status={status} salon={cycle}")
        bad_statuses = []
        for bad_put in (
                {"gallery": ["https://example.com/x.jpg"] * 6},
                {"gallery": ["javascript:alert(1)"]},
                {"gallery": [""]},
                {"amenities": [f"A{i}" for i in range(13)]},
                {"languages": [f"L{i}" for i in range(7)]},
                {"offer": {"title": "X", "percent": 91}},
                {"offer": {"percent": 10}},
                {"offer": {"title": "X", "percent": "das"}},
                {"weekly_hours": {"funday": {"open": "09:00",
                                             "close": "21:00",
                                             "closed": False}}},
                # close == open galat hai (close < open overnight
                # hai, woh cycle-4 me valid test hota hai).
                {"weekly_hours": {today_key: {"open": "21:00",
                                              "close": "21:00",
                                              "closed": False}}},
                {"weekly_hours": {today_key: {"open": "9 baje",
                                              "close": "21:00",
                                              "closed": False}}},
                {"holidays": ["01-01-2099"]},
                {"holidays": ["2099-02-30"]},
                {"holidays": ["2099-01-01"] * 31},
                {"queue_paused": "yes"}):
            st, _, _ = call("PUT", f"/api/salons/{cycle_id}", bad_put,
                            token=cycle_token)
            bad_statuses.append(st)
        _, after_bad, _ = call("GET", f"/api/salons/{cycle_id}")
        check("cycle profile galat value -> 400, purana profile bacha",
              bad_statuses == [400] * 15
              and after_bad.get("offer", {}).get("percent") == 10
              and after_bad.get("gallery")
              == ["https://example.com/g1.jpg"],
              f"{bad_statuses}")
        bad_statuses = []
        for bad_services in (
                [{"name": "Haircut", "price": 200, "duration_min": 4}],
                [{"name": "Haircut", "price": 200, "duration_min": 481}],
                [{"name": "Haircut", "price": 200, "active": "yes"}]):
            st, _, _ = call("PUT", f"/api/salons/{cycle_id}",
                            {"services": bad_services}, token=cycle_token)
            bad_statuses.append(st)
        status, edited, _ = call("PUT", f"/api/salons/{cycle_id}", {
            "services": [{"name": "Haircut", "price": 200},
                         {"name": "Beard", "price": 101, "duration_min": 15},
                         {"name": "Facial", "price": 500,
                          "duration_min": 60, "active": False}]},
            token=cycle_token)
        svc = {s["name"]: s for s in edited.get("services", [])}
        check("service duration_min/active default (30/true), galat -> 400",
              bad_statuses == [400] * 3 and status == 200
              and svc["Haircut"].get("duration_min") == 30
              and svc["Haircut"].get("minutes") == 30
              and svc["Haircut"].get("active") is True
              and svc["Facial"].get("active") is False,
              f"{bad_statuses} {svc}")
        status, edited, _ = call("PUT", f"/api/salons/{cycle_id}", {
            "barbers": ["C1", "C2", "C3"],
            "gallery": ["https://example.com/g1.jpg",
                        "https://example.com/g2.jpg"],
            "amenities": ["AC", "Parking"], "languages": ["Hindi", "Magahi"],
            "verified": True}, token=cycle_token)
        check("PUT barbers/gallery/amenities/languages edit, verified ignore",
              status == 200 and edited.get("barbers") == ["C1", "C2", "C3"]
              and len(edited.get("gallery", [])) == 2
              and edited.get("amenities") == ["AC", "Parking"]
              and edited.get("languages") == ["Hindi", "Magahi"]
              and edited.get("verified") is False, f"{edited}")

        # Booking: services list + note/style_link + offer total + proof.
        status, cb1, _ = call("POST", "/api/bookings", {
            "salon_id": cycle_id, "services": ["Haircut", "Beard"],
            "barber": "C1", "customer_name": "Cycle One",
            "customer_phone": "9810000001", "note": "side chhota rakho",
            "style_link": "https://example.com/style.jpg"})
        check("booking services list: total offer ke saath round, est, proof",
              status == 200 and cb1.get("services") == ["Haircut", "Beard"]
              and cb1.get("service") == "Haircut, Beard"
              and cb1.get("total_price") == 271  # (200+101) ka 90% = 270.9
              and cb1.get("price") == 271
              and cb1.get("est_minutes") == 45
              and bool(re.fullmatch(r"[A-Z0-9]{6}",
                                    cb1.get("proof_code") or ""))
              and cb1.get("source") == "online"
              and cb1.get("note") == "side chhota rakho"
              and cb1.get("style_link") == "https://example.com/style.jpg"
              and cb1.get("cancel_reason") == "",
              f"status={status} b={cb1}")
        status, cb2, _ = call("POST", "/api/bookings", {
            "salon_id": cycle_id, "service": "Haircut", "barber": "any",
            "customer_name": "Cycle Two", "customer_phone": "9810000002"})
        check("purana service string bhi chale (total/est/proof alag)",
              status == 200 and cb2.get("services") == ["Haircut"]
              and cb2.get("total_price") == 180
              and cb2.get("est_minutes") == 30
              and cb2.get("barber") == "C2"
              and cb2.get("proof_code") != cb1.get("proof_code")
              and cb2.get("note") == "" and cb2.get("style_link") == "",
              f"{cb2}")
        bad_statuses = []
        for i, bad_booking in enumerate((
                {"services": ["Facial"]},               # inactive service
                {"service": "Haircut", "style_link": "javascript:alert(1)"},
                {"service": "Haircut", "note": "x" * 301},
                {"services": ["Haircut", "Massage"]})):  # unknown service
            st, _, _ = call("POST", "/api/bookings", {
                "salon_id": cycle_id, "barber": "C1",
                "customer_name": "Bad Booking",
                "customer_phone": f"981000001{i}", **bad_booking})
            bad_statuses.append(st)
        check("inactive service / galat style_link / lamba note -> 400",
              bad_statuses == [400] * 4, f"{bad_statuses}")

        # Queue paused: salon open dikhe, online booking 409, walk-in chale.
        call("PUT", f"/api/salons/{cycle_id}", {"queue_paused": True},
             token=cycle_token)
        _, paused_salon, _ = call("GET", f"/api/salons/{cycle_id}")
        st_book, paused_err, _ = book(cycle_id, "9810000003", "C1",
                                      name="Cycle Three")
        check("queue_paused: is_open true, online booking 409 saaf error",
              paused_salon.get("is_open") is True
              and paused_salon.get("queue_paused") is True
              and st_book == 409 and "paused" in (paused_err.get("detail")
                                                  or ""),
              f"salon_open={paused_salon.get('is_open')} st={st_book} "
              f"err={paused_err}")
        status, walk1, _ = call("POST", f"/api/salons/{cycle_id}/walk-in",
                                {"customer_name": "Walk In One",
                                 "service": "Haircut"}, token=cycle_token)
        check("walk-in bina phone: token, source, phone null, auto barber",
              status == 200 and walk1.get("token") == 3
              and walk1.get("source") == "walk_in"
              and walk1.get("phone") is None
              and walk1.get("customer_phone") is None
              and walk1.get("barber") == "C3"
              and walk1.get("auto_assigned") is True
              and walk1.get("total_price") == 180
              and bool(re.fullmatch(r"[A-Z0-9]{6}",
                                    walk1.get("proof_code") or "")),
              f"status={status} w={walk1}")
        st_noauth, _, _ = call("POST", f"/api/salons/{cycle_id}/walk-in",
                               {"customer_name": "X", "service": "Haircut"})
        st_other, _, _ = call("POST", f"/api/salons/{cycle_id}/walk-in",
                              {"customer_name": "X", "service": "Haircut"},
                              token=queue_token)
        st_badsvc, _, _ = call("POST", f"/api/salons/{cycle_id}/walk-in",
                               {"customer_name": "X", "service": "Facial"},
                               token=cycle_token)
        st_badphone, _, _ = call("POST", f"/api/salons/{cycle_id}/walk-in",
                                 {"customer_name": "X", "service": "Haircut",
                                  "phone": "123"}, token=cycle_token)
        check("walk-in auth/inactive-service/galat-phone -> 401/403/400/400",
              (st_noauth, st_other, st_badsvc, st_badphone)
              == (401, 403, 400, 400),
              f"{(st_noauth, st_other, st_badsvc, st_badphone)}")
        call("PUT", f"/api/salons/{cycle_id}", {"queue_paused": False},
             token=cycle_token)

        # Holiday aaj -> effective closed + booking 409; hatao toh open.
        call("PUT", f"/api/salons/{cycle_id}", {"holidays": [today_iso]},
             token=cycle_token)
        _, holiday_salon, _ = call("GET", f"/api/salons/{cycle_id}")
        st_book, holiday_err, _ = book(cycle_id, "9810000004", "C1",
                                       name="Cycle Four")
        call("PUT", f"/api/salons/{cycle_id}", {"holidays": []},
             token=cycle_token)
        _, restored, _ = call("GET", f"/api/salons/{cycle_id}")
        check("aaj holiday: is_open false (manual true), booking 409, phir open",
              holiday_salon.get("is_open") is False
              and holiday_salon.get("manual_is_open") is True
              and st_book == 409
              and "holiday" in (holiday_err.get("detail") or "")
              and restored.get("is_open") is True,
              f"st={st_book} err={holiday_err}")
        # Weekly hours: aaj closed, phir aaj ke hours ke bahar, phir open.
        closed_hours = dict(all_open_hours)
        closed_hours[today_key] = {"open": "09:00", "close": "21:00",
                                   "closed": True}
        call("PUT", f"/api/salons/{cycle_id}",
             {"weekly_hours": closed_hours}, token=cycle_token)
        _, weekly_salon, _ = call("GET", f"/api/salons/{cycle_id}")
        st_closed_day, _, _ = book(cycle_id, "9810000005", "C1",
                                   name="Cycle Five")
        now_hour = datetime.now(IST).hour
        outside = ({"open": f"{now_hour + 1:02d}:00", "close": "24:00",
                    "closed": False} if now_hour < 23
                   else {"open": "00:00", "close": "00:30", "closed": False})
        outside_hours = dict(all_open_hours)
        outside_hours[today_key] = outside
        call("PUT", f"/api/salons/{cycle_id}",
             {"weekly_hours": outside_hours}, token=cycle_token)
        _, outside_salon, _ = call("GET", f"/api/salons/{cycle_id}")
        st_outside, _, _ = book(cycle_id, "9810000006", "C1",
                                name="Cycle Six")
        call("PUT", f"/api/salons/{cycle_id}",
             {"weekly_hours": all_open_hours}, token=cycle_token)
        _, open_again, _ = call("GET", f"/api/salons/{cycle_id}")
        check("weekly_hours closed day / hours ke bahar -> closed + 409",
              weekly_salon.get("is_open") is False and st_closed_day == 409
              and outside_salon.get("is_open") is False and st_outside == 409
              and open_again.get("is_open") is True,
              f"closed_day={st_closed_day} outside={st_outside}")

        # Cancel reason save; lamba reason 400.
        st_long, _, _ = call("POST", f"/api/bookings/{cb2['id']}/cancel",
                             {"phone": "9810000002", "reason": "x" * 201})
        status, cancelled2, _ = call(
            "POST", f"/api/bookings/{cb2['id']}/cancel",
            {"phone": "9810000002", "reason": "plan badal gaya"})
        check("cancel reason save hota hai, lamba reason 400",
              st_long == 400 and status == 200
              and cancelled2.get("status") == "cancelled"
              and cancelled2.get("cancel_reason") == "plan badal gaya",
              f"long={st_long} c={cancelled2}")

        # Owner ki aaj ki list: naam/phone/service/token/status/proof.
        status, owner_today, _ = call(
            "GET", f"/api/salons/{cycle_id}/bookings", token=cycle_token)
        first = next((b for b in owner_today if b["token"] == 1), {})
        walk_row = next((b for b in owner_today if b["token"] == 3), {})
        check("owner bookings list me naam/phone/service/token/status/proof",
              status == 200 and first.get("customer_name") == "Cycle One"
              and first.get("phone") == "9810000001"
              and first.get("service") == "Haircut, Beard"
              and first.get("status") == "waiting"
              and first.get("proof_code") == cb1.get("proof_code")
              and walk_row.get("phone") is None
              and walk_row.get("source") == "walk_in",
              f"first={first} walk={walk_row}")

        # Review barber_rating + owner reply.
        call("POST", f"/api/salons/{cycle_id}/next", {"barber": "C1"},
             token=cycle_token)
        call("POST", f"/api/salons/{cycle_id}/next", {"barber": "C1"},
             token=cycle_token)  # token 1 done
        bad_statuses = []
        for bad_rating in (0, 6, "5", True):
            st, _, _ = call("POST", f"/api/salons/{cycle_id}/reviews", {
                "booking_id": cb1["id"], "phone": "9810000001", "stars": 5,
                "barber_rating": bad_rating, "text": "x"})
            bad_statuses.append(st)
        status, cycle_review, _ = call(
            "POST", f"/api/salons/{cycle_id}/reviews", {
                "booking_id": cb1["id"], "phone": "9810000001", "stars": 5,
                "barber_rating": 5, "text": "Bahut badhiya"})
        check("review barber_rating save, galat rating 400, reply khaali",
              bad_statuses == [400] * 4 and status == 200
              and cycle_review.get("barber_rating") == 5
              and cycle_review.get("owner_reply") == "",
              f"{bad_statuses} r={cycle_review}")
        review_id = cycle_review.get("id")
        st_other, _, _ = call(
            "PUT", f"/api/salons/{cycle_id}/reviews/{review_id}/reply",
            {"reply": "dhanyavaad"}, token=queue_token)
        st_long, _, _ = call(
            "PUT", f"/api/salons/{cycle_id}/reviews/{review_id}/reply",
            {"reply": "x" * 501}, token=cycle_token)
        status, replied, _ = call(
            "PUT", f"/api/salons/{cycle_id}/reviews/{review_id}/reply",
            {"reply": "Dhanyavaad bhai, phir aana!"}, token=cycle_token)
        _, review_list, _ = call("GET", f"/api/salons/{cycle_id}/reviews")
        check("owner reply save + list me dikhe, doosra owner 403, lamba 400",
              st_other == 403 and st_long == 400 and status == 200
              and replied.get("owner_reply") == "Dhanyavaad bhai, phir aana!"
              and review_list and review_list[0].get("owner_reply")
              == "Dhanyavaad bhai, phir aana!"
              and review_list[0].get("barber_rating") == 5,
              f"other={st_other} long={st_long} r={replied}")

        # Booking history by phone: nayi pehle, validate, rate limit.
        _, cb3, _ = call("POST", "/api/bookings", {
            "salon_id": cycle_id, "service": "Beard", "barber": "C2",
            "customer_name": "Cycle One", "customer_phone": "9810000001"})
        status, history, _ = call(
            "GET", "/api/bookings/history?phone=%2B91%2098100%2000001")
        st_bad, _, _ = call("GET", "/api/bookings/history?phone=123")
        st_none, _, _ = call("GET", "/api/bookings/history")
        check("history phone se nayi pehle, galat/missing phone 400",
              status == 200 and [b["id"] for b in history]
              == [cb3.get("id"), cb1.get("id")]
              and history[0].get("proof_code") == cb3.get("proof_code")
              and st_bad == 400 and st_none == 400,
              f"history={[b.get('id') for b in history]} "
              f"bad={st_bad} none={st_none}")
        history_statuses = []
        for _ in range(21):
            st, _, _ = call("GET",
                            "/api/bookings/history?phone=9899999999")
            history_statuses.append(st)
        check("history rate limit (20 ok, 21st 429)",
              history_statuses == [200] * 20 + [429],
              f"{history_statuses}")

        # Walk-in phone ke saath + explicit barber.
        status, walk2, _ = call("POST", f"/api/salons/{cycle_id}/walk-in",
                                {"customer_name": "Walk In Two",
                                 "phone": "+91 98100 00010",
                                 "service": "Beard", "barber": "C2"},
                                token=cycle_token)
        check("walk-in phone+barber ke saath save",
              status == 200 and walk2.get("phone") == "9810000010"
              and walk2.get("barber") == "C2"
              and walk2.get("auto_assigned") is False
              and walk2.get("source") == "walk_in", f"{walk2}")

        # Salon report (shikayat): ok, validation, rate limit, owner list nahi.
        status, report_resp, _ = call(
            "POST", f"/api/salons/{cycle_id}/report",
            {"reason": "price zyada liya", "phone": "9810000001"})
        st_empty, _, _ = call("POST", f"/api/salons/{cycle_id}/report",
                              {"reason": "  "})
        st_long, _, _ = call("POST", f"/api/salons/{cycle_id}/report",
                             {"reason": "x" * 501})
        st_phone, _, _ = call("POST", f"/api/salons/{cycle_id}/report",
                              {"reason": "theek nahi", "phone": "123"})
        st_fifth, _, _ = call("POST", f"/api/salons/{cycle_id}/report",
                              {"reason": "doosri shikayat"})
        st_sixth, _, _ = call("POST", f"/api/salons/{cycle_id}/report",
                              {"reason": "teesri shikayat"})
        conn = sqlite3.connect(tmp.name)
        report_count = conn.execute(
            "SELECT COUNT(*) FROM reports WHERE salon_id=?",
            (cycle_id,)).fetchone()[0]
        conn.close()
        _, owner_report, _ = call("GET", f"/api/salons/{cycle_id}/report",
                                  token=cycle_token)
        check("salon report ok+save, validation 400, rate limit 429, "
              "owner ko list nahi",
              status == 200 and report_resp.get("ok") is True
              and (st_empty, st_long, st_phone) == (400, 400, 400)
              and st_fifth == 200 and st_sixth == 429
              and report_count == 2 and "reports" not in owner_report,
              f"st={status} empty={st_empty} long={st_long} "
              f"phone={st_phone} fifth={st_fifth} sixth={st_sixth} "
              f"db={report_count}")

        # Offer/weekly_hours null se clear.
        status, cleared, _ = call("PUT", f"/api/salons/{cycle_id}",
                                  {"offer": None, "weekly_hours": None},
                                  token=cycle_token)
        check("offer/weekly_hours null -> clear, salon open",
              status == 200 and cleared.get("offer") is None
              and cleared.get("weekly_hours") is None
              and cleared.get("is_open") is True, f"{cleared}")

        # 27. Recovery code + reset/change password.
        status, reg_rec, _ = call("POST", "/api/salons/register", {
            "name": "Recovery Salon", "area": "Recovery Road",
            "phone": "9810000098", "password": "rec-pass-1"})
        rec_id = (reg_rec.get("salon") or {}).get("id")
        rec_token, rec_code = reg_rec.get("token"), reg_rec.get("recovery_code")
        conn = sqlite3.connect(tmp.name)
        owner_row = conn.execute(
            "SELECT recovery_salt, recovery_hash FROM owners "
            "WHERE salon_id=?", (rec_id,)).fetchone()
        conn.close()
        check("register recovery_code XXXX-XXXX, DB me sirf hash",
              status == 201
              and bool(re.fullmatch(r"[A-Z0-9]{4}-[A-Z0-9]{4}",
                                    rec_code or ""))
              and owner_row and owner_row[1]
              and rec_code.replace("-", "") not in str(owner_row)
              and len(owner_row[1]) == 64,
              f"status={status} code_format_ok="
              f"{bool(re.fullmatch(r'[A-Z0-9]{4}-[A-Z0-9]{4}', rec_code or ''))}")
        st_wrong, _, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_id, "recovery_code": "ZZZZ-ZZZZ",
            "new_password": "rec-pass-2"})
        status, reset_resp, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_id, "recovery_code": (rec_code or "").lower(),
            "new_password": "rec-pass-2"})
        st_old_login, _, _ = call("POST", "/api/auth/login", {
            "username": rec_id, "password": "rec-pass-1"})
        st_new_login, auth_rec, _ = call("POST", "/api/auth/login", {
            "username": rec_id, "password": "rec-pass-2"})
        rec_token = auth_rec.get("token") or rec_token
        st_reuse, _, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_id, "recovery_code": rec_code,
            "new_password": "rec-pass-x"})
        check("reset-password: galat code 401, sahi se badle, code reuse 401",
              st_wrong == 401 and status == 200
              and reset_resp.get("ok") is True
              and st_old_login == 401 and st_new_login == 200
              and st_reuse == 401,
              f"wrong={st_wrong} reset={status} old={st_old_login} "
              f"new={st_new_login} reuse={st_reuse}")
        st_noauth, _, _ = call("POST", "/api/auth/recovery-code",
                               {"salon_id": rec_id})
        st_other, _, _ = call("POST", "/api/auth/recovery-code",
                              {"salon_id": rec_id}, token=cycle_token)
        _, code_a, _ = call("POST", "/api/auth/recovery-code",
                            {"salon_id": rec_id}, token=rec_token)
        _, code_b, _ = call("POST", "/api/auth/recovery-code",
                            {"salon_id": rec_id}, token=rec_token)
        st_old_code, _, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_id,
            "recovery_code": code_a.get("recovery_code"),
            "new_password": "rec-pass-3"})
        status, _, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_id,
            "recovery_code": code_b.get("recovery_code"),
            "new_password": "rec-pass-3"})
        st_login3, auth_rec, _ = call("POST", "/api/auth/login", {
            "username": rec_id, "password": "rec-pass-3"})
        rec_token = auth_rec.get("token") or rec_token
        check("recovery-code naya bane toh purana invalid, auth zaroori",
              st_noauth == 401 and st_other == 403
              and code_a.get("recovery_code")
              != code_b.get("recovery_code")
              and st_old_code == 401 and status == 200
              and st_login3 == 200,
              f"noauth={st_noauth} other={st_other} old={st_old_code} "
              f"reset={status} login={st_login3}")
        st_wrong_cur, _, _ = call("POST", "/api/auth/change-password", {
            "salon_id": rec_id, "current_password": "galat-pass",
            "new_password": "rec-pass-4"}, token=rec_token)
        st_noauth, _, _ = call("POST", "/api/auth/change-password", {
            "salon_id": rec_id, "current_password": "rec-pass-3",
            "new_password": "rec-pass-4"})
        status, _, _ = call("POST", "/api/auth/change-password", {
            "salon_id": rec_id, "current_password": "rec-pass-3",
            "new_password": "rec-pass-4"}, token=rec_token)
        st_login4, _, _ = call("POST", "/api/auth/login", {
            "username": rec_id, "password": "rec-pass-4"})
        check("change-password: galat current 401, sahi se badle+login",
              st_wrong_cur == 401 and st_noauth == 401 and status == 200
              and st_login4 == 200,
              f"wrong={st_wrong_cur} noauth={st_noauth} change={status} "
              f"login={st_login4}")
        # Reset rate limit: upar 5 attempts ho chuke, 5 aur 401, phir 429.
        reset_statuses = []
        for _ in range(6):
            st, _, _ = call("POST", "/api/auth/reset-password", {
                "salon_id": rec_id, "recovery_code": "ZZZZ-ZZZZ",
                "new_password": "rec-pass-9"})
            reset_statuses.append(st)
        check("reset-password rate limit (10 attempts, phir 429)",
              reset_statuses == [401] * 5 + [429], f"{reset_statuses}")

        # 28. Cycle-3 edge cases: offer hisaab, paused/holiday token
        # gap, parallel same-phone/walk-in+online/cancel/reset,
        # deleted barber, salon-wise skip, history privacy, badi/
        # galat input (bada id, chunked body, unicode phone, duplicate
        # service, float paisa), login/change/recovery brute force,
        # XFF spoof, reset ke baad purana token invalid.
        def edge_register(username, phone, barbers=None, services=None):
            st, reg, _ = call("POST", "/api/salons/register", {
                "name": username + " Salon", "phone": phone,
                "password": "edge-pass-1", "username": username,
                "barbers": barbers if barbers is not None else ["E1", "E2"],
                "services": services or [
                    {"name": "Haircut", "price": 199, "minutes": 20},
                    {"name": "Beard", "price": 80, "minutes": 10},
                    {"name": "FloatA", "price": 10.1, "minutes": 10},
                    {"name": "FloatB", "price": 20.2, "minutes": 10}]})
            return st, reg

        _, edge_reg = edge_register("EdgeCaseSalon", "9831000099")
        edge_id = edge_reg["salon"]["id"]
        edge_token = edge_reg["token"]
        st_case, _, _ = call("POST", "/api/auth/login", {
            "username": "EdgeCaseSalon", "password": "edge-pass-1"})
        st_slug, _, _ = call("POST", "/api/auth/login", {
            "username": "edgecasesalon", "password": "edge-pass-1"})
        check("edge login: register wala username case bhi chale",
              edge_id == "edgecasesalon" and st_case == 200
              and st_slug == 200, f"id={edge_id} case={st_case}")

        # Offer: 50% par 199 -> 100 (round half up); flat/min_bill/
        # expiry field backend me hai hi nahi -> saaf 400, purana offer
        # bacha; 0% = pura daam; 90% walk-in par bhi lage.
        call("PUT", f"/api/salons/{edge_id}",
             {"offer": {"title": "Half", "percent": 50}}, token=edge_token)
        _, ob1, _ = book(edge_id, "9831000001", "E1")
        bad_offer = []
        for extra in ({"flat": 50}, {"min_bill": 500},
                      {"expiry": "2099-01-01"}):
            st, _, _ = call("PUT", f"/api/salons/{edge_id}", {
                "offer": {"title": "X", "percent": 10, **extra}},
                token=edge_token)
            bad_offer.append(st)
        _, edge_now, _ = call("GET", f"/api/salons/{edge_id}")
        call("PUT", f"/api/salons/{edge_id}",
             {"offer": {"title": "Zero", "percent": 0}}, token=edge_token)
        _, ob2, _ = book(edge_id, "9831000002", "E1", service="Beard")
        call("PUT", f"/api/salons/{edge_id}",
             {"offer": {"title": "Big", "percent": 90}}, token=edge_token)
        _, ob3, _ = call("POST", f"/api/salons/{edge_id}/walk-in",
                         {"customer_name": "Walk Offer",
                          "service": "Haircut"}, token=edge_token)
        call("PUT", f"/api/salons/{edge_id}", {"offer": None},
             token=edge_token)
        check("edge offer: 50% round-half-up, 0%, 90% walk-in, "
              "flat/min/expiry 400",
              ob1.get("total_price") == 100 and bad_offer == [400] * 3
              and edge_now.get("offer", {}).get("percent") == 50
              and ob2.get("total_price") == 80
              and ob3.get("total_price") == 20,
              f"ob1={ob1.get('total_price')} bad={bad_offer} "
              f"ob2={ob2.get('total_price')} ob3={ob3.get('total_price')}")

        # Report kamai offer-discount snapshot se; baad me offer hatao
        # + price badhao, kamai wahi rahe. Walk-in done bhi gine.
        _, rep_reg = edge_register(
            "edge-report", "9831000098", barbers=["R1"],
            services=[{"name": "Cut", "price": 200, "minutes": 20}])
        rep_id, rep_token = rep_reg["salon"]["id"], rep_reg["token"]
        call("PUT", f"/api/salons/{rep_id}",
             {"offer": {"title": "Quarter", "percent": 25}},
             token=rep_token)
        book(rep_id, "9831000003", "R1", service="Cut")
        call("POST", f"/api/salons/{rep_id}/walk-in",
             {"customer_name": "Walk Report", "service": "Cut"},
             token=rep_token)
        for _ in range(3):  # token1 serving, token1 done+2 serving, 2 done
            call("POST", f"/api/salons/{rep_id}/next", {"barber": "R1"},
                 token=rep_token)
        call("PUT", f"/api/salons/{rep_id}", {
            "offer": None,
            "services": [{"name": "Cut", "price": 999, "minutes": 20}]},
            token=rep_token)
        _, rep_report, _ = call("GET", f"/api/salons/{rep_id}/report",
                                token=rep_token)
        check("edge report kamai: discount snapshot 150+150, "
              "price badalne par bhi wahi",
              rep_report.get("today", {}).get("done") == 2
              and rep_report.get("today", {}).get("estimated_earnings")
              == 300, f"{rep_report.get('today')}")

        # Paused / holiday / band din: booking 409 aur token gap nahi
        # (last_token 3 hai, agli safal booking token 4 hi mile).
        call("PUT", f"/api/salons/{edge_id}", {"queue_paused": True},
             token=edge_token)
        st_paused, _, _ = book(edge_id, "9831000004", "E1")
        call("PUT", f"/api/salons/{edge_id}",
             {"queue_paused": False, "holidays": [today_iso]},
             token=edge_token)
        st_holiday, _, _ = book(edge_id, "9831000005", "E1")
        closed_today = dict(all_open_hours)
        closed_today[today_key] = {"open": "09:00", "close": "21:00",
                                   "closed": True}
        call("PUT", f"/api/salons/{edge_id}",
             {"holidays": [], "weekly_hours": closed_today},
             token=edge_token)
        st_closed, _, _ = book(edge_id, "9831000006", "E1")
        call("PUT", f"/api/salons/{edge_id}", {"weekly_hours": None},
             token=edge_token)
        st_ok, ob4, _ = book(edge_id, "9831000007", "E1")
        check("edge paused/holiday/band-din 409, token gap nahi (4)",
              (st_paused, st_holiday, st_closed) == (409, 409, 409)
              and st_ok == 200 and ob4.get("token") == 4,
              f"{(st_paused, st_holiday, st_closed, st_ok)} "
              f"token={ob4.get('token')}")

        # Parallel: ek hi phone 20 ek saath -> sirf 1 booking.
        _, par_reg = edge_register("edge-par-same", "9831000097")
        par_id = par_reg["salon"]["id"]
        with ThreadPoolExecutor(max_workers=20) as pool:
            same_results = list(pool.map(
                lambda _: book(par_id, "9831000010", "E1"), range(20)))
        same_codes = [r[0] for r in same_results]
        check("edge 20 parallel same phone -> 1 ok, baaki 409/429, "
              "500 nahi",
              same_codes.count(200) == 1
              and all(c in (200, 409, 429) for c in same_codes),
              f"{sorted(same_codes)}")

        # Parallel walk-in + online 24 ek saath -> token 1-24 alag.
        _, mix_reg = edge_register("edge-par-mix", "9831000096")
        mix_id, mix_token = mix_reg["salon"]["id"], mix_reg["token"]

        def mix_booking(i):
            if i % 2:
                return call("POST", f"/api/salons/{mix_id}/walk-in",
                            {"customer_name": f"Mix Walk {i}",
                             "service": "Haircut"}, token=mix_token)
            return book(mix_id, f"98310001{i:02d}", "any")
        with ThreadPoolExecutor(max_workers=24) as pool:
            mix_results = list(pool.map(mix_booking, range(24)))
        mix_tokens = sorted(r[1].get("token") for r in mix_results)
        check("edge 24 parallel walk-in+online -> token 1-24, "
              "duplicate nahi",
              all(r[0] == 200 for r in mix_results)
              and mix_tokens == list(range(1, 25)), f"{mix_tokens}")

        # Parallel cancel ek hi booking -> 1 ok, baaki 409.
        _, cancel_booking, _ = book(par_id, "9831000011", "E1")
        with ThreadPoolExecutor(max_workers=10) as pool:
            cancel_codes = [r[0] for r in pool.map(
                lambda _: call(
                    "POST", f"/api/bookings/{cancel_booking['id']}/cancel",
                    {"phone": "9831000011"}), range(10))]
        check("edge 10 parallel cancel -> 1 ok, 9x409",
              sorted(cancel_codes) == [200] + [409] * 9,
              f"{sorted(cancel_codes)}")

        # Parallel reset ek hi recovery code -> 1 ok, baaki 401.
        _, reset_reg = edge_register("edge-par-reset", "9831000095")
        reset_id = reset_reg["salon"]["id"]
        with ThreadPoolExecutor(max_workers=10) as pool:
            reset_codes = [r[0] for r in pool.map(
                lambda _: call("POST", "/api/auth/reset-password", {
                    "salon_id": reset_id,
                    "recovery_code": reset_reg["recovery_code"],
                    "new_password": "edge-pass-2"}), range(10))]
        check("edge 10 parallel reset same code -> 1 ok, 9x401",
              sorted(reset_codes) == [200] + [401] * 9,
              f"{sorted(reset_codes)}")

        # Barber delete: uske serving/waiting customer atke nahi,
        # barber-wise next chale; bina-booking ajnabi barber 400.
        _, del_reg = edge_register("edge-del-barber", "9831000094",
                                   barbers=["D1", "D2"])
        del_id, del_token = del_reg["salon"]["id"], del_reg["token"]
        book(del_id, "9831000012", "D1")
        book(del_id, "9831000013", "D1")
        call("POST", f"/api/salons/{del_id}/next", {"barber": "D1"},
             token=del_token)
        call("PUT", f"/api/salons/{del_id}", {"barbers": ["D2"]},
             token=del_token)
        st_del1, adv1, _ = call("POST", f"/api/salons/{del_id}/next",
                                {"barber": "D1"}, token=del_token)
        st_del2, adv2, _ = call("POST", f"/api/salons/{del_id}/next",
                                {"barber": "D1"}, token=del_token)
        st_del3, _, _ = call("POST", f"/api/salons/{del_id}/next",
                             {"barber": "D1"}, token=del_token)
        st_ghost, _, _ = call("POST", f"/api/salons/{del_id}/next",
                              {"barber": "Ghost"}, token=del_token)
        check("edge deleted barber queue aage badhe, ajnabi barber 400",
              st_del1 == 200 and adv1.get("finished_token") == 1
              and adv1.get("now_serving") == 2
              and st_del2 == 200 and adv2.get("finished_token") == 2
              and (st_del3, st_ghost) == (400, 400),
              f"{(st_del1, st_del2, st_del3, st_ghost)} {adv1}")

        # Salon-wise skip: serving cancel ke baad head skip ho,
        # serving na ban jaye.
        _, skip_reg = edge_register("edge-skip", "9831000093",
                                    barbers=["S1"])
        skip_id, skip_token = skip_reg["salon"]["id"], skip_reg["token"]
        _, sk1, _ = book(skip_id, "9831000014", "S1")
        book(skip_id, "9831000015", "S1")
        book(skip_id, "9831000016", "S1")
        call("POST", f"/api/salons/{skip_id}/next", {}, token=skip_token)
        call("POST", f"/api/bookings/{sk1['id']}/cancel",
             {"phone": "9831000014"})
        st_skip, skip_adv, _ = call("POST", f"/api/salons/{skip_id}/skip",
                                    {}, token=skip_token)
        check("edge salon-wise skip: head token2 skipped, token3 serving",
              st_skip == 200 and skip_adv.get("finished_token") == 2
              and skip_adv.get("now_serving") == 3, f"{skip_adv}")

        # History privacy: dusre phone ki history/note na dikhe,
        # walk-in (bina phone) kisi ki history me na aaye.
        _, hist_reg = edge_register(
            "edge-history", "9831000092", barbers=["H1"],
            services=[{"name": "Cut", "price": 150, "minutes": 20}])
        hist_id, hist_token = hist_reg["salon"]["id"], hist_reg["token"]
        call("POST", "/api/bookings", {
            "salon_id": hist_id, "service": "Cut", "barber": "H1",
            "customer_name": "Private A", "customer_phone": "9831000017",
            "note": "secret note A"})
        book(hist_id, "9831000018", "H1", service="Cut", name="Private B")
        call("POST", f"/api/salons/{hist_id}/walk-in",
             {"customer_name": "Walk Private", "service": "Cut"},
             token=hist_token)
        _, hist_a, _ = call("GET",
                            "/api/bookings/history?phone=9831000017")
        _, hist_b, _ = call("GET",
                            "/api/bookings/history?phone=9831000018")
        check("edge history privacy: sirf apni booking, dusre ka "
              "naam/note nahi",
              len(hist_a) == 1 and hist_a[0].get("note") == "secret note A"
              and len(hist_b) == 1
              and hist_b[0].get("customer_name") == "Private B"
              and "secret" not in json.dumps(hist_b),
              f"a={len(hist_a)} b={len(hist_b)}")

        # Customer ke bheje price/status/token/proof ignore hon;
        # services=[] ke saath service string chale.
        st_cust, cust_b, _ = call("POST", "/api/bookings", {
            "salon_id": hist_id, "services": [], "service": "Cut",
            "barber": "H1", "customer_name": "Cheater",
            "customer_phone": "9831000019", "price": 1, "total_price": 1,
            "status": "done", "token_number": 999,
            "proof_code": "HACKED", "source": "walk_in"})
        check("edge customer price/status/token/proof ignore, "
              "services=[] + service chale",
              st_cust == 200 and cust_b.get("total_price") == 150
              and cust_b.get("status") == "waiting"
              and cust_b.get("proof_code") != "HACKED"
              and cust_b.get("source") == "online"
              and cust_b.get("token") != 999, f"{cust_b}")

        # Bada id (SQLite 64-bit se bada) -> 404, 500 kabhi nahi.
        huge = 99999999999999999999999
        huge_codes = [
            call("GET", f"/api/bookings/{huge}")[0],
            call("POST", f"/api/bookings/{huge}/cancel",
                 {"phone": "9831000020"})[0],
            call("POST", f"/api/salons/{edge_id}/reviews", {
                "booking_id": huge, "stars": 5,
                "phone": "9831000020"})[0],
            call("PUT", f"/api/salons/{edge_id}/reviews/{huge}/reply",
                 {"reply": "hi"}, token=edge_token)[0],
        ]
        check("edge bahut bada booking/review id -> 404, 500 nahi",
              huge_codes == [404] * 4, f"{huge_codes}")

        # Galat phone type/format + duplicate service naam.
        st_uni, _, _ = book(edge_id, "٩٨٧٦٥٤٣٢١٠", "E1")
        st_letters, _, _ = book(edge_id, "call9831000021now", "E1")
        st_dup_reg, _ = edge_register(
            "edge-dup-service", "9831000091", services=[
                {"name": "Haircut", "price": 100, "minutes": 20},
                {"name": "haircut", "price": 200, "minutes": 20}])
        st_dup_put, _, _ = call("PUT", f"/api/salons/{edge_id}", {
            "services": [{"name": "Cut", "price": 100, "minutes": 20},
                         {"name": "Cut", "price": 200, "minutes": 20}]},
            token=edge_token)
        _, edge_after_dup, _ = call("GET", f"/api/salons/{edge_id}")
        check("edge unicode/letters phone 400, duplicate service 400",
              (st_uni, st_letters, st_dup_reg, st_dup_put)
              == (400, 400, 400, 400)
              and len(edge_after_dup.get("services", [])) == 4,
              f"{(st_uni, st_letters, st_dup_reg, st_dup_put)}")

        # Float paisa saaf (10.1+20.2=30.3), control-char naam 400,
        # booking me 11 services 400.
        st_float, float_b, _ = call("POST", "/api/bookings", {
            "salon_id": edge_id, "services": ["FloatA", "FloatB"],
            "barber": "E1", "customer_name": "Float Cust",
            "customer_phone": "9831000022"})
        st_ctrl, _, _ = call("POST", "/api/bookings", {
            "salon_id": edge_id, "service": "Haircut", "barber": "E1",
            "customer_name": "A\x00B", "customer_phone": "9831000023"})
        st_many, _, _ = call("POST", "/api/bookings", {
            "salon_id": edge_id, "services": ["Haircut"] * 11,
            "barber": "E1", "customer_name": "Many",
            "customer_phone": "9831000024"})
        check("edge float total 30.3 saaf, control-char/11-service 400",
              st_float == 200 and float_b.get("total_price") == 30.3
              and (st_ctrl, st_many) == (400, 400),
              f"float={float_b.get('total_price')} "
              f"{(st_ctrl, st_many)}")

        # Chunked body: Content-Length nahi hai toh bhi bada body
        # 413; chhota chunked booking normal chale.
        def chunked_booking(payload):
            conn = http.client.HTTPConnection("127.0.0.1", PORT,
                                              timeout=15)
            conn.putrequest("POST", "/api/bookings")
            conn.putheader("Content-Type", "application/json")
            conn.putheader("Transfer-Encoding", "chunked")
            conn.endheaders()
            for i in range(0, len(payload), 65536):
                chunk = payload[i:i + 65536]
                conn.send(b"%x\r\n" % len(chunk) + chunk + b"\r\n")
            conn.send(b"0\r\n\r\n")
            resp = conn.getresponse()
            resp.read()
            conn.close()
            return resp.status
        big_chunked = chunked_booking(json.dumps({
            "salon_id": edge_id, "service": "Haircut", "barber": "E1",
            "customer_name": "Chunk Big",
            "customer_phone": "9831000025",
            "pad": "x" * 300000}).encode())
        small_chunked = chunked_booking(json.dumps({
            "salon_id": edge_id, "service": "Haircut", "barber": "E1",
            "customer_name": "Chunk Small",
            "customer_phone": "9831000026"}).encode())
        check("edge chunked bada body 413, chhota chunked booking 200",
              (big_chunked, small_chunked) == (413, 200),
              f"{(big_chunked, small_chunked)}")

        # Login brute force parallel: limit 10 sach me lage.
        edge_register("edge-brute", "9831000090")
        with ThreadPoolExecutor(max_workers=20) as pool:
            brute_codes = sorted(r[0] for r in pool.map(
                lambda _: call("POST", "/api/auth/login", {
                    "username": "edge-brute", "password": "galat-pass"}),
                range(20)))
        check("edge 20 parallel galat login -> 10x401 + 10x429",
              brute_codes == [401] * 10 + [429] * 10, f"{brute_codes}")

        # XFF ghuma kar rate limit bypass nahi (proxy trust off hai).
        edge_register("edge-xff", "9831000089")
        xff_codes = [call("POST", "/api/auth/login", {
            "username": "edge-xff", "password": "galat-pass"},
            headers={"X-Forwarded-For": f"10.9.8.{i}"})[0]
            for i in range(12)]
        check("edge X-Forwarded-For ghumane par bhi login limit lage",
              xff_codes == [401] * 10 + [429] * 2, f"{xff_codes}")

        # Change-password brute force: 10 galat current, phir 429.
        _, chg_reg = edge_register("edge-change", "9831000088")
        chg_id, chg_token = chg_reg["salon"]["id"], chg_reg["token"]
        chg_codes = [call("POST", "/api/auth/change-password", {
            "salon_id": chg_id, "current_password": "galat-pass",
            "new_password": "edge-pass-2"}, token=chg_token)[0]
            for _ in range(11)]
        check("edge change-password brute -> 10x401 + 429",
              chg_codes == [401] * 10 + [429], f"{chg_codes}")

        # Recovery code baar-baar banana bhi rate-limited.
        _, rec_reg2 = edge_register("edge-rec-limit", "9831000087")
        rec2_id = rec_reg2["salon"]["id"]
        rec_codes = [call("POST", "/api/auth/recovery-code",
                          {"salon_id": rec2_id},
                          token=rec_reg2["token"])[0]
                     for _ in range(11)]
        check("edge recovery-code banana -> 10 ok + 429",
              rec_codes == [200] * 10 + [429], f"{rec_codes}")

        # Reset ke baad purana token invalid; change-password ke baad
        # wahi session chale (website/app token nahi badalte).
        _, tok_reg = edge_register("edge-token", "9831000086")
        tok_id, old_token = tok_reg["salon"]["id"], tok_reg["token"]
        call("POST", "/api/auth/reset-password", {
            "salon_id": tok_id,
            "recovery_code": tok_reg["recovery_code"],
            "new_password": "edge-pass-2"})
        st_old_tok, _, _ = call("PUT", f"/api/salons/{tok_id}",
                                {"area": "Purana Token"},
                                token=old_token)
        _, tok_auth, _ = call("POST", "/api/auth/login", {
            "username": tok_id, "password": "edge-pass-2"})
        new_token = tok_auth.get("token")
        st_new_tok, _, _ = call("PUT", f"/api/salons/{tok_id}",
                                {"area": "Naya Token"}, token=new_token)
        call("POST", "/api/auth/change-password", {
            "salon_id": tok_id, "current_password": "edge-pass-2",
            "new_password": "edge-pass-3"}, token=new_token)
        st_after_change, _, _ = call("PUT", f"/api/salons/{tok_id}",
                                     {"area": "Change Ke Baad"},
                                     token=new_token)
        check("edge reset ke baad purana token 401, change ke baad "
              "session chale",
              (st_old_tok, st_new_tok, st_after_change) == (401, 200, 200),
              f"{(st_old_tok, st_new_tok, st_after_change)}")

        # Dusre salon ka recovery code na chale; apna code lowercase
        # bina-dash chale.
        _, rec_a = edge_register("edge-rec-a", "9831000085")
        _, rec_b = edge_register("edge-rec-b", "9831000084")
        st_other_code, _, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_b["salon"]["id"],
            "recovery_code": rec_a["recovery_code"],
            "new_password": "edge-pass-9"})
        st_own_code, _, _ = call("POST", "/api/auth/reset-password", {
            "salon_id": rec_a["salon"]["id"],
            "recovery_code": rec_a["recovery_code"].replace(
                "-", "").lower(),
            "new_password": "edge-pass-9"})
        check("edge dusre salon ka recovery code 401, apna "
              "lowercase-bina-dash 200",
              (st_other_code, st_own_code) == (401, 200),
              f"{(st_other_code, st_own_code)}")

        # Khaali lat/lng = location nahi, normal list; adhoora 400.
        st_empty_loc, empty_loc, _ = call("GET", "/api/salons?lat=&lng=")
        st_half_loc, _, _ = call("GET", "/api/salons?lat=24.75&lng=")
        check("edge khaali lat/lng par list, adhoora lat/lng 400",
              st_empty_loc == 200 and isinstance(empty_loc, list)
              and len(empty_loc) >= 6 and st_half_loc == 400,
              f"{(st_empty_loc, st_half_loc)}")

        # 29. Cycle-4: booking privacy (mask/proof), token roz reset,
        # overnight hours, salon whatsapp, review me barber naam.
        _, c4_reg = edge_register("cycle4-main", "9841000090")
        c4_id = c4_reg["salon"]["id"]
        c4_token = c4_reg["token"]
        _, c4_b1, _ = book(c4_id, "9841000001", "E1", name="Privacy Cust")
        st_mask, masked, _ = call("GET", f"/api/bookings/{c4_b1['id']}")
        st_wrong_phone, _, _ = call(
            "GET", f"/api/bookings/{c4_b1['id']}?phone=9841000999")
        st_wrong_proof, _, _ = call(
            "GET", f"/api/bookings/{c4_b1['id']}?proof_code=ZZZZZZ")
        st_by_phone, by_phone, _ = call(
            "GET", f"/api/bookings/{c4_b1['id']}?phone=%2B91%2098410%2000001")
        st_by_proof, by_proof, _ = call(
            "GET", f"/api/bookings/{c4_b1['id']}?proof_code="
                   + c4_b1["proof_code"].lower())
        check("cycle4 booking detail bina saboot masked, galat saboot "
              "403, phone/proof_code sahi toh poori detail",
              st_mask == 200 and masked.get("masked") is True
              and masked.get("customer_phone") is None
              and masked.get("phone") is None
              and masked.get("proof_code") is None
              and masked.get("customer_name") == "P***"
              and masked.get("token") == c4_b1["token"]
              and masked.get("status") == "waiting"
              and (st_wrong_phone, st_wrong_proof) == (403, 403)
              and st_by_phone == 200
              and by_phone.get("customer_name") == "Privacy Cust"
              and by_phone.get("customer_phone") == "9841000001"
              and by_phone.get("proof_code") == c4_b1["proof_code"]
              and st_by_proof == 200
              and by_proof.get("customer_phone") == "9841000001",
              f"masked={masked} codes={(st_wrong_phone, st_wrong_proof)}")
        st_hist_proof, hist_proof, _ = call(
            "GET", "/api/bookings/history?proof_code="
                   + c4_b1["proof_code"])
        st_hist_bad, _, _ = call(
            "GET", "/api/bookings/history?proof_code=ZZZZZZ")
        check("cycle4 history proof_code se sirf woh booking, "
              "galat code 404",
              st_hist_proof == 200 and len(hist_proof) == 1
              and hist_proof[0]["id"] == c4_b1["id"]
              and st_hist_bad == 404,
              f"{(st_hist_proof, st_hist_bad)}")
        _, c4_b2, _ = book(c4_id, "9841000002", "E2", name="Brute Cust")
        proof_codes = [call(
            "GET", f"/api/bookings/{c4_b2['id']}?proof_code=ZZZZZ{i}")[0]
            for i in range(11)]
        check("cycle4 galat proof brute force -> 10x403 + 429",
              proof_codes == [403] * 10 + [429], f"{proof_codes}")

        # Token roz reset: kal ki booking history bani rahe, aaj
        # pehli booking token 1, parallel me duplicate nahi.
        _, tk_reg = edge_register("cycle4-token", "9841000091")
        tk_id, tk_token = tk_reg["salon"]["id"], tk_reg["token"]
        _, tk_b1, _ = book(tk_id, "9841000011", "E1", name="Kal Cust")
        _, tk_b2, _ = book(tk_id, "9841000012", "E1", name="Kal Cust2")
        yesterday = (datetime.now(IST) - timedelta(days=1)).date().isoformat()
        conn = sqlite3.connect(tmp.name)
        conn.execute("UPDATE bookings SET created_date=? WHERE salon_id=?",
                     (yesterday, tk_id))
        conn.execute("UPDATE salons SET current_number=2, last_token=2, "
                     "token_date=? WHERE id=?", (yesterday, tk_id))
        conn.commit()
        conn.close()
        _, tk_salon, _ = call("GET", f"/api/salons/{tk_id}")
        _, tk_b3, _ = book(tk_id, "9841000011", "E1", name="Kal Cust")
        _, tk_hist, _ = call(
            "GET", "/api/bookings/history?phone=9841000011")
        with ThreadPoolExecutor(max_workers=10) as pool:
            parallel = list(pool.map(
                lambda i: book(tk_id, f"98410001{i:02d}", "E2",
                               name=f"Parallel {i}"), range(10)))
        parallel_tokens = sorted(b["token"] for _, b, _ in parallel)
        check("cycle4 token roz reset: naya din token 1, kal ki "
              "history bani rahi, parallel duplicate nahi",
              (tk_b1["token"], tk_b2["token"]) == (1, 2)
              and tk_salon.get("current_number") == 0
              and tk_salon.get("last_token") == 0
              and tk_b3["token"] == 1
              and len(tk_hist) == 2
              and sorted(b["created_date"] for b in tk_hist)
                  == sorted([yesterday, tk_b3["created_date"]])
              and all(st == 200 for st, _, _ in parallel)
              and parallel_tokens == list(range(2, 12)),
              f"salon={tk_salon.get('current_number')}/"
              f"{tk_salon.get('last_token')} b3={tk_b3.get('token')} "
              f"hist={len(tk_hist)} parallel={parallel_tokens}")
        # Naye din owner next dabaye toh kal ka phantom number aage
        # na badhe.
        conn = sqlite3.connect(tmp.name)
        conn.execute("DELETE FROM bookings WHERE salon_id=? "
                     "AND created_date=?", (tk_id, yesterday))
        conn.execute("UPDATE bookings SET created_date=? WHERE salon_id=?",
                     (yesterday, tk_id))
        conn.execute("UPDATE salons SET current_number=11, last_token=11, "
                     "token_date=? WHERE id=?", (yesterday, tk_id))
        conn.commit()
        conn.close()
        st_next, next_res, _ = call("POST", f"/api/salons/{tk_id}/next",
                                    {}, token=tk_token)
        check("cycle4 naye din next: kal ka number phantom nahi banta",
              st_next == 200 and next_res.get("previous_number") == 0
              and next_res.get("current_number") == 0
              and next_res.get("now_serving") is None,
              f"{next_res}")

        # Overnight hours: validation allow, equal reject, aur
        # open/closed hisaab fixed time par (subprocess unit check).
        overnight = {day: {"open": "18:00", "close": "02:00",
                           "closed": False}
                     for day in ("mon", "tue", "wed", "thu", "fri",
                                 "sat", "sun")}
        st_night, night_reg, _ = call("POST", "/api/salons/register", {
            "name": "Cycle4 Night", "phone": "9841000092",
            "password": "edge-pass-1", "username": "cycle4-night",
            "barbers": ["N1"], "weekly_hours": overnight,
            "services": [{"name": "Haircut", "price": 150,
                          "minutes": 20}]})
        st_equal, _, _ = call("POST", "/api/salons/register", {
            "name": "Cycle4 Equal", "phone": "9841000093",
            "password": "edge-pass-1", "username": "cycle4-equal",
            "weekly_hours": {"mon": {"open": "09:00", "close": "09:00",
                                     "closed": False}}})
        unit_code = (
            "import main\n"
            "from datetime import datetime\n"
            "W={d:{'open':'18:00','close':'02:00','closed':False} "
            "for d in main.WEEK_DAYS}\n"
            "def at(s): return datetime.fromisoformat(s).replace("
            "tzinfo=main.IST)\n"
            "cases=[\n"
            " main.effective_open(True,[],W,at('2026-12-14T19:00')),\n"
            " main.effective_open(True,[],W,at('2026-12-15T01:00')),\n"
            " main.effective_open(True,[],W,at('2026-12-15T02:00')),\n"
            " main.effective_open(True,[],W,at('2026-12-15T03:00')),\n"
            " main.effective_open(True,[],W,at('2026-12-15T12:00')),\n"
            " main.effective_open(True,['2026-12-15'],W,"
            "at('2026-12-15T01:00')),\n"
            " main.effective_open(True,['2026-12-14'],W,"
            "at('2026-12-15T01:00')),\n"
            " main.effective_open(True,[],dict(W,mon={'open':'18:00',"
            "'close':'02:00','closed':True}),at('2026-12-15T01:00')),\n"
            "]\n"
            "print(','.join(str(int(c)) for c in cases))\n")
        unit_env = dict(env, HAIRCUTTING_DB=tmp.name + ".unit")
        unit_out = subprocess.run(
            [sys.executable, "-c", unit_code],
            cwd=os.path.dirname(os.path.abspath(__file__)),
            env=unit_env, capture_output=True, text=True, timeout=30)
        for suffix in ("", "-wal", "-shm"):
            if os.path.exists(tmp.name + ".unit" + suffix):
                os.unlink(tmp.name + ".unit" + suffix)
        check("cycle4 overnight 18:00-02:00 validation + open/closed "
              "hisaab (spill, boundary, holiday, band-din)",
              st_night == 201 and st_equal == 400
              and night_reg["salon"]["weekly_hours"]["mon"]["close"]
                  == "02:00"
              and unit_out.stdout.strip() == "1,1,0,0,0,1,0,0",
              f"codes={(st_night, st_equal)} unit="
              f"{unit_out.stdout.strip()} {unit_out.stderr[-200:]}")

        # Salon whatsapp: register/PUT, validation, response me aaye.
        st_wa, wa_reg, _ = call("POST", "/api/salons/register", {
            "name": "Cycle4 WhatsApp", "phone": "9841000094",
            "password": "edge-pass-1", "username": "cycle4-whatsapp",
            "whatsapp": "+91 98410 00099", "barbers": ["W1"],
            "services": [{"name": "Haircut", "price": 150,
                          "minutes": 20}]})
        wa_id = wa_reg["salon"]["id"]
        wa_token = wa_reg["token"]
        _, wa_detail, _ = call("GET", f"/api/salons/{wa_id}")
        st_wa_bad, _, _ = call("POST", "/api/salons/register", {
            "name": "Cycle4 WhatsApp Bad", "phone": "9841000095",
            "password": "edge-pass-1", "username": "cycle4-whatsapp-bad",
            "whatsapp": "12345"})
        st_wa_put, wa_put, _ = call(
            "PUT", f"/api/salons/{wa_id}",
            {"whatsapp_number": "098410 00098"}, token=wa_token)
        st_wa_put_bad, _, _ = call(
            "PUT", f"/api/salons/{wa_id}", {"whatsapp": "abc"},
            token=wa_token)
        st_wa_clear, wa_clear, _ = call(
            "PUT", f"/api/salons/{wa_id}", {"whatsapp": ""},
            token=wa_token)
        check("cycle4 whatsapp register/PUT/detail, galat 400, "
              "khaali = hatao",
              st_wa == 201
              and wa_reg["salon"].get("whatsapp") == "9841000099"
              and wa_detail.get("whatsapp") == "9841000099"
              and st_wa_bad == 400
              and st_wa_put == 200
              and wa_put.get("whatsapp") == "9841000098"
              and st_wa_put_bad == 400
              and st_wa_clear == 200
              and wa_clear.get("whatsapp") == "",
              f"codes={(st_wa, st_wa_bad, st_wa_put, st_wa_put_bad)}")

        # Review me barber naam: booking ke barber ka naam save +
        # review list me dikhe.
        _, rv_b, _ = book(c4_id, "9841000003", "E2", name="Review Cust")
        call("POST", f"/api/salons/{c4_id}/next", {"barber": "E2"},
             token=c4_token)
        call("POST", f"/api/salons/{c4_id}/next", {"barber": "E2"},
             token=c4_token)
        # c4_b2 bhi E2 par waiting tha — woh pehle serving hua hoga;
        # rv_b done ho tabhi review chalega, isliye ek next aur.
        st_rv, rv, _ = call("POST", f"/api/salons/{c4_id}/reviews", {
            "booking_id": rv_b["id"], "stars": 5, "text": "Badhiya",
            "phone": "9841000003"})
        if st_rv == 409:
            call("POST", f"/api/salons/{c4_id}/next", {"barber": "E2"},
                 token=c4_token)
            st_rv, rv, _ = call("POST", f"/api/salons/{c4_id}/reviews", {
                "booking_id": rv_b["id"], "stars": 5, "text": "Badhiya",
                "phone": "9841000003"})
        _, rv_list, _ = call("GET", f"/api/salons/{c4_id}/reviews")
        check("cycle4 review me barber naam save + list me dikhe",
              st_rv == 200 and rv.get("barber") == "E2"
              and rv.get("barber_name") == "E2"
              and any(r.get("barber") == "E2" for r in rv_list),
              f"st={st_rv} rv={rv}")

        # Cycle-5 audit: cancel/review par galat phone guess ki limit
        # (pehle unlimited tha — booking id jaan kar phone guess karke
        # kisi ki booking cancel / nakli review ho sakta tha).
        _, c5_b, _ = book(c4_id, "9841000010", "E1", name="Cycle5 Cust")
        c5_cancel = [call("POST", f"/api/bookings/{c5_b['id']}/cancel",
                          {"phone": f"98410001{i:02d}"})[0]
                     for i in range(11)]
        c5_review = [call("POST", f"/api/salons/{c4_id}/reviews",
                          {"booking_id": c5_b["id"], "stars": 5,
                           "phone": f"98410002{i:02d}"})[0]
                     for i in range(11)]
        check("cycle5 cancel/review galat phone brute -> 10x403 + 429",
              c5_cancel == [403] * 10 + [429]
              and c5_review == [403] * 10 + [429],
              f"cancel={c5_cancel} review={c5_review}")

        # Quote wala photo/style URL reject (stored URL saaf rahe).
        st_c5_style, _, _ = call("POST", "/api/bookings", {
            "salon_id": c4_id, "service": "Haircut", "barber": "E1",
            "customer_name": "Quote Cust", "customer_phone": "9841000011",
            "style_link": 'https://example.com/a"onerror="x'})
        st_c5_photo, _, _ = call(
            "PUT", f"/api/salons/{wa_id}",
            {"photo_url": 'https://example.com/a".jpg'}, token=wa_token)
        _, wa_after, _ = call("GET", f"/api/salons/{wa_id}")
        check("cycle5 quote wala style_link/photo_url -> 400, photo bachi",
              st_c5_style == 400 and st_c5_photo == 400
              and wa_after.get("photo_url") is None,
              f"style={st_c5_style} photo={st_c5_photo}")

        # Reviews list cap: 205 review DB me daalo, list max 200 naye pehle.
        cap_conn = sqlite3.connect(tmp.name)
        cap_conn.executemany(
            "INSERT INTO reviews (salon_id, stars, text, name, created_date)"
            " VALUES (?,?,?,?,?)",
            [(c4_id, 5, f"cap {i}", "Cap Cust", "2026-01-01")
             for i in range(205)])
        cap_conn.commit()
        cap_conn.close()
        _, cap_list, _ = call("GET", f"/api/salons/{c4_id}/reviews")
        check("cycle5 reviews list max 200, sabse naya pehle",
              len(cap_list) == 200 and cap_list[0].get("text") == "cap 204",
              f"len={len(cap_list)} first={cap_list[0].get('text') if cap_list else None}")

        # Unknown username/salon par bhi PBKDF2 jitna time lage
        # (timing se enumeration na ho; pehle ~2ms vs ~45ms tha).
        def min_ms(fn, n=3):
            times = []
            for _ in range(n):
                t0 = time.perf_counter()
                fn()
                times.append((time.perf_counter() - t0) * 1000)
            return min(times)
        login_ms = min_ms(lambda: call(
            "POST", "/api/auth/login",
            {"username": "koi-salon-nahi-xyz", "password": "galat-pass"}))
        reset_ms = min_ms(lambda: call(
            "POST", "/api/auth/reset-password",
            {"salon_id": "koi-salon-nahi-xyz",
             "recovery_code": "AAAA-BBBB", "new_password": "naya-pass-1"}))
        check("cycle5 unknown login/reset timing (dummy hash, >15ms)",
              login_ms > 15 and reset_ms > 15,
              f"login_min={login_ms:.1f}ms reset_min={reset_ms:.1f}ms")

        # Rate-limit store hadd: attacker key ghuma-ghuma kar store
        # bina hadd bada nahi kar sakta (unit, alag process me).
        prune_code = (
            "import time, main\n"
            "now = time.time()\n"
            "main._login_failures.update({('ip', 'u%d' % i): "
            "[(now - 100000, i)] for i in range(20000)})\n"
            "main._auth_attempt_reserve(main._login_failures, "
            "('ip', 'naya'), 10, 600)\n"
            "main._booking_attempts.update({('phone', '98%08d' % i): "
            "[now - 10] for i in range(20000)})\n"
            "main._rate_limited(main._booking_attempts, "
            "('phone', '9800000000'), 5, 3600)\n"
            "print(len(main._login_failures), "
            "len(main._booking_attempts))\n")
        prune_env = dict(env, HAIRCUTTING_DB=tmp.name + ".unit2")
        prune_out = subprocess.run(
            [sys.executable, "-c", prune_code],
            cwd=os.path.dirname(os.path.abspath(__file__)),
            env=prune_env, capture_output=True, text=True, timeout=30)
        for suffix in ("", "-wal", "-shm"):
            if os.path.exists(tmp.name + ".unit2" + suffix):
                os.unlink(tmp.name + ".unit2" + suffix)
        prune_sizes = prune_out.stdout.split()
        check("cycle5 rate-limit store size hadd ke andar (prune)",
              len(prune_sizes) == 2
              and int(prune_sizes[0]) <= 10001
              and int(prune_sizes[1]) <= 10001,
              f"sizes={prune_out.stdout.strip()} "
              f"{prune_out.stderr[-200:]}")

        # PlugPe-style layout fields: salon card par price_from (sabse
        # sasti ACTIVE service, offer katkar) + waiting_count (kul
        # waiting), aur My Bookings history/detail me salon_name,
        # is_active, now_serving, people_ahead. Mask niyam same.
        _, reglay, _ = call("POST", "/api/salons/register", {
            "name": "Layout Salon", "area": "Layout Road",
            "city": "Aurangabad", "phone": "9842000001",
            "password": "owner-pass-lay", "barbers": ["Lay"],
            "offer": {"title": "10% off", "percent": 10},
            "services": [
                {"name": "Haircut", "price": 200, "minutes": 20},
                {"name": "Beard Trim", "price": 100, "minutes": 10,
                 "active": False}]})
        layout_id = reglay["salon"]["id"]
        check("layout price_from inactive service chhodkar offer ke saath",
              reglay["salon"].get("price_from") == 180
              and reglay["salon"].get("waiting_count") == 0,
              f"salon={reglay['salon'].get('price_from')} "
              f"waiting={reglay['salon'].get('waiting_count')}")
        _, lay1, _ = book(layout_id, "9842000011", "Lay", name="Lay One")
        _, lay2, _ = book(layout_id, "9842000012", "Lay", name="Lay Two")
        _, layout_salon, _ = call("GET", f"/api/salons/{layout_id}")
        _, lay_history, _ = call(
            "GET", "/api/bookings/history?phone=9842000012")
        lay_hist = lay_history[0] if lay_history else {}
        check("layout waiting_count + history salon/active/people_ahead",
              layout_salon.get("waiting_count") == 2
              and lay_hist.get("salon_name") == "Layout Salon"
              and lay_hist.get("salon_city") == "Aurangabad"
              and lay_hist.get("is_active") is True
              and lay_hist.get("people_ahead") == 1
              and lay_hist.get("proof_code") == lay2.get("proof_code"),
              f"waiting={layout_salon.get('waiting_count')} hist={lay_hist}")
        _, lay_masked, _ = call("GET", f"/api/bookings/{lay1['id']}")
        check("layout masked detail: salon naam hai, personal data nahi",
              lay_masked.get("masked") is True
              and lay_masked.get("salon_name") == "Layout Salon"
              and lay_masked.get("is_active") is True
              and lay_masked.get("people_ahead") == 0
              and lay_masked.get("customer_phone") is None
              and lay_masked.get("proof_code") is None,
              f"{lay_masked}")

        # Account system: mobile+password register/login/me/logout,
        # favourites, account bookings, ek account = ek salon.
        st, acc, _ = call("POST", "/api/accounts/register", {
            "name": "Account User", "phone": "+91 98430 00001",
            "password": "account-pass-1"})
        acc_token = acc.get("token")
        check("account register -> 201 token+account, phone normalized",
              st == 201 and bool(acc_token)
              and acc["account"]["phone"] == "9843000001"
              and acc["account"]["name"] == "Account User"
              and isinstance(acc["account"]["id"], int),
              f"st={st} acc={acc.get('account')}")
        st_dup, dup, _ = call("POST", "/api/accounts/register", {
            "name": "Dusra", "phone": "9843000001",
            "password": "account-pass-2"})
        st_short, _, _ = call("POST", "/api/accounts/register", {
            "name": "Chhota", "phone": "9843000002", "password": "abc"})
        st_badphone, _, _ = call("POST", "/api/accounts/register", {
            "name": "Galat", "phone": "123", "password": "account-pass-3"})
        check("account duplicate phone 409, chhota password/galat phone 400",
              st_dup == 409 and st_short == 400 and st_badphone == 400,
              f"dup={st_dup} short={st_short} phone={st_badphone}")
        st_wrong, wrong, _ = call("POST", "/api/accounts/login", {
            "phone": "9843000001", "password": "galat-pass"})
        st_unknown, unknown, _ = call("POST", "/api/accounts/login", {
            "phone": "9843000999", "password": "galat-pass"})
        check("account galat password/unknown phone ek hi 401",
              st_wrong == 401 and st_unknown == 401
              and wrong.get("detail") == unknown.get("detail"),
              f"wrong={st_wrong} unknown={st_unknown}")
        st, login_acc, _ = call("POST", "/api/accounts/login", {
            "phone": "9843000001", "password": "account-pass-1"})
        acc_token = login_acc.get("token") or acc_token
        st_me, me, _ = call("GET", "/api/accounts/me", token=acc_token)
        check("account login + me",
              st == 200 and st_me == 200
              and me["account"]["phone"] == "9843000001",
              f"login={st} me={st_me}")
        no_token_codes = [
            call("GET", "/api/accounts/me")[0],
            call("GET", "/api/accounts/me/favourites")[0],
            call("PUT", "/api/accounts/me/favourites",
                 {"salon_ids": []})[0],
            call("GET", "/api/accounts/me/bookings")[0],
            call("GET", "/api/accounts/me/salon")[0],
            call("POST", "/api/accounts/logout")[0],
            # Owner token account endpoint par nahi chalega.
            call("GET", "/api/accounts/me", token=token)[0],
        ]
        check("account bina token / owner token -> 401 sab par",
              no_token_codes == [401] * 7, f"{no_token_codes}")
        # SAVE=ACCOUNT GATE: salon list/save bina account token 401;
        # favourite save aur My Bookings upar wale codes me pehle se
        # 401 pakke hain. Guest browse/booking khula rehta hai.
        st_gate, gate, _ = call("POST", "/api/salons/register", {
            "name": "Gate Salon", "area": "X", "phone": "9843000020",
            "password": "owner-pass-gate"}, auto_account=False)
        st_browse, browse, _ = call("GET", "/api/salons")
        check("save=account gate: salon save bina token 401, browse khula",
              st_gate == 401 and bool(gate.get("detail"))
              and st_browse == 200 and len(browse) >= 6,
              f"gate={st_gate} browse={st_browse}")
        st, fav, _ = call("PUT", "/api/accounts/me/favourites",
                          {"salon_ids": ["royal-look", "style-point",
                                         "royal-look"]},
                          token=acc_token)
        st_get, fav_get, _ = call("GET", "/api/accounts/me/favourites",
                                  token=acc_token)
        check("account favourites save/lao (duplicate hata, order same)",
              st == 200 and st_get == 200
              and fav.get("salon_ids") == ["royal-look", "style-point"]
              and fav_get.get("salon_ids") == ["royal-look", "style-point"],
              f"fav={fav} get={fav_get}")
        st_nosalon, nosalon, _ = call("GET", "/api/accounts/me/salon",
                                      token=acc_token)
        check("account me/salon bina salon -> 404 detail",
              st_nosalon == 404 and bool(nosalon.get("detail")),
              f"st={st_nosalon} {nosalon}")
        # Account booking My Bookings me; guest booking bhi chale.
        st, acc_book, _ = call("POST", "/api/bookings", {
            "salon_id": layout_id, "service": "Haircut", "barber": "Lay",
            "customer_name": "Account User",
            "customer_phone": "9843000001"}, token=acc_token)
        st_my, my_bookings, _ = call("GET", "/api/accounts/me/bookings",
                                     token=acc_token)
        mine = my_bookings[0] if my_bookings else {}
        check("account booking me/bookings me (salon naam, proof, active)",
              st == 200 and st_my == 200 and len(my_bookings) == 1
              and mine.get("id") == acc_book.get("id")
              and mine.get("salon_name") == "Layout Salon"
              and mine.get("proof_code") == acc_book.get("proof_code")
              and mine.get("is_active") is True
              and mine.get("token_number") == acc_book.get("token"),
              f"st={st} mine={mine}")
        st_dup_acc, dup_acc, _ = call("POST", "/api/bookings", {
            "salon_id": layout_id, "service": "Haircut", "barber": "Lay",
            "customer_name": "Account User",
            "customer_phone": "9843000007"}, token=acc_token)
        check("account duplicate active booking (dusra phone) -> 409",
              st_dup_acc == 409 and bool(dup_acc.get("detail")),
              f"st={st_dup_acc} {dup_acc}")
        st_guest, guest_book, _ = book(layout_id, "9843000008", "Lay",
                                       name="Guest User")
        st_my2, my_bookings2, _ = call("GET", "/api/accounts/me/bookings",
                                       token=acc_token)
        check("guest booking chale, account ki list me na aaye",
              st_guest == 200 and len(my_bookings2) == 1
              and guest_book.get("account_id") is None,
              f"guest={st_guest} my={len(my_bookings2)}")
        st_bad_tok, _, _ = call("POST", "/api/bookings", {
            "salon_id": layout_id, "service": "Haircut", "barber": "Lay",
            "customer_name": "Bad Token",
            "customer_phone": "9843000009"}, token="galat.token")
        check("booking galat account token -> 401 (guest nahi banta)",
              st_bad_tok == 401, f"st={st_bad_tok}")
        # Ek account = ek salon: photo ke saath register, dusra 409.
        tiny_png = ("data:image/png;base64,"
                    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=")
        st, acc_salon, _ = call("POST", "/api/salons/register", {
            "name": "Account Salon", "area": "Acc Road",
            "city": "Aurangabad", "phone": "9843000010",
            "password": "owner-pass-acc", "barbers": ["Acc"],
            "photo_url": tiny_png,
            "services": [{"name": "Haircut", "price": 150,
                          "minutes": 20}]}, token=acc_token)
        st_mysalon, my_salon, _ = call("GET", "/api/accounts/me/salon",
                                       token=acc_token)
        check("account se salon register (photo upload) + me/salon",
              st == 201 and st_mysalon == 200
              and my_salon.get("id") == acc_salon["salon"]["id"]
              and my_salon.get("photo_url") == tiny_png
              and "account_id" not in my_salon,
              f"st={st} mysalon={st_mysalon}")
        st_second, second, _ = call("POST", "/api/salons/register", {
            "name": "Account Dusra Salon", "area": "Acc Road",
            "phone": "9843000011", "password": "owner-pass-acc2"},
            token=acc_token)
        st_badphoto, _, _ = call("POST", "/api/salons/register", {
            "name": "Bad Photo Salon", "area": "X",
            "phone": "9843000012", "password": "owner-pass-bp",
            "photo_url": "data:text/html;base64,SGVsbG8="})
        check("ek account dusra salon 409, galat photo type 400",
              st_second == 409 and st_badphoto == 400,
              f"second={st_second} photo={st_badphoto}")
        # Owner login purana wala ab bhi chale (account salon ka bhi).
        st_owner, owner_auth, _ = call("POST", "/api/auth/login", {
            "username": acc_salon["salon"]["id"],
            "password": "owner-pass-acc"})
        check("account salon ka owner login purana flow chale",
              st_owner == 200 and bool(owner_auth.get("token")),
              f"st={st_owner}")
        # Logout: purana token band, naya login chale.
        st_out, _, _ = call("POST", "/api/accounts/logout",
                            token=acc_token)
        st_after, _, _ = call("GET", "/api/accounts/me", token=acc_token)
        st_relogin, relogin, _ = call("POST", "/api/accounts/login", {
            "phone": "9843000001", "password": "account-pass-1"})
        st_me2, _, _ = call("GET", "/api/accounts/me",
                            token=relogin.get("token"))
        check("account logout purana token band, phir login chale",
              st_out == 200 and st_after == 401
              and st_relogin == 200 and st_me2 == 200,
              f"out={st_out} after={st_after} relogin={st_relogin}")
        # Account login brute limit: 10 galat -> 401, 11va -> 429
        # (taaza phone, upar ke galat attempts isme na gine jayein).
        acc_login_codes = [
            call("POST", "/api/accounts/login",
                 {"phone": "9843000777",
                  "password": "galat-pass"})[0]
            for _ in range(11)]
        check("account login rate limit 10x401 + 429",
              acc_login_codes == [401] * 10 + [429],
              f"{acc_login_codes}")

        # ETA range + ek hi queue (online+walk-in) + owner last-active.
        # Account Salon: barber Acc, Haircut 20 minute, abhi khaali.
        acc_salon_id = acc_salon["salon"]["id"]
        owner_tok = owner_auth["token"]
        _, eta_b1, _ = book(acc_salon_id, "9843000021", "Acc")
        _, eta_b2, _ = book(acc_salon_id, "9843000022", "Acc")
        _, eta_salon, _ = call("GET", f"/api/salons/{acc_salon_id}")
        _, salon_list, _ = call("GET", "/api/salons")
        check("salon submit hote hi live list me, ETA khaali-se-queue",
              any(x["id"] == acc_salon_id for x in salon_list)
              and eta_b1.get("eta_range_minutes") == [0, 0]
              and eta_b2.get("eta_range_minutes") == [20, 20]
              and eta_b2.get("people_ahead") == 1
              and eta_salon.get("waiting_count") == 2
              and eta_salon.get("eta_range_minutes") == [40, 40]
              and eta_salon.get("owner_recently_active") is True,
              f"b2eta={eta_b2.get('eta_range_minutes')} "
              f"saloneta={eta_salon.get('eta_range_minutes')}")
        call("POST", f"/api/salons/{acc_salon_id}/next",
             {"barber": "Acc"}, token=owner_tok)
        _, eta_salon2, _ = call("GET", f"/api/salons/{acc_salon_id}")
        _, eta_hist2, _ = call(
            "GET", "/api/bookings/history?phone=9843000022")
        _, eta_hist1, _ = call(
            "GET", "/api/bookings/history?phone=9843000021")
        check("ETA range serving ke baad salon+booking dono par sahi",
              eta_salon2.get("eta_range_minutes") == [20, 40]
              and eta_salon2["barber_queues"][0].get(
                  "eta_range_minutes") == [20, 40]
              # Booking2 ke aage sirf serving token1 hai: wait [0, 20].
              and eta_hist2[0].get("eta_range_minutes") == [0, 20]
              and eta_hist2[0].get("people_ahead") == 1
              and eta_hist1[0].get("eta_range_minutes") == [0, 0],
              f"salon={eta_salon2.get('eta_range_minutes')} "
              f"hist2={eta_hist2[0].get('eta_range_minutes')}")
        st_walk_dup, walk_dup, _ = call(
            "POST", f"/api/salons/{acc_salon_id}/walk-in",
            {"customer_name": "Walk Dup", "phone": "9843000022",
             "service": "Haircut", "barber": "Acc"}, token=owner_tok)
        st_walk, walk3, _ = call(
            "POST", f"/api/salons/{acc_salon_id}/walk-in",
            {"customer_name": "Walk Teen", "phone": "9843000023",
             "service": "Haircut", "barber": "Acc"}, token=owner_tok)
        _, eta_salon3, _ = call("GET", f"/api/salons/{acc_salon_id}")
        check("walk-in duplicate phone 409, naya walk-in ek hi queue",
              st_walk_dup == 409 and bool(walk_dup.get("detail"))
              and st_walk == 200 and walk3.get("token") == 3
              and walk3.get("source") == "walk_in"
              and walk3.get("eta_range_minutes") == [20, 40]
              and eta_salon3.get("waiting_count") == 2
              and eta_salon3.get("eta_range_minutes") == [40, 60],
              f"dup={st_walk_dup} walk={walk3.get('token')} "
              f"eta={eta_salon3.get('eta_range_minutes')}")
        # Stale owner: last-active 3 ghante purana kar do (DB se, jaise
        # owner subah se panel khole hi na ho) -> salon par stale dikhe;
        # owner action (panel bookings) par turant taaza ho jaye.
        stale_db = sqlite3.connect(tmp.name)
        stale_db.execute(
            "UPDATE salons SET owner_last_active_at=? WHERE id=?",
            ((datetime.now(IST) - timedelta(hours=3)).isoformat(
                timespec="seconds"), acc_salon_id))
        stale_db.commit()
        stale_db.close()
        _, stale_salon, _ = call("GET", f"/api/salons/{acc_salon_id}")
        call("GET", f"/api/salons/{acc_salon_id}/bookings",
             token=owner_tok)
        _, fresh_salon, _ = call("GET", f"/api/salons/{acc_salon_id}")
        _, closed_salon, _ = call("GET", "/api/salons/classic-cuts")
        check("owner last-active stale dikhe, owner action par refresh",
              (stale_salon.get("owner_last_active_minutes_ago") or 0) >= 170
              and stale_salon.get("owner_recently_active") is False
              and bool(stale_salon.get("owner_last_active_at"))
              and (fresh_salon.get("owner_last_active_minutes_ago")
                   if fresh_salon.get(
                       "owner_last_active_minutes_ago") is not None
                   else 99) <= 1
              and fresh_salon.get("owner_recently_active") is True
              and closed_salon.get("eta_range_minutes") is None,
              f"stale={stale_salon.get('owner_last_active_minutes_ago')} "
              f"fresh={fresh_salon.get('owner_last_active_minutes_ago')}")
        # Dusra salon 409 ke baad edit ka rasta: owner PUT, me/salon me
        # badla naam dikhe.
        st_edit, edited, _ = call(
            "PUT", f"/api/salons/{acc_salon_id}",
            {"name": "Account Salon Edited"}, token=owner_tok)
        st_my3, my_salon3, _ = call("GET", "/api/accounts/me/salon",
                                    token=relogin["token"])
        check("ek account ek salon: edit rasta owner PUT -> me/salon",
              st_edit == 200
              and edited.get("name") == "Account Salon Edited"
              and st_my3 == 200
              and my_salon3.get("name") == "Account Salon Edited",
              f"edit={st_edit} my={my_salon3.get('name')}")

        # Trusted proxy mode (HAIRCUTTING_TRUST_PROXY=1): XFF ki
        # aakhri entry asal client; usi IP par limit, dusri IP alag,
        # aage jodi hui spoof entry se bypass nahi.
        proxy_tmp = tempfile.NamedTemporaryFile(suffix=".db",
                                                delete=False)
        proxy_tmp.close()
        os.unlink(proxy_tmp.name)
        proxy_base = "http://127.0.0.1:8003"
        proxy_env = dict(env, HAIRCUTTING_DB=proxy_tmp.name,
                         HAIRCUTTING_TRUST_PROXY="1",
                         HAIRCUTTING_REGISTER_LIMIT_PER_HOUR="3")
        proxy_proc = subprocess.Popen(
            [sys.executable, "-m", "uvicorn", "main:app",
             "--port", "8003"],
            cwd=os.path.dirname(os.path.abspath(__file__)),
            env=proxy_env, stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL)
        try:
            started = wait_for_server(proxy_proc, base=proxy_base)
            proxy_codes = []
            if started:
                for _ in range(11):
                    proxy_codes.append(call(
                        "POST", "/api/auth/login",
                        {"username": "style-point",
                         "password": "galat-pass"},
                        headers={"X-Forwarded-For": "1.2.3.4"},
                        base=proxy_base)[0])
                proxy_codes.append(call(
                    "POST", "/api/auth/login",
                    {"username": "style-point", "password": "galat-pass"},
                    headers={"X-Forwarded-For": "5.6.7.8"},
                    base=proxy_base)[0])
                proxy_codes.append(call(
                    "POST", "/api/auth/login",
                    {"username": "style-point", "password": "galat-pass"},
                    headers={"X-Forwarded-For": "9.9.9.9, 1.2.3.4"},
                    base=proxy_base)[0])
            check("edge trust-proxy: XFF aakhri entry par limit, "
                  "spoof prefix bypass nahi",
                  started
                  and proxy_codes == [401] * 10 + [429, 401, 429],
                  f"started={started} codes={proxy_codes}")
            # Register spam limit: is server par limit 3/hour hai
            # (HAIRCUTTING_REGISTER_LIMIT_PER_HOUR=3) — 3 salon banein,
            # chautha 429. Asal default 30/hour hai.
            reg_codes = []
            if started:
                for i in range(4):
                    reg_codes.append(call(
                        "POST", "/api/salons/register",
                        {"name": f"Spam Salon {i}", "area": "X",
                         "phone": f"984100003{i}",
                         "password": "spam-pass-1"},
                        base=proxy_base)[0])
            check("cycle5 register spam limit (3 ok, chautha 429)",
                  reg_codes == [201, 201, 201, 429],
                  f"codes={reg_codes}")
            # Account register par bhi wahi per-IP limit (is server par
            # 3/hour; upar ke 3 salon ke auto-account se quota bhar gaya).
            st_acc_reg, _, _ = call(
                "POST", "/api/accounts/register",
                {"name": "Spam Account", "phone": "9841000099",
                 "password": "spam-account-pass"}, base=proxy_base)
            check("account register rate limit -> 429",
                  st_acc_reg == 429, f"st={st_acc_reg}")
        finally:
            proxy_proc.terminate()
            try:
                proxy_proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proxy_proc.kill()
            for suffix in ("", "-wal", "-shm"):
                if os.path.exists(proxy_tmp.name + suffix):
                    os.unlink(proxy_tmp.name + suffix)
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
