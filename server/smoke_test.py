"""Smoke test for the Haircutting backend.

Starts the server on a FRESH temp database, then checks:
health, list salons, book a token, advance the queue, post a review,
owner login. Prints PASS/FAIL for each step and a final verdict.

Run from the server/ folder:  python smoke_test.py
"""
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

PORT = 8001
BASE = f"http://127.0.0.1:{PORT}"

results = []


def check(name, ok, detail=""):
    results.append((name, ok))
    print(("PASS" if ok else "FAIL"), "-", name, ("| " + str(detail) if detail else ""))


def call(method, path, body=None, token=None):
    req = urllib.request.Request(BASE + path, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    data = json.dumps(body).encode() if body is not None else None
    try:
        with urllib.request.urlopen(req, data=data, timeout=10) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read() or b"{}")
        except Exception:
            return e.code, {}


def wait_for_server(proc, timeout=20):
    for _ in range(timeout * 2):
        if proc.poll() is not None:
            return False
        try:
            status, _ = call("GET", "/api/health")
            if status == 200:
                return True
        except Exception:
            pass
        time.sleep(0.5)
    return False


def main():
    # Fresh temp DB — the real haircutting.db is never touched.
    tmp = tempfile.NamedTemporaryFile(suffix=".db", delete=False)
    tmp.close()
    os.unlink(tmp.name)
    env = dict(os.environ, HAIRCUTTING_DB=tmp.name)
    proc = subprocess.Popen(
        [sys.executable, "-m", "uvicorn", "main:app", "--port", str(PORT)],
        cwd=os.path.dirname(os.path.abspath(__file__)), env=env,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    try:
        if not wait_for_server(proc):
            print("FAIL - server did not start")
            return 1
        check("health check", True)

        # 1. List salons — expect the 6 sample salons.
        status, salons = call("GET", "/api/salons")
        check("list salons (6 sample salons)", status == 200 and len(salons) == 6,
              f"got {len(salons) if isinstance(salons, list) else salons}")
        royal = next((s for s in salons if s["id"] == "royal-look"), None)
        check("salon detail has services + barbers",
              royal is not None and len(royal["services"]) == 4 and len(royal["barbers"]) == 3)

        # 2. Book a token — royal-look last_token is 11, so new token is 12.
        status, booking = call("POST", "/api/bookings", {
            "salon_id": "royal-look", "service_name": "Haircut",
            "barber": "Ramesh Kumar", "customer_name": "Test Kumar",
            "customer_phone": "+91 90000 00000", "time_slot": "10:00 AM",
        })
        check("book a token (token 12)", status == 200 and booking.get("token_number") == 12,
              f"status={status} booking={booking}")

        # 3. Booking a closed salon must fail with 400.
        status, _ = call("POST", "/api/bookings", {
            "salon_id": "classic-cuts", "service_name": "Haircut",
            "customer_name": "Test Kumar", "customer_phone": "+91 90000 00000",
            "time_slot": "10:00 AM",
        })
        check("closed salon booking rejected (400)", status == 400, f"status={status}")

        # 4. Owner login, then advance the queue with /next.
        status, auth = call("POST", "/api/auth/login",
                            {"username": "royal-look", "password": "demo1234"})
        token = auth.get("token") if status == 200 else None
        check("owner login (demo1234)", status == 200 and token is not None,
              f"status={status}")
        status, nxt = call("POST", "/api/salons/royal-look/next", {}, token=token)
        check("advance queue with /next (7 -> 8)",
              status == 200 and nxt.get("current_number") == 8, f"{nxt}")

        # 5. Today's bookings list (owner only) shows the new booking.
        status, today = call("GET", "/api/salons/royal-look/bookings", token=token)
        check("owner sees today's bookings",
              status == 200 and any(b.get("token_number") == 12 for b in today),
              f"count={len(today) if isinstance(today, list) else today}")

        # 6. Post a review, then read it back.
        status, review = call("POST", "/api/salons/royal-look/reviews",
                              {"stars": 5, "text": "Great haircut!", "name": "Tester"})
        check("post a review", status == 200 and review.get("stars") == 5,
              f"status={status}")
        status, reviews = call("GET", "/api/salons/royal-look/reviews")
        check("list reviews shows new review",
              status == 200 and any(r.get("text") == "Great haircut!" for r in reviews))

        # 7. Booking without a token must fail (owner-only endpoint).
        status, _ = call("POST", "/api/salons/royal-look/next", {})
        check("owner endpoint without login rejected (401)", status == 401,
              f"status={status}")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
        if os.path.exists(tmp.name):
            os.unlink(tmp.name)

    failed = [n for n, ok in results if not ok]
    print()
    print(f"{len(results) - len(failed)}/{len(results)} checks passed")
    print("SMOKE TEST: " + ("ALL PASS" if not failed else "FAILED: " + ", ".join(failed)))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
