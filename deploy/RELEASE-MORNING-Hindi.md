# Haircutting — Subah Release, Ek-Ek Kadam

Ye subah ki checklist hai. Har kadam par saaf likha hai **kaun karega —
Satyam ya Muse**. Upar se neeche isi order me chalo; koi kadam chhodo
mat. Kul samay lagbhag 30–45 minute (poster print aur salon jaana alag).

> **Secret wala niyam:** password, MFA code, recovery code ya server ka
> koi secret is file me, GitHub par ya chat me kabhi mat likho. Jo code
> screen par ek baar dikhe, use kagaz/notes me khud surakshit rakho.

---

## Kadam 0 — Pehle pakka karo (Muse)

1. **Muse:** raat ka saara code GitHub `main` par push karega aur
   confirm karega ki push ho gaya. Push ke bina neeche wali Oracle
   command purana code uthayegi. Dhyaan do: `app/` badla ho toh push
   par GitHub Actions APK bhi banega aur Release v1.0 par purana APK
   badal dega — wo APK demo wala hai (usme live API ka pata nahi
   hota), use kisi ko bhejna mat. Actions ke **Analyze** step ka
   output bhi dekh lena — wo step report-only hai, galti par build
   rukta nahi.
2. **Muse:** website kholkar dekhega ki abhi demo/sample salon dikh
   rahe hain (ye normal hai, backend abhi live nahi hai).

## Kadam 1 — Oracle par backend live karo (Satyam)

1. Browser me [cloud.oracle.com](https://cloud.oracle.com) kholo, sign
   in karo. **MFA code** maange toh authenticator app ka taaza 6-digit
   code daalo.
2. Left menu: **Compute → Instances → `satyam-server`** kholo. Instance
   **Running** hona chahiye.
3. Instance page par **Run command → Create command** kholo.
4. Command wale box me ye **ek line** paste karo:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/haircutting-ss/Haircutting/main/deploy/oracle-deploy.sh | sudo bash
   ```

5. Timeout poochhe toh **600 seconds** rakho. **Create / Run** dabao,
   2–5 minute ruko. Status **Succeeded** aana chahiye.
6. Command ke **Output** ke aakhir me aisa dikhega:

   ```text
   HAIRCUTTING BACKEND LIVE HAI
     API URL:      https://haircutting.<ip-dash-wala>.sslip.io
     Health check: https://haircutting.<ip-dash-wala>.sslip.io/api/health
   ```

7. **Satyam:** wahi **API URL Muse ko batao** (URL secret nahi hai,
   chat me bhej sakte ho). Password/output ka baaki hissa bhejne ki
   zaroorat nahi.

**Agar fail ho:** output ka error Muse ko bhejo. Log dekhna ho toh Run
Command me ye chalao aur output bhejo:

```bash
sudo journalctl -u haircutting -n 50 --no-pager
sudo systemctl status haircutting --no-pager
```

Wahi ek line dobara chalana safe hai — purana data aur secrets nahi
udte, sirf code update + service restart hota hai.

## Kadam 2 — Health check (Satyam + Muse, dono)

1. **Satyam:** browser me health wala URL kholo (output wala hi URL,
   IP me dash honge, jaise `haircutting.1-2-3-4.sslip.io`) —
   `https://haircutting.<ip-dash-wala>.sslip.io/api/health`
   `{"status":"ok"}` dikha toh backend live hai.
2. Certificate banne me 1–2 minute lag sakte hain; pehli baar error
   aaye toh thoda ruk kar refresh karo.
3. Phir bhi na khule toh Oracle me **Networking → Virtual Cloud
   Networks → Security Lists** me port **80** aur **443** (source
   `0.0.0.0/0`) khula hai ya nahi dekho, aur Muse ko batao.
4. **Muse:** wahi health URL aur `/api/salons` khud bhi check karke
   confirm karega.

## Kadam 3 — Website ko live API se jodo (Muse)

1. **Muse:** `website/config.js` me ye line daalega (asli API URL ke
   saath) aur GitHub push karega:

   ```js
   window.HAIRCUTTING_API_BASE_URL = 'https://haircutting.<ip-dash-wala>.sslip.io';
   ```

2. Push ke 1–2 minute baad website
   (https://haircutting-ss.github.io/Haircutting/) refresh karo.
3. Backend judte hi website demo data chhod kar backend ki list
   dikhati hai, aur "Demo · sample salons" wala chip gayab ho jata
   hai. Agar chip abhi bhi dikhe toh samjho API URL sahi nahi pada ya
   backend jawab nahi de raha — Muse ko batao, aage mat badho.
4. **Sample salon phir bhi dikhenge — ye sabse zaroori baat hai.**
   Backend pehli baar chalne par wahi 6 sample salon (Royal Look,
   Style Point waghera) apne database me seed kar deta hai, isliye
   list khaali nahi hogi aur demo chip hatne ke baad bhi nakli salon
   asli jaise dikhenge. **Poster lagane ya link bhejne se pehle Muse
   se ye sample salon backend se hatwao ya band karwao**, aur website
   par pakka karo ki sirf asli salon bacha hai. Ye na ho toh graahak
   nakli salon par number book karega aur koi use dekhega hi nahi.

## Kadam 4 — Pehla asli salon register karo (Satyam, salon malik ke saath)

Salon par khade hokar karo, taaki location sahi pade.

1. **Website** par **"Apna salon jodo / Add your salon"** kholo
   (website ka form poora hai). App se register karo toh form chhota
   hai — services, barber, timing aur WhatsApp number baad me panel
   se bharna padega, warna default Haircut ₹150 / subah 9–raat 9 /
   koi barber nahi chalega.
2. Salon ka naam, sheher, ilaaka, phone, **WhatsApp number** (jis par
   graahak message karega), services aur daam, barber ke naam, khulne-
   band hone ka samay bharo.
   - Raat wala salon hai toh samay aise likho: **6:00 PM se 2:00 AM**
     (agle din band) — app/website me "(agle din)" dikhega.
3. **Location:** salon ke andar khade hokar location capture wala
   button dabao aur izaazat do — pin wahi padega jahan dukaan hai.
4. Username aur password chuno. Password malik ko yaad rahe aisa rakho.
5. Register dabate hi **recovery code sirf ek baar dikhega**. Malik ko
   use kagaz par likhkar surakshit rakhne ko bolo — password bhoolne
   par naya password isi se banta hai. Code kisi ko bhejo mat, photo
   bhi mat kheecho.
6. Phir **owner login** karke panel kholo aur check karo:
   - Salon tab me services/daam/barber/samaya sahi dikh raha hai.
   - WhatsApp number sahi hai (galat ho toh Salon tab → WhatsApp
     number se badal do).
   - Queue tab me salon **khula** hai.
7. Website par wapas jaakar dekho: salon list me asli salon dikh raha
   hai. Sample salon abhi bhi dikh rahe hon toh Kadam 3 wala sample-
   hatane wala kaam pehle karwao — uske bina poster/link mat bhejo.

## Kadam 5 — Pehli jaanch (poster/APK bhejne se pehle) (Satyam + Muse, saath me)

Ek-ek karke tick karo. Kuch fail ho toh wahi ruk kar Muse ko batao —
poster lagane aur APK link bhejne se pehle ye jaanch poori honi
chahiye, warna graahak tooti cheez par aayega.

- [ ] **Booking:** apne phone se website par asli salon me ek service
      book karo. Token number aur **proof code** dikha? Code note karo.
- [ ] **Queue:** owner panel (Queue tab) me wahi token dikha? **Agla/
      NEXT** dabane par graahak ke phone par number badla?
- [ ] **History/privacy:** "Meri booking → purani booking" me apna
      phone daalkar booking dikhi? (Proof code sirf tab lagega jab
      screen maange.)
- [ ] **Direction:** salon page se raasta (direction) khola — pin sahi
      dukaan par hai, doori sahi lag rahi hai?
- [ ] **WhatsApp:** salon page ka WhatsApp button sahi number par
      khula?
- [ ] **Owner report:** panel ke Report tab me aaj ki booking ginti
      me aayi? WhatsApp par report share hota hai?
- [ ] **Walk-in:** panel se ek walk-in token dekar dekho, phir use
      NEXT karke khatam karo — queue saaf ho gayi?
- [ ] **Hindi + dark mode:** app/website Hindi me aur dark mode me
      kholkar dekho — text kata hua ya bahar nikla hua toh nahi?
- [ ] **Sample gaya:** website par demo chip gayab hai **aur** 6 sample
      salon bhi list me nahi hain (Kadam 3) — sirf asli salon hai?

Jaanch ke test token/booking ko panel se khatam (done/no-show) kar do,
taaki asli graahak ko saaf queue mile.

## Kadam 6 — Poster lagao (jaanch ke baad) (Satyam)

1. `deploy/salon-poster.html` browser me kholo, A4 par print karo
   (print setting me "Background graphics" on rakho, taaki rang aaye).
2. Poster par QR aur website ka pata pehle se hai — print se pehle
   apne phone se QR scan karke dekho ki website khulti hai.
3. Poster salon ki deewar par aisi jagah lagao jahan graahak khada
   hota hai (kursi ke saamne / counter ke paas).
4. Malik ko ek line samjhao: "Graahak QR scan karke ghar baithe number
   book karega, aapko panel me **Agla/NEXT** dabana hai."

## Kadam 7 — APK link share karo (jaanch ke baad) (Muse banayega, Satyam bhejega)

1. **Muse:** pehle GitHub Actions workflow me live API URL
   `--dart-define API_BASE_URL=...` se dena padega — bina iske bana
   APK demo mode me rehta hai aur sample salon dikhata hai, chahe
   backend live ho. Phir naya APK build karke download link dega aur
   pehle khud check karega ki app sample nahi, asli salon dikha raha
   hai. Purana v1.0 APK link:
   https://github.com/haircutting-ss/Haircutting/releases/download/v1.0/Haircutting.apk
   — ye demo wala hai, **release me naya link hi bhejna**.
2. **Satyam:** naya APK link salon malik aur pehle graahakon ko
   WhatsApp par bhejo, saath me website ka link bhi:
   https://haircutting-ss.github.io/Haircutting/
3. Saaf bolo: "App ya website, dono se number book hota hai. Paisa
   salon par hi dena hai, advance zaroori nahi."

## Kuch gadbad ho toh

| Dikkat | Kya karo |
|---|---|
| Oracle command fail | Output Muse ko bhejo; wahi line dobara chalana safe hai |
| Health URL nahi khula | 2 minute ruk kar refresh; phir port 80/443 check (Kadam 2) |
| Website par demo chip abhi bhi hai | API URL config me sahi pada ya nahi — Muse check karega |
| Salon list khaali hai | Backend live hai par salon register nahi hua — Kadam 4 karo |
| Demo chip gaya par sample salon dikh rahe hain | Backend ne sample seed kiye hain — Muse se hatwao/band karwao (Kadam 3), tab tak poster/link mat bhejo |
| APK me sample salon dikh rahe hain | APK bina `API_BASE_URL` bana hai — workflow theek karke dobara build karo (Kadam 7) |
| Owner login nahi ho raha | Username salon ka id hai; password bhoola toh recovery code se naya banao |
| Booking par error aaya | Error ka screenshot/text Muse ko bhejo, nakli token mat banao |

**Release ho gaya matlab:** backend live, website asli data par
(sample salon hate hue), pehla salon register, jaanch ke saare tick
lag gaye, poster laga, aur live-API wala APK link gaya.
