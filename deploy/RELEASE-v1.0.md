# Haircutting v1.1 — Release Notes

**Live website: https://haircutting-ss.github.io/Haircutting/**
**App version: 1.1.0+2** (source me; v1.1 APK ka fresh GitHub Actions
build abhi banna hai — v1.0 APK GitHub Release v1.0 par attached hai)

Salon jaakar line me khade hone ke bajaye, customer ghar baithe paas ke
salon dekhta hai, apna token number book karta hai, aur live queue dekh
kar sahi samay par salon pahunchta hai. Salon malik ek tap (Next) se
queue aage badhata hai aur har waiting customer ka number kuch second
me update ho jata hai.

v1.1 me cycle-1 ke naye function, cycle-2 ka premium design, aur app
ka gehra audit-fix round hai.

## v1.1 me naya kya hai

### Customer ke liye
- **City/place search** — sheher ya jagah ka naam likhne par sujhaav
  aate hain; jagah chunne par salon wahan se doori ke hisaab se lagte
  hain. **Map view** me har salon pin ke saath dikhta hai (hara =
  khula, slate = band), pin dabane par Book/Directions card khulta hai
- Search + filter: Open only, Rating 4+, "Free right now",
  **Favourites**, daam/rating/doori sort; "Near me" se asli GPS doori
  (location device me hi rehti hai, server par save nahi hoti)
- **Multi-service booking** — ek se zyada service ek saath, kul daam
  (offer katkar) aur andazan samay pehle dikhta hai; barber ke liye
  note aur style-photo link bhi de sakte ho
- Token par **proof code** — kursi par ye code batana hai, taaki
  number koi aur na le le
- **Booking history** phone number se, ek tap me **rebook**; cancel
  wajah ke saath; galat salon ki **report** bhi bhej sakte ho
- Salon page par gallery photo, suvidha/bhasha chips, hafte ka samay,
  chhutti ki tareekh, chal raha offer, aur verified badge (sirf jab
  backend salon ko verified mark kare)
- Live queue screen — apna number, aage kitne log, andazan wait,
  progress bar; har 5 second me auto-refresh; baari 2 number paas aane
  par notification
- **Direction view** — OpenStreetMap par salon pin, tumhara live blue
  dot, live doori, sadak wala route line, paidal/bike ka time,
  step-by-step raasta, bada map, aur Google Maps me raasta kholne ka
  button
- Kaam done hone par star rating, likha review aur barber ki alag
  rating; malik ka jawab review ke neeche dikhta hai
- WhatsApp par token share, salon ko WhatsApp, optional ₹20 UPI token
  advance (salon confirm karta hai)
- **Hindi/English toggle**, **dark mode**, aur **PWA install**

### Salon malik ke liye
- **Apna salon khud register karo** — website ke form me naam, sheher,
  area, phone, WhatsApp number, services/daam, barber, timing, UPI ID,
  aur salon par khade hokar consent se public location capture. App ka
  register form chhota hai (naam/sheher/area/phone/username/password/
  UPI/location) — services, barber, timing aur WhatsApp phir panel se
  bharna padta hai, warna default (Haircut ₹150, subah 9–raat 9, koi
  barber nahi) chalta hai. Register par ek **recovery code** sirf ek
  baar dikhta hai — password bhoolne par usi se naya password banta hai
- Owner login wala Salon Panel — har malik sirf apna salon dekhta hai
- Har barber ki alag queue: **Next / Skip / No-show**, **queue pause**
  (salon khula, naye number band), aur dukaan par aaye customer ke
  liye **walk-in token** usi queue me
- Barber jodo/hatao/naam badlo; services ka daam, samay (duration)
  aur on/off; hafte ka samay aur chhutti; offer; gallery photo;
  suvidha/bhasha; sheher/area; khula/band; UPI ID; location; aur salon
  ki photo — **website se phone gallery upload** (photo phone par hi
  chhoti ho jati hai), **app me photo ka link paste** (gallery se
  chunna app me abhi nahi hai)
- Review ke jawab panel se; password badlo ya naya recovery code banao
- Aaj ki report — kul booking, done, no-show, cancel, andazan kamai,
  sabse vyast ghanta, repeat customer — **WhatsApp par report share**
  ke saath; 25+ din se na aaye customer ki repeat-reminder list bhi
- Deewar par lagane ke liye QR wala **A4 salon poster**
  (`deploy/salon-poster.html`)

### Design (cycle 2)
- Premium charcoal/gold/cream design dono mode me (light + dark),
  animated hero, staggered cards, count-up number, token ticket wala
  look — sab reduced-motion setting ka samman karte hain

### App audit-fix round (v1.1)
- App aur backend ke beech ke field-naam mismatch fix: salon timing
  (`opening_time`), hafte ka samay (HH:MM), owner report ke number,
  review ka booking id, walk-in pehchan, serving/no-show status
- Server ke mana karne par (duplicate booking, band salon) app ab
  nakli local token nahi banata — asli wajah dikhata hai
- Backend judne par sample salon list se hat jate hain; server band
  ho toh demo chip wapas aa jata hai
- Notification ki izaazat ab app khulte hi nahi, pehli booking ke
  baad maangi jati hai
- Owner ka khula/band switch ab backend ke `manual_is_open` se chalta
  hai — chhutti ya samay ke bahar salon band dikhne par bhi switch ki
  asli haalat sahi dikhti aur sahi badalti hai

### Technical
- Website: static HTML/CSS/JS + PWA (manifest + service worker),
  GitHub Pages par live
- App: Flutter (Android) 1.1.0+2 — website wala hi flow, map view,
  Direction view aur local notification ke saath
- Backend: FastAPI + SQLite, IST-aware; password hash + signed owner
  token; parallel booking me token duplicate na ho, iske liye
  transaction-safe queue
- **Oracle deploy kit**: ek command me backend HTTPS par live
  (auto-restart service, roz ka DB backup 14 din tak, secrets server
  par hi bante hain — repo me koi secret nahi). Render blueprint bhi hai
- Hindi guides: salon malik ke liye `deploy/OWNER-GUIDE-Hindi.md`,
  customer ke liye `deploy/CUSTOMER-GUIDE-Hindi.md`, backend live
  karne ke liye `deploy/README-Hindi.md`

## Test numbers (local)

- Backend smoke test: **saare checks pass** (`server/smoke_test.py`;
  exact count run ke output me aata hai, checks badhte rehte hain)
- **200 booking ek saath:** 200/200 safal, **0 duplicate token**,
  ~163 booking/second
- 50 parallel salon-list request: sab safal
- Owner "Next" (queue aage badhana): **~4.8 ms average**

## Known limits (imaandari se)

- **Backend abhi deploy nahi hua hai** — isliye live website aur app
  abhi **sample salon data** dikhate hain. Oracle one-command kit
  taiyaar hai; wo chalte hi aur `website/config.js` me live API ka
  pata padte hi website asli booking par aa jayegi, demo chip hat
  jayega, aur queue sab phone par shared hogi. **Lekin backend pehli
  baar chalne par wahi 6 sample salon apne database me seed kar deta
  hai** — asli launch se pehle unhe hatana/band karna zaroori hai,
  warna graahak nakli salon book kar sakta hai (kadam
  `RELEASE-MORNING-Hindi.md` me hai). Tab tak demo me register kiya
  salon sirf usi phone par rehta hai. App ko live backend se jodne
  ke liye build ke samay `API_BASE_URL` dena padta hai — maujooda
  GitHub Actions APK workflow ye abhi nahi deta, isliye uska APK
  demo-only hai.
- **Abhi koi asli salon juda nahi hai** — sample data hai, sample
  location andazan hai.
- **v1.1 APK abhi nahi bana** — v1.0 APK GitHub Actions se bankar
  Release v1.0 par hai; v1.1 ke liye fresh Actions build aur
  `flutter analyze`/test ek Flutter wali machine par pending hai
  (development environment me Flutter nahi hai; CI ka analyze step
  report-only hai, uska output aankh se dekhna padega). Tab tak
  website/PWA ya v1.0 APK istemal karo — dono demo data par hain.
- **Automatic WhatsApp/push nahi hai** — WhatsApp taiyaar message
  wala deep-link hai (bhejna khud dabana padta hai), baari ka alert
  browser/local notification hai. Automatic message ke liye paid
  provider lagega.
- **Payment gateway nahi hai** — paisa salon par do, ya salon ne UPI
  ID di ho toh optional ₹20 advance link hai jo salon khud confirm
  karta hai.
- **Password reset sirf recovery code se hai** — email/SMS reset
  nahi hai, code surakshit rakho.
- Direction view ka sadak-route public OSRM demo server se aata hai
  (production guarantee nahi); wo band ho toh seedhi-line doori saaf
  note ke saath dikhti hai.

## Aage kya

1. Oracle kit se backend live + website/app ko asli data par lana
2. 5–10 asli salon jodna, unki deewar par QR poster lagana
3. `flutter analyze` + test, phir GitHub Actions se v1.1 APK
4. Zaroorat pade toh automatic WhatsApp/push (paid provider) aur
   payment gateway
