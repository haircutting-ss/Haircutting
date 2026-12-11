# Haircutting Backend

Python **FastAPI + SQLite** backend for the Haircutting salon-booking app.
Only stdlib + `fastapi` + `uvicorn` — no other dependencies.

## Start (one command)

From this `server/` folder:

```bash
uvicorn main:app --reload --port 8000
```

API docs (auto-generated): http://127.0.0.1:8000/docs

> Python setup: this machine's system Python has user site-packages disabled,
> so the packages live in a virtualenv at `~/.venvs/haircutting-server`.
> Use that Python to run it:
> `~/.venvs/haircutting-server/bin/uvicorn main:app --reload --port 8000`
> (or `~/.venvs/haircutting-server/bin/python -m pip install -r requirements.txt`
> on a fresh machine, then the plain command above works).

## Database

SQLite file `haircutting.db` in this folder, created on first run.
It is in `.gitignore` — **never commit the .db file**.
Override the path with `HAIRCUTTING_DB=/path/to/file.db`.

On first run the DB is seeded with the **same 6 sample salons as the Flutter
app** (`app/lib/data.dart`): Royal Look, Style Point, New Fashion Hair Dresser,
Classic Cuts, Smart Look, Golden Scissors — with their real areas, prices,
services, ratings, queue numbers and open/closed status. Sample data is
clearly marked in `main.py` (`SAMPLE_SALONS`). Each salon also gets 2–3
sample barbers, opening 9:00 AM / closing 9:00 PM, `photo_url` and `upi_id`
empty (`null` — the frontend shows coloured initials instead).

## Environment variables

| Variable | Default | Notes |
|---|---|---|
| `JWT_SECRET` | `dev-only-change-me` | Signs owner tokens. **Dev default only — set a long random secret in production. Never commit a real secret.** |
| `HAIRCUTTING_DB` | `server/haircutting.db` | SQLite file path. |

## Demo owner logins (demo only!)

Every salon has one owner account. **Username = salon id, password = `demo1234`**
for all of them, e.g.:

| Username | Salon |
|---|---|
| `royal-look` | Royal Look Salon |
| `style-point` | Style Point |
| `new-fashion` | New Fashion Hair Dresser |
| `classic-cuts` | Classic Cuts |
| `smart-look` | Smart Look Salon |
| `golden-scissors` | Golden Scissors |

Passwords are stored as PBKDF2 hashes (stdlib `hashlib`, no extra dep).
Tokens are HMAC-signed (stdlib `hashlib`/`hmac`) and last 24 hours.
Send the token as `Authorization: Bearer <token>`.
**Change these demo passwords before any real use.**

## API endpoints (all under `/api`)

| Method | Endpoint | Auth | What it does |
|---|---|---|---|
| GET | `/api/health` | — | `{"status": "ok"}` |
| GET | `/api/salons` | — | All salons, nearest first |
| GET | `/api/salons/{id}` | — | One salon with services + barbers |
| POST | `/api/bookings` | — | Book a token. Body: `salon_id, service_name, barber, customer_name, customer_phone, time_slot` (e.g. `"10:00 AM"`). Returns the booking with its token number. **400 if the salon is closed.** |
| GET | `/api/bookings/{id}` | — | One booking |
| GET | `/api/salons/{id}/bookings` | Owner | Today's bookings for that salon |
| POST | `/api/salons/{id}/next` | Owner | Serve current token, advance queue by 1 |
| POST | `/api/salons/{id}/skip` | Owner | Skip current token, advance queue by 1 |
| POST | `/api/salons/{id}/no-show` | Owner | Mark current booking no-show, advance queue by 1 |
| GET | `/api/salons/{id}/reviews` | — | Reviews for a salon |
| POST | `/api/salons/{id}/reviews` | — | Add a review. Body: `stars` (1–5), `text`, `name` |
| POST | `/api/auth/login` | — | Body: `username, password`. Returns `{token, salon_id}` |
| PUT | `/api/salons/{id}` | Owner | Edit services, prices, opening/closing times, `is_open`, `upi_id`, `photo_url` |

An owner can only manage **their own** salon — another salon's token gets 403.

## Smoke test

```bash
python smoke_test.py
```

Starts the server on a **fresh temp database** (the real DB is untouched),
checks health, salon list, booking, closed-salon rejection, owner login,
queue advance, today's bookings, review post + list, and unauthenticated
rejection — then prints PASS/FAIL per check.
