# Haircutting

See nearby salons, book your number, and watch the live queue from home.

People open the app, see nearby salons with rating, phone number and
Open/Closed status, book a service, and get a token number. The live queue
screen shows your number, the number being served now, how many people are
ahead of you, and the estimated wait. When the salon owner taps **Next** in
the salon panel, every customer's number updates. After the haircut, the
customer can give a star rating.

## What is in this repo

- `app/` — Flutter app (Android). This is the main product.
- `website/` — static website with the same features (`index.html`,
  `styles.css`, `app.js`). Open `website/index.html` in a browser, or serve
  the folder with any static host.
- `server/` — FastAPI + SQLite backend (`main.py`). Start it with
  `uvicorn main:app --reload --port 8000` from `server/` (see
  `server/README.md`). It stores salons, bookings, the live queue, reviews
  and owner logins. Without it, the app and website still work in offline
  demo mode with sample data.

## Features

- Nearby salon list with distance, rating, phone number, Open/Closed badge,
  opening/closing times, current number being served, and how many people
  are waiting.
- Search by salon, area or service, plus an "Open only" filter.
- Salon page with services and prices, barbers, opening times, a photo
  (or an initial badge when there is no photo), written reviews, and a
  Directions link. Closed salons cannot be booked.
- Booking asks for your name and phone, a time slot and a barber, and gives
  a token number. Your booking is saved on the device, so it survives
  closing and reopening the app. The live queue screen shows your number,
  the number being served, people ahead of you, and estimated wait. When
  your turn is 2 numbers away, the app shows a local notification.
- Owner login (username = salon id, demo password `demo1234`): each salon
  owner sees only their own salon panel, with today's booking list and
  **Next / Skip / No-show** buttons.
- Star rating with a written review after your turn is done.
- Payment is at the salon. No advance payment, no payment gateway. If a
  salon sets a UPI ID, it is shown at booking time.
- Real GPS distance in the app when location permission is granted;
  sample distances otherwise.

## Connecting the app / website to the backend

Start the server first (see `server/README.md`), then run the app with
the server address:

```bash
cd app
flutter run --dart-define API_BASE_URL=http://localhost:8000
```

For the website, set `API_BASE_URL` at the top of `website/app.js`.
With no backend configured, both fall back to the local demo store.

## Honest status

This version has a real backend, but it is still a first version: the
salon data is sample data (no real salons yet), distances in the sample
data are approximate, and the queue is only shared across phones when
everyone points at the same running server. There is no push
notification service yet (only a local notification on the device), and
no Android APK could be built in this environment because no Android
SDK is installed here — the app is verified by `flutter analyze` and
`flutter test` only. Run `flutter build apk --debug` on a machine with
the Android SDK to make the APK.

## Next steps

1. Real salon onboarding: real names, photos, services, prices, timings.
2. Run the backend on a server so all phones share one live queue.
3. Push notifications when your turn is near (needs a notification
   service account).
4. Payment: only if a salon wants advance payment — needs a merchant
   account with a payment gateway.
