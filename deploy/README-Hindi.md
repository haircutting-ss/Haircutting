# Haircutting Backend Live Karna — Step by Step

Ye guide Satyam ke liye hai. Backend ko Oracle server (`satyam-server`)
par live karna hai, taaki website demo mode se nikal kar asli data par
chale. Poora kaam 5–10 minute ka hai. Server par kuch type nahi karna,
sirf ek line paste karni hai.

> **Pehle ye pakka karo:** `deploy/` folder GitHub par push ho chuka ho
> (ye kaam main agent karega). Push ke bina neeche wali line kaam nahi
> karegi, kyunki script GitHub se hi aati hai.

## Step 1 — Oracle Console kholo

1. Browser me [cloud.oracle.com](https://cloud.oracle.com) kholo aur
   apne account se sign in karo.
2. Agar **MFA code** maange toh apne authenticator app (phone wala)
   me dikh raha 6-digit code daalo. Code har 30 second me badalta hai,
   isliye taaza wala code daalna.
3. Left menu se **Compute → Instances** kholo aur **`satyam-server`**
   instance par click karo. Instance **Running** hona chahiye.

## Step 2 — Run Command me ek line paste karo

1. Instance page par **Run command** wala section kholo
   (menu me "Run command" search karne se bhi milega).
2. **Create command** par click karo.
3. Command wale box me ye **ek line** paste karo:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/haircutting-ss/Haircutting/main/deploy/oracle-deploy.sh | sudo bash
   ```

4. Timeout agar poochhe toh **600 seconds** (10 minute) rakh do —
   pehli baar packages install hone me time lagta hai.
5. **Create / Run** dabao aur 2–5 minute ruko. Page refresh karke
   status dekho — **Succeeded** aana chahiye.

Ye ek line khud sab karti hai: code GitHub se laati hai, Python venv
banati hai, secret aur owner password server par hi generate karti hai,
`haircutting` naam ki hamesha-chalne-wali service (systemd,
Restart=always) lagati hai, Caddy se HTTPS lagati hai, aur roz ka DB
backup (14 din tak) set karti hai. Isi server par chal rahi Voice AI
Care website ko ye chhooti bhi nahi — Haircutting ki site alag file me
judti hai.

## Step 3 — Live API URL lo

Command ke **Output** me aakhir me aisa dikhega:

```
HAIRCUTTING BACKEND LIVE HAI
  API URL:      https://haircutting.<server-ip>.sslip.io
  Health check: https://haircutting.<server-ip>.sslip.io/api/health
```

Wahi `API URL` tumhara live backend address hai.

## Step 4 — Health check verify karo

Browser me health check wala URL kholo:

```
https://haircutting.<server-ip>.sslip.io/api/health
```

`{"status":"ok"}` dikha toh backend live hai. Salon list bhi dekh sakte
ho: usi URL ke aakhir me `/api/salons` laga do.

- Certificate banne me **1–2 minute** lag sakte hain, pehli baar error
  aaye toh thoda ruk kar refresh karo.
- Phir bhi na khule toh Oracle me **Networking → Virtual Cloud
  Networks → Security Lists** me port **80** aur **443** (source
  `0.0.0.0/0`) khula hai ya nahi check karo. Voice AI Care isi server
  par chal raha hai, isliye ye pehle se khula hona chahiye.

## Step 5 — Website ko live mode me karo

API URL **main agent ko bata do**. Woh website ke `website/config.js`
me ye line daal kar GitHub push karega:

```js
window.HAIRCUTTING_API_BASE_URL = 'https://haircutting.<server-ip>.sslip.io';
```

Push ke 1–2 minute baad GitHub Pages wali website
(https://haircutting-ss.github.io/Haircutting/) demo data chhod kar
asli backend se salon/booking dikhayegi.

## Owner password kahan hai?

Sample salon ke owner login ka password script ne server par hi banaya
hai, output me print nahi kiya. Dekhna ho toh Run Command me ye chalao:

```bash
sudo grep HAIRCUTTING_OWNER_PASSWORD /etc/haircutting.env
```

Owner username salon ka id hai (jaise `royal-look`, `style-point`).
**Ye password kisi ko bhejna mat** — GitHub par bhi nahi, chat me bhi
nahi.

## Dobara chalana ho toh?

Wahi ek line phir se chala sakte ho — script idempotent hai. Code
update ho jayega aur service restart ho jayegi, lekin **DB ka data aur
purane secrets nahi udenge**. Naya code GitHub par push hone ke baad
backend update karne ka yahi tareeka hai.

## Kuch gadbad ho toh

Run Command me ye chalakar log dekho aur main agent ko bhejo:

```bash
sudo journalctl -u haircutting -n 50 --no-pager
sudo systemctl status haircutting --no-pager
```
