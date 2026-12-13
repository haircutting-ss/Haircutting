# Haircutting

**Nearby salons, token booking and a live queue you can watch from home.**

![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B) ![FastAPI](https://img.shields.io/badge/FastAPI-Python-009688) ![SQLite](https://img.shields.io/badge/SQLite-Database-003B57) ![Website](https://img.shields.io/badge/Website-HTML%20%2F%20CSS%20%2F%20JS-F7DF1E)

Nobody likes reaching a salon only to sit and wait in line with no idea when their turn will come. Haircutting fixes that: see nearby salons from home, book your token number, and watch the live queue move — so you leave home when your turn is actually near.

People open the app, see nearby salons with rating, phone number and Open/Closed status, book a service, and get a token number. The live queue screen shows your number, the number being served now, how many people are ahead of you, and the estimated wait. When the salon owner taps **Next** in the salon panel, every customer's number updates. After the haircut, the customer can give a star rating.

## How it works

### For customers

1. Open the app or website and browse nearby salons with distance, rating, phone number, Open/Closed badge, opening/closing times, the current number being served, and how many people are waiting.
2. Search by salon, area or service, or use the "Open only" filter.
3. Open a salon page to see services and prices, barbers, opening times, a photo (or an initial badge when there is no photo), written reviews, and a Directions link. Closed salons cannot be booked.
4. Book with your name, phone, service and barber — token only, no confusing time slot — and get your token number. Your booking is saved on the device, so it survives closing and reopening the app.
5. Watch the live queue from home: your number, the number being served, people ahead of you, and the estimated wait. When your turn is 2 numbers away, the app shows a local notification.
6. Pay at the salon by default. If a salon sets a UPI ID, you may optionally send a small ₹20 token advance by UPI link and show it at the salon — the salon confirms it; there is no payment gateway.
7. After your turn is done, leave a star rating with a written review.

### For salon owners

1. Log in with the owner login (username = salon id; demo credentials are in the local server setup). Each owner sees only their own salon panel.
2. See today's booking list for your salon.
3. Tap **Next / Skip / No-show** (per barber) as customers are served — every waiting customer's queue updates within seconds.
4. See today's report: bookings, done, no-shows, cancelled, estimated earnings, busiest hour and repeat customers, plus WhatsApp links for customers whose turn is near and for regulars who have not visited in 25+ days.

## Features

### Customer

- Nearby salon list with distance, rating, phone number, Open/Closed badge, opening/closing times, current number being served, and how many people are waiting
- Search by salon, area or service, plus an "Open only" filter
- Salon page with services and prices, barbers, opening times, photo or initial badge, written reviews, and a Directions link; closed salons cannot be booked
- Token booking with name, phone, service and barber, saved on the device; cancel removes you from the server queue too
- Barber-wise live queue: now serving, waiting and estimated wait for the barber you chose
- Hindi / English toggle on the website and in the app
- Live queue screen with your number, the number being served, people ahead, and estimated wait
- Notification when your turn is 2 numbers away (browser notification on the website, local notification in the app); the queue auto-refreshes every few seconds
- Star rating with a written review — only after your booking is marked done, one review per booking
- Real GPS distance in the app and website when location permission is granted; sample distances otherwise. Your live location stays on your device and is never stored on our server
- **Direction view** (website + app): OpenStreetMap map with the salon pin, your live blue dot, live "X away · updates as you move" distance, a road route line with distance, time to reach and step-by-step directions, a big-map view, and a Get Directions button that opens Google Maps. Road routing uses the public OSRM demo server, which is not guaranteed for production — if it is unavailable, a straight line with a clear note is shown instead
- Premium motion: animated hero glow, staggered cards, count-up queue numbers, queue progress bars and a token celebration, all respecting reduced-motion settings
- **Installable PWA**: add the website to your phone home screen like an app; the app shell works offline, but booking and queue data always come fresh from the network — a cached queue number is never shown

### Salon owner

- **Add your salon** self-registration (name, area, phone, services, barbers, timings, optional UPI ID), including a consent-based "use my current location" capture so customers can navigate to the salon — only tap it while standing at the salon, because that location becomes public
- Owner login where each salon owner sees only their own salon panel
- Today's booking list with **Next / Skip / No-show** per barber
- Edit services, prices, timings, open/closed and UPI ID from the panel
- Today's report: total, done, no-show, cancelled, estimated earnings, busiest hour, repeat customers
- WhatsApp deep-links with a ready message for waiting customers and 25+ day repeat reminders (you press send — nothing is sent automatically)

### Shared

- Payment is at the salon by default; an optional ₹20 UPI token-advance link appears if the salon sets a UPI ID (no payment gateway, salon confirms)
- One active booking per phone per salon, phone validation and rate limits against fake bookings and fake reviews
- The app and website work in offline demo mode with sample data when no backend is configured
- With the backend running, salons, bookings, the live queue, reviews and owner logins are stored server-side

## Tech stack

| Part | Technology | Notes |
| --- | --- | --- |
| Mobile app (`app/`) | Flutter (Dart), Android | The main product |
| Website (`website/`) | Static HTML, CSS and JavaScript | `index.html`, `styles.css`, `app.js`, `config.js` (API URL) — same features as the app, GitHub Pages workflow included |
| Backend (`server/`) | FastAPI (Python) + SQLite | `main.py`; stores salons, bookings, the live queue, reviews and owner logins |
| Tests | `server/smoke_test.py` — 78 API checks (register, booking, cancel, barber queue, reviews, report, rate limits, salon location, nearby sort, DB migration, 20 parallel bookings with unique tokens, input validation) | Run it before deploying |

## Project structure

```text
Haircutting/
├── app/        # Flutter app (Android) — the main product
├── website/    # Static website: index.html, styles.css, app.js, config.js
├── server/     # FastAPI + SQLite backend: main.py, README.md,
│               # requirements.txt, render.yaml, Procfile, smoke_test.py
├── .github/    # GitHub Pages deploy workflow for website/
└── README.md
```

## Run locally

### Website

Open `website/index.html` in a browser, or serve the `website/` folder with any static host. To connect it to the backend, set the API URL in `website/config.js` (one line). Pushing to `main` deploys `website/` to GitHub Pages via `.github/workflows/pages.yml` (enable Pages → GitHub Actions in repo settings once).

### Backend

Start the server from the `server/` folder (see `server/README.md`):

```bash
cd server
uvicorn main:app --reload --port 8000
```

### Flutter app

Start the server first, then run the app with the server address:

```bash
cd app
flutter run --dart-define API_BASE_URL=http://localhost:8000
```

> With no backend configured, both the app and the website fall back to the local demo store with sample data, so you can explore the full flow offline.

## Current status

This version has a real backend, but it is still a first version:

- The salon data is sample data — no real salons yet, and distances in the sample data are approximate. Real salons can now register themselves, but none have yet
- The backend is deploy-ready (Render `render.yaml` / Oracle steps in `server/README.md`) but not hosted yet, so the queue is only shared across phones once it is deployed and `website/config.js` points at it
- WhatsApp is a deep-link with a ready message — automatic WhatsApp API messages need a paid provider
- There is no push notification service yet — browser/local notification only
- No Android APK release yet: no APK could be built in the development environment because no Android SDK is installed there, so `flutter analyze`/`flutter test` still need to run on a laptop with Flutter before release. Run `flutter build apk --debug` there to make the APK
- No payment gateway — pay at the salon, or the optional ₹20 UPI advance link the salon confirms manually

## Roadmap

- Deploy the backend (Render/Oracle) and point `website/config.js` at it so all phones share one live queue
- Onboard 5–10 real salons with real photos, services, prices and timings
- Automatic WhatsApp/push notifications (needs a paid provider / notification service account)
- Android APK release
- Online payment gateway, only if salons want confirmed advance payment
