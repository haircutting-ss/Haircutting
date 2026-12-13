# Haircutting

## ▶ Live website: https://haircutting-ss.github.io/Haircutting/

**Nearby salons, token booking and a live queue you can watch from home.**
पास के सैलून देखो, घर से नंबर बुक करो, लाइव कतार देखो।

![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B) ![FastAPI](https://img.shields.io/badge/FastAPI-Python-009688) ![SQLite](https://img.shields.io/badge/SQLite-Database-003B57) ![PWA](https://img.shields.io/badge/PWA-Installable-5A0FC8) ![Website](https://img.shields.io/badge/Website-HTML%20%2F%20CSS%20%2F%20JS-F7DF1E)

Nobody likes reaching a salon only to sit and wait with no idea when their
turn will come. Haircutting fixes that: see nearby salons from home, book
your token number, and watch the live queue move — leave home only when
your turn is actually near. The salon owner taps **Next** as each customer
is served, and every waiting customer's number updates within seconds.

> **Honest status up front:** the website above is live, but it currently
> runs on **sample salon data** because the backend is not deployed yet.
> The one-command Oracle deploy kit is ready (`deploy/`), and once it runs
> and `website/config.js` points at it, the same website switches to real
> salons, real bookings and one shared live queue across all phones.
> Details in [Current status](#current-status--known-limits).

## How it works

### For customers

1. Open the [live website](https://haircutting-ss.github.io/Haircutting/)
   (or the app) and browse nearby salons: distance, rating, phone,
   Open/Closed badge, opening/closing times, the number being served now,
   and how many people are waiting.
2. Search by salon, area or service, and filter: **Open only**,
   **Rating 4+**, **Free right now**, or sort by price (low→high /
   high→low) or nearest first. **Near me** sorts by real GPS distance —
   your location stays in your browser and is never stored on the server.
3. Open a salon to see services and prices, barbers, timings, the salon
   photo (or a premium gradient cover when there is no photo), written
   reviews, and the **Direction view**. Closed salons cannot be booked.
4. Book with name, 10-digit mobile, service and barber — token only, no
   confusing time slot. Pick **"Any barber (whoever is free)"** and the
   system auto-assigns the freest barber. Your booking is saved on the
   device, so it survives closing and reopening.
5. Watch the live queue from home (auto-refresh every 5 seconds): your
   number, now serving, people ahead, estimated wait and a progress bar.
   When your turn is 2 numbers away you get a browser/local notification,
   with an optional beep.
6. Share your token and live-queue link on WhatsApp, or cancel — cancelling
   removes you from the server queue too.
7. Pay at the salon by default. If the salon set a UPI ID, you may
   optionally send a ₹20 token advance by UPI link and show it at the
   salon; the salon confirms it (there is no payment gateway).
8. After your turn is marked done, leave a star rating with a written
   review — one review per booking.

### For salon owners

1. **Add your salon**: self-register with name, area, phone, services and
   prices, barbers, timings, optional UPI ID, and — only while standing at
   the salon — a consent-based "use my current location" capture so
   customers can navigate to you (that location becomes public).
2. Log in to the Salon Panel (username = your salon id; each owner sees
   only their own salon).
3. Run the queue per barber with **Next / Skip / No-show** — every waiting
   customer's screen updates within seconds.
4. Edit services, prices, timings, open/closed, UPI ID, salon photo
   (upload from phone; it is shrunk on the phone before saving) and salon
   location from the panel.
5. See today's report — total, done, no-shows, cancelled, estimated
   earnings, busiest hour, repeat customers — and send it on WhatsApp.
   WhatsApp deep-links with ready messages also cover waiting customers
   whose turn is near and repeat-customer reminders (25+ days since last
   visit). You press send; nothing is sent automatically.
6. Print the A4 salon poster (`deploy/salon-poster.html`) with the QR code
   and put it on the wall — customers scan and book.

Step-by-step guides in simple Hindi/Hinglish:
[Salon owner guide](deploy/OWNER-GUIDE-Hindi.md) ·
[Customer guide](deploy/CUSTOMER-GUIDE-Hindi.md)

## Features

### Customer

- Nearby salon list with distance, rating, phone, Open/Closed badge,
  timings, now-serving number and waiting count; premium charcoal/gold/
  cream design with animated hero, staggered cards and count-up numbers
  (all respecting reduced-motion settings)
- Search + filters: Open only, Rating 4+, Free right now, price sort
  low→high / high→low, nearest-first sort, clear-filters
- **Hindi / English toggle** and **dark mode**, both remembered on the device
- **Installable PWA**: "Install app" adds the website to the home screen
  like an app; the app shell works offline, but booking/queue data always
  comes fresh from the network — a cached queue number is never shown
- Token booking with **barber auto-assign** ("any barber" → freest barber),
  saved on device; one active booking per phone per salon, phone
  validation and rate limits against fake bookings/reviews
- Barber-wise live queue, 5-second auto-refresh, notification + optional
  beep when your turn is 2 numbers away
- **Direction view** (website + app): OpenStreetMap map with the salon
  pin, your live blue dot, live "X away · updates as you move" distance,
  road route line with distance, time to reach and step-by-step
  directions (walking/driving), big-map view, and a Get Directions button
  that opens Google Maps. Routing uses the public OSRM demo server, which
  is not guaranteed for production — if it is unavailable, a straight line
  with a clear note is shown instead
- WhatsApp queue share (token, barber, estimated wait, live link),
  WhatsApp the salon, optional ₹20 UPI token-advance link
- Star rating + written review after the visit is marked done

### Salon owner

- Self-registration with consent-based public salon location capture
- Owner login; each owner manages only their own salon (another salon's
  token gets 403)
- Per-barber queue control: Next / Skip / No-show
- Edit services, prices, timings, open/closed, UPI ID, location, and
  **salon photo upload** from the phone (resized/compressed on-device;
  server accepts jpeg/png/webp up to 200 KB, or a photo URL)
- Today's report + **WhatsApp report share**; repeat-customer reminders
  (25+ days) and waiting-customer WhatsApp deep-links
- Printable A4 **salon poster** with QR code (`deploy/salon-poster.html`)

### Shared / platform

- Pay at the salon by default; optional ₹20 UPI advance link, confirmed
  manually by the salon — no payment gateway
- Offline demo mode with sample data when no backend is configured;
  with the backend, salons/bookings/queue/reviews/owner logins are
  server-side and shared across phones
- Customer location is used only to compute distance — never stored,
  and redacted from server logs
- **Oracle deploy kit**: one command on an Oracle Cloud Ubuntu VM brings
  the backend live over HTTPS (systemd service with auto-restart, Caddy
  HTTPS, daily DB backup kept 14 days, secrets generated on the server —
  none in this repo). See [deploy/README-Hindi.md](deploy/README-Hindi.md).
  A Render blueprint (`server/render.yaml`) is also included

## Tested numbers

Local load test against the backend (not the live website):

| Test | Result |
| --- | --- |
| 200 bookings fired at the same time | **200/200 succeeded, 0 duplicate tokens**, ~163 bookings/second |
| 50 parallel salon-list requests | all succeeded |
| Owner "Next" (queue advance) | **~4.8 ms average** |

Backend smoke test: **94/94 checks pass** (`server/smoke_test.py` —
registration, login, booking rules, cancel, barber-wise next/skip/no-show,
barber auto-assign, photo upload limits, reviews, report numbers, rate
limits, nearby sort, location privacy, DB migration, parallel
booking/register/next, input validation). It runs on a fresh temp
database, so the real DB is untouched:

```bash
cd server && python smoke_test.py
```

## Tech stack

| Part | Technology | Notes |
| --- | --- | --- |
| Website (`website/`) | Static HTML, CSS, JavaScript + PWA (manifest + service worker) | `index.html`, `styles.css`, `app.js`, `config.js` (API URL — one line); deployed to GitHub Pages by `.github/workflows/pages.yml` |
| Mobile app (`app/`) | Flutter (Dart), Android | Same flow as the website, incl. Direction view (`flutter_map`/OpenStreetMap) and local notifications |
| Backend (`server/`) | FastAPI (Python) + SQLite | Only `fastapi` + `uvicorn`; IST-aware "today"; PBKDF2 password hashes, HMAC owner tokens; WAL + transactions so parallel bookings never duplicate a token |
| Deploy (`deploy/`) | Oracle one-command script, Hindi guides, A4 poster | `oracle-deploy.sh`, `README-Hindi.md`, `OWNER-GUIDE-Hindi.md`, `CUSTOMER-GUIDE-Hindi.md`, `salon-poster.html`, `RELEASE-v1.0.md` |
| Tests | `server/smoke_test.py` (94 checks) | Run before deploying |

## Project structure

```text
Haircutting/
├── website/    # Live website + PWA: index.html, styles.css, app.js,
│               # config.js (API URL), manifest.json, sw.js, icons/
├── app/        # Flutter app (Android): lib/ (main, screens, data,
│               # api_client, directions, notifications, store, models)
├── server/     # FastAPI + SQLite backend: main.py, README.md,
│               # requirements.txt, render.yaml, Procfile, smoke_test.py
├── deploy/     # Oracle deploy script + Hindi guides + salon poster
├── .github/    # GitHub Pages deploy workflow for website/
└── README.md
```

## Run locally

### Website

Open `website/index.html` in a browser, or serve the `website/` folder
with any static host. To connect it to the backend, set the API URL in
`website/config.js` (one line). Pushing to `main` deploys `website/` to
GitHub Pages via `.github/workflows/pages.yml`.

### Backend

```bash
cd server
python -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn main:app --reload --port 8000
```

API docs: http://127.0.0.1:8000/docs · Health: http://127.0.0.1:8000/api/health
Full API and environment-variable reference: [server/README.md](server/README.md).

### Flutter app

Start the server first, then:

```bash
cd app
flutter run --dart-define API_BASE_URL=http://localhost:8000
```

> With no backend configured, both the app and the website fall back to
> the local demo store with sample data, so you can explore the full
> flow offline.

## Current status & known limits

Honest list — what is real today and what is not:

- **Website is live** at https://haircutting-ss.github.io/Haircutting/ ,
  but on **sample salon data** (6 sample salons, approximate locations).
  No real salons have registered yet.
- **Backend deploy is pending.** The code is deploy-ready and the Oracle
  one-command kit is prepared (`deploy/oracle-deploy.sh` +
  `deploy/README-Hindi.md`); until it runs and `website/config.js` points
  at the live API, the queue is not shared across phones and salon
  registration cannot complete.
- **Flutter app**: source is complete, but `flutter analyze` / tests /
  APK build still need to run on a laptop with Flutter + Android SDK
  (not available in the development environment). No APK release yet.
- **No automatic WhatsApp or push notifications** — WhatsApp is a
  deep-link with a ready message (you press send), and turn alerts are
  browser/local notifications. Automatic messaging needs a paid provider.
- **No payment gateway** — pay at the salon, or the optional ₹20 UPI
  advance link that the salon confirms manually.
- **No password-reset flow** for owners yet — keep the owner password safe.
- Direction-view road routing uses the public OSRM demo server (not a
  production guarantee); straight-line fallback is shown if it is down.

## Roadmap

- Run the Oracle deploy kit, point `website/config.js` at the live API —
  real salons, shared live queue
- Onboard 5–10 real salons with real photos, services, prices, timings;
  put the QR poster on their walls
- `flutter analyze` + APK build on a laptop, then an Android release
- Automatic WhatsApp/push notifications (paid provider) and an online
  payment gateway — only if salons actually want them
