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
> bookings and one shared live queue across all phones. One catch: on
> first start the backend seeds the same 6 sample salons into its
> database, so they must be removed/closed before a real launch —
> otherwise customers can book fake salons (see
> `deploy/RELEASE-MORNING-Hindi.md`).
> Details in [Current status](#current-status--known-limits).

## How it works

### For customers

1. Open the [live website](https://haircutting-ss.github.io/Haircutting/)
   (or the app) and browse nearby salons: distance, rating, phone,
   Open/Closed badge, opening/closing times, the number being served now,
   and how many people are waiting.
2. Search by salon, city, area or service — typing a city/place name
   also brings place suggestions, and picking one sorts salons by
   distance from there. Filter: **Open only**, **Rating 4+**,
   **Free right now**, **Favourites**, or sort by price (low→high /
   high→low), rating, or nearest first. A **map view** shows every
   salon as a pin (green = open, grey = closed) with a Book/Directions
   card. **Near me** sorts by real GPS distance — your location is
   never stored on our server (map tiles / road route / place search
   coordinates go to OpenStreetMap/OSRM/Nominatim to draw the map).
3. Open a salon to see services and prices, barbers, timings, the salon
   photo (or a premium gradient cover when there is no photo), written
   reviews, and the **Direction view**. Closed salons cannot be booked.
4. Book with name, 10-digit mobile, one or more services and a barber —
   token only, no confusing time slot. Add a note for the barber or a
   style-photo link if you like. Pick **"Any barber (whoever is free)"**
   and the system auto-assigns the freest barber. The token carries a
   short **proof code** to tell at the chair, so nobody else takes your
   number. Your booking is saved on the device, so it survives closing
   and reopening. Favourite salons and past bookings (with one-tap
   rebook) are remembered on the device too.
5. Watch the live queue from home (auto-refresh every 5 seconds): your
   number, now serving, people ahead, estimated wait and a progress bar.
   When your turn is 2 numbers away you get a browser/local notification,
   with an optional beep.
6. Share your token and live-queue link on WhatsApp, or cancel with a
   reason — cancelling removes you from the server queue too. A salon
   with wrong info can be reported from its page.
7. Pay at the salon by default. If the salon set a UPI ID, you may
   optionally send a ₹20 token advance by UPI link and show it at the
   salon; the salon confirms it (there is no payment gateway).
8. After your turn is marked done, leave a star rating with a written
   review and a separate barber rating — one review per booking, and
   the owner can reply under it.

### For salon owners

1. **Add your salon**: self-register on the website with name, city,
   area, phone, WhatsApp number, services and prices, barbers, timings,
   optional UPI ID, and — only while standing at the salon — a
   consent-based "use my current location" capture so customers can
   navigate to you (that location becomes public). The app's register
   form is shorter (name/city/area/phone/username/password/UPI/
   location); services, barbers, timings and WhatsApp are then filled
   from the panel, otherwise defaults (Haircut ₹150, 9 AM–9 PM, no
   barbers) apply. Registration shows a one-time **recovery code** —
   save it; it is the only forgot-password route.
2. Log in to the Salon Panel (username = your salon id; each owner sees
   only their own salon).
3. Run the queue per barber with **Next / Skip / No-show**, pause new
   tokens for a while without closing, and add **walk-in** customers at
   the shop into the same queue — every waiting customer's screen
   updates within seconds.
4. Edit barbers, services (price, duration, on/off), weekly hours and
   holidays, an offer, gallery photos, amenities/languages, city/area,
   open/closed, UPI ID, location, and salon photo — **upload from the
   phone gallery on the website** (resized/compressed on-device; server
   accepts jpeg/png/webp up to 200 KB); in the app you paste a photo
   URL instead (gallery picking is not in the app yet). Reply to
   customer reviews from the
   panel, and change your password or make a fresh **recovery code**
   (shown once) for forgot-password resets.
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
- Search + filters: Open only, Rating 4+, Free right now, Favourites,
  price sort low→high / high→low, rating sort, nearest-first sort,
  clear-filters; **city/place search** with suggestions and a **map
  view** (salon pins, searched-place and GPS dots, Book/Directions card)
- Multi-service booking with total price (offer applied) and estimated
  time, barber note, style-photo link, token **proof code**, booking
  history with one-tap rebook, cancel-with-reason, report-this-salon
- Salon page extras: gallery photos, amenities/languages chips, weekly
  hours, holidays, running offer, verified badge (only when the
  backend marks the salon verified)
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
- Star rating + written review + separate barber rating after the
  visit is marked done; owner reply shows under the review

### Salon owner

- Self-registration with consent-based public salon location capture
- Owner login; each owner manages only their own salon (another salon's
  token gets 403)
- Per-barber queue control: Next / Skip / No-show, **queue pause**,
  and **walk-in** tokens for customers standing at the shop
- Edit barbers, services (price/duration/on-off), weekly hours,
  holidays, offer, gallery, amenities/languages, city/area,
  open/closed, UPI ID, location, and salon photo (**gallery upload on
  the website**, resized/compressed on-device, jpeg/png/webp up to
  200 KB; **photo URL paste in the app**)
- Review replies, password change, and one-time **recovery code**
  for forgot-password reset
- Today's report + **WhatsApp report share**; repeat-customer reminders
  (25+ days) and waiting-customer WhatsApp deep-links
- Printable A4 **salon poster** with QR code (`deploy/salon-poster.html`)

### Shared / platform

- Pay at the salon by default; optional ₹20 UPI advance link, confirmed
  manually by the salon — no payment gateway
- Offline demo mode with sample data when no backend is configured;
  with the backend, salons/bookings/queue/reviews/owner logins are
  server-side and shared across phones
- Customer location is never stored on our server and is redacted
  from server logs; coordinates go to OpenStreetMap/OSRM/Nominatim
  only to draw maps, road routes and place suggestions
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

Backend smoke test: **all checks pass** (`server/smoke_test.py` — exact
count is printed by the run and grows as checks are added;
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
| Mobile app (`app/`) | Flutter (Dart), Android, version 1.1.0+2 | Same flow as the website, incl. map view, Direction view (`flutter_map`/OpenStreetMap) and local notifications |
| Backend (`server/`) | FastAPI (Python) + SQLite | Only `fastapi` + `uvicorn`; IST-aware "today"; PBKDF2 password hashes, HMAC owner tokens; WAL + transactions so parallel bookings never duplicate a token |
| Deploy (`deploy/`) | Oracle one-command script, Hindi guides, A4 poster | `oracle-deploy.sh`, `README-Hindi.md`, `OWNER-GUIDE-Hindi.md`, `CUSTOMER-GUIDE-Hindi.md`, `salon-poster.html`, `RELEASE-v1.0.md`, `RELEASE-MORNING-Hindi.md` (release-day checklist) |
| Tests | `server/smoke_test.py` (full backend smoke suite) | Run before deploying |

## Project structure

```text
Haircutting/
├── website/    # Live website + PWA: index.html, styles.css, app.js,
│               # config.js (API URL), manifest.json, sw.js, icons/
├── app/        # Flutter app (Android): lib/ (main, screens, data,
│               # api_client, directions, map_view, notifications,
│               # store, models)
├── server/     # FastAPI + SQLite backend: main.py, README.md,
│               # requirements.txt, render.yaml, Procfile, smoke_test.py
├── deploy/     # Oracle deploy script + Hindi guides + salon poster
├── .github/    # Workflows: GitHub Pages (website/) + APK build (app/)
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
  at the live API, the queue is not shared across phones and a salon
  registered in demo mode exists only on that one device. On first
  start the backend also seeds the 6 sample salons — remove/close them
  before onboarding real customers, or fake salons stay bookable.
- **Flutter app**: version **1.1.0+2** in source. The v1.0 APK was
  built by GitHub Actions and is attached to the GitHub Release v1.0;
  a v1.1 APK still needs a fresh Actions build, and `flutter analyze`
  / widget tests still need a machine with Flutter + Android SDK
  (not available in the development environment). The app runs in
  offline demo mode with sample salons until it is built with
  `--dart-define API_BASE_URL=...` pointing at the live backend. The
  current GitHub Actions APK workflow does **not** pass that define,
  so its APK is demo-only until the workflow is updated. Also,
  `app/pubspec.lock` does not yet contain `flutter_map`/`latlong2`;
  CI's `flutter pub get` resolves them fresh within the pubspec
  constraints, and its `flutter analyze` step is report-only
  (continue-on-error), so check that step's output by eye.
- **No automatic WhatsApp or push notifications** — WhatsApp is a
  deep-link with a ready message (you press send), and turn alerts are
  browser/local notifications. Automatic messaging needs a paid provider.
- **No payment gateway** — pay at the salon, or the optional ₹20 UPI
  advance link that the salon confirms manually.
- **Owner password reset** works with the one-time recovery code
  shown at registration (or a fresh one made from the panel); there
  is no email/SMS reset, so keep that code safe.
- Direction-view road routing uses the public OSRM demo server (not a
  production guarantee); straight-line fallback is shown if it is down.

## Roadmap

- Run the Oracle deploy kit, point `website/config.js` at the live API —
  real salons, shared live queue
- Onboard 5–10 real salons with real photos, services, prices, timings;
  put the QR poster on their walls
- `flutter analyze` + tests, then a v1.1 APK build via GitHub Actions
- Automatic WhatsApp/push notifications (paid provider) and an online
  payment gateway — only if salons actually want them

## Team

Haircutting is built together by:

- Satyam Patel ([@satyampatelz](https://github.com/satyampatelz))
- Shivam Kumar ([@shivamkumarwoob7250-bit](https://github.com/shivamkumarwoob7250-bit))


