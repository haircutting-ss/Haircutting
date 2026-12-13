# Haircutting Backend

Python **FastAPI + SQLite** backend for the Haircutting salon-booking app.
Only stdlib + `fastapi` + `uvicorn` — no other dependencies.
"Today" and booking hours use IST (UTC+5:30), whatever timezone the
server machine runs in.

## Run locally

From this `server/` folder:

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn main:app --reload --port 8000
```

API docs (auto-generated): http://127.0.0.1:8000/docs
Health check: http://127.0.0.1:8000/api/health

## Database

SQLite file `haircutting.db` in this folder, created on first run.
It is in `.gitignore` — **never commit the .db file**.
Override the path with `HAIRCUTTING_DB=/path/to/file.db`.

On first run (empty DB) it is seeded with the **same 6 sample salons as
the Flutter app** (`app/lib/data.dart`) — including the same approximate
Aurangabad, Bihar sample `latitude`/`longitude` values, so app, website
and backend all show the salons in one place — marked as sample data in
`main.py` (`SAMPLE_SALONS`). Real salons join through
`POST /api/salons/register`. An old DB is migrated in place on startup
(missing columns, e.g. `latitude`/`longitude`, are added with
`ALTER TABLE`, no data is lost; sample salons seeded before those
columns existed get their sample coordinates backfilled).

## Environment variables

| Variable | Default | Notes |
|---|---|---|
| `HAIRCUTTING_JWT_SECRET` | dev default + startup warning | Signs owner tokens. **Set a long random secret in production. Never commit a real secret.** The old name `JWT_SECRET` is also accepted. |
| `HAIRCUTTING_OWNER_PASSWORD` | demo seed (local try-out only) | Password given to the seeded sample-salon owners on first run. Set it before the first production start; changing it later does not update an existing DB. |
| `HAIRCUTTING_DB` | `server/haircutting.db` | SQLite file path. |
| `HAIRCUTTING_THREADPOOL` | `8` | Sync-endpoint worker threads. SQLite has one writer, so on a small VM fewer threads beat the FastAPI default of 40 (load test: 200 parallel bookings + 50 parallel salon-list both faster at 8). Raise it on a bigger machine. |

## Owner accounts

Every salon has one owner account: **username = salon id**. Sample
salons get the password from `HAIRCUTTING_OWNER_PASSWORD` (see above);
a salon that registers through the API chooses its own password there.
Passwords are stored as PBKDF2 hashes, tokens are HMAC-signed and last
24 hours. Send the token as `Authorization: Bearer <token>`.
An owner can only manage **their own** salon — another salon's token
gets 403. Login is rate-limited: 10 failed attempts per IP+username in
10 minutes → 429.

## API endpoints (all under `/api`)

Salon objects carry the usual fields (`id, name, area, distance_km,
rating, review_count, phone, is_open, current_number, last_token,
opening_time, closing_time, services, barbers, photo_url, upi_id,
latitude, longitude`) plus
`barber_queues`: `[{barber, now_serving, waiting, next_token}]` —
barber-wise queue for today (tokens stay salon-wise).
`latitude`/`longitude` are the salon's own location (`null` if the owner
has not set one): the owner gives them voluntarily in the register/edit
form, knowing they are public — that consent is what makes a salon's
location public.

**Nearby / privacy:** `GET /api/salons?lat=<lat>&lng=<lng>` takes the
customer's current location, computes each salon's real `distance_km`
(haversine, rounded to 2 decimals), returns salons nearest-first
(salons without coordinates come last, with their stored `distance_km`),
and then forgets it. The customer's location is **never stored** in the
database and is redacted from the server access log
(`lat=REDACTED&lng=REDACTED`). Without `lat`/`lng`, the list keeps the
old behaviour (stored `distance_km` order). `lat` must be -90..90 and
`lng` -180..180, given together — anything else is a 400.

Booking statuses: `waiting → serving → done`, or `skipped` / `no_show`
/ `cancelled`.

**Barber auto-assign:** `POST /api/bookings` me `barber` empty, missing
ya `"any"` (case-insensitive) ho toh backend aaj ke active
(waiting+serving) bookings gin ke sabse khaali barber khud chunta hai
(tie par `barbers` order me pehla) aur response booking me assigned
`barber` ke saath `"auto_assigned": true` aata hai. Explicit barber
bheja toh wahi lagta hai aur `auto_assigned: false`. Salon ke paas
barber hi na hon toh booking bina barber banti hai (`auto_assigned:
false`).

**Salon photo upload:** `PUT /api/salons/{id}` ka `photo_url` normal
http(s) URL ke alawa image data URI bhi leta hai —
`data:image/jpeg;base64,...` / `image/png` / `image/webp`, decoded
photo **max 200 KB** (website/app photo ko pehle resize/compress karke
bhejein). Galat type, galat base64 ya 200 KB se badi photo → 400.
`photo_url: ""` (ya `null`) bhejne se photo hat jati hai. Photo
`salons.photo_url` column me hi save hoti hai aur GET salon me wapas
aati hai.

| Method | Endpoint | Auth | What it does |
|---|---|---|---|
| GET | `/api/health` | — | `{"status": "ok"}` |
| GET | `/api/salons` | — | All salons (stored `distance_km` order). With `?lat=&lng=`: real haversine `distance_km`, nearest first, no-coordinate salons last; galat/adhoora lat/lng → 400. Customer location is used only for the calculation — not stored, redacted from logs (see Privacy above) |
| GET | `/api/salons/{id}` | — | One salon with services, barbers, `barber_queues` |
| POST | `/api/salons/register` | — | New salon + owner. Body: `name, area, phone, password, opening_time?, closing_time?, services?:[{name,price,minutes}], barbers?:[names], upi_id?, latitude?, longitude?` (`lat`/`lng` also accepted; latitude -90..90, longitude -180..180, dono saath bhejo, number hi bhejo — string/null/galat value → 400). The owner sets the salon's public location here, by consent. Returns 201 `{salon, token}`; salon id is a unique slug of the name (same naam phir se → `slug-2`, `slug-3`...). Optional `username` bhejo toh wahi salon id/owner login banta hai; pehle se liya hua username → 409. Same phone se dusra salon register ho sakta hai (ek owner, do salon) |
| PUT | `/api/salons/{id}` | Owner | Edit any of `name, area, phone, barbers, services, opening_time, closing_time, upi_id, photo_url, is_open, latitude, longitude` (same coordinate validation — bheja hai toh sahi number hona chahiye, `null`/string → 400) — only fields sent are updated. `photo_url` http(s) URL ya image data URI (jpeg/png/webp, decoded max 200 KB; `""`/`null` = photo hatao) — see Photo upload above |
| POST | `/api/bookings` | — | Book a token. Body: `salon_id, customer_name, customer_phone, service, barber, time_slot?` (`service_name` also accepted). `barber` empty/missing/`"any"` → sabse khaali barber auto-assign, response me `auto_assigned: true/false` (see above). Phone must be a valid 10-digit Indian number (+91 optional, stored normalized). One active booking per phone+salon (duplicate → 409), max 5 attempts/hour per phone (→ 429), closed salon → 400 |
| GET | `/api/bookings/{id}` | — | One booking |
| POST | `/api/bookings/{id}/cancel` | — | Body: `phone`. Cancels only if the phone matches (wrong phone → 403, already done → 409) |
| GET | `/api/salons/{id}/bookings` | Owner | Today's bookings for that salon |
| POST | `/api/salons/{id}/next` | Owner | Body optional `{barber}`. With barber: that barber's serving customer → `done`, next waiting → `serving`. Without: old salon-wise advance |
| POST | `/api/salons/{id}/skip` | Owner | Same, but current customer → `skipped` |
| POST | `/api/salons/{id}/no-show` | Owner | Same, but current customer → `no_show` |
| GET | `/api/salons/{id}/report` | Owner | `{today:{total,done,no_show,cancelled,estimated_earnings,busiest_hour,repeat_customers}, repeat_reminders:[{name,phone,last_visit,days_ago}]}` — earnings = today's done bookings' service prices; reminders = last done visit 25+ days ago (max 20) |
| GET | `/api/salons/{id}/reviews` | — | Reviews for a salon |
| POST | `/api/salons/{id}/reviews` | — | Body: `booking_id, phone, stars, text?`. Only a `done` booking can review, phone must match, one review per booking (duplicate → 409) |
| POST | `/api/auth/login` | — | Body: `username, password`. Returns `{token, salon_id}` |

CORS is open (`allow_origins=["*"]`) for now so the website/app can call
the API from any origin.

Input limits: request body max 256 KB (→ 413; sirf salon PUT ko photo
data URI ke liye 2 MB tak ki chhoot hai, photo khud decoded 200 KB max);
naam/area/phone/service
par length limits aur type checks hain — galat/badi input par hamesha
4xx, 500 nahi. Parallel booking/register/next SQLite transaction
(`BEGIN IMMEDIATE` + WAL + busy_timeout) se safe hain: token duplicate
nahi hota. Report ki kamai booking-time service price se banti hai
(owner baad me price badle toh purani kamai nahi badalti).

## Smoke test

```bash
python smoke_test.py
```

Starts the server on a **fresh temp database** (the real DB is
untouched) and checks registration, login, booking rules, cancel,
barber-wise next/skip/no-show, reviews, report numbers, rate limits,
CORS, latitude/longitude (sample coordinates, register/PUT validation,
nearby haversine sort, customer location absent from the access log),
old-DB migration (a DB without the lat/lng columns is started and
its data verified intact), parallel booking/register/next, cancel ke
baad next, barber-wise alag queue, report exact numbers, duplicate
phone/username, badi/galat input par 4xx, barber auto-assign
(any/empty/missing, parallel balance) aur photo upload (data URI,
200 KB limit, galat type/base64) — then prints PASS/FAIL
per check (94 checks).

## Deploy on Render (free)

`render.yaml` + `Procfile` in this folder are ready.

1. Push the repo to GitHub.
2. Render dashboard → **New → Blueprint** → select the repo. If Render
   does not find the blueprint (it lives in `server/`), either set the
   service **Root Directory** to `server`, or create a **Web Service**
   manually with Root Directory `server`, build command
   `pip install -r requirements.txt`, start command
   `uvicorn main:app --host 0.0.0.0 --port $PORT`.
3. Set env vars: `HAIRCUTTING_JWT_SECRET` (long random string; the
   blueprint auto-generates it), `HAIRCUTTING_OWNER_PASSWORD` (your
   choice), `HAIRCUTTING_DB=/tmp/haircutting.db`.
4. Deploy, then open `https://<your-service>.onrender.com/api/health`.

Free-plan notes: the service sleeps when idle (first request is slow)
and the disk is **ephemeral** — the SQLite file is wiped on every
deploy/restart and sample salons are re-seeded. Fine for a demo; real
salon data needs a persistent disk or a hosted database.

## Deploy on an Oracle Cloud VM (short version)

```bash
# on the VM (Ubuntu), with the repo cloned:
cd Haircutting/server
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
HAIRCUTTING_JWT_SECRET="<long-random-secret>" \
HAIRCUTTING_OWNER_PASSWORD="<your-password>" \
HAIRCUTTING_DB="$HOME/haircutting.db" \
.venv/bin/uvicorn main:app --host 127.0.0.1 --port 8000
```

For always-on: run that command from a `systemd` service
(`Restart=always`, env vars in an `EnvironmentFile` outside the repo),
and put Caddy or nginx in front for HTTPS (reverse-proxy to
`127.0.0.1:8000`). Open only ports 80/443 in the Oracle security list.
The DB file on the VM disk survives restarts — back it up regularly.
