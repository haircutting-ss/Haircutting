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

## Features

- Nearby salon list with distance, rating, phone number, Open/Closed badge,
  current number being served, and how many people are waiting.
- Search by salon, area or service, plus an "Open only" filter.
- Salon page with services and prices. Closed salons cannot be booked.
- Booking gives a token number. Live queue screen shows your number, the
  number being served, people ahead of you, and estimated wait.
- Salon panel with one big **Next** button and an Open/Closed switch.
- Star rating after your turn is done.
- Payment is at the salon. No advance payment.

## Run the app

```bash
cd app
flutter pub get
flutter run
```

## Honest status

This first version uses **local sample salon data** on the device. There is
no backend yet, so the queue is live only within the same device, distances
are sample values (no real GPS yet), and there are no notifications yet.

## Next steps

1. Backend so salons, bookings and the live queue are shared across phones
   in real time.
2. Real location (GPS) for true nearby salons and distances.
3. Notifications when your turn is near (for example, 2 numbers left).
4. Salon owner login, so each salon manages only its own queue.
5. Real salon onboarding: name, photo, services, prices, timings.
