# Customer Guide — Haircutting (Number Ghar Se Lo)

Salon jaakar line me khade hone ki zaroorat nahi. Ghar baithe apna
token number lo, live number dekho, aur jab tumhari baari paas aaye tab
salon pahuncho.

Website: **https://haircutting-ss.github.io/Haircutting/**

> Agar website/app par demo/sample salon dikh raha hai, toh abhi
> sample salon hain, asli nahi — unpar ki booking asli salon tak nahi
> jayegi. Neeche wale step waise hi kaam karenge jab asli salon
> judenge. Yehi guide app par bhi lagti hai; jahan farak hai wahan
> saaf likha hai.

## 1. Salon chuno

1. Website kholo — paas ke salon ki list dikhegi: naam, rating (star),
   phone number, **Open/Closed**, khulne-band hone ka time, abhi kaun sa
   number chal raha hai aur kitne log wait kar rahe hain.
2. Upar search me salon ka naam, **sheher, ilaka** ya service (jaise
   "beard") likh kar dhoondh sakte ho. Sheher/jagah ka naam likhne par
   **jagah ke sujhaav** aayenge; sujhaav chunne par salon us jagah se
   doori ke hisaab se lag jayenge.
3. Filter bhi hain:
   - **Open only / सिर्फ़ खुले हुए** — sirf khule salon
   - **Rating 4+ / रेटिंग 4+** — 4 star se upar wale salon
   - **Free right now / अभी खाली है** — jahan abhi koi wait nahi kar raha
   - **Favourites / पसंदीदा** — dil wale nishan se pasandeeda salon
     yaad rakho, phir sirf wahi dekho
   - **Sort** — sabse paas pehle, rating zyada pehle, ya daam kam se
     zyada / zyada se kam
4. **Map view** me har salon pin ke saath dikhta hai (hara = khula,
   slate = band); pin dabane par Book/Directions card khulta hai.
   Jis salon ki map location nahi judi, uska pin nahi dikhega.
5. **"📍 Near me / मेरी location"** dabane par tumhari location se
   asli doori ke hisaab se salon lag jayenge. Tumhari location hamare
   server par save nahi hoti (map/raasta banane ke liye coordinates
   OpenStreetMap/OSRM ko jate hain).
6. Salon par tap karo — services aur daam, barber ke naam, timing,
   hafte ka samay/chhutti, chalta offer, gallery photo, suvidha/bhasha
   aur purane customer ke review dikhenge. Band (Closed) salon par,
   chhutti wale din, ya queue pause ho toh booking nahi hoti.

## 2. Apna number (token) lo

1. Salon page par **service chuno** — ek se zyada service ek saath
   chun sakte ho (jaise Haircut + Beard); kul daam (offer katkar) aur
   andazan samay pehle dikh jata hai. Chaaho toh barber ke liye chhota
   note ("side chhota rakho") ya style photo ka link bhi de sakte ho.
2. **Barber chuno** — ya **"Any barber (whoever is free) / कोई भी नाई
   (जो खाली हो)"** chuno. Ye chunne par system khud sabse khaali barber
   de dega, taaki tumhara wait sabse kam ho. Screen par dikhega bhi ki
   abhi sabse khaali barber kaun hai.
3. **Apna naam aur 10-digit mobile number** daalo.
4. **"Book my number / मेरा नंबर बुक करो"** dabao — tumhara **token
   number** aur ek chhota **proof code** turant milega. Kursi par
   salon wala ye code poochhega, taaki tumhara number koi aur na le
   le — code yaad rakho.

Yaad rakho:
- Ek mobile number se ek salon me ek hi booking chal sakti hai.
- Booking tumhare phone me save rehti hai — website band karke phir
  khologe toh bhi **"My Number / मेरा नंबर"** tab me mil jayegi.
- Paisa salon par hi dena hai, pehle kuch nahi. Agar salon ne UPI ID di
  hai toh chaaho toh ₹20 token advance UPI se bhej sakte ho (optional
  hai) — salon par dikha dena, confirm salon karega.

## 3. Apna number aur queue live dekho

**"My Number / मेरा नंबर"** tab me dikhta hai:

- **Tumhara token number** (bada-bada)
- Abhi kaun sa number chal raha hai, tumse **kitne log aage** hain
- **Andazan kitna wait** hai (minute me) aur progress bar
- Tumhara barber kaun hai

Ye screen har 5 second me khud update hoti hai — refresh karne ki
zaroorat nahi. Jab tumhari baari 2 number paas reh jayegi, toh phone
par **notification** aayega (permission maange toh Allow kar do; app
me ye izaazat pehli booking ke baad maangi jati hai). Website par
chaaho toh "beep" wala sound reminder bhi on kar sakte ho. Tab ghar
se nikal jao — salon pahunchte-pahunchte tumhari baari aa jayegi.

**Purani booking:** "My Number" me phone number daalkar purani
booking dekh sakte ho aur ek tap me **phir book (rebook)** kar sakte
ho. Kabhi proof code maanga jaye toh booking par mila code daal do.

## 4. Raasta dekho (Direction view)

Salon page par **"🧭 Directions — see the way / रास्ता देखो"** dabao:

- Map par salon ka pin dikhega.
- **"📍 Show my live location"** dabane par tumhara neela dot (blue dot)
  map par chalega jaise-jaise tum chalte ho, aur doori live update hogi
  ("X away · updates as you move"). Location ki permission deni hogi;
  tumhari location sirf tumhare browser me rehti hai, server par nahi jati.
- Sadak wala raasta line se dikhega — kitni doori hai, paidal/bike se
  kitna time lagega, aur mod-dar-mod (step-by-step) raasta bhi.
  Raasta na mile (internet/router band) toh seedhi line saaf note ke
  saath dikhegi — asli raasta Google Maps me dekho.
- Bada map dekhna ho toh **"⛶ View route map"** dabao.
- **"Get Directions in Google Maps"** dabane par Google Maps khul jayega,
  wahan se bhi raasta le sakte ho.

Agar salon ne apni location di hi nahi hai, toh map par pin nahi
dikhega — aise me salon ko phone karke pata poochh lo (number salon page
par hai). Location permission mana kar di ho toh bhi salon ka pin aur
Google Maps wala raasta kaam karega.

## 5. Booking cancel karna / salon ki report

Plan badal gaya? **My Number** tab me **"Cancel booking"** dabao aur
wajah chuno. Tumhara number queue se hat jayega aur peeche walon ka
number aage badh jayega. Cancel karne ke baad chaaho toh naya number
phir se le sakte ho.

Salon ki jaankari galat ho (salon hai hi nahi, daam galat, bura
bartav) toh salon page se **report** bhej sakte ho.

## 6. WhatsApp par share karna

- **Apna number share karo:** My Number tab me **"Share on WhatsApp /
  WhatsApp पर भेजो"** dabao — tumhara token number, barber, andazan wait
  aur live queue ka link taiyaar message me WhatsApp par jayega. Ghar
  walon ko bata sakte ho ki tumhara number kab aayega. Bhejna tumhe
  dabana hoga, apne aap kuch nahi jata.
- **Salon ko WhatsApp karo:** salon page / booking screen par
  **"WhatsApp the salon"** button hai — taiyaar message ke saath WhatsApp
  khulega.

## 7. Kaam ho jaye toh rating do

Jab salon wala tumhara number "done" kar de, toh My Number tab me
**"How was your haircut?"** aayega — star do (1 se 5), chaaho toh
barber ki alag rating do, aur do-chaar shabd likh kar **Submit
review** dabao. Ek booking par ek hi review hota hai, aur salon
malik ka jawab review ke neeche dikh sakta hai. Tumhara review
doosre customer ko sahi salon chunne me madad karta hai.

## 8. Website ko app ki tarah phone me lagao (PWA install)

Baar-baar browser me pata type karne ki zaroorat nahi:

1. Website phone ke browser (Chrome) me kholo.
2. Upar **"Install app / ऐप लगाओ"** button dikhe toh use dabao. Button
   na dikhe toh browser ke menu (⋮) me **"Add to Home screen"** /
   **"Install app"** chuno.
3. Phone ki home screen par Haircutting ka icon ban jayega — ab ye app
   ki tarah khulega.

Dhyaan do: app ka khol (shell) bina internet ke bhi khul jata hai, lekin
booking aur live number ke liye internet chahiye — purana (cached)
number kabhi nahi dikhaya jata, taaki galat number dekh kar galat samay
par na pahuncho.

## 9. Hindi bhasha aur dark mode

- Upar **हिं** dabao toh poori website Hindi me ho jayegi, **EN** dabao
  toh English. Setting phone me yaad rehti hai.
- Chaand (☾) wala button dabane se **dark mode** on/off hota hai —
  raat me aankhon ke liye aaramdayak. Ye bhi yaad rehta hai.

## Chhoti dikkaton ke hal

- **Booking nahi ho rahi:** salon band (Closed) toh nahi? Band salon par
  booking nahi hoti. Mobile number sahi 10-digit daala hai? Ek salon me
  tumhari ek booking pehle se chal rahi ho toh nayi nahi hogi — pehle
  wali cancel karo ya poori hone do.
- **Number update nahi ho raha:** internet check karo. Queue har 5 second
  me khud update hoti hai, lekin internet band ho toh purana number
  dikhega.
- **Notification nahi aaya:** browser ki notification permission Allow
  ki thi? My Number wali screen khuli rakhne par bhi number live dikhta
  rahega — baari paas aane par wahi dekh kar nikal jao.
