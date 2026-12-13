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
4. Book with your name and phone, a time slot and a barber, and get a token number. Your booking is saved on the device, so it survives closing and reopening the app.
5. Watch the live queue from home: your number, the number being served, people ahead of you, and the estimated wait. When your turn is 2 numbers away, the app shows a local notification.
6. Pay at the salon — no advance payment, no payment gateway. If a salon sets a UPI ID, it is shown at booking time.
7. After your turn is done, leave a star rating with a written review.

### For salon owners

1. Log in with the owner login (username = salon id; demo credentials are in the local server setup). Each owner sees only their own salon panel.
2. See today's booking list for your salon.
3. Tap **Next / Skip / No-show** as customers are served — every waiting customer's queue updates.

## Features

### Customer

- Nearby salon list with distance, rating, phone number, Open/Closed badge, opening/closing times, current number being served, and how many people are waiting
- Search by salon, area or service, plus an "Open only" filter
- Salon page with services and prices, barbers, opening times, photo or initial badge, written reviews, and a Directions link; closed salons cannot be booked
- Booking with name, phone, time slot and barber, with a token number saved on the device
- Live queue screen with your number, the number being served, people ahead, and estimated wait
- Local notification when your turn is 2 numbers away
- Star rating with a written review after your turn is done
- Real GPS distance in the app when location permission is granted; sample distances otherwise

### Salon owner

- Owner login where each salon owner sees only their own salon panel
- Today's booking list
- **Next / Skip / No-show** controls that move the live queue for everyone

### Shared

- Payment is at the salon — no advance payment and no payment gateway; a salon's UPI ID is shown at booking time if it sets one
- The app and website work in offline demo mode with sample data when no backend is configured
- With the backend running, salons, bookings, the live queue, reviews and owner logins are stored server-side

## Tech stack

| Part | Technology | Notes |
| --- | --- | --- |
| Mobile app (`app/`) | Flutter (Dart), Android | The main product |
| Website (`website/`) | Static HTML, CSS and JavaScript | `index.html`, `styles.css`, `app.js` — same features as the app |
| Backend (`server/`) | FastAPI (Python) + SQLite | `main.py`; stores salons, bookings, the live queue, reviews and owner logins |
| Tests | API tests in `server/tests/test_api.py`; app verified with `flutter analyze` and `flutter test` | See Current status for APK note |

## Project structure

```text
Haircutting/
├── app/        # Flutter app (Android) — the main product
├── website/    # Static website: index.html, styles.css, app.js
├── server/     # FastAPI + SQLite backend: main.py, README.md,
│               # requirements.txt, render.yaml, tests/test_api.py
└── README.md
```

## Run locally

### Website

Open `website/index.html` in a browser, or serve the `website/` folder with any static host. To connect it to the backend, set `API_BASE_URL` at the top of `website/app.js`.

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

- The salon data is sample data — no real salons yet, and distances in the sample data are approximate
- The backend is not hosted yet, so the queue is only shared across phones when everyone points at the same running server
- There is no push notification service yet — only a local notification on the device
- No Android APK release yet: no APK could be built in the development environment because no Android SDK is installed there; the app is verified by `flutter analyze` and `flutter test` only. Run `flutter build apk --debug` on a machine with the Android SDK to make the APK
- Payment is at the salon — no advance payment and no payment gateway

## Roadmap

- Real salon onboarding: real names, photos, services, prices and timings
- Run the backend on a server so all phones share one live queue
- Push notifications when your turn is near (needs a notification service account)
- Android APK release
- Online payment, only if a salon wants advance payment — needs a merchant account with a payment gateway
