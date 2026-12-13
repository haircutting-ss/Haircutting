# Haircutting v1.0 — Pehla Release

**Live website: https://haircutting-ss.github.io/Haircutting/**

Haircutting ka pehla release. Salon jaakar line me khade hone ke bajaye,
customer ghar baithe paas ke salon dekhta hai, apna token number book
karta hai, aur live queue dekh kar sahi samay par salon pahunchta hai.
Salon malik ek tap (Next) se queue aage badhata hai aur har waiting
customer ka number kuch second me update ho jata hai.

## Kya hai is release me

### Customer ke liye
- Paas ke salon ki list — doori, rating, phone, Open/Closed, timing,
  abhi chal raha number aur waiting count; premium charcoal/gold/cream
  design
- Search + filter: Open only, Rating 4+, "Free right now", daam ke
  hisaab se sort (kam→zyada / zyada→kam), sabse paas pehle; "Near me"
  se asli GPS doori (location browser me hi rehti hai, server par save
  nahi hoti)
- Token booking — naam, mobile, service, barber; **"koi bhi barber jo
  khaali ho"** chunne par sabse khaali barber auto-assign ho jata hai
- Live queue screen — apna number, aage kitne log, andazan wait,
  progress bar; har 5 second me auto-refresh; baari 2 number paas aane
  par notification (+ optional beep)
- **Direction view** — OpenStreetMap par salon pin, tumhara live blue
  dot, live doori, sadak wala route line, paidal/gaadi ka time,
  step-by-step raasta, bada map, aur Google Maps me raasta kholne ka button
- Booking cancel, WhatsApp par apna token + live queue link share,
  salon ko WhatsApp, optional ₹20 UPI token advance (salon confirm karta hai)
- Kaam done hone par star rating + likha hua review
- **Hindi/English toggle**, **dark mode**, aur **PWA install** — website
  phone ki home screen par app ki tarah lag jati hai

### Salon malik ke liye
- **Apna salon khud register karo** — naam, area, phone, services/daam,
  barber, timing, UPI ID, aur salon par khade hokar consent se public
  location capture
- Owner login wala Salon Panel — har malik sirf apna salon dekhta hai
- Har barber ki alag queue: **Next / Skip / No-show**
- Services, daam, timing, khula/band, UPI ID, location aur **salon ki
  photo phone se upload** (photo phone par hi chhoti ho jati hai)
- Aaj ki report — kul booking, done, no-show, cancel, andazan kamai,
  sabse vyast ghanta, repeat customer — **WhatsApp par report share**
  ke saath
- 25+ din se na aaye purane customer ki repeat-reminder list, WhatsApp
  taiyaar message ke saath (bhejna malik dabata hai, auto kuch nahi jata)
- Deewar par lagane ke liye QR wala **A4 salon poster**
  (`deploy/salon-poster.html`)

### Technical
- Website: static HTML/CSS/JS + PWA (manifest + service worker),
  GitHub Pages par live
- App: Flutter (Android) — website wala hi flow, Direction view aur
  local notification ke saath
- Backend: FastAPI + SQLite, IST-aware; password hash + signed owner
  token; parallel booking me token duplicate na ho, iske liye
  transaction-safe queue
- **Oracle deploy kit**: ek command me backend HTTPS par live
  (auto-restart service, roz ka DB backup 14 din tak, secrets server par
  hi bante hain — repo me koi secret nahi). Render blueprint bhi hai
- Hindi guides: salon malik ke liye `deploy/OWNER-GUIDE-Hindi.md`,
  customer ke liye `deploy/CUSTOMER-GUIDE-Hindi.md`, backend live karne
  ke liye `deploy/README-Hindi.md`

## Test numbers (local)

- **200 booking ek saath:** 200/200 safal, **0 duplicate token**,
  ~163 booking/second
- 50 parallel salon-list request: sab safal
- Owner "Next" (queue aage badhana): **~4.8 ms average**
- Backend smoke test: **94/94 checks pass** (`server/smoke_test.py`)

## Known limits (imaandari se)

- **Backend abhi deploy nahi hua hai** — isliye live website abhi
  **sample salon data** dikhati hai. Oracle one-command kit taiyaar hai;
  wo chalte hi aur `website/config.js` me live API ka pata padte hi
  website asli salon/booking par aa jayegi aur queue sab phone par
  shared hogi. Tab tak naya salon register nahi hoga.
- **Abhi koi asli salon juda nahi hai** — sample data hai, sample
  location andazan hai.
- **Flutter app ka APK abhi nahi bana** — `flutter analyze`/test/APK
  build laptop par (Flutter + Android SDK ke saath) pending hai.
  Tab tak website/PWA hi istemal karo.
- **Automatic WhatsApp/push nahi hai** — WhatsApp taiyaar message wala
  deep-link hai (bhejna khud dabana padta hai), baari ka alert
  browser/local notification hai. Automatic message ke liye paid
  provider lagega.
- **Payment gateway nahi hai** — paisa salon par do, ya salon ne UPI ID
  di ho toh optional ₹20 advance link hai jo salon khud confirm karta hai.
- **Owner password reset ka flow abhi nahi hai** — password surakshit rakho.
- Direction view ka sadak-route public OSRM demo server se aata hai
  (production guarantee nahi); wo band ho toh seedhi-line doori saaf
  note ke saath dikhti hai.

## Aage kya

1. Oracle kit se backend live + website ko asli data par lana
2. 5–10 asli salon jodna, unki deewar par QR poster lagana
3. Laptop par flutter analyze + APK build, Android release
4. Zaroorat pade toh automatic WhatsApp/push (paid provider) aur
   payment gateway
