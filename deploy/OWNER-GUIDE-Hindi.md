# Salon Malik Guide — Haircutting

Ye guide salon malik ke liye hai. Website kholo:
**https://haircutting-ss.github.io/Haircutting/**

Upar **हिं / EN** button se bhasha Hindi ya English kar sakte ho, aur
chaand (☾) wale button se dark mode. Dono setting phone me yaad rehti hai.

> **Pehle ye samjho:** jab tak backend live nahi hota, website par
> "Sample data · demo" dikhega — matlab abhi sample salon dikh rahe hain
> aur naya salon register nahi hoga. Backend live hote hi ye note hat
> jayega aur neeche wale saare step asli me kaam karenge. Register karne
> par agar "Registration needs the live backend" wala message aaye, toh
> samjho backend abhi live nahi hua hai.

## 1. Apna salon register karna

1. Website par **"Add your salon / अपना सैलून जोड़ो"** button dabao.
2. Ye bharo:
   - **Salon ka naam** (jaise: Royal Look Salon)
   - **Area / ilaka** (jaise: Station Road)
   - **Salon ka phone number** — sahi 10-digit number daalo, customer
     isi par call/WhatsApp karega.
   - **Owner password** — ye tumhara panel ka password hai. **Ise kahin
     likh kar surakshit rakho** (neeche "login bhool gaya" wala hissa
     padho — abhi password reset ka button nahi hai).
   - **Barbers ke naam** — comma laga kar, jaise: `Ramesh Kumar, Imran Khan`
   - **Services** — har service ka naam, daam (₹) aur kitne minute lagte
     hain. Kam se kam ek service zaroor daalo. "+ Add service" se aur
     service jod sakte ho.
   - **Khulne aur band hone ka time**, aur chaaho toh **UPI ID**
     (jaise `yourname@upi`) — UPI ID doge toh customer chahe toh ₹20
     token advance UPI se bhej sakta hai; nahi doge toh paisa seedha
     salon par hi milega.
3. **Location (bahut zaroori):** salon ke andar khade hokar hi
   **"📍 Use my current location / मेरी current location use करो"**
   button dabao aur location ki permission do. Ye location tumhare salon
   page par **sabko public dikhegi**, taaki customer map par raasta dekh
   kar salon tak aa sake. Ghar baithe ye button mat dabana, warna
   customer galat jagah pahunchega.
4. **"Register my salon"** dabao. Salon ban jayega aur tum seedha apne
   panel me login ho jaoge.

**Username kya hoga?** Tumhara login username tumhare salon ka id hota
hai (salon ke naam se banta hai, jaise `royal-look`). Panel me
"Logged in as" ke paas ye dikhta hai — ise note kar lo, dobara login
ke liye yahi username lagega.

## 2. Salon ki photo lagana

Photo wale salon par customer zyada bharosa karta hai. Photo website se
hi lagti hai:

1. **Salon Panel** me login karo.
2. Neeche **"Edit salon / सैलून बदलो"** hisse me **"Salon photo"** milega.
3. **"Choose photo from phone / फ़ोन से फोटो चुनो"** dabakar phone ki
   gallery se salon ki saaf photo chuno. (Chaaho toh photo ka https
   link bhi daal sakte ho.)
4. Photo phone par hi chhoti kar di jati hai, taaki halki aur tez rahe.
   "Photo ready hai" wala message aane par **"Save changes / बदलाव सेव
   करो"** dabao — tabhi photo lagegi.
5. Photo hatani ho toh photo wala khana khaali karke Save kar do.
   Photo na ho toh salon ke naam ke pehle akshar wala design dikhta hai.

## 3. Services, daam, timing, UPI badalna

Sab kuch **Salon Panel → Edit salon** se badalta hai:

- **Services:** naam, daam (₹), minute badlo; "+ Add service" se nayi
  service jodo. Jo service nahi chahiye, uska naam khaali chhod do.
- **Opening time / Closing time:** khulne-band hone ka time badlo.
  Band time ke baad customer booking nahi kar payega.
- **UPI ID:** daalo ya badlo. Khaali chhodoge toh ₹20 advance wala
  option customer ko nahi dikhega — paisa salon par hi lega.
- **Salon khula/band:** panel me upar **"Salon is open / Salon is
  closed"** wala switch hai. Chhutti ho ya kaam zyada ho toh band kar
  do — band salon par booking nahi hoti. Khulne par wapas open kar do.
- **Location badalna:** salon shift ho gaya ho toh nayi jagah par khade
  hokar Edit salon me "Use my current location" phir se dabao, phir Save.
- Har badlav ke baad **"Save changes"** dabana mat bhoolo. "Saved."
  dikha matlab ho gaya.

Dhyaan do: report ki kamai booking ke samay wale daam se banti hai —
baad me daam badalne se purani kamai nahi badalti.

## 4. Roz ki queue chalana (Agla / Skip / Aaya nahi)

1. **Salon Panel** kholo aur login karo. Aaj ki saari booking dikhengi —
   har barber ki queue alag-alag.
2. Jab ek customer ka kaam ho jaye, us barber ke liye **NEXT / Agla**
   dabao. Uska number "done" ho jayega aur agla waiting customer
   "serving" ban jayega. Har waiting customer ke phone par naya number
   kuch second me khud update ho jata hai — unhe refresh nahi karna padta.
3. **Skip:** current customer ko chhod kar aage badhna ho toh Skip dabao.
4. **No-show / Aaya nahi:** customer aaya hi nahi toh No-show dabao,
   queue aage badh jayegi.
5. Kisi waiting customer ko bulana ho toh uski booking ke paas
   **WhatsApp** button hai — WhatsApp taiyaar message ke saath khulega,
   bhejna tumhe dabana hoga. Apne aap koi message nahi jata.
6. Din khatam ho toh salon band (closed) kar do, taaki raat ko booking
   na aaye. Subah open karna yaad rakho.

**Aadat bana lo:** har customer ke khatam hote hi NEXT dabao. Yahi ek
button poori live queue ko sahi rakhta hai — agar NEXT nahi dabaya toh
ghar baithe customer ko purana number dikhega aur wo der se aayega.

## 5. Aaj ki report dekhna aur WhatsApp par bhejna

Panel me **"Today's report / आज की रिपोर्ट"** hisse me dikhta hai:

- Aaj kul kitni booking aayi, kitni **done** hui, kitne **no-show**,
  kitni **cancel** hui
- **Andazan kamai (₹)** — aaj done hui booking ke daam jod kar
- **Sabse vyast ghanta** — kis ghante sabse zyada booking aayi
- **Repeat customers** — dobara aane wale grahak kitne

**"Send report on WhatsApp / रिपोर्ट WhatsApp पर भेजो"** button se ye
report taiyaar message ke roop me WhatsApp par bhej sakte ho (khud ko ya
partner ko) — bhejna tumhe dabana hoga, apne aap kuch nahi jata.

## 6. Purane customer ko dobara bulana (repeat reminder)

Report ke neeche **"Repeat reminders / दोबारा बुलाने की सूची"** me wo
customer dikhte hain jo **25 din se zyada** se nahi aaye. Har naam ke
paas WhatsApp button hai — dabao, taiyaar dostana message khulega,
bhej do. Ye sabse sasta tareeka hai purane grahak ko wapas bulane ka.

## 7. Poster lagana (QR wala)

Salon ki deewar par QR poster lagao — customer scan karke seedha website
kholega aur number lega:

1. Poster file hai: **`deploy/salon-poster.html`** (repo me). Ise
   computer/phone ke browser me kholo.
2. Print karo — ye A4 size ke liye bana hai. Print settings me
   **"Background graphics"** on kar do, warna rang nahi aayenge.
3. Poster salon ke bahar/deewar par aisi jagah lagao jahan waiting
   customer aasani se scan kar sake.
4. Poster par website ka QR aur pata (haircutting-ss.github.io/Haircutting)
   pehle se chhapa hai — kuch badalna nahi hai.

## 8. Aam dikkat aur hal

**Login bhool gaya / password yaad nahi**
- Username tumhare salon ka id hai (naam se bana hua, jaise `royal-look`).
  Pehle wahi sahi likha hai ya nahi, ye check karo.
- Password galat daalne par "Wrong username or password" aayega. Baar-baar
  galat try mat karo — zyada galat koshish par kuch der ke liye login ruk
  jata hai (suraksha ke liye). Thodi der ruk kar sahi password daalo.
- **Sach ye hai: abhi "password bhool gaya" wala reset button nahi hai.**
  Isliye register karte samay password likh kar surakshit jagah rakho.
  Phir bhi bhool jao toh website chalane wale (admin) se sampark karo —
  wahi server se madad kar sakta hai.

**Queue atak gayi / number aage nahi badh raha**
- Sabse pehle check karo salon **open** hai ya nahi — band salon ki
  queue nahi chalti, panel me open karo.
- NEXT sahi barber ke liye dabaya tha? Har barber ki queue alag hai.
- Phone ka internet check karo aur page refresh karo. Queue har 5 second
  me khud update hoti hai; internet band ho toh purana number dikhega.
- Customer aaya nahi aur queue ruki hai toh **No-show** dabakar aage badhao.

**Photo upload fail ho gaya**
- "Photo could not be saved (too big or wrong type)" aaye toh doosri,
  chhoti photo chuno. Sirf aam photo (jpeg/png/webp) chalegi.
- Photo chunne ke baad **Save changes** dabana bhool gaye toh photo
  nahi lagegi — "Photo ready hai" ke baad Save zaroor dabao.
- Internet slow ho toh thoda ruk kar phir Save karo.

**Location galat dikh rahi hai**
- Location wahi save hoti hai jahan khade hokar button dabaya tha. Salon
  ke andar khade hokar **Edit salon → "Use my current location"** phir
  dabao, permission do, phir **Save changes** dabao.
- Phone ka GPS/location on rakho, warna galat jagah pakad sakta hai.
- Location kabhi di hi nahi, toh customer ko map par pin nahi dikhega
  ("This salon has not shared its map location yet") — upar wale step
  se de do.

**Customer bol raha hai booking nahi ho rahi**
- Salon band (closed) toh nahi? Band salon par booking band rehti hai.
- Ek phone number se ek salon me ek hi active booking hoti hai — purani
  booking chal rahi ho toh nayi nahi hogi, pehle wali cancel/done karni hogi.
- Mobile number sahi 10-digit hona chahiye.

**Paisa kaise milega?**
- Paisa salon par hi lo — cash ya apna UPI, jaise hamesha lete ho.
  Website paisa nahi kaat-ti. Agar tumne UPI ID di hai toh customer
  chahe toh ₹20 token advance pehle bhej sakta hai; wo paisa seedha
  tumhare UPI par aayega, customer salon par dikhayega — confirm tumhe
  khud karna hai, website confirm nahi karti.
