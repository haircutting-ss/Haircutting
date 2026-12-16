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
| `HAIRCUTTING_REGISTER_LIMIT_PER_HOUR` | `30` | New-salon **and new customer-account** registrations allowed per IP per hour (→ 429 after that). Stops fake-salon spam (each register also runs PBKDF2 twice). Raise it if many real owners share one NAT/hostel IP; behind a proxy also set `HAIRCUTTING_TRUST_PROXY=1` so the limit keys on the real client, not the shared proxy bucket. |
| `HAIRCUTTING_TRUST_PROXY` | off | Set to `1` **only** when the server sits behind one trusted reverse proxy (Render, or Caddy/nginx on the Oracle VM) that sets/appends `X-Forwarded-For`. Then rate limits key on the **last** XFF entry (the real client as the proxy saw it; a client-supplied prefix cannot spoof it). Without it, XFF is never trusted for identity — rotating the header cannot bypass login/booking rate limits, but behind a proxy all customers share one rate-limit bucket, so set it in production behind a proxy. |

## Owner accounts

Every salon has one owner account: **username = salon id**. Sample
salons get the password from `HAIRCUTTING_OWNER_PASSWORD` (see above);
a salon that registers through the API chooses its own password there.
Passwords are stored as PBKDF2 hashes, tokens are HMAC-signed and last
24 hours. Send the token as `Authorization: Bearer <token>`.
An owner can only manage **their own** salon — another salon's token
gets 403. Login is rate-limited: 10 failed attempts per IP+username in
10 minutes → 429 (the slot is counted before the password check, so
parallel guessing hits the limit too; username case does not matter —
it is slugified like at register). Register par ek **recovery code**
(`XXXX-XXXX`) milta hai — password bhool jao toh usi se reset hota hai
(`/api/auth/reset-password`); DB me code ka sirf salt+hash hai, asal
code kabhi log/save nahi hota, code ki koi expiry nahi hai (use ya
replace hone tak valid), aur **reset ke baad purane saare owner token
invalid ho jate hain** — phir se login karna padega. Owner login hote
hue naya code bana sakta hai (`/api/auth/recovery-code`, purana
invalid, 10/hour per IP+salon) ya password badal sakta hai
(`/api/auth/change-password`; galat current password par login jaisa
rate limit, aur session chalta rehta hai).

## Customer accounts (mobile + password)

Guest browse aur guest booking bina account ke chalta hai. **Save =
account gate:** favourite save, My Bookings aur salon list/save
(`POST /api/salons/register`) ke liye customer account token zaroori
hai — bina token **401**, frontend login page dikhayega. Account
`{name, phone, password}` se banta hai: phone 10-digit Indian
(+91 chalega, normalized save), ek phone = ek account (duplicate →
409 "please login"), password kam se kam 6 akshar, PBKDF2 hash me
save (plain kabhi nahi). Galat phone/password dono par ek hi 401
"wrong phone or password" (account hai ya nahi, pata nahi chalta);
login brute limit 10 galat / 10 minute per IP+phone → 429, register
limit upar wala per-IP/hour. Token HMAC-signed, 30 din; logout par
us account ke purane saare token band. Account token aur owner token
alag hain — ek dusre ki jagah nahi chalte (401).

Booking par account token bhejo toh booking account se jud jati hai
aur My Bookings (`GET /api/accounts/me/bookings`) me dikhti hai;
guest booking kisi account me save nahi hoti. Galat/expire account
token booking par bheja toh 401 — chup-chaap guest nahi banta.
**Ek account = ek salon:** account se salon register hote hi salon
live list me aa jata hai (approval nahi); dusra salon usi account se
→ 409, badlav owner panel (`PUT /api/salons/{id}`) se karo.
`GET /api/accounts/me/salon` apna salon deta hai, na ho toh 404.

## API endpoints (all under `/api`)

Salon objects carry the usual fields (`id, name, area, city, distance_km,
rating, review_count, phone, is_open, current_number, last_token,
opening_time, closing_time, services, barbers, photo_url, upi_id,
latitude, longitude, whatsapp` — 10-digit Indian number ya `""`) plus the profile fields `gallery` (list of photo
strings, max 5, same validation as `photo_url`), `amenities` (max 12),
`languages` (max 6), `offer` (`{title, percent}` with percent 0–90, or
`null`), `weekly_hours`
(`{mon..sun: {open: "09:00", close: "21:00", closed: bool}}` or `null`;
close may be `"24:00"`; **overnight** bhi chalega — close open se chhota matlab agle din subah band, jaise `18:00`–`02:00`; close == open → 400), `holidays` (list of `YYYY-MM-DD`, max 30),
`queue_paused` (bool), `verified` (bool — the owner cannot set it;
sending it in register/PUT is ignored, never rejected; offer me
`title`/`percent` ke alawa koi field — flat/min_bill/expiry — bhejo
toh 400, woh feature hai hi nahi aur chup-chaap ignore nahi hota) and
`barber_queues`: `[{barber, now_serving, waiting, next_token}]` —
barber-wise queue for today (tokens stay salon-wise), plus card-layout
fields `price_from` (sabse sasti **active** service ka daam, offer
katkar — "₹X se shuru"; active service na ho toh `null`),
`waiting_count` (sab barber ke waiting jodkar kul), **ETA range**
`eta_min_minutes / eta_max_minutes / eta_range_minutes: [min, max]`
(abhi judne wale ko sabse khaali barber ki queue ka wait minute me;
waiting walo ka poora `est_minutes` dono me, serving wale ka sirf
max me kyunki woh kabhi bhi khatam ho sakta hai; khaali queue
`[0, 0]`; band ya queue-paused salon par `null` — "0 minute" ka
jhootha vaada nahi; har `barber_queues` entry me bhi usi barber ka
ETA range hai) aur **owner last-active** `owner_last_active_at`
(ISO IST ya `null`), `owner_last_active_minutes_ago` (int ya
`null`), `owner_recently_active` (bool, pichhle 30 minute me owner
login/queue/edit/walk-in/panel activity hui ho toh `true`) — stale
salon pehchanne ke liye, jaise "owner ne 3 ghante se queue nahi
dekhi". Kabhi owner activity record hi na hui ho (sample/purana
salon) toh `null/null/false`.
Each service is `{name, price, minutes, duration_min, active}`:
`duration_min` is 5–480 (default 30; the old `minutes` name is still
accepted and kept in sync), `active` defaults to `true` and an inactive
service cannot be booked. Barbers are editable through PUT.

**Effective `is_open`:** manual switch (`manual_is_open` in the salon
object) **and** today is not a holiday **and** — when `weekly_hours` is
set — the current IST time is inside today's range (and the day is not
`closed`). `queue_paused` is separate: the salon can look open while
new online bookings are refused. Booking a closed or queue-paused
salon returns **409** with a clear message (closed / holiday / outside
opening hours / queue paused). Overnight salon (18:00–02:00) aadhi raat
ke baad bhi khula rahega: 01:00 par kal ki session chalti hai, aaj
holiday/band-din ho tab bhi 02:00 tak band nahi hogi.
**Token roz reset:** naya IST din = token 1 se shuru, `current_number`/
`last_token` subah 0 dikhte hain; purani booking history bani rehti hai.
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
| POST | `/api/accounts/register` | — | Customer account. Body: `name, phone, password` (phone 10-digit Indian, +91 chalega; password ≥6). 201 `{token, account:{id,name,phone}}`; duplicate phone → 409, galat phone/chhota password → 400, register spam → 429 |
| POST | `/api/accounts/login` | — | Body: `phone, password`. `{token, account}`; galat phone/password → ek hi 401; 10 galat/10 min per IP+phone → 429 |
| GET | `/api/accounts/me` | Account | `{account:{id,name,phone}}`; bina/galat token → 401 |
| POST | `/api/accounts/logout` | Account | `{ok:true}`; is account ke purane saare token band |
| GET | `/api/accounts/me/favourites` | Account | `{salon_ids:[...]}`; bina token → 401 |
| PUT | `/api/accounts/me/favourites` | Account | Body: `{salon_ids:[...]}` poori list badal deta hai (duplicate hate, order same, max 100); bina token → 401 |
| GET | `/api/accounts/me/bookings` | Account | Account se judi bookings, nayi pehle, max 50 — salon naam/area/city/photo, `is_active, people_ahead, eta_range_minutes`, proof_code; bina token → 401. Guest booking isme kabhi nahi aati |
| GET | `/api/accounts/me/salon` | Account | Account ka apna salon (poora salon object); salon na ho toh 404; bina token → 401 |
| POST | `/api/salons/register` | Account | **Save=account gate:** bina account token → 401. New salon + owner, account se jud jata hai aur turant live hota hai; ek account ka dusra salon → 409 (edit owner panel se). Body: `name, area, city?, phone, password, opening_time?, closing_time?, services?:[{name,price,duration_min?,active?}], barbers?:[names], upi_id?, photo_url?, latitude?, longitude?, gallery?, amenities?, languages?, offer?, weekly_hours?, holidays?, queue_paused?, is_open?, whatsapp? (10-digit Indian, +91 chalega; galat → 400; `whatsapp_number` alias bhi)` (`lat`/`lng` also accepted; latitude -90..90, longitude -180..180, dono saath bhejo, number hi bhejo — string/null/galat value → 400; `verified` bhejo toh ignore). The owner sets the salon's public location here, by consent. Returns 201 `{salon, token, recovery_code}` — the recovery code (`XXXX-XXXX`) is shown **only this once** (DB stores only its hash; save it somewhere safe). Salon id is a unique slug of the name (same naam phir se → `slug-2`, `slug-3`...). Optional `username` bhejo toh wahi salon id/owner login banta hai; pehle se liya hua username → 409. Ek account se dusra salon nahi banta (409) |
| PUT | `/api/salons/{id}` | Owner | Edit any of `name, area, city, phone, barbers, services, opening_time, closing_time, upi_id, photo_url, is_open, latitude, longitude, gallery, amenities, languages, offer, weekly_hours, holidays, queue_paused, whatsapp` (same validation; `whatsapp: ""` = hatao; `offer: null` / `weekly_hours: null` clears them; `verified` ignore hota hai) — only fields sent are updated. `photo_url`/`gallery` http(s) URL ya image data URI (jpeg/png/webp, decoded max 200 KB each; `photo_url: ""`/`null` = photo hatao) — see Photo upload above |
| POST | `/api/bookings` | — / Account? | Book a token. Guest booking chalta hai (account me save nahi hota); account token bhejo toh booking account se judti hai (My Bookings me dikhegi, duplicate active check account par bhi); galat token → 401. Body: `salon_id, customer_name, customer_phone, service` **or** `services: [names]`, `barber?, time_slot?, note?` (max 300), `style_link?` (http/https link max 500, ya khaali). Response booking me `services, total_price` (offer percent lagakar round), `est_minutes` (kul), `proof_code` (6-char), `source: "online"`, `note, style_link, cancel_reason`, `account_id` (guest par `null`), salon card fields aur `people_ahead` + ETA range (`eta_min/max/range_minutes` — aage walo ke est se wait [min,max]; serving par `[0,0]`) sab aata hai. `barber` empty/missing/`"any"` → sabse khaali barber auto-assign, `auto_assigned: true/false`. Phone valid 10-digit Indian number (+91 optional, stored normalized). One active booking per phone+salon, account ho toh per account+salon bhi (duplicate → 409), max 5 attempts/hour per phone (→ 429), closed/holiday/outside-hours/queue-paused → 409, inactive/unknown service → 400 |
| GET | `/api/bookings/history?phone=...` | — | Us phone ki bookings, nayi pehle, max 50 (phone hi saboot hai). Ya `?proof_code=...` se sirf woh ek booking (galat code → 404). Har booking me card fields bhi: `salon_name, salon_area, salon_city, salon_photo_url, is_active` (waiting/serving), `now_serving` (salon ka abhi ka number, token roz reset ke hisaab se), `people_ahead` (aaj ki active booking par apne barber ki queue me aage kitne; serving par 0, khatam booking par `null`) aur ETA range `eta_min/max/range_minutes` (khatam/purani booking par `null`). Phone validate hota hai (galat → 400), rate limit 20/hour (→ 429), phone/proof_code access log me redacted |
| GET | `/api/bookings/{id}` | — | One booking (history wale card fields — `salon_name, is_active, now_serving, people_ahead` — ke saath; ye public salon/queue jaankari hai). **Bina saboot masked:** `customer_name` mask (`P***`), `phone`/`proof_code` `null`, note/style_link khaali, `masked: true` — token/status/service/barber/price milta hai (status polling chale). Poori detail ke liye `?phone=<booking wala number>` ya `?proof_code=<booking par mila code>`; galat saboot → 403, 10 galat/10 min per IP+booking → 429 |
| POST | `/api/bookings/{id}/cancel` | — | Body: `phone, reason?` (max 200, `cancel_reason` me save). Cancels only if the phone matches (wrong phone → 403, already done → 409; 10 galat phone/10 min per IP+booking → 429, phone guess karke cancel nahi hoga) |
| GET | `/api/salons/{id}/bookings` | Owner | Today's bookings for that salon — har booking me `customer_name, phone, service, token, status, proof_code` (aur baaki booking fields) |
| POST | `/api/salons/{id}/walk-in` | Owner | Dukaan par aaye customer ko queue me jodo. Body: `customer_name, service` (ya `services`), `phone?, barber?, note?`. Token milta hai, `source: "walk_in"`; phone na ho toh response me `phone: null` (andar dummy unique phone, kabhi bahar nahi dikhta); barber na do toh auto-assign. Owner khud jod raha hai, isliye closed/queue-paused walk-in ko nahi rokta (online booking ko rokta hai); phone diya ho aur usi phone ka active token pehle se ho (online ya walk-in) → 409, ek phone ek active token, online+walk-in ek hi queue |
| POST | `/api/salons/{id}/report` | — | Salon ki shikayat. Body: `reason` (max 500), `phone?`. `{"ok": true}` aata hai; reports table me save hoti hai, owner ko report list nahi milti. Rate limit 5/hour per IP+salon (→ 429) |
| POST | `/api/salons/{id}/next` | Owner | Body optional `{barber}`. With barber: that barber's serving customer → `done`, next waiting → `serving`. Without: old salon-wise advance |
| POST | `/api/salons/{id}/skip` | Owner | Same, but current customer → `skipped` |
| POST | `/api/salons/{id}/no-show` | Owner | Same, but current customer → `no_show` |
| GET | `/api/salons/{id}/report` | Owner | `{today:{total,done,no_show,cancelled,estimated_earnings,busiest_hour,repeat_customers}, repeat_reminders:[{name,phone,last_visit,days_ago}]}` — earnings = today's done bookings' service prices; reminders = last done visit 25+ days ago (max 20) |
| GET | `/api/salons/{id}/reviews` | — | Reviews for a salon, naye pehle, max 200 (har review me `barber`/`barber_name` — booking ke barber ka naam, `barber_rating, owner_reply`) |
| POST | `/api/salons/{id}/reviews` | — | Body: `booking_id, phone, stars, text?, barber_rating?` (1–5). Only a `done` booking can review, phone must match, one review per booking (duplicate → 409; 10 galat phone/10 min per IP+booking → 429) |
| PUT | `/api/salons/{id}/reviews/{review_id}/reply` | Owner | Body: `reply` (max 500; khaali = jawab hatao). Updated review return hota hai |
| POST | `/api/auth/login` | — | Body: `username, password`. Returns `{token, salon_id}` |
| POST | `/api/auth/recovery-code` | Owner | Body: `salon_id`. Naya recovery code banata hai (purana turant invalid), `{recovery_code, salon_id}` — code sirf is response me dikhta hai, DB me hash |
| POST | `/api/auth/reset-password` | — | Body: `salon_id, recovery_code, new_password`. Sahi code par password badalta hai aur code invalid ho jata hai (ek baar hi chalta hai); galat code/salon → 401. Rate limit 10 attempts/hour per IP+salon (→ 429) |
| POST | `/api/auth/change-password` | Owner | Body: `salon_id, current_password, new_password`. Galat current password → 401 |

CORS is open (`allow_origins=["*"]`) for now so the website/app can call
the API from any origin.

**Guest vs account:** browse aur booking guest ke liye khula hai;
save wali cheezein (favourites, My Bookings, apna salon list karna)
account maangti hain (401 bina token). Guest booking/history ki
pehchan phone number (ya booking ka proof code) hi rehti hai.

Input limits: request body max 256 KB (→ 413; salon register/PUT ko
gallery photo data URI ke liye 2 MB tak ki chhoot hai, har photo khud
decoded 200 KB max; limit asal body gin kar lagti hai, chunked
encoding se bypass nahi hoti);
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
(any/empty/missing, parallel balance), photo upload (data URI,
200 KB limit, galat type/base64), city/search aur cycle-1 features
(gallery/amenities/languages/offer/weekly_hours/holidays/queue_paused/
verified-ignore, service duration_min/active, services-list booking +
note/style_link/total_price/est_minutes/proof_code, closed/paused 409,
walk-in, booking history, cancel reason, barber_rating + owner reply,
salon report, recovery code/reset/change password) aur cycle-3 edge
cases (offer round/flat-min-expiry reject/report snapshot,
paused/holiday token gap, parallel same-phone/walk-in+online/
cancel/reset, deleted barber, salon-wise skip, history privacy, bada
id/chunked body/unicode phone/duplicate service/float paisa,
login/change/recovery brute force, XFF spoof + trust-proxy mode,
reset ke baad purana token invalid), account system (register/login/
me/logout, bina token favourites/My Bookings/salon-save 401, guest
booking account me save nahi, ek account = ek salon + edit rasta,
account login/register rate limit), ETA range (salon/barber/booking,
band salon par null), owner last-active (stale dikhe, owner action
par refresh) aur walk-in duplicate phone 409 — then prints PASS/FAIL
per check (193 checks).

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
   choice), `HAIRCUTTING_DB=/tmp/haircutting.db`,
   `HAIRCUTTING_TRUST_PROXY=1` (Render is the trusted proxy in front,
   so rate limits key on the real client IP).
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
`127.0.0.1:8000`). With that proxy in front also set
`HAIRCUTTING_TRUST_PROXY=1` so rate limits key on the real client IP
instead of one shared bucket. Open only ports 80/443 in the Oracle
security list.
The DB file on the VM disk survives restarts — back it up regularly.
