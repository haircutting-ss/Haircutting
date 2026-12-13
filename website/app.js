'use strict';

// ---------------------------------------------------------------------------
// Backend address comes from config.js — change it there, not here.
// Empty means demo mode with the sample data below. When a backend is
// configured but cannot be reached, the site falls back to sample data and
// shows a small "Sample data · demo" chip.
// ---------------------------------------------------------------------------
const API_BASE_URL = (window.HAIRCUTTING_API_BASE_URL || '').replace(/\/$/, '');
const DEMO_PASSWORD = 'demo1234'; // demo-mode owner login only; never shown in UI

let backendConnected = false;
let backendFailed = false;

// ---------------------------------------------------------------------------
// Language (English / Hindi), remembered in localStorage. Default English.
// ---------------------------------------------------------------------------
let lang = 'en';
try {
  if (localStorage.getItem('hc-lang') === 'hi') lang = 'hi';
} catch (err) { /* private mode: stay English */ }

const STRINGS = {
  en: {
    tabSalons: 'Salons', tabBooking: 'My Number', tabPanel: 'Salon Panel',
    addSalon: 'Add your salon',
    heroKicker: 'Live salon queue',
    heroTitle: 'Your chair is waiting. Skip the wait.',
    heroSub: 'See the live number at nearby salons, book your token from home, and walk in when your turn comes.',
    searchPlaceholder: 'Search salon, area or service',
    openOnly: 'Open only',
    demoChip: 'Sample data · demo',
    liveNow: 'Live now',
    nowServing: 'Now serving', waiting: 'Waiting', nextToken: 'Next token',
    heroQueueNote: 'Book from home — reach the salon just before your number.',
    nearbySalons: 'Nearby salons',
    nearbySub: 'Live queue, honest prices — pay at the salon.',
    emptyTitle: 'No salon found',
    emptySub: 'Try another name, area or service — or clear the search.',
    backAll: '← All salons',
    myBooking: 'My booking',
    salonPanel: 'Salon panel',
    panelSub: 'For the salon owner. One tap on Next and every customer sees the new number live.',
    addSalonTitle: 'Add your salon',
    addSalonSub: 'Register your salon so customers nearby can see your live queue and book their number.',
    open: 'Open', closed: 'Closed', closedNow: 'Closed now',
    walkIn: 'No one waiting — walk in',
    from: 'From', directions: 'Directions',
    sampleLocation: 'Directions (sample location)',
    queueWaiting: 'waiting',
    chooseService: 'Choose a service',
    chooseBarber: 'Choose a barber',
    yourDetails: 'Your details',
    yourName: 'Your name', yourNamePh: 'Your full name',
    mobileNumber: 'Mobile number', mobilePh: '10-digit mobile number',
    bookMyNumber: 'Book my number',
    salonIsClosed: 'Salon is closed',
    payAtSalon: 'Pay at the salon. No advance payment needed.',
    aboutMinutes: 'About {n} minutes',
    reviews: 'Reviews',
    noReviews: 'No reviews yet.',
    reviewAfterDone: 'Book a number and complete your visit to write a review.',
    errName: 'Please enter your name.',
    errPhone: 'Please enter a correct 10-digit mobile number.',
    errService: 'Please choose a service.',
    noBookingYet: 'No booking yet.',
    noBookingSub: 'Pick a nearby salon and book your number.',
    yourNumber: 'YOUR NUMBER',
    statusDone: 'Done. Thank you!',
    statusYourTurn: 'Your turn now. Please go in.',
    statusNext: 'You are next after the current customer.',
    statusAhead: '{n} people ahead of you.',
    statusCancelled: 'This booking was cancelled.',
    peopleAhead: 'People ahead',
    estimatedWait: 'Estimated wait',
    aboutWait: 'About {n} minutes',
    salonPhone: 'Salon phone',
    payment: 'Payment', payAtSalonShort: 'Pay at the salon',
    cancelBooking: 'Cancel booking', clearBooking: 'Clear booking',
    cancelling: 'Cancelling…',
    alertTitle: 'Your number is close!',
    alertBody: 'Only {n} ahead of you at {salon}. Please reach the salon now.',
    alertBodyTurn: 'Your turn has come at {salon}. Please go in.',
    notifyTitle: 'Haircutting — your number is close',
    waSalon: 'WhatsApp the salon',
    waNote: 'WhatsApp opens with a ready message — you press send. Nothing is sent automatically.',
    upiAdvance: 'Pay ₹20 token advance by UPI',
    upiNote: 'Optional. After paying, show it at the salon — the salon confirms it. Or simply pay at the salon.',
    howWas: 'How was your haircut?',
    writeReview: 'Write a review',
    reviewPh: 'How was your haircut?',
    submitReview: 'Submit review',
    thanksReview: 'Thanks for your review.',
    errStars: 'Please pick a star rating first.',
    errReviewText: 'Please write a few words about your visit.',
    ownerLogin: 'Owner login',
    ownerLoginSub: 'Log in to manage your salon queue.',
    username: 'Username', usernamePh: 'Salon username',
    password: 'Password', passwordPh: 'Password',
    login: 'Log in', logout: 'Log out',
    errLoginFields: 'Please enter your username and password.',
    errLoginWrong: 'Wrong username or password. Please try again.',
    loggedInAs: 'Logged in as',
    salonIsOpen: 'Salon is open', salonIsClosedToggle: 'Salon is closed',
    lastToken: 'Last token',
    nextHint: 'Tap NEXT when the current customer is done.',
    nextHintEmpty: 'No one is waiting right now.',
    nextHintClosed: 'Open the salon to start the queue.',
    bookings: 'Bookings',
    noBookings: 'No bookings yet for this salon.',
    skip: 'Skip', noShow: 'No-show',
    waCustomer: 'WhatsApp',
    waOwnerNote: 'WhatsApp opens with a ready message for the customer — you press send. Nothing is sent automatically.',
    statusWaiting: 'Waiting', statusDoneChip: 'Done', statusNoShow: 'No-show',
    statusCancelledChip: 'Cancelled', statusSkipped: 'Skipped',
    barberQueues: 'Barber queues',
    editSalon: 'Edit salon',
    editSalonSub: 'Services, prices, timing, open/close and UPI ID.',
    openingTime: 'Opening time', closingTime: 'Closing time',
    upiId: 'UPI ID (optional)', upiIdPh: 'yourname@upi',
    services: 'Services',
    serviceName: 'Service name', price: 'Price ₹', minutes: 'Minutes',
    addServiceRow: '+ Add service',
    saveChanges: 'Save changes', saving: 'Saving…',
    savedOk: 'Saved.',
    savedDemo: 'Saved on this device (demo mode). Connect the backend to save for everyone.',
    errSave: 'Could not save. Please try again.',
    report: 'Today\u2019s report',
    reportSub: 'Live numbers for your salon.',
    reportDemoNote: 'Demo mode: these numbers come from bookings made on this device.',
    statTotal: 'Total today', statDone: 'Done', statNoShow: 'No-show',
    statCancelled: 'Cancelled', statEarnings: 'Est. earnings',
    statBusyHour: 'Busiest hour', statRepeat: 'Repeat customers',
    repeatReminders: 'Repeat reminders',
    repeatSub: 'Customers who have not visited in 25+ days. Send them a friendly WhatsApp.',
    noRepeat: 'No repeat reminders right now.',
    lastVisitDays: 'Last visit {n} days ago',
    regSalonName: 'Salon name', regSalonNamePh: 'e.g. Royal Look Salon',
    regArea: 'Area', regAreaPh: 'e.g. Station Road',
    regPhone: 'Salon phone (10-digit)',
    regPassword: 'Owner password', regPasswordPh: 'Set a password for the owner panel',
    regBarbers: 'Barbers (comma separated)', regBarbersPh: 'e.g. Ramesh Kumar, Imran Khan',
    regSubmit: 'Register my salon', regSubmitting: 'Registering…',
    regDemoMsg: 'Registration needs the live backend. Connect the backend (website/config.js) and then register — your salon will appear for every customer.',
    errRegFields: 'Please fill salon name, area, 10-digit phone and owner password.',
    errRegService: 'Please add at least one service with name and price.',
    errRegFailed: 'Registration failed. Please check the details and try again.',
    footerDemo: 'Demo with sample salon data. Real salons, real location and live updates across phones come with the backend.',
    footerLive: 'Connected to the live backend. Salons, queue and reviews are real.',
    barberQueueLine: '{barber}: now serving {now} · {waiting} waiting · about {mins} min wait',
    bookBar: 'Book',
  },
  hi: {
    tabSalons: 'सैलून', tabBooking: 'मेरा नंबर', tabPanel: 'सैलून पैनल',
    addSalon: 'अपना सैलून जोड़ो',
    heroKicker: 'लाइव सैलून कतार',
    heroTitle: 'आपकी कुर्सी तैयार है। इंतज़ार छोड़ो।',
    heroSub: 'पास के सैलून का लाइव नंबर देखो, घर से अपना टोकन बुक करो, और नंबर आने पर सीधे पहुँचो।',
    searchPlaceholder: 'सैलून, इलाका या सर्विस खोजो',
    openOnly: 'सिर्फ़ खुले हुए',
    demoChip: 'सैंपल डेटा · डेमो',
    liveNow: 'अभी लाइव',
    nowServing: 'अभी चल रहा', waiting: 'इंतज़ार में', nextToken: 'अगला टोकन',
    heroQueueNote: 'घर से बुक करो — अपने नंबर से ठीक पहले सैलून पहुँचो।',
    nearbySalons: 'पास के सैलून',
    nearbySub: 'लाइव कतार, सही दाम — पैसा सैलून पर दो।',
    emptyTitle: 'कोई सैलून नहीं मिला',
    emptySub: 'दूसरा नाम, इलाका या सर्विस आज़माओ — या खोज साफ़ करो।',
    backAll: '← सभी सैलून',
    myBooking: 'मेरी बुकिंग',
    salonPanel: 'सैलून पैनल',
    panelSub: 'सैलून मालिक के लिए। Next दबाते ही हर ग्राहक को नया नंबर लाइव दिखता है।',
    addSalonTitle: 'अपना सैलून जोड़ो',
    addSalonSub: 'अपना सैलून रजिस्टर करो ताकि पास के ग्राहक आपकी लाइव कतार देखकर नंबर बुक कर सकें।',
    open: 'खुला है', closed: 'बंद है', closedNow: 'अभी बंद है',
    walkIn: 'कोई इंतज़ार में नहीं — सीधे आ जाओ',
    from: 'शुरू', directions: 'रास्ता देखो',
    sampleLocation: 'रास्ता देखो (सैंपल लोकेशन)',
    queueWaiting: 'इंतज़ार में',
    chooseService: 'सर्विस चुनो',
    chooseBarber: 'नाई चुनो',
    yourDetails: 'आपकी जानकारी',
    yourName: 'आपका नाम', yourNamePh: 'पूरा नाम लिखो',
    mobileNumber: 'मोबाइल नंबर', mobilePh: '10 अंकों का मोबाइल नंबर',
    bookMyNumber: 'मेरा नंबर बुक करो',
    salonIsClosed: 'सैलून बंद है',
    payAtSalon: 'पैसा सैलून पर दो। पहले से कोई पेमेंट नहीं।',
    aboutMinutes: 'लगभग {n} मिनट',
    reviews: 'रिव्यू',
    noReviews: 'अभी कोई रिव्यू नहीं है।',
    reviewAfterDone: 'नंबर बुक करके विज़िट पूरी करो, फिर रिव्यू लिख सकते हो।',
    errName: 'कृपया अपना नाम लिखो।',
    errPhone: 'कृपया सही 10 अंकों का मोबाइल नंबर लिखो।',
    errService: 'कृपया सर्विस चुनो।',
    noBookingYet: 'अभी कोई बुकिंग नहीं है।',
    noBookingSub: 'पास का सैलून चुनो और अपना नंबर बुक करो।',
    yourNumber: 'आपका नंबर',
    statusDone: 'हो गया। धन्यवाद!',
    statusYourTurn: 'अब आपकी बारी है। अंदर आ जाइए।',
    statusNext: 'मौजूदा ग्राहक के बाद आपकी बारी है।',
    statusAhead: 'आपसे आगे {n} लोग हैं।',
    statusCancelled: 'यह बुकिंग रद्द हो गई है।',
    peopleAhead: 'आगे कितने लोग',
    estimatedWait: 'अंदाज़न इंतज़ार',
    aboutWait: 'लगभग {n} मिनट',
    salonPhone: 'सैलून का फ़ोन',
    payment: 'पेमेंट', payAtSalonShort: 'सैलून पर दो',
    cancelBooking: 'बुकिंग रद्द करो', clearBooking: 'बुकिंग हटाओ',
    cancelling: 'रद्द हो रही है…',
    alertTitle: 'आपका नंबर पास आ गया!',
    alertBody: '{salon} में आपसे आगे सिर्फ़ {n} हैं। कृपया अभी सैलून पहुँचो।',
    alertBodyTurn: '{salon} में आपकी बारी आ गई है। अंदर आ जाइए।',
    notifyTitle: 'Haircutting — आपका नंबर पास है',
    waSalon: 'सैलून को WhatsApp करो',
    waNote: 'WhatsApp तैयार मैसेज के साथ खुलेगा — भेजना आपको दबाना होगा। अपने आप कुछ नहीं जाता।',
    upiAdvance: '₹20 टोकन एडवांस UPI से दो',
    upiNote: 'वैकल्पिक है। पेमेंट के बाद सैलून पर दिखा दो — कन्फर्म सैलून करेगा। या सीधे सैलून पर ही पैसा दो।',
    howWas: 'आपका हेयरकट कैसा रहा?',
    writeReview: 'रिव्यू लिखो',
    reviewPh: 'आपका हेयरकट कैसा रहा?',
    submitReview: 'रिव्यू भेजो',
    thanksReview: 'रिव्यू के लिए धन्यवाद।',
    errStars: 'पहले स्टार चुनो।',
    errReviewText: 'अपनी विज़िट के बारे में कुछ शब्द लिखो।',
    ownerLogin: 'मालिक लॉगिन',
    ownerLoginSub: 'अपनी सैलून कतार संभालने के लिए लॉगिन करो।',
    username: 'यूज़रनेम', usernamePh: 'सैलून यूज़रनेम',
    password: 'पासवर्ड', passwordPh: 'पासवर्ड',
    login: 'लॉगिन करो', logout: 'लॉगआउट',
    errLoginFields: 'कृपया यूज़रनेम और पासवर्ड लिखो।',
    errLoginWrong: 'यूज़रनेम या पासवर्ड गलत है। फिर कोशिश करो।',
    loggedInAs: 'लॉगिन है',
    salonIsOpen: 'सैलून खुला है', salonIsClosedToggle: 'सैलून बंद है',
    lastToken: 'आखिरी टोकन',
    nextHint: 'मौजूदा ग्राहक हो जाए तो NEXT दबाओ।',
    nextHintEmpty: 'अभी कोई इंतज़ार में नहीं है।',
    nextHintClosed: 'कतार शुरू करने के लिए सैलून खोलो।',
    bookings: 'बुकिंग',
    noBookings: 'इस सैलून की अभी कोई बुकिंग नहीं है।',
    skip: 'छोड़ो', noShow: 'नहीं आया',
    waCustomer: 'WhatsApp',
    waOwnerNote: 'WhatsApp ग्राहक के लिए तैयार मैसेज के साथ खुलेगा — भेजना आपको दबाना होगा। अपने आप कुछ नहीं जाता।',
    statusWaiting: 'इंतज़ार में', statusDoneChip: 'हो गया', statusNoShow: 'नहीं आया',
    statusCancelledChip: 'रद्द', statusSkipped: 'छोड़ा गया',
    barberQueues: 'नाई अनुसार कतार',
    editSalon: 'सैलून बदलो',
    editSalonSub: 'सर्विस, दाम, समय, खुला/बंद और UPI ID।',
    openingTime: 'खुलने का समय', closingTime: 'बंद होने का समय',
    upiId: 'UPI ID (वैकल्पिक)', upiIdPh: 'yourname@upi',
    services: 'सर्विस',
    serviceName: 'सर्विस का नाम', price: 'दाम ₹', minutes: 'मिनट',
    addServiceRow: '+ सर्विस जोड़ो',
    saveChanges: 'बदलाव सेव करो', saving: 'सेव हो रहा है…',
    savedOk: 'सेव हो गया।',
    savedDemo: 'इस डिवाइस पर सेव हुआ (डेमो मोड)। सबके लिए सेव करने को बैकएंड जोड़ो।',
    errSave: 'सेव नहीं हुआ। फिर कोशिश करो।',
    report: 'आज की रिपोर्ट',
    reportSub: 'आपके सैलून के लाइव आंकड़े।',
    reportDemoNote: 'डेमो मोड: ये आंकड़े इस डिवाइस पर हुई बुकिंग से बने हैं।',
    statTotal: 'आज कुल', statDone: 'हो गए', statNoShow: 'नहीं आए',
    statCancelled: 'रद्द', statEarnings: 'अंदाज़न कमाई',
    statBusyHour: 'सबसे व्यस्त घंटा', statRepeat: 'दोबारा आए ग्राहक',
    repeatReminders: 'दोबारा बुलाने की सूची',
    repeatSub: 'जो ग्राहक 25+ दिन से नहीं आए। उन्हें प्यार से WhatsApp करो।',
    noRepeat: 'अभी कोई रिमाइंडर नहीं है।',
    lastVisitDays: 'आखिरी विज़िट {n} दिन पहले',
    regSalonName: 'सैलून का नाम', regSalonNamePh: 'जैसे Royal Look Salon',
    regArea: 'इलाका', regAreaPh: 'जैसे Station Road',
    regPhone: 'सैलून का फ़ोन (10 अंक)',
    regPassword: 'मालिक का पासवर्ड', regPasswordPh: 'मालिक पैनल के लिए पासवर्ड रखो',
    regBarbers: 'नाई (कॉमा से अलग करो)', regBarbersPh: 'जैसे Ramesh Kumar, Imran Khan',
    regSubmit: 'मेरा सैलून रजिस्टर करो', regSubmitting: 'रजिस्टर हो रहा है…',
    regDemoMsg: 'रजिस्ट्रेशन के लिए लाइव बैकएंड चाहिए। बैकएंड जोड़ो (website/config.js) फिर रजिस्टर करो — आपका सैलून हर ग्राहक को दिखेगा।',
    errRegFields: 'कृपया सैलून का नाम, इलाका, 10 अंकों का फ़ोन और मालिक पासवर्ड भरो।',
    errRegService: 'कृपया नाम और दाम के साथ कम से कम एक सर्विस जोड़ो।',
    errRegFailed: 'रजिस्ट्रेशन नहीं हुआ। जानकारी जाँचकर फिर कोशिश करो।',
    footerDemo: 'सैंपल सैलून डेटा के साथ डेमो। असली सैलून, असली लोकेशन और फ़ोन-से-फ़ोन लाइव अपडेट बैकएंड के साथ आएंगे।',
    footerLive: 'लाइव बैकएंड से जुड़ा है। सैलून, कतार और रिव्यू असली हैं।',
    barberQueueLine: '{barber}: अभी {now} चल रहा · {waiting} इंतज़ार में · लगभग {mins} मिनट लगेंगे',
    bookBar: 'बुक करो',
  },
};

function t(key, vars) {
  let text = (STRINGS[lang] && STRINGS[lang][key]) || STRINGS.en[key] || key;
  if (vars) {
    for (const name of Object.keys(vars)) {
      text = text.split('{' + name + '}').join(String(vars[name]));
    }
  }
  return text;
}

function applyStaticStrings() {
  document.documentElement.lang = lang === 'hi' ? 'hi' : 'en';
  document.querySelectorAll('[data-i18n]').forEach((el) => {
    el.textContent = t(el.dataset.i18n);
  });
  document.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
    el.placeholder = t(el.dataset.i18nPlaceholder);
  });
  document.querySelectorAll('.lang-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.lang === lang);
  });
}

// ---------------------------------------------------------------------------
// Sample demo data. This is not real salon data — a backend with real
// salons, real location and live updates is the next step.
// lat/lng are approximate sample locations, not real salon addresses.
// ---------------------------------------------------------------------------
const sampleSalons = [
  {
    id: 'royal-look', name: 'Royal Look Salon', area: 'Station Road',
    distanceKm: 0.4, rating: 4.6, reviewCount: 212, phone: '+91 98765 43210',
    isOpen: true, currentNumber: 7, lastToken: 11,
    openTime: '10:00', closeTime: '21:00',
    lat: 25.5941, lng: 85.1376, photoUrl: '', upiId: 'royallook@upi',
    barbers: ['Ramesh Kumar', 'Imran Khan', 'Sunil Verma'],
    barberQueues: [
      { barber: 'Ramesh Kumar', nowServing: 4, waiting: 2, nextToken: 7 },
      { barber: 'Imran Khan', nowServing: 3, waiting: 1, nextToken: 5 },
      { barber: 'Sunil Verma', nowServing: 2, waiting: 0, nextToken: 3 },
    ],
    services: [
      { name: 'Haircut', price: 150, minutes: 20 },
      { name: 'Beard Trim', price: 80, minutes: 10 },
      { name: 'Haircut + Beard', price: 200, minutes: 30 },
      { name: 'Hair Colour', price: 499, minutes: 45 },
    ],
    reviews: [
      { name: 'Amit', stars: 5, text: 'Best haircut on Station Road. Ramesh bhaiya understands the style I want.' },
      { name: 'Vikash', stars: 4, text: 'Good service, fair price. A little wait on Sundays.' },
    ],
  },
  {
    id: 'style-point', name: 'Style Point', area: 'Main Market',
    distanceKm: 0.8, rating: 4.3, reviewCount: 148, phone: '+91 98765 43211',
    isOpen: true, currentNumber: 3, lastToken: 5,
    openTime: '09:30', closeTime: '21:30',
    lat: 25.5982, lng: 85.1410, photoUrl: '', upiId: '',
    barbers: ['Arjun Singh', 'Mohd. Salim'],
    barberQueues: [],
    services: [
      { name: 'Haircut', price: 120, minutes: 20 },
      { name: 'Beard Trim', price: 60, minutes: 10 },
      { name: 'Facial', price: 399, minutes: 40 },
    ],
    reviews: [
      { name: 'Rohit', stars: 4, text: 'Clean shop, quick service. Facial is worth it.' },
      { name: 'Sanjay', stars: 5, text: 'Arjun gives a neat haircut every time.' },
    ],
  },
  {
    id: 'new-fashion', name: 'New Fashion Hair Dresser', area: 'Bus Stand Road',
    distanceKm: 1.2, rating: 4.1, reviewCount: 96, phone: '+91 98765 43212',
    isOpen: true, currentNumber: 12, lastToken: 12,
    openTime: '09:00', closeTime: '20:00',
    lat: 25.5905, lng: 85.1298, photoUrl: '', upiId: '',
    barbers: ['Prakash Jha', 'Deepak Yadav', 'Anil Sharma'],
    barberQueues: [],
    services: [
      { name: 'Haircut', price: 100, minutes: 15 },
      { name: 'Beard Trim', price: 50, minutes: 10 },
      { name: 'Head Massage', price: 150, minutes: 20 },
    ],
    reviews: [
      { name: 'Manoj', stars: 4, text: 'Cheap and decent. Head massage is relaxing.' },
    ],
  },
  {
    id: 'classic-cuts', name: 'Classic Cuts', area: 'College Road',
    distanceKm: 1.6, rating: 4.8, reviewCount: 324, phone: '+91 98765 43213',
    isOpen: false, currentNumber: 0, lastToken: 0,
    openTime: '10:00', closeTime: '20:30',
    lat: 25.6010, lng: 85.1455, photoUrl: '', upiId: '',
    barbers: ['Rajesh Gupta', 'Karan Mehta'],
    barberQueues: [],
    services: [
      { name: 'Haircut', price: 180, minutes: 25 },
      { name: 'Beard Trim', price: 100, minutes: 10 },
      { name: 'Hair Spa', price: 599, minutes: 50 },
    ],
    reviews: [
      { name: 'Aditya', stars: 5, text: 'Premium feel, best hair spa in the area.' },
      { name: 'Nikhil', stars: 5, text: 'Rajesh is a master. Worth every rupee.' },
    ],
  },
  {
    id: 'smart-look', name: 'Smart Look Salon', area: 'Cinema Road',
    distanceKm: 2.1, rating: 4.4, reviewCount: 187, phone: '+91 98765 43214',
    isOpen: true, currentNumber: 5, lastToken: 9,
    openTime: '10:00', closeTime: '21:00',
    lat: 25.5968, lng: 85.1332, photoUrl: '', upiId: '',
    barbers: ['Vivek Tiwari', 'Suresh Prasad', 'Rahul Verma'],
    barberQueues: [],
    services: [
      { name: 'Haircut', price: 140, minutes: 20 },
      { name: 'Beard Trim', price: 70, minutes: 10 },
      { name: 'Haircut + Beard', price: 190, minutes: 30 },
    ],
    reviews: [
      { name: 'Pawan', stars: 4, text: 'Good haircut, no long wait in the morning.' },
    ],
  },
  {
    id: 'golden-scissors', name: 'Golden Scissors', area: 'Old Town',
    distanceKm: 2.8, rating: 3.9, reviewCount: 74, phone: '+91 98765 43215',
    isOpen: false, currentNumber: 0, lastToken: 0,
    openTime: '09:00', closeTime: '19:30',
    lat: 25.5880, lng: 85.1501, photoUrl: '', upiId: '',
    barbers: ['Harish Chandra', 'Nitesh Kumar'],
    barberQueues: [],
    services: [
      { name: 'Haircut', price: 90, minutes: 15 },
      { name: 'Beard Trim', price: 50, minutes: 10 },
    ],
    reviews: [
      { name: 'Gaurav', stars: 4, text: 'Old shop, honest prices.' },
    ],
  },
];

let salons = sampleSalons;
let booking = null; // { id, salonId, serviceName, token, customerName, customerPhone, barber, status, createdAt }
let ratingGiven = false;
let selectedSalonId = null;
let selectedServiceName = null;
let selectedBarber = null;
let reviewStars = 0;
let owner = null; // { salonId, token } after login
let localBookings = []; // demo-mode bookings, newest first
let panelBookings = []; // bookings shown in the owner panel
let ownerReport = null; // report from backend, when connected
let currentView = 'salons';
let notifiedForBookingId = null; // browser Notification sent once per booking
let listLoading = true;

const $ = (id) => document.getElementById(id);

function esc(value) {
  return String(value == null ? '' : value)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

// ---------------------------------------------------------------------------
// Backend helpers
// ---------------------------------------------------------------------------
async function apiRequest(method, path, body, token) {
  const headers = {};
  if (body != null) headers['Content-Type'] = 'application/json';
  if (token) headers.Authorization = 'Bearer ' + token;
  const res = await fetch(API_BASE_URL + path, {
    method, headers, body: body != null ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) throw new Error('Request failed: ' + res.status);
  const text = await res.text();
  return text ? JSON.parse(text) : {};
}
const apiGet = (path, token) => apiRequest('GET', path, null, token);
const apiPost = (path, body, token) => apiRequest('POST', path, body || {}, token);
const apiPut = (path, body, token) => apiRequest('PUT', path, body || {}, token);

const liveBackend = () => Boolean(API_BASE_URL && backendConnected);

// The API may use snake_case; normalise a salon object to the shape the
// site uses. Missing fields fall back to sensible defaults.
function normaliseSalon(s) {
  return {
    id: s.id,
    name: s.name || 'Salon',
    area: s.area || '',
    distanceKm: s.distance_km != null ? s.distance_km : (s.distanceKm || 0),
    rating: s.rating || 0,
    reviewCount: s.review_count != null ? s.review_count : (s.reviewCount || 0),
    phone: s.phone || '',
    isOpen: s.is_open != null ? s.is_open : !!s.isOpen,
    currentNumber: s.current_number != null ? s.current_number : (s.currentNumber || 0),
    lastToken: s.last_token != null ? s.last_token : (s.lastToken || 0),
    openTime: s.open_time || s.openTime || '10:00',
    closeTime: s.close_time || s.closeTime || '21:00',
    lat: s.lat != null ? s.lat : (s.latitude != null ? s.latitude : null),
    lng: s.lng != null ? s.lng : (s.longitude != null ? s.longitude : null),
    photoUrl: s.photo_url || s.photoUrl || '',
    upiId: s.upi_id || s.upiId || '',
    barbers: (s.barbers || []).map((b) => typeof b === 'string' ? b : b.name),
    barberQueues: (s.barber_queues || s.barberQueues || []).map((q) => ({
      barber: q.barber || q.barber_name || q.name || '',
      nowServing: q.now_serving != null ? q.now_serving : (q.nowServing || 0),
      waiting: q.waiting || 0,
      nextToken: q.next_token != null ? q.next_token : (q.nextToken || 0),
    })),
    services: (s.services || []).map((svc) => ({
      name: svc.name, price: svc.price, minutes: svc.minutes,
    })),
    reviews: (s.reviews || []).map((r) => ({
      name: r.name || 'Guest', stars: r.stars, text: r.text || '',
    })),
  };
}

function normaliseBooking(b, salonId) {
  return {
    id: b.id,
    salonId: b.salon_id || salonId,
    serviceName: b.service_name || b.serviceName || '',
    token: b.token,
    customerName: b.customer_name || b.customerName || 'Guest',
    customerPhone: b.customer_phone || b.customerPhone || '',
    barber: b.barber || '',
    status: b.status || 'waiting',
    createdAt: b.created_at || b.createdAt || null,
  };
}

// Load salons from the backend when configured. On any failure, keep the
// local sample data and show the demo chip.
async function loadSalons() {
  if (!API_BASE_URL) { updateBackendNote(); return; }
  try {
    const data = await apiGet('/api/salons');
    const list = Array.isArray(data) ? data : (data.salons || []);
    if (!list.length) throw new Error('Empty salon list');
    salons = list.map(normaliseSalon);
    backendConnected = true;
    backendFailed = false;
  } catch (err) {
    backendConnected = false;
    backendFailed = true;
    salons = sampleSalons;
  }
  updateBackendNote();
}

function updateBackendNote() {
  const chip = $('demo-note');
  if (chip) chip.hidden = backendConnected;
  const footer = $('footer-note');
  if (footer) footer.textContent = backendConnected ? t('footerLive') : t('footerDemo');
}

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------
function salonById(id) {
  return salons.find((s) => String(s.id) === String(id));
}

function waiting(salon) {
  if (!salon.isOpen || salon.currentNumber === 0) return 0;
  return Math.max(0, salon.lastToken - salon.currentNumber);
}

function queueEmpty(salon) {
  return !salon.isOpen || salon.currentNumber === 0 ||
    salon.currentNumber > salon.lastToken;
}

// Barber-wise queue for one barber, when the backend sends it.
function barberQueue(salon, barberName) {
  if (!salon || !salon.barberQueues || !barberName) return null;
  return salon.barberQueues.find((q) => q.barber === barberName) || null;
}

function badge(salon) {
  return '<span class="badge ' + (salon.isOpen ? 'open' : 'closed') + '">' +
    (salon.isOpen ? t('open') : t('closed')) + '</span>';
}

function ratingBadge(salon) {
  return '<span class="badge rating-badge">&#9733; ' + salon.rating.toFixed(1) +
    ' (' + salon.reviewCount + ')</span>';
}

// "10:00" (24h) -> "10:00 AM"
function formatTime(time24) {
  const parts = String(time24).split(':');
  const h24 = Number(parts[0]);
  const mins = String(parts[1] || '00').padStart(2, '0');
  const period = h24 >= 12 ? 'PM' : 'AM';
  const h12 = h24 % 12 || 12;
  return h12 + ':' + mins + ' ' + period;
}

function hoursText(salon) {
  return formatTime(salon.openTime) + ' – ' + formatTime(salon.closeTime);
}

function mapsUrl(salon) {
  if (salon.lat == null || salon.lng == null) return null;
  return 'https://www.google.com/maps?q=' + salon.lat + ',' + salon.lng;
}

// Deterministic premium cover gradient per salon (no fake photo URLs).
const COVER_GRADIENTS = [
  'linear-gradient(150deg, #3a2c1c, #17140f 70%)',
  'linear-gradient(150deg, #4a3418, #211a10 70%)',
  'linear-gradient(150deg, #2e2a24, #141210 70%)',
  'linear-gradient(150deg, #513a1e, #241a0e 70%)',
  'linear-gradient(150deg, #33302a, #171512 70%)',
  'linear-gradient(150deg, #43301c, #1c150d 70%)',
];
function coverGradient(salon) {
  let hash = 0;
  const key = String(salon.id || salon.name);
  for (let i = 0; i < key.length; i++) hash = (hash * 31 + key.charCodeAt(i)) >>> 0;
  return COVER_GRADIENTS[hash % COVER_GRADIENTS.length];
}

// Cover area: real photo when the salon has one, else gradient + big initial.
function coverHtml(salon, extraClass) {
  const inner = salon.photoUrl
    ? '<img src="' + esc(salon.photoUrl) + '" alt="' + esc(salon.name) + '">'
    : '<span class="initial" aria-hidden="true">' + esc(salon.name.charAt(0)) + '</span>';
  return '<div class="cover ' + (extraClass || '') + '" style="background:' +
    coverGradient(salon) + '">' + inner +
    '<div class="cover-badges">' + badge(salon) + ratingBadge(salon) + '</div></div>';
}

function starsText(stars) {
  let out = '';
  for (let i = 1; i <= 5; i++) out += i <= stars ? '&#9733;' : '&#9734;';
  return out;
}

// 10-digit Indian mobile, accepting a leading 91 / +91.
function cleanPhone(raw) {
  let phone = String(raw || '').replace(/\D/g, '');
  if (phone.length === 12 && phone.startsWith('91')) phone = phone.slice(2);
  if (phone.length === 11 && phone.startsWith('0')) phone = phone.slice(1);
  return phone;
}
const validPhone = (raw) => /^[6-9]\d{9}$/.test(cleanPhone(raw));

// WhatsApp deep link (opens WhatsApp with a ready message; user presses send).
function waLink(phone, message) {
  const digits = cleanPhone(phone);
  if (digits.length !== 10) return null;
  return 'https://wa.me/91' + digits + '?text=' + encodeURIComponent(message);
}

function showView(name) {
  currentView = name;
  for (const view of ['salons', 'detail', 'booking', 'panel', 'register']) {
    $('view-' + view).hidden = view !== name;
  }
  document.querySelectorAll('.tab').forEach((tab) => {
    tab.classList.toggle('active', tab.dataset.view === name);
  });
  window.scrollTo({ top: 0, behavior: 'smooth' });
}

// Keep typed form values across re-renders (live polling, language switch).
function captureFormValues(root) {
  const values = {};
  if (!root) return values;
  root.querySelectorAll('input[id], textarea[id], select[id]').forEach((field) => {
    values[field.id] = field.type === 'checkbox' ? field.checked : field.value;
  });
  return values;
}
function restoreFormValues(values) {
  for (const id of Object.keys(values)) {
    const field = $(id);
    if (!field) continue;
    if (field.type === 'checkbox') field.checked = values[id];
    else field.value = values[id];
  }
}
function userIsTyping() {
  const el = document.activeElement;
  return el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' ||
    el.tagName === 'SELECT');
}

// ---------------------------------------------------------------------------
// Hero live-queue glass card + salon list
// ---------------------------------------------------------------------------
function renderHeroQueue() {
  const el = $('hero-queue');
  if (!el) return;
  const open = salons.filter((s) => s.isOpen && !queueEmpty(s))
    .sort((a, b) => a.distanceKm - b.distanceKm);
  const salon = open[0] || salons.find((s) => s.isOpen) || salons[0];
  if (!salon) { el.innerHTML = ''; return; }
  el.innerHTML =
    '<div class="hq-label"><span class="live-dot"></span>' + t('liveNow') + '</div>' +
    '<div class="hq-salon">' + esc(salon.name) + '</div>' +
    '<div class="hq-area">' + esc(salon.area) + ' · ' + salon.distanceKm.toFixed(1) +
      ' km · ' + hoursText(salon) + '</div>' +
    '<div class="hq-numbers">' +
      '<div><div class="value gold">' + (queueEmpty(salon) ? '—' : salon.currentNumber) +
        '</div><div class="label">' + t('nowServing') + '</div></div>' +
      '<div><div class="value">' + waiting(salon) +
        '</div><div class="label">' + t('waiting') + '</div></div>' +
      '<div><div class="value">' + (salon.isOpen ? salon.lastToken + 1 : '—') +
        '</div><div class="label">' + t('nextToken') + '</div></div>' +
    '</div>' +
    '<p class="hq-note">' + t('heroQueueNote') + '</p>';
}

function queueLineHtml(salon) {
  if (!salon.isOpen) {
    return '<div class="queue-line quiet"><div class="q-num">—</div>' +
      '<div class="q-text"><strong>' + t('closedNow') + '</strong>' +
      '<span>' + hoursText(salon) + '</span></div></div>';
  }
  if (queueEmpty(salon)) {
    return '<div class="queue-line quiet"><div class="q-num">&#10003;</div>' +
      '<div class="q-text"><strong>' + t('walkIn') + '</strong>' +
      '<span>' + t('nextToken') + ' ' + (salon.lastToken + 1) + '</span></div></div>';
  }
  return '<div class="queue-line"><div class="q-num">' + salon.currentNumber + '</div>' +
    '<div class="q-text"><strong>' + t('nowServing') + ' ' + salon.currentNumber +
    '</strong><span>' + waiting(salon) + ' ' + t('queueWaiting') + ' · ' +
    t('nextToken') + ' ' + (salon.lastToken + 1) + '</span></div></div>';
}

function skeletonHtml() {
  let cards = '';
  for (let i = 0; i < 6; i++) {
    cards += '<div class="card skeleton-card">' +
      '<div class="skeleton skeleton-cover"></div>' +
      '<div class="skeleton skeleton-line mid"></div>' +
      '<div class="skeleton skeleton-line short"></div>' +
      '<div class="skeleton skeleton-line"></div></div>';
  }
  return cards;
}

function renderList() {
  renderHeroQueue();
  const listEl = $('salon-list');
  if (listLoading) {
    $('empty-list').hidden = true;
    listEl.innerHTML = skeletonHtml();
    return;
  }
  const query = $('search').value.trim().toLowerCase();
  const openOnly = $('open-only').checked;
  const list = salons
    .filter((salon) => {
      if (openOnly && !salon.isOpen) return false;
      if (!query) return true;
      return salon.name.toLowerCase().includes(query) ||
        salon.area.toLowerCase().includes(query) ||
        salon.services.some((s) => s.name.toLowerCase().includes(query));
    })
    .sort((a, b) => a.distanceKm - b.distanceKm);

  $('empty-list').hidden = list.length > 0;
  listEl.innerHTML = list.map((salon) => {
    const cheapest = salon.services.length
      ? Math.min(...salon.services.map((s) => s.price)) : 0;
    const directions = mapsUrl(salon);
    return '<article class="card salon-card" tabindex="0" data-salon="' + esc(salon.id) + '">' +
      coverHtml(salon) +
      '<div class="card-body">' +
        '<h2>' + esc(salon.name) + '</h2>' +
        '<div class="row"><span class="meta">' + esc(salon.area) + ' · ' +
          salon.distanceKm.toFixed(1) + ' km</span>' +
          '<span class="price">' + t('from') + ' &#8377;' + cheapest + '</span></div>' +
        '<div class="row"><span class="meta">' + esc(salon.phone) + ' · ' +
          hoursText(salon) + '</span>' +
          (directions
            ? '<a class="directions" href="' + directions + '" target="_blank" rel="noopener">' + t('directions') + '</a>'
            : '') +
        '</div>' +
        queueLineHtml(salon) +
      '</div></article>';
  }).join('');

  document.querySelectorAll('[data-salon]').forEach((el) => {
    el.addEventListener('click', (event) => {
      if (event.target.closest('a')) return;
      openDetail(el.dataset.salon);
    });
    el.addEventListener('keydown', (event) => {
      if (event.key === 'Enter') openDetail(el.dataset.salon);
    });
  });
}

function statsHtml(nowServing, waitingCount, nextToken, thirdLabel) {
  return '<div class="stats">' +
    '<div><div class="value gold">' + nowServing + '</div>' +
      '<div class="label">' + t('nowServing') + '</div></div>' +
    '<div><div class="value">' + waitingCount + '</div>' +
      '<div class="label">' + t('waiting') + '</div></div>' +
    '<div><div class="value">' + nextToken + '</div>' +
      '<div class="label">' + t(thirdLabel || 'nextToken') + '</div></div>' +
    '</div>';
}

// Stats for the chosen barber when barber-wise queue exists, else salon-level.
function detailStatsHtml(salon) {
  const bq = barberQueue(salon, selectedBarber);
  if (bq && salon.isOpen) {
    const service = salon.services.find((s) => s.name === selectedServiceName) ||
      salon.services[0];
    const mins = service ? (bq.waiting + 1) * service.minutes : 0;
    return statsHtml(bq.nowServing || '—', bq.waiting, bq.nextToken || '—') +
      '<p class="barber-queue-note"><strong>' +
      t('barberQueueLine', {
        barber: esc(bq.barber), now: bq.nowServing,
        waiting: bq.waiting, mins,
      }) + '</strong></p>';
  }
  return statsHtml(
    queueEmpty(salon) ? '—' : salon.currentNumber,
    waiting(salon),
    salon.isOpen ? salon.lastToken + 1 : '—');
}

// ---------------------------------------------------------------------------
// Salon detail + booking form + reviews
// ---------------------------------------------------------------------------
function openDetail(id) {
  selectedSalonId = id;
  const salon = salonById(id);
  if (!salon) return;
  selectedServiceName = salon.services[0] ? salon.services[0].name : '';
  selectedBarber = salon.barbers[0] || '';
  reviewStars = 0;
  renderDetail();
  showView('detail');
  loadReviews(id);
}

async function loadReviews(salonId) {
  if (!liveBackend()) return;
  try {
    const data = await apiGet('/api/salons/' + salonId + '/reviews');
    const list = Array.isArray(data) ? data : (data.reviews || []);
    const salon = salonById(salonId);
    if (salon && list.length) {
      salon.reviews = list.map((r) => ({
        name: r.name || 'Guest', stars: r.stars, text: r.text || '',
      }));
      if (String(selectedSalonId) === String(salonId) && currentView === 'detail') {
        renderDetail();
      }
    }
  } catch (err) {
    // Keep the local reviews; the page still works.
  }
}

function renderDetail() {
  const salon = salonById(selectedSalonId);
  if (!salon) return;
  const keep = captureFormValues($('detail'));
  const directions = mapsUrl(salon);
  const service = salon.services.find((s) => s.name === selectedServiceName) ||
    salon.services[0];

  $('detail').innerHTML =
    '<div class="detail-cover" style="background:' + coverGradient(salon) + '">' +
      (salon.photoUrl
        ? '<img src="' + esc(salon.photoUrl) + '" alt="' + esc(salon.name) + '">'
        : '<span class="initial" aria-hidden="true">' + esc(salon.name.charAt(0)) + '</span>') +
      '<div class="detail-cover-text">' + badge(salon) + ' ' + ratingBadge(salon) +
        '<h1>' + esc(salon.name) + '</h1>' +
        '<div class="meta">' + esc(salon.area) + ' · ' + salon.distanceKm.toFixed(1) +
          ' km · ' + hoursText(salon) + '<br>' +
          '<a href="tel:' + esc(salon.phone.replace(/ /g, '')) + '">' + esc(salon.phone) + '</a>' +
          (directions
            ? ' · <a href="' + directions + '" target="_blank" rel="noopener">' +
              (backendConnected ? t('directions') : t('sampleLocation')) + '</a>'
            : '') +
        '</div></div></div>' +
    '<div class="detail-grid">' +
      '<div class="detail-main">' +
        detailStatsHtml(salon) +
        '<h2>' + t('chooseService') + '</h2>' +
        salon.services.map((svc) =>
          '<button class="card service' +
            (svc.name === selectedServiceName ? ' selected' : '') +
            '" type="button" data-service="' + esc(svc.name) + '">' +
            '<span><span class="name">' + esc(svc.name) + '</span>' +
            '<div class="mins">' + t('aboutMinutes', { n: svc.minutes }) + '</div></span>' +
            '<span class="price">&#8377;' + svc.price + '</span></button>'
        ).join('') +
        '<h2>' + t('chooseBarber') + '</h2>' +
        '<div class="chips">' + salon.barbers.map((barber) =>
          '<button class="chip' + (barber === selectedBarber ? ' active' : '') +
          '" type="button" data-barber="' + esc(barber) + '">' + esc(barber) + '</button>'
        ).join('') + '</div>' +
        '<h2>' + t('reviews') + '</h2>' +
        '<div id="reviews">' + reviewsHtml(salon) + '</div>' +
        '<p class="note" style="text-align:left">' + t('reviewAfterDone') + '</p>' +
      '</div>' +
      '<div class="detail-side" id="booking-form">' +
        '<div class="card">' +
          '<h2>' + t('yourDetails') + '</h2>' +
          '<div class="form">' +
            '<label>' + t('yourName') +
              '<input id="cust-name" type="text" placeholder="' + t('yourNamePh') +
              '" autocomplete="name"></label>' +
            '<label>' + t('mobileNumber') +
              '<input id="cust-phone" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
              t('mobilePh') + '" autocomplete="tel"></label>' +
          '</div>' +
          '<p id="book-error" class="error" hidden></p>' +
          '<button id="book" class="primary" type="button" style="margin-top:16px"' +
            (salon.isOpen ? '' : ' disabled') + '>' +
            (salon.isOpen ? t('bookMyNumber') : t('salonIsClosed')) + '</button>' +
          '<p class="note">' + t('payAtSalon') + '</p>' +
        '</div>' +
      '</div>' +
    '</div>' +
    '<div class="detail-spacer"></div>' +
    '<div class="sticky-book-bar">' +
      '<div><div class="sb-price">&#8377;' + (service ? service.price : 0) + '</div>' +
      '<div class="sb-service">' + esc(service ? service.name : '') + '</div></div>' +
      '<button id="sticky-book" type="button"' + (salon.isOpen ? '' : ' disabled') + '>' +
        t('bookBar') + '</button>' +
    '</div>';

  restoreFormValues(keep);
  document.querySelectorAll('[data-service]').forEach((el) => {
    el.addEventListener('click', () => {
      selectedServiceName = el.dataset.service;
      renderDetail();
    });
  });
  document.querySelectorAll('[data-barber]').forEach((el) => {
    el.addEventListener('click', () => {
      selectedBarber = el.dataset.barber;
      renderDetail();
    });
  });
  const bookBtn = $('book');
  if (bookBtn) bookBtn.addEventListener('click', book);
  const stickyBtn = $('sticky-book');
  if (stickyBtn) {
    stickyBtn.addEventListener('click', () => {
      $('booking-form').scrollIntoView({ behavior: 'smooth', block: 'center' });
      const nameField = $('cust-name');
      if (nameField) setTimeout(() => nameField.focus({ preventScroll: true }), 450);
    });
  }
}

function reviewsHtml(salon) {
  if (!salon.reviews || !salon.reviews.length) {
    return '<p class="empty-sub">' + t('noReviews') + '</p>';
  }
  return salon.reviews.map((review) =>
    '<div class="card review">' +
      '<div class="row" style="margin-top:0"><strong>' + esc(review.name) + '</strong>' +
        '<span class="rating"><span class="star">' + starsText(review.stars) +
        '</span></span></div>' +
      '<p>' + esc(review.text) + '</p>' +
    '</div>'
  ).join('');
}

function showError(id, message) {
  const el = $(id);
  if (!el) return;
  el.textContent = message;
  el.hidden = false;
}

async function book() {
  const salon = salonById(selectedSalonId);
  if (!salon || !salon.isOpen) return;

  const name = $('cust-name').value.trim();
  const phone = cleanPhone($('cust-phone').value);

  if (!name) { showError('book-error', t('errName')); return; }
  if (!validPhone(phone)) { showError('book-error', t('errPhone')); return; }
  if (!selectedServiceName) { showError('book-error', t('errService')); return; }

  const payload = {
    salon_id: salon.id,
    service_name: selectedServiceName,
    barber: selectedBarber || '',
    customer_name: name,
    customer_phone: phone,
  };

  let token = null;
  let bookingId = null;
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/bookings', payload);
      const created = data.booking || data;
      token = created.token;
      bookingId = created.id != null ? created.id : null;
    } catch (err) {
      backendFailed = true;
      updateBackendNote();
    }
  }
  if (token == null) {
    // Demo mode: token from the chosen barber's queue when present.
    const bq = barberQueue(salon, selectedBarber);
    if (bq) {
      token = bq.nextToken;
      bq.nextToken += 1;
      bq.waiting += 1;
      salon.lastToken += 1;
    } else {
      salon.lastToken += 1;
      if (salon.currentNumber === 0) salon.currentNumber = salon.lastToken;
      token = salon.lastToken;
    }
    bookingId = 'local-' + salon.id + '-' + token + '-' + Date.now();
  }

  booking = {
    id: bookingId,
    salonId: salon.id,
    serviceName: selectedServiceName,
    token,
    customerName: name,
    customerPhone: phone,
    barber: selectedBarber || '',
    status: 'waiting',
    createdAt: new Date().toISOString(),
  };
  localBookings.unshift({ ...booking });
  ratingGiven = false;
  reviewStars = 0;
  notifiedForBookingId = null;
  askNotificationPermission();
  renderAll();
  showView('booking');
  if (liveBackend()) loadSalons().then(renderAll);
}

// ---------------------------------------------------------------------------
// My booking — live status, cancel, WhatsApp, UPI advance, review when done
// ---------------------------------------------------------------------------
function bookingQueue(salon) {
  // Barber-wise numbers when available, else salon-level.
  const bq = booking ? barberQueue(salon, booking.barber) : null;
  if (bq) return { nowServing: bq.nowServing, waiting: bq.waiting };
  return { nowServing: salon.currentNumber, waiting: waiting(salon) };
}

function peopleAhead() {
  if (!booking) return 0;
  const salon = salonById(booking.salonId);
  if (!salon) return 0;
  const q = bookingQueue(salon);
  // Nobody serving yet (barber queue just started): waiting includes me.
  if (!q.nowServing) return Math.max(0, (q.waiting || 1) - 1);
  return Math.max(0, booking.token - q.nowServing - 1);
}

function isMyTurn() {
  if (!booking || booking.status === 'cancelled') return false;
  const salon = salonById(booking.salonId);
  return salon && bookingQueue(salon).nowServing === booking.token;
}

function isDone() {
  if (!booking) return false;
  if (booking.status === 'done') return true;
  const salon = salonById(booking.salonId);
  return salon && bookingQueue(salon).nowServing > booking.token;
}

function estimatedWait() {
  if (!booking || isMyTurn() || isDone()) return 0;
  const salon = salonById(booking.salonId);
  const service = salon.services.find((s) => s.name === booking.serviceName) ||
    salon.services[0];
  return service ? (peopleAhead() + 1) * service.minutes : 0;
}

function askNotificationPermission() {
  try {
    if ('Notification' in window && Notification.permission === 'default') {
      Notification.requestPermission();
    }
  } catch (err) { /* notifications are a bonus, never block booking */ }
}

function maybeNotify(salon) {
  if (!booking || booking.status === 'cancelled' || isDone()) return;
  if (peopleAhead() > 2) return;
  if (String(notifiedForBookingId) === String(booking.id)) return;
  notifiedForBookingId = booking.id;
  try {
    if ('Notification' in window && Notification.permission === 'granted') {
      new Notification(t('notifyTitle'), {
        body: isMyTurn()
          ? t('alertBodyTurn', { salon: salon.name })
          : t('alertBody', { n: peopleAhead(), salon: salon.name }),
      });
    }
  } catch (err) { /* ignore */ }
}

function renderBooking() {
  const el = $('booking');
  if (!booking) {
    el.innerHTML = '<div class="empty"><p class="empty-title">' + t('noBookingYet') +
      '</p><p class="empty-sub">' + t('noBookingSub') + '</p></div>';
    return;
  }
  const salon = salonById(booking.salonId);
  if (!salon) { booking = null; renderBooking(); return; }
  const keep = captureFormValues(el);
  const cancelled = booking.status === 'cancelled';
  const done = isDone();
  const ahead = peopleAhead();
  const queue = bookingQueue(salon);

  let status;
  if (cancelled) status = t('statusCancelled');
  else if (done) status = t('statusDone');
  else if (isMyTurn()) status = t('statusYourTurn');
  else if (ahead === 0) status = t('statusNext');
  else status = t('statusAhead', { n: ahead });

  const showAlert = !cancelled && !done && ahead <= 2;
  if (showAlert) maybeNotify(salon);

  const wa = waLink(salon.phone,
    'Namaste ' + salon.name + ', mera token number ' + booking.token +
    ' hai (' + booking.serviceName + '). Main jald aa raha hoon.');
  const upiLink = salon.upiId && !cancelled && !done
    ? 'upi://pay?pa=' + encodeURIComponent(salon.upiId) +
      '&pn=' + encodeURIComponent(salon.name) +
      '&am=20&cu=INR&tn=' + encodeURIComponent('Token ' + booking.token)
    : null;

  let reviewBlock = '';
  if (done && !cancelled) {
    reviewBlock = '<div class="card info"><h2 style="margin:0 0 4px">' + t('howWas') +
      '</h2>' + (ratingGiven
        ? '<p class="success-note">' + t('thanksReview') + '</p>'
        : '<div class="stars">' + [1, 2, 3, 4, 5].map((stars) =>
            '<button type="button" data-review-stars="' + stars +
            '" aria-label="' + stars + ' stars">' +
            (stars <= reviewStars ? '&#9733;' : '&#9734;') + '</button>').join('') + '</div>' +
          '<div class="form" style="margin-top:10px">' +
            '<label>' + t('writeReview') +
              '<textarea id="review-text" rows="3" placeholder="' + t('reviewPh') +
              '"></textarea></label>' +
          '</div>' +
          '<p id="review-error" class="error" hidden></p>' +
          '<button id="submit-review" class="primary" type="button" style="margin-top:14px">' +
            t('submitReview') + '</button>') +
      '</div>';
  }

  el.innerHTML =
    (showAlert
      ? '<div class="alert-banner" role="alert"><div>' +
          '<div class="alert-title">' + t('alertTitle') + '</div>' +
          '<p>' + (isMyTurn()
            ? t('alertBodyTurn', { salon: esc(salon.name) })
            : t('alertBody', { n: ahead, salon: esc(salon.name) })) + '</p>' +
        '</div></div>'
      : '') +
    '<div class="token-card">' +
      '<div class="salon">' + esc(salon.name) + '</div>' +
      '<div class="service-name">' + esc(booking.serviceName) +
        (booking.barber ? ' · ' + esc(booking.barber) : '') + '</div>' +
      '<div class="service-name">' + esc(booking.customerName) + '</div>' +
      '<div class="your">' + t('yourNumber') + '</div>' +
      '<div class="token">' + booking.token + '</div>' +
      '<div class="status">' + status + '</div>' +
    '</div>' +
    '<div class="card info">' +
      '<div class="row"><span class="label">' + t('nowServing') +
        (booking.barber && barberQueue(salon, booking.barber)
          ? ' (' + esc(booking.barber) + ')' : '') + '</span>' +
        '<span class="value">' + (queue.nowServing || '—') + '</span></div>' +
      '<div class="row"><span class="label">' + t('peopleAhead') + '</span>' +
        '<span class="value">' + (cancelled || done ? '—' : ahead) + '</span></div>' +
      '<div class="row"><span class="label">' + t('estimatedWait') + '</span>' +
        '<span class="value">' +
          (cancelled || done || isMyTurn() ? '—' : t('aboutWait', { n: estimatedWait() })) +
        '</span></div>' +
      '<div class="row"><span class="label">' + t('salonPhone') + '</span>' +
        '<span class="value">' + esc(salon.phone) + '</span></div>' +
      '<div class="row"><span class="label">' + t('payment') + '</span>' +
        '<span class="value">' + t('payAtSalonShort') + '</span></div>' +
    '</div>' +
    (!cancelled && !done
      ? '<div class="action-row">' +
          (wa ? '<a class="wa-btn" href="' + wa + '" target="_blank" rel="noopener">' +
            t('waSalon') + '</a>' : '') +
          (upiLink ? '<a class="upi-btn" href="' + upiLink + '">' +
            t('upiAdvance') + '</a>' : '') +
        '</div>' +
        (wa ? '<p class="deep-link-note">' + t('waNote') + '</p>' : '') +
        (upiLink ? '<p class="deep-link-note">' + t('upiNote') + '</p>' : '')
      : '') +
    reviewBlock +
    '<button id="cancel" class="ghost danger" type="button">' +
      (done || cancelled ? t('clearBooking') : t('cancelBooking')) + '</button>';

  restoreFormValues(keep);
  document.querySelectorAll('[data-review-stars]').forEach((btn) => {
    btn.addEventListener('click', () => {
      reviewStars = Number(btn.dataset.reviewStars);
      renderBooking();
    });
  });
  const submitBtn = $('submit-review');
  if (submitBtn) submitBtn.addEventListener('click', submitReview);
  $('cancel').addEventListener('click', cancelBooking);
}

async function cancelBooking() {
  if (!booking) return;
  if (isDone() || booking.status === 'cancelled') {
    booking = null;
    ratingGiven = false;
    renderAll();
    return;
  }
  const btn = $('cancel');
  if (btn) { btn.disabled = true; btn.textContent = t('cancelling'); }
  if (liveBackend()) {
    try {
      await apiPost('/api/bookings/' + booking.id + '/cancel',
        { phone: booking.customerPhone });
    } catch (err) {
      // Server could not be reached: still cancel on this device and say so
      // via the demo chip; the salon list refresh will reconcile.
      backendFailed = true;
      updateBackendNote();
    }
  }
  booking.status = 'cancelled';
  const local = localBookings.find((b) => String(b.id) === String(booking.id));
  if (local) local.status = 'cancelled';
  const salon = salonById(booking.salonId);
  const bq = salon ? barberQueue(salon, booking.barber) : null;
  if (bq && bq.waiting > 0) bq.waiting -= 1;
  renderAll();
  if (liveBackend()) loadSalons().then(renderAll);
}

async function submitReview() {
  if (!booking || !isDone() || ratingGiven) return;
  const salon = salonById(booking.salonId);
  const text = ($('review-text') ? $('review-text').value : '').trim();
  if (!reviewStars) { showError('review-error', t('errStars')); return; }
  if (!text) { showError('review-error', t('errReviewText')); return; }

  if (liveBackend()) {
    try {
      await apiPost('/api/salons/' + salon.id + '/reviews', {
        booking_id: booking.id,
        phone: booking.customerPhone,
        stars: reviewStars,
        text,
      });
    } catch (err) {
      // Fall through to saving the review locally.
    }
  }
  salon.reviews = salon.reviews || [];
  salon.reviews.unshift({ name: booking.customerName, stars: reviewStars, text });
  salon.rating = (salon.rating * salon.reviewCount + reviewStars) /
    (salon.reviewCount + 1);
  salon.reviewCount += 1;
  ratingGiven = true;
  reviewStars = 0;
  renderAll();
}

// ---------------------------------------------------------------------------
// Salon panel (owner login, queue, bookings, edit salon, report)
// ---------------------------------------------------------------------------
function serviceRowsHtml(services, prefix) {
  return services.map((svc, i) =>
    '<div class="service-row">' +
      '<input id="' + prefix + '-name-' + i + '" type="text" value="' + esc(svc.name) +
        '" placeholder="' + t('serviceName') + '" aria-label="' + t('serviceName') + '">' +
      '<input id="' + prefix + '-price-' + i + '" type="number" min="0" inputmode="numeric" value="' +
        (svc.price != null ? svc.price : '') + '" placeholder="' + t('price') +
        '" aria-label="' + t('price') + '">' +
      '<input id="' + prefix + '-mins-' + i + '" type="number" min="0" inputmode="numeric" value="' +
        (svc.minutes != null ? svc.minutes : '') + '" placeholder="' + t('minutes') +
        '" aria-label="' + t('minutes') + '">' +
    '</div>'
  ).join('');
}

function readServiceRows(prefix, count) {
  const services = [];
  for (let i = 0; i < count; i++) {
    const nameEl = $(prefix + '-name-' + i);
    if (!nameEl) continue;
    const name = nameEl.value.trim();
    const price = Number($(prefix + '-price-' + i).value);
    const minutes = Number($(prefix + '-mins-' + i).value) || 20;
    if (name && price > 0) services.push({ name, price, minutes });
  }
  return services;
}

let editServiceCount = 0;
let regServiceCount = 3;

function renderPanel() {
  const el = $('panel');
  if (!owner) {
    const keep = captureFormValues(el);
    el.innerHTML =
      '<div class="card form panel-login">' +
        '<h2>' + t('ownerLogin') + '</h2>' +
        '<p class="note" style="text-align:left;margin-top:0">' + t('ownerLoginSub') + '</p>' +
        '<label>' + t('username') +
          '<input id="owner-user" type="text" placeholder="' + t('usernamePh') +
          '" autocomplete="username"></label>' +
        '<label>' + t('password') +
          '<input id="owner-pass" type="password" placeholder="' + t('passwordPh') +
          '" autocomplete="current-password"></label>' +
        '<p id="login-error" class="error" hidden></p>' +
        '<button id="login" class="primary" type="button">' + t('login') + '</button>' +
      '</div>';
    restoreFormValues(keep);
    $('login').addEventListener('click', ownerLogin);
    $('owner-pass').addEventListener('keydown', (e) => {
      if (e.key === 'Enter') ownerLogin();
    });
    return;
  }

  const salon = salonById(owner.salonId);
  if (!salon) {
    owner = null;
    renderPanel();
    return;
  }
  const keep = captureFormValues(el);
  if (!editServiceCount) editServiceCount = Math.max(1, salon.services.length);
  const editServices = [];
  for (let i = 0; i < editServiceCount; i++) {
    editServices.push(salon.services[i] || { name: '', price: '', minutes: '' });
  }

  el.innerHTML =
    '<div class="row"><span class="meta">' + t('loggedInAs') + ' <strong>' +
      esc(salon.name) + '</strong></span>' +
      '<button id="logout" class="ghost small" type="button">' + t('logout') + '</button></div>' +
    '<label class="switch-label" style="margin-top:14px">' +
      '<input id="panel-open" type="checkbox"' + (salon.isOpen ? ' checked' : '') + '>' +
      '<span>' + (salon.isOpen ? t('salonIsOpen') : t('salonIsClosedToggle')) + '</span></label>' +
    '<div style="margin-top:16px">' + statsHtml(
      queueEmpty(salon) ? '—' : salon.currentNumber,
      waiting(salon),
      salon.isOpen ? salon.lastToken : '—', 'lastToken') + '</div>' +
    (salon.barberQueues && salon.barberQueues.length
      ? '<h2 style="font-size:22px;margin:20px 0 10px">' + t('barberQueues') + '</h2>' +
        salon.barberQueues.map((q) =>
          '<div class="card booking-row"><div class="row" style="margin-top:0">' +
            '<strong>' + esc(q.barber) + '</strong>' +
            '<span class="meta">' + t('nowServing') + ' ' + q.nowServing + ' · ' +
              q.waiting + ' ' + t('queueWaiting') + ' · ' + t('nextToken') + ' ' +
              q.nextToken + '</span></div></div>'
        ).join('')
      : '') +
    '<button id="next" class="next-btn" type="button" style="margin-top:14px"' +
      (salon.isOpen && !queueEmpty(salon) ? '' : ' disabled') + '>NEXT</button>' +
    '<p class="note">' + (!salon.isOpen
      ? t('nextHintClosed')
      : queueEmpty(salon) ? t('nextHintEmpty') : t('nextHint')) + '</p>' +

    '<div class="panel-section"><h2>' + t('bookings') + '</h2>' +
      '<div id="panel-bookings">' + panelBookingsHtml(salon) + '</div>' +
      '<p class="deep-link-note" style="text-align:left">' + t('waOwnerNote') + '</p></div>' +

    '<div class="panel-section"><h2>' + t('report') + '</h2>' +
      '<p class="section-sub">' + t('reportSub') +
        (liveBackend() ? '' : ' ' + t('reportDemoNote')) + '</p>' +
      reportHtml(salon) + '</div>' +

    '<div class="panel-section"><h2>' + t('editSalon') + '</h2>' +
      '<p class="section-sub">' + t('editSalonSub') + '</p>' +
      '<div class="card form">' +
        '<div class="form-grid-2">' +
          '<label>' + t('openingTime') +
            '<input id="edit-open" type="time" value="' + esc(salon.openTime) + '"></label>' +
          '<label>' + t('closingTime') +
            '<input id="edit-close" type="time" value="' + esc(salon.closeTime) + '"></label>' +
        '</div>' +
        '<label class="switch-label"><input id="edit-is-open" type="checkbox"' +
          (salon.isOpen ? ' checked' : '') + '><span>' +
          (salon.isOpen ? t('salonIsOpen') : t('salonIsClosedToggle')) + '</span></label>' +
        '<label>' + t('upiId') +
          '<input id="edit-upi" type="text" value="' + esc(salon.upiId) +
          '" placeholder="' + t('upiIdPh') + '"></label>' +
        '<label>' + t('services') + '</label>' +
        '<div class="form" id="edit-services">' +
          serviceRowsHtml(editServices, 'edit-svc') + '</div>' +
        '<button id="edit-add-service" class="ghost" type="button" style="margin-top:0">' +
          t('addServiceRow') + '</button>' +
        '<p id="edit-error" class="error" hidden></p>' +
        '<p id="edit-saved" class="success-note" hidden></p>' +
        '<button id="edit-save" class="primary" type="button">' + t('saveChanges') + '</button>' +
      '</div></div>';

  restoreFormValues(keep);

  $('logout').addEventListener('click', () => {
    owner = null;
    panelBookings = [];
    ownerReport = null;
    editServiceCount = 0;
    renderPanel();
  });
  $('panel-open').addEventListener('change', (event) => {
    setSalonOpen(salon, event.target.checked);
  });
  const nextBtn = $('next');
  if (nextBtn) nextBtn.addEventListener('click', () => ownerNext(salon));
  document.querySelectorAll('[data-skip]').forEach((btn) => {
    btn.addEventListener('click', () => ownerSkip(salon, btn.dataset.skip));
  });
  document.querySelectorAll('[data-noshow]').forEach((btn) => {
    btn.addEventListener('click', () => ownerNoShow(salon, btn.dataset.noshow));
  });
  $('edit-add-service').addEventListener('click', () => {
    editServiceCount += 1;
    renderPanel();
  });
  $('edit-save').addEventListener('click', () => saveSalonEdit(salon));
}

function statusChip(status) {
  const labels = {
    waiting: t('statusWaiting'), done: t('statusDoneChip'),
    no_show: t('statusNoShow'), cancelled: t('statusCancelledChip'),
    skipped: t('statusSkipped'),
  };
  return '<span class="status-chip ' + esc(status) + '">' +
    (labels[status] || esc(status)) + '</span>';
}

function panelBookingsHtml(salon) {
  const list = panelBookings.filter((b) => String(b.salonId) === String(salon.id));
  if (!list.length) {
    return '<div class="empty"><p class="empty-sub">' + t('noBookings') + '</p></div>';
  }
  return list.map((b) => {
    const wa = waLink(b.customerPhone,
      'Namaste ' + b.customerName + ' ji, ' + salon.name +
      ' se bol rahe hain. Aapka number paas hai — aapka token number ' + b.token +
      ' hai. Kripya jald salon aa jaiye.');
    const active = !b.status || b.status === 'waiting';
    return '<div class="card booking-row ' + esc(b.status || 'waiting') + '">' +
      '<div class="row" style="margin-top:0"><strong>#' + b.token + ' ' +
        esc(b.customerName) + '</strong>' + statusChip(b.status || 'waiting') + '</div>' +
      '<div class="row"><span>' + esc(b.serviceName) +
        (b.barber ? ' · ' + esc(b.barber) : '') + '</span>' +
        '<span class="meta">' + esc(b.customerPhone) + '</span></div>' +
      '<div class="row actions">' +
        (wa ? '<a class="wa-small" href="' + wa + '" target="_blank" rel="noopener">' +
          t('waCustomer') + '</a>' : '') +
        (active
          ? '<button class="ghost small" type="button" data-skip="' + esc(b.id) + '">' +
              t('skip') + '</button>' +
            '<button class="ghost small" type="button" data-noshow="' + esc(b.id) + '">' +
              t('noShow') + '</button>'
          : '') +
      '</div></div>';
  }).join('');
}

// --- Report: backend when connected, else basic stats from local bookings.
function localReport(salon) {
  const mine = localBookings.filter((b) => String(b.salonId) === String(salon.id));
  const today = new Date().toDateString();
  const todays = mine.filter((b) =>
    !b.createdAt || new Date(b.createdAt).toDateString() === today);
  const priceOf = (b) => {
    const svc = salon.services.find((s) => s.name === b.serviceName);
    return svc ? svc.price : 0;
  };
  const doneList = todays.filter((b) => b.status === 'done');
  const hours = {};
  todays.forEach((b) => {
    if (!b.createdAt) return;
    const h = new Date(b.createdAt).getHours();
    hours[h] = (hours[h] || 0) + 1;
  });
  let busyHour = null;
  for (const h of Object.keys(hours)) {
    if (busyHour == null || hours[h] > hours[busyHour]) busyHour = Number(h);
  }
  const byPhone = {};
  mine.forEach((b) => {
    if (!b.customerPhone) return;
    if (!byPhone[b.customerPhone]) byPhone[b.customerPhone] = [];
    byPhone[b.customerPhone].push(b);
  });
  const repeat = Object.values(byPhone).filter((list) => list.length > 1).length;
  const reminders = Object.values(byPhone)
    .map((list) => list.slice().sort((a, b) =>
      new Date(b.createdAt || 0) - new Date(a.createdAt || 0))[0])
    .filter((b) => b.createdAt &&
      (Date.now() - new Date(b.createdAt).getTime()) >= 25 * 24 * 3600 * 1000)
    .map((b) => ({
      name: b.customerName, phone: b.customerPhone,
      days: Math.floor((Date.now() - new Date(b.createdAt).getTime()) / 86400000),
    }));
  return {
    total: todays.length,
    done: doneList.length,
    noShow: todays.filter((b) => b.status === 'no_show').length,
    cancelled: todays.filter((b) => b.status === 'cancelled').length,
    earnings: doneList.reduce((sum, b) => sum + priceOf(b), 0),
    busyHour,
    repeat,
    reminders,
  };
}

function normaliseReport(data) {
  const r = (data && data.report) || data || {};
  const remindersRaw = r.repeat_reminders || r.repeatReminders ||
    r.reminders || [];
  return {
    total: r.total != null ? r.total : (r.total_today || 0),
    done: r.done || 0,
    noShow: r.no_show != null ? r.no_show : (r.noShow || 0),
    cancelled: r.cancelled || 0,
    earnings: r.estimated_earnings != null ? r.estimated_earnings
      : (r.earnings || 0),
    busyHour: r.busy_hour != null ? r.busy_hour
      : (r.busiest_hour != null ? r.busiest_hour : null),
    repeat: r.repeat_customers != null ? r.repeat_customers : (r.repeat || 0),
    reminders: remindersRaw.map((item) => ({
      name: item.name || item.customer_name || 'Customer',
      phone: item.phone || item.customer_phone || '',
      days: item.days_since != null ? item.days_since
        : (item.days != null ? item.days : 25),
    })),
  };
}

function reportHtml(salon) {
  const r = ownerReport || localReport(salon);
  const busy = r.busyHour == null ? '—'
    : formatTime(String(r.busyHour).padStart(2, '0') + ':00');
  const cards =
    '<div class="report-grid">' +
      '<div class="stat-card dark"><div class="stat-value">&#8377;' + r.earnings +
        '</div><div class="stat-label">' + t('statEarnings') + '</div></div>' +
      '<div class="stat-card"><div class="stat-value">' + r.total +
        '</div><div class="stat-label">' + t('statTotal') + '</div></div>' +
      '<div class="stat-card"><div class="stat-value">' + r.done +
        '</div><div class="stat-label">' + t('statDone') + '</div></div>' +
      '<div class="stat-card"><div class="stat-value">' + r.noShow +
        '</div><div class="stat-label">' + t('statNoShow') + '</div></div>' +
      '<div class="stat-card"><div class="stat-value">' + r.cancelled +
        '</div><div class="stat-label">' + t('statCancelled') + '</div></div>' +
      '<div class="stat-card"><div class="stat-value">' + busy +
        '</div><div class="stat-label">' + t('statBusyHour') + '</div></div>' +
      '<div class="stat-card"><div class="stat-value">' + r.repeat +
        '</div><div class="stat-label">' + t('statRepeat') + '</div></div>' +
    '</div>';
  const reminders = '<h2 style="font-size:22px;margin:24px 0 4px">' +
    t('repeatReminders') + '</h2>' +
    '<p class="section-sub" style="margin-bottom:14px">' + t('repeatSub') + '</p>' +
    (r.reminders.length
      ? r.reminders.map((item) => {
          const wa = waLink(item.phone,
            'Namaste ' + item.name + ' ji, ' + salon.name +
            ' se bol rahe hain. Bahut din ho gaye aap aaye nahi — ' +
            'is hafte haircut ke liye aa jaiye, aapka number pehle se book kar denge.');
          return '<div class="card booking-row"><div class="row" style="margin-top:0">' +
            '<strong>' + esc(item.name) + '</strong>' +
            '<span class="meta">' + t('lastVisitDays', { n: item.days }) + '</span></div>' +
            '<div class="row actions">' +
              (wa ? '<a class="wa-small" href="' + wa + '" target="_blank" rel="noopener">' +
                t('waCustomer') + '</a>' : '') +
              '<span class="meta">' + esc(item.phone) + '</span></div></div>';
        }).join('')
      : '<div class="empty"><p class="empty-sub">' + t('noRepeat') + '</p></div>');
  return cards + reminders;
}

async function refreshReport() {
  if (!owner || !liveBackend()) { ownerReport = null; return; }
  try {
    const data = await apiGet('/api/salons/' + owner.salonId + '/report', owner.token);
    ownerReport = normaliseReport(data);
  } catch (err) {
    ownerReport = null; // fall back to local stats
  }
}

async function saveSalonEdit(salon) {
  const services = readServiceRows('edit-svc', editServiceCount);
  if (!services.length) { showError('edit-error', t('errRegService')); return; }
  const payload = {
    open_time: $('edit-open').value || salon.openTime,
    close_time: $('edit-close').value || salon.closeTime,
    is_open: $('edit-is-open').checked,
    upi_id: $('edit-upi').value.trim(),
    services,
  };
  const btn = $('edit-save');
  btn.disabled = true;
  btn.textContent = t('saving');
  let savedOnServer = false;
  if (liveBackend()) {
    try {
      await apiPut('/api/salons/' + salon.id, payload, owner.token);
      savedOnServer = true;
      await loadSalons();
    } catch (err) {
      btn.disabled = false;
      btn.textContent = t('saveChanges');
      showError('edit-error', t('errSave'));
      return;
    }
  }
  if (!savedOnServer) {
    salon.openTime = payload.open_time;
    salon.closeTime = payload.close_time;
    salon.isOpen = payload.is_open;
    salon.upiId = payload.upi_id;
    salon.services = services;
  }
  editServiceCount = 0;
  renderAll();
  const saved = $('edit-saved');
  if (saved) {
    saved.textContent = savedOnServer ? t('savedOk') : t('savedDemo');
    saved.hidden = false;
  }
}

async function setSalonOpen(salon, open) {
  if (liveBackend()) {
    try {
      await apiPut('/api/salons/' + salon.id, { is_open: open }, owner.token);
      await loadSalons();
      renderAll();
      return;
    } catch (err) { /* keep the local change below */ }
  }
  salon.isOpen = open;
  if (!salon.isOpen) {
    salon.currentNumber = 0;
    salon.lastToken = 0;
  }
  renderAll();
}

async function ownerLogin() {
  const username = $('owner-user').value.trim();
  const password = $('owner-pass').value;
  if (!username || !password) {
    showError('login-error', t('errLoginFields'));
    return;
  }
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/auth/login', { username, password });
      owner = { salonId: data.salon_id || data.salonId, token: data.token };
      editServiceCount = 0;
      await refreshPanelBookings();
      await refreshReport();
      renderPanel();
      return;
    } catch (err) {
      showError('login-error', t('errLoginWrong'));
      return;
    }
  }
  // Demo mode login (sample salons only).
  const salon = salonById(username);
  if (salon && password === DEMO_PASSWORD) {
    owner = { salonId: salon.id, token: 'demo' };
    editServiceCount = 0;
    await refreshPanelBookings();
    renderPanel();
  } else {
    showError('login-error', t('errLoginWrong'));
  }
}

async function refreshPanelBookings() {
  if (!owner) return;
  if (liveBackend()) {
    try {
      const data = await apiGet('/api/salons/' + owner.salonId + '/bookings', owner.token);
      const list = Array.isArray(data) ? data : (data.bookings || []);
      panelBookings = list.map((b) => normaliseBooking(b, owner.salonId));
      return;
    } catch (err) {
      // Fall through to the local list.
    }
  }
  panelBookings = localBookings.filter(
    (b) => String(b.salonId) === String(owner.salonId));
}

function markLocalStatus(bookingId, status) {
  for (const list of [panelBookings, localBookings]) {
    const found = list.find((b) => String(b.id) === String(bookingId));
    if (found) found.status = status;
  }
  if (booking && String(booking.id) === String(bookingId)) {
    booking.status = status;
  }
}

async function ownerNext(salon) {
  if (!salon.isOpen || queueEmpty(salon)) return;
  if (liveBackend()) {
    try {
      await apiPost('/api/salons/' + salon.id + '/next', {}, owner.token);
      await loadSalons();
      await refreshPanelBookings();
      await refreshReport();
      renderAll();
      return;
    } catch (err) {
      // Fall through to the local update.
    }
  }
  const finishedToken = salon.currentNumber;
  salon.currentNumber += 1;
  const finished = panelBookings.find(
    (b) => b.token === finishedToken && (!b.status || b.status === 'waiting'));
  if (finished) markLocalStatus(finished.id, 'done');
  if (salon.barberQueues) {
    salon.barberQueues.forEach((q) => {
      if (q.nowServing < q.nextToken - 1) q.nowServing += 1;
      if (q.waiting > 0) q.waiting -= 1;
    });
  }
  renderAll();
}

async function ownerSkip(salon, bookingId) {
  if (liveBackend()) {
    try {
      await apiPost('/api/salons/' + salon.id + '/skip',
        { booking_id: bookingId }, owner.token);
      await refreshPanelBookings();
      renderAll();
      return;
    } catch (err) { /* fall through to local */ }
  }
  markLocalStatus(bookingId, 'skipped');
  renderAll();
}

async function ownerNoShow(salon, bookingId) {
  if (liveBackend()) {
    try {
      await apiPost('/api/salons/' + salon.id + '/no-show',
        { booking_id: bookingId }, owner.token);
      await refreshPanelBookings();
      await refreshReport();
      renderAll();
      return;
    } catch (err) { /* fall through to local */ }
  }
  markLocalStatus(bookingId, 'no_show');
  renderAll();
}

// ---------------------------------------------------------------------------
// Salon onboarding (register) — real submit only with a live backend.
// ---------------------------------------------------------------------------
function renderRegister() {
  const el = $('register');
  const keep = captureFormValues(el);
  const rows = [];
  for (let i = 0; i < regServiceCount; i++) {
    rows.push({ name: '', price: '', minutes: '' });
  }
  el.innerHTML =
    '<div class="card form" style="max-width:680px">' +
      '<div class="form-grid-2">' +
        '<label>' + t('regSalonName') +
          '<input id="reg-name" type="text" placeholder="' + t('regSalonNamePh') + '"></label>' +
        '<label>' + t('regArea') +
          '<input id="reg-area" type="text" placeholder="' + t('regAreaPh') + '"></label>' +
      '</div>' +
      '<div class="form-grid-2">' +
        '<label>' + t('regPhone') +
          '<input id="reg-phone" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
          t('mobilePh') + '"></label>' +
        '<label>' + t('regPassword') +
          '<input id="reg-pass" type="password" placeholder="' + t('regPasswordPh') +
          '" autocomplete="new-password"></label>' +
      '</div>' +
      '<div class="form-grid-2">' +
        '<label>' + t('openingTime') +
          '<input id="reg-open" type="time" value="10:00"></label>' +
        '<label>' + t('closingTime') +
          '<input id="reg-close" type="time" value="21:00"></label>' +
      '</div>' +
      '<label>' + t('services') + '</label>' +
      '<div class="form" id="reg-services">' + serviceRowsHtml(rows, 'reg-svc') + '</div>' +
      '<button id="reg-add-service" class="ghost" type="button" style="margin-top:0">' +
        t('addServiceRow') + '</button>' +
      '<label>' + t('regBarbers') +
        '<input id="reg-barbers" type="text" placeholder="' + t('regBarbersPh') + '"></label>' +
      '<label>' + t('upiId') +
        '<input id="reg-upi" type="text" placeholder="' + t('upiIdPh') + '"></label>' +
      '<p id="reg-error" class="error" hidden></p>' +
      '<p id="reg-info" class="info-note" hidden></p>' +
      '<button id="reg-submit" class="primary" type="button">' + t('regSubmit') + '</button>' +
    '</div>';
  restoreFormValues(keep);
  $('reg-add-service').addEventListener('click', () => {
    regServiceCount += 1;
    renderRegister();
  });
  $('reg-submit').addEventListener('click', submitRegister);
}

async function submitRegister() {
  const name = $('reg-name').value.trim();
  const area = $('reg-area').value.trim();
  const phone = cleanPhone($('reg-phone').value);
  const password = $('reg-pass').value;
  const services = readServiceRows('reg-svc', regServiceCount);
  const barbers = $('reg-barbers').value.split(',')
    .map((b) => b.trim()).filter(Boolean);

  if (!name || !area || !validPhone(phone) || !password) {
    showError('reg-error', t('errRegFields'));
    return;
  }
  if (!services.length) {
    showError('reg-error', t('errRegService'));
    return;
  }
  if (!liveBackend()) {
    // No fake success: registration needs the backend.
    const info = $('reg-info');
    info.textContent = t('regDemoMsg');
    info.hidden = false;
    return;
  }
  const btn = $('reg-submit');
  btn.disabled = true;
  btn.textContent = t('regSubmitting');
  try {
    const data = await apiPost('/api/salons/register', {
      name,
      area,
      phone,
      password,
      open_time: $('reg-open').value || '10:00',
      close_time: $('reg-close').value || '21:00',
      services,
      barbers,
      upi_id: $('reg-upi').value.trim(),
    });
    const salonId = data.salon_id || data.salonId ||
      (data.salon && data.salon.id) || data.id;
    const token = data.token || data.access_token || '';
    await loadSalons();
    if (salonId && salonById(salonId)) {
      owner = { salonId, token };
      editServiceCount = 0;
      await refreshPanelBookings();
      await refreshReport();
      renderAll();
      showView('panel');
      return;
    }
    renderAll();
    showView('panel');
  } catch (err) {
    btn.disabled = false;
    btn.textContent = t('regSubmit');
    showError('reg-error', t('errRegFailed'));
  }
}

// ---------------------------------------------------------------------------
// Live auto-refresh: poll every 5 seconds while a live view is open.
// Pauses when the tab is hidden, and never re-renders over someone typing.
// ---------------------------------------------------------------------------
async function pollLive() {
  if (document.hidden) return;
  if (!['salons', 'detail', 'booking', 'panel'].includes(currentView)) return;
  if (liveBackend()) {
    await loadSalons();
    if (currentView === 'panel' && owner) {
      await refreshPanelBookings();
      await refreshReport();
    }
  }
  if (userIsTyping()) return;
  renderAll();
}
setInterval(pollLive, 5000);

// ---------------------------------------------------------------------------
function renderAll() {
  applyStaticStrings();
  updateBackendNote();
  renderList();
  if (selectedSalonId) renderDetail();
  renderBooking();
  renderPanel();
  renderRegister();
}

document.querySelectorAll('.tab').forEach((tab) => {
  tab.addEventListener('click', () => {
    showView(tab.dataset.view);
    if (tab.dataset.view === 'panel' && owner) {
      refreshPanelBookings().then(refreshReport).then(renderPanel);
    }
  });
});
$('search').addEventListener('input', renderList);
$('open-only').addEventListener('change', renderList);
$('back').addEventListener('click', () => showView('salons'));
$('add-salon-btn').addEventListener('click', () => showView('register'));
$('add-salon-footer').addEventListener('click', () => showView('register'));
document.querySelectorAll('.lang-btn').forEach((btn) => {
  btn.addEventListener('click', () => {
    lang = btn.dataset.lang;
    try { localStorage.setItem('hc-lang', lang); } catch (err) { /* ignore */ }
    renderAll();
  });
});

// Skeleton first, then real (or sample) data.
renderAll();
Promise.all([
  loadSalons(),
  new Promise((resolve) => setTimeout(resolve, 450)),
]).then(() => {
  listLoading = false;
  renderAll();
});
