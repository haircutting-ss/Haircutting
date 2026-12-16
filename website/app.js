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
    tabSalons: 'Home', tabBooking: 'My Bookings', tabList: 'List Salon', tabPanel: 'Salon Panel',
    addSalon: 'Add your salon',
    heroKicker: 'Live salon queue',
    heroTitle: 'Your chair is waiting. Skip the wait.',
    heroSub: 'See the live number at nearby salons, book your token from home, and walk in when your turn comes.',
    searchPlaceholder: 'Search salon or area',
    openOnly: 'Open now',
    demoChip: 'Sample data · demo',
    liveNow: 'Live now',
    nowServing: 'Now serving', waiting: 'Waiting', nextToken: 'Next token',
    heroQueueNote: 'Book from home — reach the salon just before your number.',
    heroArtLabel: 'Live chair · Live number',
    nearbySalons: 'Salons near you',
    nearbySub: 'Live queue, honest prices — pay at the salon.',
    emptyTitle: 'No salon found',
    emptySub: 'Try another name, city, area or service — or clear the search and filters.',
    backAll: '← All salons',
    myBooking: 'My Bookings',
    salonPanel: 'Salon panel',
    panelSub: 'For the salon owner. One tap on Next and every customer sees the new number live.',
    addSalonTitle: 'List your salon',
    addSalonSub: 'Register your salon so customers nearby can see your live queue and book their number.',
    open: 'Open', closed: 'Closed', closedNow: 'Closed now',
    walkIn: 'No one waiting — walk in',
    from: 'From', directions: 'Directions',
    sampleLocation: 'sample location',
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
    errBookingFailed: 'Booking did not reach the salon. Please check your internet and try again — no number was given yet.',
    errCancelFailed: 'Cancel did not reach the salon. Please try again.',
    errReviewFailed: 'Review could not be saved. Please try again.',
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
    errServicePrice: 'Every service with a name needs a price above ₹0 and minutes above 0. Fix it or clear the name to remove that service.',
    errOfferPercent: 'Offer percent must be between 0 and 90.',
    errWeeklyHours: 'Weekly hours: closing time must be after opening time on every open day.',
    errHolidayDate: 'Holiday dates must be real dates like 2026-12-25, separated by commas.',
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
    regCity: 'City', regCityPh: 'e.g. Aurangabad',
    regPhone: 'Salon phone (10-digit)',
    regPassword: 'Owner password', regPasswordPh: 'Set a password for the owner panel',
    regBarbers: 'Barbers (comma separated)', regBarbersPh: 'e.g. Ramesh Kumar, Imran Khan',
    regSubmit: 'List salon', regSubmitting: 'Listing…',
    regDemoMsg: 'Registration needs the live backend. Connect the backend (website/config.js) and then register — your salon will appear for every customer.',
    errRegFields: 'Please fill salon name, city, area, 10-digit phone and owner password.',
    errRegService: 'Please add at least one service with name and price.',
    errRegFailed: 'Registration failed. Please check the details and try again.',
    footerDemo: 'Demo with sample salon data. Real salons, real location and live updates across phones come with the backend.',
    footerLive: 'Connected to the live backend. Salons, queue and reviews are real.',
    barberQueueLine: '{barber}: now serving {now} · {waiting} waiting · about {mins} min wait',
    bookBar: 'Book',
    back: '← Back',
    nearMe: 'Live location',
    nearMeLocating: 'Finding your location…',
    nearMeOn: 'Sorted by real distance from you. Location stays in your browser.',
    nearMeDenied: 'Location permission was denied, so sample distances are shown.',
    nearMeFailed: 'Could not get your location, so sample distances are shown.',
    nearMeUnsupported: 'This browser does not support location, so sample distances are shown.',
    fromYou: 'from you',
    directionTitle: 'Directions',
    directionBtn: 'Directions — see the way',
    liveLocationBtn: 'Show my live location',
    liveLocationOn: 'Live location on — the blue dot moves with you.',
    locating: 'Finding your location… please allow permission.',
    geoDenied: 'Location permission was denied. The salon pin is still on the map, and Google Maps directions will still work. You can allow location in your browser settings and try again.',
    geoTimeout: 'Location is taking too long. The salon pin is still on the map — please try again.',
    geoUnavailable: 'Your location is not available right now (GPS may be off). The salon pin is still on the map.',
    geoUnsupported: 'This browser does not support location. The salon pin is still on the map.',
    retryLocation: 'Try location again',
    awayLive: '{dist} away · updates as you move',
    distanceLabel: 'Distance',
    etaLabel: 'Time to reach',
    walking: 'Walking',
    driving: 'Driving',
    routeSteps: 'Route steps',
    routeLoading: 'Finding the road route…',
    routeStraightNote: 'Road route not found — showing straight-line distance instead.',
    routeFootFallback: 'Walking route not available, so the driving route is shown.',
    openGoogleMaps: 'Get Directions in Google Maps',
    expandMap: '⛶ View route map',
    shrinkMap: '✕ Close big map',
    privacyNote: 'Your location stays only in your browser — it is never sent to our server.',
    sampleLocationNote: 'Sample location: the backend is not connected yet, so this pin is an approximate demo location, not the real salon.',
    mapFailed: 'The map could not load (network issue). You can still open directions in Google Maps below.',
    noSalonLocation: 'This salon has not shared its map location yet.',
    arrivedNear: 'You are very close to the salon!',
    stepDepart: 'Start from your location',
    stepArrive: 'Arrive at the salon',
    stepTurnLeft: 'Turn left',
    stepTurnRight: 'Turn right',
    stepSlightLeft: 'Keep slightly left',
    stepSlightRight: 'Keep slightly right',
    stepSharpLeft: 'Take a sharp left',
    stepSharpRight: 'Take a sharp right',
    stepStraight: 'Go straight',
    stepContinue: 'Continue',
    stepRoundabout: 'At the roundabout, take exit {n}',
    stepMerge: 'Merge',
    stepForkLeft: 'At the fork, keep left',
    stepForkRight: 'At the fork, keep right',
    stepOnto: 'onto {road}',
    stepOnRoad: 'on {road}',
    minutesShort: '{n} min',
    hoursMinutes: '{h} h {m} min',
    useMyLocation: 'Use my current location',
    locationPublicNote: 'Only when you press this button will your current location be captured. It will be shown publicly on your salon page so customers can find you — press it only when you are at the salon.',
    locationCaptured: 'Location captured: {lat}, {lng}. This will be public on your salon page.',
    locationSavedAlready: 'Saved salon location: {lat}, {lng} (public on your salon page). Press the button at the salon to update it.',
    locationCaptureFailed: 'Could not capture location. Please allow permission and try again at the salon.',
    queueProgress: 'Queue progress',
    installApp: 'Install app',
    mapLoading: 'Loading map…',
    starsAria: '{n} stars',
    anyBarber: 'Any barber (whoever is free)',
    anyBarberNote: 'The freest barber right now is {barber} ({waiting} waiting) — booking will auto-assign whoever is freest.',
    yourBarber: 'Your barber',
    autoAssignedNote: '(auto-assigned — freest barber)',
    rating4: 'Rating 4+',
    freeNow: 'Free right now',
    sortDefault: 'Sort: nearby first',
    sortRating: 'Rating: high first',
    placeToggle: 'Change city / place',
    placePlaceholder: 'Search city or place — e.g. Aurangabad, Patna',
    placeNote: 'Place search text goes to OpenStreetMap Nominatim to find the place. Your GPS location is never sent to our server.',
    placeSearching: 'Searching places…',
    placeNoResults: 'No place found for that search. Try the city or area name again.',
    placeSearchFailed: 'Place search could not connect (network issue). Salon search and filters still work — please try again.',
    placeSelected: 'Showing salons nearest to {place} first.',
    placeClear: 'Clear place',
    fromPlace: 'from {place}',
    viewList: 'Hide map', viewMap: 'View map',
    legendOpen: 'Open salon', legendClosed: 'Closed salon', legendYou: 'You',
    mapNoSalons: 'No salon with a map location matches these filters. Clear filters to see all pins.',
    errCityArea: 'Please fill city and area.',
    sortPriceLow: 'Price: low to high',
    sortPriceHigh: 'Price: high to low',
    clearFilters: 'Clear search & filters',
    salonPhoto: 'Salon photo',
    photoUrlPh: 'Photo link (https://…) — or choose from phone below',
    choosePhoto: 'Choose photo from phone',
    photoNote: 'The photo is shrunk on your phone before saving, so it stays small and fast.',
    photoReady: 'Photo ready ({kb} KB) — press Save changes to apply it.',
    errPhoto: 'That photo could not be used. Please pick another image.',
    errPhotoSave: 'Photo could not be saved (too big or wrong type). Pick a smaller photo and try again.',
    shareQueue: 'Share on WhatsApp',
    shareReport: 'Send report on WhatsApp',
    shareMsg: 'My token number is {token} at {salon}. Barber: {barber}. Estimated wait: about {mins} minutes. Live queue: {url}',
    shareMsgNoBarber: 'My token number is {token} at {salon}. Estimated wait: about {mins} minutes. Live queue: {url}',
    reportMsg: '{salon} — today\u2019s report: total {total} bookings, {done} done, estimated earnings \u20b9{earnings}.',
    beepLabel: 'Beep when my turn is close (sound reminder)',
    favOnly: 'Favourites', favourite: 'Favourite', addFavourite: 'Add to favourites',
    removeFavourite: 'Remove from favourites', verified: 'Verified',
    offerOff: '{percent}% OFF', queuePaused: 'Queue paused — short break',
    queuePausedBtn: 'Queue paused', closedToday: 'Closed today',
    holidayToday: 'Holiday today — salon is closed',
    gallery: 'Salon photos', amenities: 'Facilities', languages: 'Languages',
    chooseServices: 'Choose services (you can pick more than one)',
    total: 'Total', subtotal: 'Subtotal', offerDiscount: 'Offer discount',
    estTime: 'Approx. time', bookingNote: 'Note for the salon (optional)',
    bookingNotePh: 'e.g. side short, top long please',
    styleLink: 'Style photo link (optional)', styleLinkPh: 'Paste a photo link of the style you want',
    errStyleLink: 'Style link should start with http:// or https://',
    proofCode: 'Show this code at the salon', yourProof: 'Your proof code',
    history: 'My booking history', historySub: 'Bookings saved on this phone. Enter your mobile number to also load history from the salon system.',
    historyPhonePh: 'Mobile number for history', loadHistory: 'Load history',
    historyLoading: 'Loading history…', historyLoaded: 'History loaded.',
    historyFailed: 'Could not load from the system — showing bookings saved on this phone.',
    historyDemoNote: 'Demo mode: history is saved on this phone only.',
    noHistory: 'No past bookings yet.', rebook: 'Book again',
    cancelReasonTitle: 'Why are you cancelling?', cancelReasonPh: 'Write the reason (optional)',
    cancelConfirm: 'Yes, cancel booking', cancelKeep: 'Keep my booking',
    reasonPlan: 'Plan changed', reasonLate: 'Running late', reasonPrice: 'Price is high',
    reasonOther: 'Other reason', cancelledBecause: 'Cancel reason',
    reportSalon: 'Report this salon', reportReason: 'What is the problem?',
    reportWrongInfo: 'Wrong information', reportClosed: 'Salon was closed',
    reportBehaviour: 'Bad behaviour', reportPrice: 'Price was different',
    reportOther: 'Something else', reportTextPh: 'Tell us what happened (optional)',
    reportPhone: 'Your mobile (optional)', reportSubmit: 'Send report',
    reportThanks: 'Thanks — your report was sent.', reportSavedDemo: 'Thanks — report saved on this phone (demo mode).',
    reportFailed: 'Report could not be sent. Please try again.',
    barberRating: 'Rate your barber', ownerReply: 'Salon owner reply',
    weeklyHours: 'Weekly hours', holidays: 'Holidays', holidayOn: 'Holiday: {date}',
    dayMon: 'Monday', dayTue: 'Tuesday', dayWed: 'Wednesday', dayThu: 'Thursday',
    dayFri: 'Friday', daySat: 'Saturday', daySun: 'Sunday', dayClosed: 'Closed',
    sourceWalkIn: 'Walk-in', sourceOnline: 'Online',
    walkInTitle: 'Walk-in customer — give a number',
    walkInSub: 'Customer is at the salon. Give them the next token right here.',
    walkInName: 'Customer name', walkInPhone: 'Mobile (optional)',
    walkInGive: 'Give token number', walkInDone: 'Token {token} given to {name}. Proof code: {code}',
    errWalkInName: 'Please enter the customer name.',
    pauseQueue: 'Pause queue (break)', resumeQueue: 'Queue is paused — tap to resume',
    queuePausedNote: 'New online bookings are stopped while the queue is paused.',
    todayBookings: "Today's bookings",
    barbersTitle: 'Barbers', barberNamePh: 'Barber name', addBarber: '+ Add barber',
    removeBarber: 'Remove', saveBarbers: 'Save barber names', barbersSaved: 'Barbers saved.',
    errBarberName: 'Barber name cannot be empty.', errBarberLast: 'Keep at least one barber.',
    serviceOn: 'On', serviceOff: 'Off',
    offerTitle: 'Offer', offerName: 'Offer name', offerNamePh: 'e.g. Weekday offer',
    offerPercent: 'Discount %', offerRemove: 'Remove offer',
    offerNote: 'Discount applies automatically to the booking total.',
    amenitiesEdit: 'Facilities (comma separated)', amenitiesPh: 'e.g. AC, Parking, UPI, Wi-Fi',
    languagesEdit: 'Languages (comma separated)', languagesPh: 'e.g. Hindi, English, Bhojpuri',
    holidaysEdit: 'Holiday dates (comma separated)', holidaysPh: 'e.g. 2026-12-25, 2027-01-01',
    weeklyEditNote: 'Set open/close time for every day. Tick Closed for the weekly off day.',
    galleryEdit: 'Salon gallery photos (max 5)', galleryAdd: 'Add gallery photo',
    galleryFull: 'Gallery is full (5 photos). Remove one to add another.',
    galleryRemove: 'Remove photo', galleryNote: 'Photos are shrunk on your phone before saving.',
    accountTitle: 'Account security', changePassword: 'Change password',
    currentPassword: 'Current password', newPassword: 'New password',
    passwordChanged: 'Password changed.', errPasswordFields: 'Please fill current and new password.',
    errPasswordWrong: 'Current password is wrong.', errPasswordShort: 'New password should be at least 6 characters.',
    recoveryTitle: 'Recovery code', recoverySub: 'If you forget your password, this code lets you set a new one. Keep it safe — anyone with this code can change your password.',
    recoveryMake: 'Make a new recovery code', recoveryOnce: 'Save this code now — it is shown only once. Making a new code cancels the old one.',
    copyCode: 'Copy code', copied: 'Copied!', copyFailed: 'Copy failed — write the code down.',
    forgotPassword: 'Forgot password?', forgotTitle: 'Reset password with recovery code',
    salonIdLabel: 'Salon ID / username', salonIdPh: 'e.g. royal-look',
    recoveryCodeLabel: 'Recovery code', resetPasswordBtn: 'Set new password',
    resetDone: 'Password reset done. Now log in with the new password.',
    resetFailed: 'Reset failed — check salon ID and recovery code.',
    resetDemoNote: 'Demo mode: reset works on this phone if a recovery code was made here. On the live backend it works from any phone.',
    errResetFields: 'Please fill salon ID, recovery code and new password.',
    reviewReplyPh: 'Write a reply to this review…', replyBtn: 'Reply',
    replySaved: 'Reply saved.', ownerReviews: 'Reviews — reply to customers',
    registerRecoveryTitle: 'Your recovery code — save it now',
    registerRecoveryNote: 'Shown only once. If you forget your password, this code is the only way back in.',
    goToPanel: 'Go to my salon panel',
    tokenLabel: 'Token', statusLabel: 'Status',
    ownerTabQueue: 'Queue', ownerTabSalon: 'Salon',
    ownerTabReport: 'Report', ownerTabSettings: 'Settings',
    nextBtn: 'NEXT',
    whatsappLabel: 'WhatsApp number (optional)',
    whatsappPh: '10-digit WhatsApp number — leave empty to use salon phone',
    whatsappNote: 'Customers who tap WhatsApp will message this number. Leave it empty and the salon phone is used instead.',
    errWhatsapp: 'WhatsApp number should be a correct 10-digit mobile number, or left empty.',
    reviewBarber: 'Barber',
    historyProofPh: 'Proof code (e.g. HC-ABC12)',
    historyNeedProof: 'For your safety, this history needs your mobile number or the proof code from your booking. Fill one of them and try again — bookings saved on this phone are still shown below.',
    historyProofNote: 'Your proof code is saved on this phone after booking and sent automatically. On a new phone, type the code or your mobile number.',
    proofVerifyTitle: 'Confirm it is your booking',
    proofVerifySub: 'The salon system asked for proof before showing this booking. Enter your mobile number or proof code — it stays on this phone.',
    proofVerifyBtn: 'Confirm and load',
    proofVerifyFailed: 'That mobile number / proof code did not match. Please check and try again.',
    profileTitle: 'Profile', guestName: 'Guest',
    profileGuestSub: 'Book once and your name and phone stay saved on this phone.',
    profileSavedSub: 'Saved on this phone only — no account, no password.',
    profileEditTitle: 'Your details', saveProfile: 'Save details',
    profileSaved: 'Saved on this phone.', errProfilePhone: 'Phone should be a correct 10-digit mobile number, or left empty.',
    menuBookingsSub: 'Your live token and past bookings',
    menuFav: 'Favourites', menuFavSub: 'Salons you marked with a heart',
    menuListSub: 'Anyone can list their own salon',
    menuOwner: 'Owner login / panel', menuOwnerSub: 'Manage your salon queue and bookings',
    menuLang: 'Language', menuLangSub: 'English or Hindi',
    menuDark: 'Dark mode', menuDarkSub: 'Easy on the eyes at night',
    menuHelp: 'Help / guide', menuHelpSub: 'How booking and tokens work',
    helpStep1: '1. Pick a nearby salon and choose your service and barber.',
    helpStep2: '2. Book your number from home — your token and proof code appear in My Bookings.',
    helpStep3: '3. Watch the live queue and reach the salon just before your number. Pay at the salon.',
    helpOwner: 'Salon owners: use List Salon to add your salon, then Owner login to run the queue.',
    locationDefault: 'Your area', locationLiveSub: 'Live location on',
    locationPlaceSub: 'Nearest salons to this place first',
    locationIdleSub: 'Live location',
    salonCount: '{n} salons', salonCountOne: '1 salon',
    priceFrom: '\u20b9{n} onwards', waitingChip: '{n} waiting',
    etaRange: '~{low}\u2013{high} min wait',
    accountSub: 'Your account \u2014 bookings, favourites and your salon stay saved here.',
    goHome: 'See salons', activeBookingTitle: 'Your booking today',
    secSalonDetails: 'Salon details', secLocation: 'Salon location (GPS)',
    secServices: 'Services and prices', secBarberTiming: 'Barbers and timing',
    secPhoto: 'Salon photo (optional)', secOwner: 'Owner account',
    regPhotoNote: 'Add a photo of your salon front or chairs. It is shrunk on your phone before saving.',
    statusPillWaiting: 'Waiting', statusPillTurn: 'Your turn',
    authLoginTitle: 'Log in', authRegisterTitle: 'Create account',
    authSub: 'Name, mobile and password — no OTP, no spam.',
    authReasonFav: 'Log in to save favourites to your account.',
    authReasonBookings: 'Log in to see your bookings with live status.',
    authReasonList: 'Log in first, then list your salon. It goes live at once.',
    authReasonProfile: 'Log in to open this part of your profile.',
    authReasonGeneric: 'Log in to continue.',
    authCreate: 'Create account', authHaveAccount: 'Already have an account? Log in',
    authNoAccount: 'New here? Create account',
    authDemoNote: 'Demo mode: this account is saved on this device only. With the live backend it becomes a real account.',
    authErrFields: 'Please fill name, correct 10-digit mobile and password (6+ characters).',
    authErrLoginFields: 'Please fill correct 10-digit mobile and password.',
    authErrExists: 'An account with this mobile already exists. Please log in.',
    authErrWrong: 'Wrong mobile number or password. Please try again.',
    authErrBackend: 'Could not reach the server. Check internet and try again.',
    authWorking: 'Please wait…', retry: 'Retry',
    guestHistoryLink: 'No account? See bookings with mobile number',
    signOut: 'Sign out', signOutSub: 'Log out of this device',
    mySalon: 'My Salon', mySalonSub: 'Edit details, open/close, queue and report',
    loginRow: 'Log in / Create account',
    loginRowSub: 'Bookings, favourites and your salon in one place',
    favouritesTitle: 'Favourites', favouritesEmpty: 'No favourite salon yet. Tap the heart on a salon to save it here.',
    backendDown: 'Could not connect to the server. Showing sample salons — check internet and tap Retry.',
    createAccountCta: 'Create account so this booking always shows in My Bookings',
    createAccountBtn: 'Create account',
    editMySalon: 'Edit salon details', openCloseSalon: 'Salon open / closed',
    salonLiveNote: 'Your salon is live. Customers nearby can see it and book.',
    ownerQueue: 'Queue', ownerReport: 'Report',
    peopleAheadShort: '{n} ahead', mapStripBook: 'Book',
    authReasonBooking: 'Log in so this booking saves to your account and always shows in My Bookings.',
    authReasonSave: 'Create an account first — without an account this will not save.',
    guestTokenLink: 'Take token without account',
    guestTokenNote: 'This booking will not save to an account.',
    themeDark: 'Switch to dark mode',
    themeLight: 'Switch to light mode',
  },
  hi: {
    tabSalons: 'होम', tabBooking: 'मेरी बुकिंग', tabList: 'सैलून जोड़ें', tabPanel: 'सैलून पैनल',
    addSalon: 'अपना सैलून जोड़ो',
    heroKicker: 'लाइव सैलून कतार',
    heroTitle: 'आपकी कुर्सी तैयार है। इंतज़ार छोड़ो।',
    heroSub: 'पास के सैलून का लाइव नंबर देखो, घर से अपना टोकन बुक करो, और नंबर आने पर सीधे पहुँचो।',
    searchPlaceholder: 'सैलून या इलाका खोजो',
    openOnly: 'सिर्फ़ खुले हुए',
    demoChip: 'सैंपल डेटा · डेमो',
    liveNow: 'अभी लाइव',
    nowServing: 'अभी चल रहा', waiting: 'इंतज़ार में', nextToken: 'अगला टोकन',
    heroQueueNote: 'घर से बुक करो — अपने नंबर से ठीक पहले सैलून पहुँचो।',
    heroArtLabel: 'लाइव कुर्सी · लाइव नंबर',
    nearbySalons: 'आस-पास के सैलून',
    nearbySub: 'लाइव कतार, सही दाम — पैसा सैलून पर दो।',
    emptyTitle: 'कोई सैलून नहीं मिला',
    emptySub: 'दूसरा नाम, शहर, इलाका या सर्विस आज़माओ — या खोज और फ़िल्टर साफ़ करो।',
    backAll: '← सभी सैलून',
    myBooking: 'मेरी बुकिंग',
    salonPanel: 'सैलून पैनल',
    panelSub: 'सैलून मालिक के लिए। अगला दबाते ही हर ग्राहक को नया नंबर लाइव दिखता है।',
    addSalonTitle: 'अपना सैलून जोड़ें',
    addSalonSub: 'अपना सैलून रजिस्टर करो ताकि पास के ग्राहक आपकी लाइव कतार देखकर नंबर बुक कर सकें।',
    open: 'खुला', closed: 'बंद', closedNow: 'अभी बंद है',
    walkIn: 'कोई इंतज़ार में नहीं — सीधे आ जाओ',
    from: 'शुरू', directions: 'रास्ता देखो',
    sampleLocation: 'सैंपल लोकेशन',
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
    errBookingFailed: 'बुकिंग सैलून तक नहीं पहुँची। इंटरनेट जाँचकर फिर कोशिश करो — अभी कोई नंबर नहीं मिला है।',
    errCancelFailed: 'रद्द करना सैलून तक नहीं पहुँचा। फिर कोशिश करो।',
    errReviewFailed: 'रिव्यू सेव नहीं हुआ। फिर कोशिश करो।',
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
    nextHint: 'मौजूदा ग्राहक हो जाए तो अगला दबाओ।',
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
    editSalonSub: 'सर्विस, दाम, समय, खुला/बंद और UPI आईडी।',
    openingTime: 'खुलने का समय', closingTime: 'बंद होने का समय',
    upiId: 'UPI आईडी (वैकल्पिक)', upiIdPh: 'yourname@upi',
    services: 'सर्विस',
    serviceName: 'सर्विस का नाम', price: 'दाम ₹', minutes: 'मिनट',
    addServiceRow: '+ सर्विस जोड़ो',
    saveChanges: 'बदलाव सेव करो', saving: 'सेव हो रहा है…',
    savedOk: 'सेव हो गया।',
    savedDemo: 'इस डिवाइस पर सेव हुआ (डेमो मोड)। सबके लिए सेव करने को बैकएंड जोड़ो।',
    errSave: 'सेव नहीं हुआ। फिर कोशिश करो।',
    errServicePrice: 'नाम वाली हर सर्विस का दाम ₹0 से ज़्यादा और मिनट 0 से ज़्यादा होना चाहिए। ठीक करो, या नाम मिटाकर वह सर्विस हटाओ।',
    errOfferPercent: 'ऑफ़र प्रतिशत 0 से 90 के बीच होना चाहिए।',
    errWeeklyHours: 'हफ़्ते के समय: खुले दिन बंद होने का समय खुलने के समय के बाद होना चाहिए।',
    errHolidayDate: 'छुट्टी की तारीख़ असली तारीख़ होनी चाहिए, जैसे 2026-12-25, कॉमा से अलग करके।',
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
    regSalonName: 'सैलून का नाम', regSalonNamePh: 'जैसे Royal Look सैलून',
    regArea: 'इलाका', regAreaPh: 'जैसे Station Road',
    regCity: 'शहर', regCityPh: 'जैसे Aurangabad',
    regPhone: 'सैलून का फ़ोन (10 अंक)',
    regPassword: 'मालिक का पासवर्ड', regPasswordPh: 'मालिक पैनल के लिए पासवर्ड रखो',
    regBarbers: 'नाई (कॉमा से अलग करो)', regBarbersPh: 'जैसे Ramesh Kumar, Imran Khan',
    regSubmit: 'सैलून जोड़ो', regSubmitting: 'जोड़ रहे हैं…',
    regDemoMsg: 'रजिस्ट्रेशन के लिए लाइव बैकएंड चाहिए। बैकएंड जुड़ने के बाद रजिस्टर करो — आपका सैलून हर ग्राहक को दिखेगा।',
    errRegFields: 'कृपया सैलून का नाम, शहर, इलाका, 10 अंकों का फ़ोन और मालिक पासवर्ड भरो।',
    errRegService: 'कृपया नाम और दाम के साथ कम से कम एक सर्विस जोड़ो।',
    errRegFailed: 'रजिस्ट्रेशन नहीं हुआ। जानकारी जाँचकर फिर कोशिश करो।',
    footerDemo: 'सैंपल सैलून डेटा के साथ डेमो। असली सैलून, असली लोकेशन और फ़ोन-से-फ़ोन लाइव अपडेट बैकएंड के साथ आएंगे।',
    footerLive: 'लाइव बैकएंड से जुड़ा है। सैलून, कतार और रिव्यू असली हैं।',
    barberQueueLine: '{barber}: अभी {now} चल रहा · {waiting} इंतज़ार में · लगभग {mins} मिनट लगेंगे',
    bookBar: 'बुक करो',
    back: '← वापस',
    nearMe: 'लाइव लोकेशन',
    nearMeLocating: 'आपका स्थान ढूँढ रहे हैं…',
    nearMeOn: 'आपसे असली दूरी के हिसाब से क्रम लगा है। स्थान सिर्फ़ आपके ब्राउज़र में रहता है।',
    nearMeDenied: 'स्थान की अनुमति नहीं मिली, इसलिए सैंपल दूरी दिखाई जा रही है।',
    nearMeFailed: 'आपका स्थान नहीं मिला, इसलिए सैंपल दूरी दिखाई जा रही है।',
    nearMeUnsupported: 'इस ब्राउज़र में स्थान नहीं चलता, इसलिए सैंपल दूरी दिखाई जा रही है।',
    fromYou: 'आपसे',
    directionTitle: 'रास्ता',
    directionBtn: 'रास्ता देखो',
    liveLocationBtn: 'मेरा लाइव स्थान दिखाओ',
    liveLocationOn: 'लाइव स्थान चालू है — नीला बिंदु आपके साथ चलता है।',
    locating: 'आपका स्थान ढूँढ रहे हैं… कृपया अनुमति दो।',
    geoDenied: 'स्थान की अनुमति नहीं मिली। सैलून का पिन फिर भी नक्शे पर है, और Google Maps से रास्ता फिर भी खुलेगा। ब्राउज़र सेटिंग में स्थान चालू करके फिर कोशिश करो।',
    geoTimeout: 'स्थान मिलने में समय लग रहा है। सैलून का पिन नक्शे पर है — फिर कोशिश करो।',
    geoUnavailable: 'अभी आपका स्थान नहीं मिल रहा (GPS बंद हो सकता है)। सैलून का पिन नक्शे पर है।',
    geoUnsupported: 'इस ब्राउज़र में स्थान नहीं चलता। सैलून का पिन नक्शे पर है।',
    retryLocation: 'स्थान फिर कोशिश करो',
    awayLive: '{dist} दूर · चलते ही अपडेट होता है',
    distanceLabel: 'दूरी',
    etaLabel: 'पहुँचने का समय',
    walking: 'पैदल',
    driving: 'गाड़ी से',
    routeSteps: 'रास्ते के चरण',
    routeLoading: 'सड़क वाला रास्ता ढूँढ रहे हैं…',
    routeStraightNote: 'सड़क वाला रूट नहीं मिला — सीधी दूरी दिखाई गई है।',
    routeFootFallback: 'पैदल रूट नहीं मिला, इसलिए गाड़ी वाला रूट दिखाया है।',
    openGoogleMaps: 'Google Maps में रास्ता खोलो',
    expandMap: '⛶ बड़ा रूट नक्शा देखो',
    shrinkMap: '✕ बड़ा नक्शा बंद करो',
    privacyNote: 'आपका स्थान सिर्फ़ आपके ब्राउज़र में रहता है — सर्वर पर कभी नहीं जाता।',
    sampleLocationNote: 'सैंपल स्थान: बैकएंड अभी जुड़ा नहीं है, इसलिए यह पिन अंदाज़न डेमो स्थान है, असली सैलून नहीं।',
    mapFailed: 'नक्शा लोड नहीं हुआ (नेटवर्क की दिक्कत)। नीचे Google Maps में रास्ता फिर भी खोल सकते हो।',
    noSalonLocation: 'इस सैलून ने अभी अपना नक्शे वाला स्थान नहीं दिया है।',
    arrivedNear: 'आप सैलून के बिल्कुल पास हैं!',
    stepDepart: 'अपने स्थान से शुरू करो',
    stepArrive: 'सैलून पहुँच गए',
    stepTurnLeft: 'बाएँ मुड़ो',
    stepTurnRight: 'दाएँ मुड़ो',
    stepSlightLeft: 'हल्का बाएँ रहो',
    stepSlightRight: 'हल्का दाएँ रहो',
    stepSharpLeft: 'तेज़ बाएँ मुड़ो',
    stepSharpRight: 'तेज़ दाएँ मुड़ो',
    stepStraight: 'सीधे जाओ',
    stepContinue: 'आगे बढ़ते रहो',
    stepRoundabout: 'गोल चक्कर से {n} नंबर निकास लो',
    stepMerge: 'मुख्य सड़क में मिलो',
    stepForkLeft: 'दो राहे पर बाएँ रहो',
    stepForkRight: 'दो राहे पर दाएँ रहो',
    stepOnto: '{road} पर',
    stepOnRoad: '{road} पर',
    minutesShort: '{n} मिनट',
    hoursMinutes: '{h} घंटा {m} मिनट',
    useMyLocation: 'मेरा मौजूदा स्थान लो',
    locationPublicNote: 'सिर्फ़ यह बटन दबाने पर आपका मौजूदा स्थान लिया जाएगा। यह आपके सैलून पेज पर सबको दिखेगा ताकि ग्राहक आपको ढूँढ सकें — बटन तभी दबाओ जब आप सैलून पर हो।',
    locationCaptured: 'स्थान मिल गया: {lat}, {lng}। यह आपके सैलून पेज पर सार्वजनिक होगा।',
    locationSavedAlready: 'सेव किया हुआ सैलून स्थान: {lat}, {lng} (सैलून पेज पर सार्वजनिक है)। बदलने के लिए सैलून पर जाकर बटन दबाओ।',
    locationCaptureFailed: 'स्थान नहीं मिला। अनुमति देकर सैलून पर फिर कोशिश करो।',
    queueProgress: 'कतार की प्रगति',
    installApp: 'ऐप लगाओ',
    mapLoading: 'नक्शा लोड हो रहा है…',
    starsAria: '{n} स्टार',
    anyBarber: 'कोई भी नाई (जो खाली हो)',
    anyBarberNote: 'अभी सबसे खाली नाई {barber} है ({waiting} इंतज़ार में) — बुकिंग पर जो सबसे खाली होगा, वही अपने आप मिल जाएगा।',
    yourBarber: 'आपका नाई',
    autoAssignedNote: '(अपने आप मिला — सबसे खाली नाई)',
    rating4: 'रेटिंग 4+',
    freeNow: 'अभी खाली',
    sortDefault: 'क्रम: सबसे पास पहले',
    sortRating: 'रेटिंग: ज़्यादा पहले',
    placeToggle: 'शहर / जगह बदलो',
    placePlaceholder: 'अपना शहर या जगह खोजो — जैसे Aurangabad, Patna',
    placeNote: 'जगह खोजने के लिए लिखा हुआ शब्द OpenStreetMap Nominatim को जाता है। आपका GPS स्थान हमारे सर्वर पर कभी नहीं जाता।',
    placeSearching: 'जगह खोज रहे हैं…',
    placeNoResults: 'इस खोज से कोई जगह नहीं मिली। शहर या इलाके का नाम फिर लिखो।',
    placeSearchFailed: 'जगह खोज जुड़ नहीं पाई (नेटवर्क की दिक्कत)। सैलून खोज और फ़िल्टर फिर भी चलेंगे — फिर कोशिश करो।',
    placeSelected: '{place} से सबसे पास वाले सैलून पहले दिखा रहे हैं।',
    placeClear: 'जगह हटाओ',
    fromPlace: '{place} से',
    viewList: 'नक्शा बंद करो', viewMap: 'नक्शा देखो',
    legendOpen: 'खुला सैलून', legendClosed: 'बंद सैलून', legendYou: 'आप',
    mapNoSalons: 'इन फ़िल्टर से नक्शे वाले स्थान वाला कोई सैलून नहीं मिला। सारे पिन देखने के लिए फ़िल्टर साफ़ करो।',
    errCityArea: 'कृपया शहर और इलाका भरो।',
    sortPriceLow: 'दाम: कम से ज़्यादा',
    sortPriceHigh: 'दाम: ज़्यादा से कम',
    clearFilters: 'खोज और फ़िल्टर साफ़ करो',
    salonPhoto: 'सैलून की फोटो',
    photoUrlPh: 'फोटो का लिंक (https://…) — या नीचे फ़ोन से चुनो',
    choosePhoto: 'फ़ोन से फोटो चुनो',
    photoNote: 'फोटो सेव होने से पहले आपके फ़ोन पर ही छोटी कर दी जाती है, ताकि हल्की और तेज़ रहे।',
    photoReady: 'फोटो तैयार है ({kb} KB) — लगाने के लिए बदलाव सेव करो दबाओ।',
    errPhoto: 'यह फोटो नहीं चल पाई। कृपया दूसरी तस्वीर चुनो।',
    errPhotoSave: 'फोटो सेव नहीं हुई (बहुत बड़ी या गलत प्रकार)। छोटी फोटो चुनकर फिर कोशिश करो।',
    shareQueue: 'WhatsApp पर भेजो',
    shareReport: 'रिपोर्ट WhatsApp पर भेजो',
    shareMsg: 'मेरा टोकन नंबर {token} है, {salon} में। नाई: {barber}। अंदाज़न इंतज़ार: लगभग {mins} मिनट। लाइव कतार: {url}',
    shareMsgNoBarber: 'मेरा टोकन नंबर {token} है, {salon} में। अंदाज़न इंतज़ार: लगभग {mins} मिनट। लाइव कतार: {url}',
    reportMsg: '{salon} — आज की रिपोर्ट: कुल {total} बुकिंग, {done} हो गए, अंदाज़न कमाई ₹{earnings}।',
    beepLabel: 'बारी पास आए तो आवाज़ (बीप) बजाओ',
    favOnly: 'पसंदीदा', favourite: 'पसंदीदा', addFavourite: 'पसंदीदा में जोड़ो',
    removeFavourite: 'पसंदीदा से हटाओ', verified: 'सत्यापित',
    offerOff: '{percent}% छूट', queuePaused: 'कतार रुकी है — छोटा विराम',
    queuePausedBtn: 'कतार रुकी है', closedToday: 'आज बंद है',
    holidayToday: 'आज छुट्टी है — सैलून बंद है',
    gallery: 'सैलून की फोटो', amenities: 'सुविधाएँ', languages: 'भाषाएँ',
    chooseServices: 'सर्विस चुनो (एक से ज़्यादा भी चुन सकते हो)',
    total: 'कुल', subtotal: 'कुल दाम', offerDiscount: 'ऑफ़र छूट',
    estTime: 'अंदाज़न समय', bookingNote: 'सैलून के लिए नोट (वैकल्पिक)',
    bookingNotePh: 'जैसे साइड छोटा, ऊपर लंबा रखना',
    styleLink: 'स्टाइल फोटो का लिंक (वैकल्पिक)', styleLinkPh: 'जो स्टाइल चाहिए उसकी फोटो का लिंक डालो',
    errStyleLink: 'स्टाइल लिंक http:// या https:// से शुरू होना चाहिए',
    proofCode: 'सैलून पर यह कोड दिखाओ', yourProof: 'आपका प्रूफ़ कोड',
    history: 'मेरी बुकिंग इतिहास', historySub: 'इस फ़ोन पर सेव बुकिंग। मोबाइल नंबर डालो तो सैलून सिस्टम से भी इतिहास आ जाएगा।',
    historyPhonePh: 'इतिहास के लिए मोबाइल नंबर', loadHistory: 'इतिहास लाओ',
    historyLoading: 'इतिहास आ रही है…', historyLoaded: 'इतिहास आ गई।',
    historyFailed: 'सिस्टम से इतिहास नहीं आई — इस फ़ोन पर सेव बुकिंग दिखा रहे हैं।',
    historyDemoNote: 'डेमो मोड: इतिहास सिर्फ़ इस फ़ोन पर सेव है।',
    noHistory: 'अभी कोई पुरानी बुकिंग नहीं है।', rebook: 'फिर बुक करो',
    cancelReasonTitle: 'रद्द क्यों कर रहे हो?', cancelReasonPh: 'वजह लिखो (वैकल्पिक)',
    cancelConfirm: 'हाँ, बुकिंग रद्द करो', cancelKeep: 'बुकिंग रहने दो',
    reasonPlan: 'योजना बदल गया', reasonLate: 'देर हो रही है', reasonPrice: 'दाम ज़्यादा है',
    reasonOther: 'दूसरी वजह', cancelledBecause: 'रद्द करने की वजह',
    reportSalon: 'इस सैलून की शिकायत करो', reportReason: 'दिक्कत क्या है?',
    reportWrongInfo: 'गलत जानकारी', reportClosed: 'सैलून बंद था',
    reportBehaviour: 'बुरा व्यवहार', reportPrice: 'दाम अलग बताया गया',
    reportOther: 'कुछ और', reportTextPh: 'क्या हुआ, बताओ (वैकल्पिक)',
    reportPhone: 'आपका मोबाइल (वैकल्पिक)', reportSubmit: 'शिकायत भेजो',
    reportThanks: 'धन्यवाद — शिकायत भेज दी गई।', reportSavedDemo: 'धन्यवाद — शिकायत इस फ़ोन पर सेव हो गई (डेमो मोड)।',
    reportFailed: 'शिकायत नहीं गई। फिर कोशिश करो।',
    barberRating: 'अपने नाई को रेटिंग दो', ownerReply: 'सैलून मालिक का जवाब',
    weeklyHours: 'हफ़्ते का समय', holidays: 'छुट्टियाँ', holidayOn: 'छुट्टी: {date}',
    dayMon: 'सोमवार', dayTue: 'मंगलवार', dayWed: 'बुधवार', dayThu: 'गुरुवार',
    dayFri: 'शुक्रवार', daySat: 'शनिवार', daySun: 'रविवार', dayClosed: 'बंद',
    sourceWalkIn: 'बिना बुकिंग आए', sourceOnline: 'ऑनलाइन',
    walkInTitle: 'बिना बुकिंग आए ग्राहक — नंबर दो',
    walkInSub: 'ग्राहक सैलून पर है। यहीं से अगला टोकन दे दो।',
    walkInName: 'ग्राहक का नाम', walkInPhone: 'मोबाइल (वैकल्पिक)',
    walkInGive: 'टोकन नंबर दो', walkInDone: '{name} को टोकन {token} मिला। प्रूफ़ कोड: {code}',
    errWalkInName: 'कृपया ग्राहक का नाम लिखो।',
    pauseQueue: 'कतार रोको (विराम)', resumeQueue: 'कतार रुकी है — फिर शुरू करने को दबाओ',
    queuePausedNote: 'कतार रुकी रहने पर नई ऑनलाइन बुकिंग बंद रहती है।',
    todayBookings: 'आज की बुकिंग',
    barbersTitle: 'नाई', barberNamePh: 'नाई का नाम', addBarber: '+ नाई जोड़ो',
    removeBarber: 'हटाओ', saveBarbers: 'नाई के नाम सेव करो', barbersSaved: 'नाई सेव हो गए।',
    errBarberName: 'नाई का नाम खाली नहीं हो सकता।', errBarberLast: 'कम से कम एक नाई रखो।',
    serviceOn: 'चालू', serviceOff: 'बंद',
    offerTitle: 'ऑफ़र', offerName: 'ऑफ़र का नाम', offerNamePh: 'जैसे हफ़्ते के दिन का ऑफ़र',
    offerPercent: 'छूट %', offerRemove: 'ऑफ़र हटाओ',
    offerNote: 'छूट बुकिंग के कुल दाम पर अपने आप लग जाती है।',
    amenitiesEdit: 'सुविधाएँ (कॉमा से अलग करो)', amenitiesPh: 'जैसे एसी, पार्किंग, UPI, वाई-फ़ाई',
    languagesEdit: 'भाषाएँ (कॉमा से अलग करो)', languagesPh: 'जैसे हिंदी, अंग्रेज़ी, भोजपुरी',
    holidaysEdit: 'छुट्टी की तारीख़ें (कॉमा से अलग करो)', holidaysPh: 'जैसे 2026-12-25, 2027-01-01',
    weeklyEditNote: 'हर दिन का खुलने/बंद होने का समय रखो। हफ़्ते की छुट्टी वाले दिन बंद टिक करो।',
    galleryEdit: 'सैलून गैलरी फोटो (ज़्यादा से ज़्यादा 5)', galleryAdd: 'गैलरी फोटो जोड़ो',
    galleryFull: 'गैलरी भर गई है (5 फोटो)। नई जोड़ने के लिए एक हटाओ।',
    galleryRemove: 'फोटो हटाओ', galleryNote: 'फोटो सेव होने से पहले आपके फ़ोन पर छोटी कर दी जाती हैं।',
    accountTitle: 'खाता सुरक्षा', changePassword: 'पासवर्ड बदलो',
    currentPassword: 'मौजूदा पासवर्ड', newPassword: 'नया पासवर्ड',
    passwordChanged: 'पासवर्ड बदल गया।', errPasswordFields: 'कृपया मौजूदा और नया पासवर्ड भरो।',
    errPasswordWrong: 'मौजूदा पासवर्ड गलत है।', errPasswordShort: 'नया पासवर्ड कम से कम 6 अक्षर का रखो।',
    recoveryTitle: 'रिकवरी कोड', recoverySub: 'पासवर्ड भूल जाओ तो इस कोड से नया पासवर्ड बन जाएगा। इसे संभालकर रखो — जिसके पास यह कोड है, वह पासवर्ड बदल सकता है।',
    recoveryMake: 'नया रिकवरी कोड बनाओ', recoveryOnce: 'यह कोड अभी सेव कर लो — सिर्फ़ एक बार दिखता है। नया कोड बनाने से पुराना बंद हो जाता है।',
    copyCode: 'कोड कॉपी करो', copied: 'कॉपी हो गया!', copyFailed: 'कॉपी नहीं हुआ — कोड लिख लो।',
    forgotPassword: 'पासवर्ड भूल गए?', forgotTitle: 'रिकवरी कोड से पासवर्ड रीसेट करो',
    salonIdLabel: 'सैलून आईडी / यूज़रनेम', salonIdPh: 'जैसे royal-look',
    recoveryCodeLabel: 'रिकवरी कोड', resetPasswordBtn: 'नया पासवर्ड रखो',
    resetDone: 'पासवर्ड रीसेट हो गया। अब नए पासवर्ड से लॉगिन करो।',
    resetFailed: 'रीसेट नहीं हुआ — सैलून आईडी और रिकवरी कोड जाँचो।',
    resetDemoNote: 'डेमो मोड: अगर रिकवरी कोड इसी फ़ोन पर बना था तो रीसेट यहीं काम करेगा। लाइव बैकएंड पर किसी भी फ़ोन से काम करेगा।',
    errResetFields: 'कृपया सैलून आईडी, रिकवरी कोड और नया पासवर्ड भरो।',
    reviewReplyPh: 'इस रिव्यू का जवाब लिखो…', replyBtn: 'जवाब दो',
    replySaved: 'जवाब सेव हो गया।', ownerReviews: 'रिव्यू — ग्राहकों को जवाब दो',
    registerRecoveryTitle: 'आपका रिकवरी कोड — अभी सेव कर लो',
    registerRecoveryNote: 'सिर्फ़ एक बार दिखता है। पासवर्ड भूल गए तो यही कोड वापस अंदर ले जाएगा।',
    goToPanel: 'मेरे सैलून पैनल पर जाओ',
    tokenLabel: 'टोकन', statusLabel: 'स्थिति',
    ownerTabQueue: 'कतार', ownerTabSalon: 'सैलून',
    ownerTabReport: 'रिपोर्ट', ownerTabSettings: 'सेटिंग',
    nextBtn: 'अगला नंबर',
    whatsappLabel: 'WhatsApp नंबर (वैकल्पिक)',
    whatsappPh: '10 अंकों का WhatsApp नंबर — खाली छोड़ो तो सैलून का फ़ोन चलेगा',
    whatsappNote: 'ग्राहक WhatsApp दबाएगा तो संदेश इसी नंबर पर जाएगा। खाली छोड़ो तो सैलून का फ़ोन नंबर चलेगा।',
    errWhatsapp: 'WhatsApp नंबर सही 10 अंकों का मोबाइल नंबर रखो, या खाली छोड़ दो।',
    reviewBarber: 'नाई',
    historyProofPh: 'प्रूफ़ कोड (जैसे HC-ABC12)',
    historyNeedProof: 'आपकी सुरक्षा के लिए इस इतिहास में आपका मोबाइल नंबर या बुकिंग का प्रूफ़ कोड चाहिए। एक भरकर फिर कोशिश करो — इस फ़ोन पर सेव बुकिंग नीचे फिर भी दिख रही है।',
    historyProofNote: 'बुकिंग के बाद आपका प्रूफ़ कोड इस फ़ोन पर सेव रहता है और अपने आप भेजा जाता है। नए फ़ोन पर कोड या मोबाइल नंबर लिखो।',
    proofVerifyTitle: 'पक्का करो कि यह आपकी बुकिंग है',
    proofVerifySub: 'सैलून सिस्टम ने यह बुकिंग दिखाने से पहले सबूत माँगा है। अपना मोबाइल नंबर या प्रूफ़ कोड लिखो — यह इसी फ़ोन पर रहता है।',
    proofVerifyBtn: 'पक्का करके लाओ',
    proofVerifyFailed: 'वह मोबाइल नंबर / प्रूफ़ कोड नहीं मिला। जाँचकर फिर कोशिश करो।',
    profileTitle: 'प्रोफ़ाइल', guestName: 'मेहमान',
    profileGuestSub: 'एक बार बुक करो, नाम और फ़ोन इसी फ़ोन पर सेव रहेंगे।',
    profileSavedSub: 'सिर्फ़ इसी फ़ोन पर सेव है — कोई अकाउंट नहीं, कोई पासवर्ड नहीं।',
    profileEditTitle: 'आपकी जानकारी', saveProfile: 'जानकारी सेव करो',
    profileSaved: 'इस फ़ोन पर सेव हो गया।', errProfilePhone: 'फ़ोन सही 10 अंकों का मोबाइल नंबर रखो, या खाली छोड़ दो।',
    menuBookingsSub: 'आपका लाइव टोकन और पुरानी बुकिंग',
    menuFav: 'पसंदीदा', menuFavSub: 'जिन सैलून पर दिल लगाया है',
    menuListSub: 'कोई भी अपना सैलून जोड़ सकता है',
    menuOwner: 'मालिक लॉगिन / पैनल', menuOwnerSub: 'अपनी सैलून कतार और बुकिंग संभालो',
    menuLang: 'भाषा', menuLangSub: 'हिंदी या English',
    menuDark: 'डार्क मोड', menuDarkSub: 'रात में आँखों के लिए आरामदायक',
    menuHelp: 'मदद / गाइड', menuHelpSub: 'बुकिंग और टोकन कैसे काम करते हैं',
    helpStep1: '1. पास का सैलून चुनो, सर्विस और नाई चुनो।',
    helpStep2: '2. घर से नंबर बुक करो — टोकन और प्रूफ़ कोड मेरी बुकिंग में दिखेगा।',
    helpStep3: '3. लाइव कतार देखो और अपने नंबर से ठीक पहले सैलून पहुँचो। पैसा सैलून पर दो।',
    helpOwner: 'सैलून मालिक: सैलून जोड़ें से अपना सैलून जोड़ो, फिर मालिक लॉगिन से कतार चलाओ।',
    locationDefault: 'आपका इलाका', locationLiveSub: 'लाइव लोकेशन चालू है',
    locationPlaceSub: 'इस जगह से सबसे पास वाले पहले',
    locationIdleSub: 'लाइव लोकेशन',
    salonCount: '{n} सैलून', salonCountOne: '1 सैलून',
    priceFrom: '\u20b9{n} से', waitingChip: '{n} इंतज़ार में',
    etaRange: '~{low}\u2013{high} मिनट लगेंगे',
    accountSub: 'आपका अकाउंट \u2014 बुकिंग, पसंदीदा और आपका सैलून यहाँ सेव रहते हैं।',
    goHome: 'सैलून देखो', activeBookingTitle: 'आज की आपकी बुकिंग',
    secSalonDetails: 'सैलून की जानकारी', secLocation: 'सैलून का स्थान (GPS)',
    secServices: 'सर्विस और दाम', secBarberTiming: 'नाई और समय',
    secPhoto: 'सैलून की फोटो (वैकल्पिक)', secOwner: 'मालिक खाता',
    regPhotoNote: 'अपने सैलून के सामने या कुर्सियों की फोटो जोड़ो। सेव होने से पहले फोटो आपके फ़ोन पर छोटी कर दी जाती है।',
    statusPillWaiting: 'इंतज़ार में', statusPillTurn: 'आपकी बारी',
    authLoginTitle: 'लॉगिन करो', authRegisterTitle: 'अकाउंट बनाओ',
    authSub: 'नाम, मोबाइल और पासवर्ड — कोई OTP नहीं, कोई स्पैम नहीं।',
    authReasonFav: 'पसंदीदा अपने अकाउंट में सेव करने के लिए लॉगिन करो।',
    authReasonBookings: 'लाइव स्थिति के साथ अपनी बुकिंग देखने के लिए लॉगिन करो।',
    authReasonList: 'पहले लॉगिन करो, फिर सैलून जोड़ो। सैलून तुरंत लाइव हो जाएगा।',
    authReasonProfile: 'प्रोफ़ाइल का यह हिस्सा खोलने के लिए लॉगिन करो।',
    authReasonGeneric: 'आगे बढ़ने के लिए लॉगिन करो।',
    authCreate: 'अकाउंट बनाओ', authHaveAccount: 'पहले से अकाउंट है? लॉगिन करो',
    authNoAccount: 'नए हो? अकाउंट बनाओ',
    authDemoNote: 'डेमो मोड: यह अकाउंट सिर्फ़ इसी डिवाइस पर सेव है। लाइव बैकएंड जुड़ते ही असली अकाउंट बन जाएगा।',
    authErrFields: 'कृपया नाम, सही 10 अंकों का मोबाइल और पासवर्ड (6+ अक्षर) भरो।',
    authErrLoginFields: 'कृपया सही 10 अंकों का मोबाइल और पासवर्ड भरो।',
    authErrExists: 'इस मोबाइल से अकाउंट पहले से है। कृपया लॉगिन करो।',
    authErrWrong: 'मोबाइल नंबर या पासवर्ड गलत है। फिर कोशिश करो।',
    authErrBackend: 'सर्वर से संपर्क नहीं हुआ। इंटरनेट जाँचकर फिर कोशिश करो।',
    authWorking: 'रुको…', retry: 'फिर कोशिश करो',
    guestHistoryLink: 'अकाउंट नहीं है? मोबाइल नंबर से बुकिंग देखो',
    signOut: 'साइन आउट', signOutSub: 'इस डिवाइस से लॉगआउट करो',
    mySalon: 'मेरा सैलून', mySalonSub: 'जानकारी बदलो, खुला/बंद, कतार और रिपोर्ट',
    loginRow: 'लॉगिन / अकाउंट बनाओ',
    loginRowSub: 'बुकिंग, पसंदीदा और आपका सैलून एक जगह',
    favouritesTitle: 'पसंदीदा', favouritesEmpty: 'अभी कोई पसंदीदा सैलून नहीं है। सैलून पर दिल दबाकर यहाँ सेव करो।',
    backendDown: 'सर्वर से संपर्क नहीं हो रहा। सैंपल सैलून दिख रहे हैं — इंटरनेट जाँचकर फिर कोशिश करो।',
    createAccountCta: 'अकाउंट बनाओ ताकि यह बुकिंग मेरी बुकिंग में हमेशा दिखे',
    createAccountBtn: 'अकाउंट बनाओ',
    editMySalon: 'सैलून की जानकारी बदलो', openCloseSalon: 'सैलून खुला / बंद',
    salonLiveNote: 'आपका सैलून लाइव है। पास के ग्राहक इसे देखकर बुक कर सकते हैं।',
    ownerQueue: 'कतार', ownerReport: 'रिपोर्ट',
    peopleAheadShort: 'आगे {n}', mapStripBook: 'बुक करो',
    authReasonBooking: 'लॉगिन करो ताकि यह बुकिंग आपके अकाउंट में सेव हो और मेरी बुकिंग में हमेशा दिखे।',
    authReasonSave: 'पहले अकाउंट बनाओ — अकाउंट नहीं है तो यह सेव नहीं होगा।',
    guestTokenLink: 'बिना अकाउंट टोकन लो',
    guestTokenNote: 'यह बुकिंग अकाउंट में सेव नहीं होगी।',
    themeDark: 'डार्क मोड चालू करो',
    themeLight: 'लाइट मोड चालू करो',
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

// Hero headline rises word by word. Re-split only when the text changes
// (language switch), so polling re-renders never restart the animation.
function splitHeroTitle() {
  const el = document.querySelector('.hero-title');
  if (!el) return;
  const text = t('heroTitle');
  if (el.dataset.splitText === text) return;
  el.dataset.splitText = text;
  el.innerHTML = text.split(' ').map((word, i) =>
    '<span class="hero-word" style="animation-delay:' + (i * 90) + 'ms">' +
    esc(word) + '</span>').join(' ');
}

function applyStaticStrings() {
  document.documentElement.lang = lang === 'hi' ? 'hi' : 'en';
  document.querySelectorAll('[data-i18n]').forEach((el) => {
    if (el.classList.contains('hero-title')) return; // handled by splitHeroTitle
    const text = t(el.dataset.i18n);
    // Never show a raw key: if a stale cached app.js lacks the string,
    // keep the readable text already in the HTML instead.
    if (text === el.dataset.i18n && el.textContent.trim() &&
        el.textContent.trim() !== el.dataset.i18n) return;
    el.textContent = text;
  });
  splitHeroTitle();
  const nearMsg = $('near-me-msg');
  if (nearMsg) nearMsg.textContent = nearMeMessageKey ? t(nearMeMessageKey) : '';
  const placeMsg = $('place-msg');
  if (placeMsg) {
    placeMsg.textContent = placeMsgKey
      ? t(placeMsgKey, placeSearch ? { place: placeSearch.label } : undefined)
      : '';
  }
  const placeChip = $('place-selected');
  if (placeChip) {
    placeChip.hidden = !placeSearch;
    const chipLabel = $('place-selected-label');
    if (chipLabel && placeSearch) chipLabel.textContent = placeSearch.label;
  }
  document.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
    const text = t(el.dataset.i18nPlaceholder);
    if (text === el.dataset.i18nPlaceholder && el.placeholder) return;
    el.placeholder = text;
  });
  document.querySelectorAll('.lang-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.lang === lang);
    btn.setAttribute('aria-pressed', btn.dataset.lang === lang ? 'true' : 'false');
  });
  updateLocationHead();
  updateProfileAvatar();
}

// Dark location panel head: chosen place / live location / default.
function updateLocationHead() {
  const title = $('location-title');
  const status = $('location-status');
  if (!title || !status) return;
  if (placeSearch) {
    title.textContent = placeSearch.label;
    status.textContent = t('locationPlaceSub');
  } else if (nearMeActive && userLocation) {
    title.textContent = t('locationDefault');
    status.textContent = t('locationLiveSub');
  } else {
    title.textContent = t('locationDefault');
    status.textContent = t('locationIdleSub');
  }
}

// ---------------------------------------------------------------------------
// Sample demo data. This is not real salon data — a backend with real
// salons, real location and live updates is the next step.
// lat/lng are approximate sample locations near Aurangabad, Bihar (same
// sample coordinates as the app and backend), not real salon addresses.
// ---------------------------------------------------------------------------
const sampleSalons = [
  {
    id: 'royal-look', name: 'Royal Look Salon', area: 'Station Road', city: 'Aurangabad',
    distanceKm: 0.4, rating: 4.6, reviewCount: 212, phone: '+91 98765 43210',
    isOpen: true, currentNumber: 7, lastToken: 11,
    openTime: '10:00', closeTime: '21:00',
    lat: 24.7521, lng: 84.3743, photoUrl: '', upiId: 'royallook@upi',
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
    id: 'style-point', name: 'Style Point', area: 'Main Market', city: 'Aurangabad',
    distanceKm: 0.8, rating: 4.3, reviewCount: 148, phone: '+91 98765 43211',
    isOpen: true, currentNumber: 3, lastToken: 5,
    openTime: '09:30', closeTime: '21:30',
    lat: 24.7502, lng: 84.3711, photoUrl: '', upiId: '',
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
    id: 'new-fashion', name: 'New Fashion Hair Dresser', area: 'Bus Stand Road', city: 'Aurangabad',
    distanceKm: 1.2, rating: 4.1, reviewCount: 96, phone: '+91 98765 43212',
    isOpen: true, currentNumber: 12, lastToken: 12,
    openTime: '09:00', closeTime: '20:00',
    lat: 24.7550, lng: 84.3780, photoUrl: '', upiId: '',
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
    id: 'classic-cuts', name: 'Classic Cuts', area: 'College Road', city: 'Aurangabad',
    distanceKm: 1.6, rating: 4.8, reviewCount: 324, phone: '+91 98765 43213',
    isOpen: false, currentNumber: 0, lastToken: 0,
    openTime: '10:00', closeTime: '20:30',
    lat: 24.7480, lng: 84.3690, photoUrl: '', upiId: '',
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
    id: 'smart-look', name: 'Smart Look Salon', area: 'Cinema Road', city: 'Aurangabad',
    distanceKm: 2.1, rating: 4.4, reviewCount: 187, phone: '+91 98765 43214',
    isOpen: true, currentNumber: 5, lastToken: 9,
    openTime: '10:00', closeTime: '21:00',
    lat: 24.7530, lng: 84.3800, photoUrl: '', upiId: '',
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
    id: 'golden-scissors', name: 'Golden Scissors', area: 'Old Town', city: 'Aurangabad',
    distanceKm: 2.8, rating: 3.9, reviewCount: 74, phone: '+91 98765 43215',
    isOpen: false, currentNumber: 0, lastToken: 0,
    openTime: '09:00', closeTime: '19:30',
    lat: 24.7460, lng: 84.3660, photoUrl: '', upiId: '',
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


// Cycle 1 demo enrichment: gallery / amenities / languages / offer /
// weekly hours / holidays / verified / queue pause on the sample salons,
// so every new screen works in demo mode too. Gallery pictures are small
// generated SVG tiles (no external photo URLs, works offline).
function demoGallerySvg(label, c1, c2) {
  const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="640" height="420">' +
    '<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">' +
    '<stop offset="0" stop-color="' + c1 + '"/><stop offset="1" stop-color="' + c2 + '"/>' +
    '</linearGradient><radialGradient id="r" cx="0.82" cy="0.08" r="0.75">' +
    '<stop offset="0" stop-color="#f0d9a8" stop-opacity="0.5"/>' +
    '<stop offset="1" stop-color="#f0d9a8" stop-opacity="0"/></radialGradient></defs>' +
    '<rect width="640" height="420" fill="url(#g)"/><rect width="640" height="420" fill="url(#r)"/>' +
    '<rect x="18" y="18" width="604" height="384" rx="22" fill="none" ' +
    'stroke="#d9a84e" stroke-opacity="0.45" stroke-width="2"/>' +
    '<circle cx="320" cy="178" r="96" fill="none" stroke="#e8c37a" stroke-opacity="0.35" stroke-width="2"/>' +
    '<circle cx="320" cy="178" r="78" fill="rgba(250,246,238,0.07)" stroke="#e8c37a" stroke-width="4"/>' +
    '<text x="320" y="206" font-family="Georgia,serif" font-size="72" fill="#f4e3bb" ' +
    'text-anchor="middle">&#9986;</text>' +
    '<text x="320" y="338" font-family="Georgia,serif" font-size="34" fill="#f4e3bb" ' +
    'text-anchor="middle">' + label + '</text></svg>';
  return 'data:image/svg+xml;utf8,' + encodeURIComponent(svg);
}
const DAY_KEYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
function defaultWeekly(open, close, closedDays) {
  const weekly = {};
  DAY_KEYS.forEach((day) => {
    weekly[day] = { open, close, closed: (closedDays || []).includes(day) };
  });
  return weekly;
}
(function enrichSampleSalons() {
  const byId = {};
  sampleSalons.forEach((salon) => {
    byId[salon.id] = salon;
    salon.gallery = [];
    salon.amenities = [];
    salon.languages = ['Hindi'];
    salon.offer = null;
    salon.weeklyHours = defaultWeekly(salon.openTime, salon.closeTime, []);
    salon.holidays = [];
    salon.queuePaused = false;
    salon.verified = false;
    salon.services.forEach((svc) => { svc.active = true; });
    salon.reviews.forEach((review, i) => {
      review.id = salon.id + '-r' + (i + 1);
      review.barber = salon.barbers[0] || '';
      review.barberStars = review.stars;
      review.ownerReply = '';
    });
  });
  const royal = byId['royal-look'];
  royal.verified = false;
  royal.offer = { title: 'Weekday offer', percent: 20 };
  royal.amenities = ['AC', 'Parking', 'UPI accepted', 'Waiting chairs'];
  royal.languages = ['Hindi', 'English', 'Bhojpuri'];
  royal.gallery = [
    demoGallerySvg('Royal Look', '#4a3418', '#17140f'),
    demoGallerySvg('Haircut chair', '#3a2c1c', '#241a0e'),
    demoGallerySvg('Beard trim', '#513a1e', '#1c150d'),
  ];
  sampleSalons.forEach((salon) => { if (salon.whatsapp == null) salon.whatsapp = ''; });
  royal.whatsapp = '+91 98765 43219'; // sample: WhatsApp differs from salon phone
  royal.reviews[0].ownerReply = 'Dhanyavaad Amit ji! Sunday ko bhi aaiye, number pehle se book kar dijiyega.';
  const style = byId['style-point'];
  style.amenities = ['AC', 'UPI accepted'];
  style.languages = ['Hindi', 'English'];
  style.gallery = [demoGallerySvg('Style Point', '#33302a', '#141210')];
  style.weeklyHours = defaultWeekly(style.openTime, style.closeTime, ['tue']);
  const fashion = byId['new-fashion'];
  fashion.offer = { title: 'Morning offer', percent: 10 };
  fashion.amenities = ['UPI accepted'];
  fashion.languages = ['Hindi', 'Magahi'];
  const classic = byId['classic-cuts'];
  classic.verified = false;
  classic.amenities = ['AC', 'Parking', 'Card accepted'];
  classic.languages = ['Hindi', 'English'];
  classic.gallery = [
    demoGallerySvg('Classic Cuts', '#2e2a24', '#141210'),
    demoGallerySvg('Hair spa', '#43301c', '#17140f'),
  ];
  const smart = byId['smart-look'];
  smart.amenities = ['AC'];
  smart.languages = ['Hindi'];
})();

let salons = sampleSalons;
let booking = null; // { id, salonId, serviceName, token, customerName, customerPhone, barber, status, createdAt }
let ratingGiven = false;
let selectedSalonId = null;
let selectedServiceName = null;
let selectedServices = []; // multi-service pick (names), detail page
let barberReviewStars = 0;
let favourites = new Set();
try {
  favourites = new Set(JSON.parse(localStorage.getItem('hc-favourites') || '[]')
    .map(String));
} catch (err) { /* private mode: favourites stay in memory */ }
let historyBookings = []; // local saved + backend history, newest first
let historyMsgKey = '';
let ownerTab = 'queue'; // queue | salon | report | settings
let bookingProofNeeded = false; // backend 403 on booking sync: ask phone/code
let proofVerifyMsgKey = '';
let cancelReasonPick = '';
let showCancelForm = false;
let showReportForm = false;
let showForgotForm = false;
let recoveryCodeShown = ''; // shown once, then cleared on logout/navigation
let registerRecoveryCode = '';
let walkInMsg = '';
let rebookPrefill = null; // { name, phone } applied once on detail render
let editGallery = null; // pending gallery list in owner edit form
let editGallerySalonId = null;
let selectedBarber = null;
let reviewStars = 0;
let owner = null; // { salonId, token } after login
let localBookings = []; // demo-mode bookings, newest first
let panelBookings = []; // bookings shown in the owner panel
let ownerReport = null; // report from backend, when connected
let currentView = 'salons';
let notifiedForBookingId = null; // browser Notification sent once per booking
let beepedForBookingId = null; // reminder beep played once per booking
let beepOn = false; // sound reminder, DEFAULT OFF, remembered per device
try { beepOn = localStorage.getItem('hc-beep') === '1'; } catch (err) { /* off */ }
let editPhotoValue = null; // owner photo pending save (data URI / URL / '')
let editPhotoStatus = ''; // sticky status line under the photo picker
let listLoading = true;
// Live location is kept only in this tab's memory — never sent to a server.
let userLocation = null; // { lat, lng, accuracy }
let nearMeActive = false;
let nearMeMessageKey = '';
let justBooked = false; // token pop + confetti, once, right after booking
let placeSearch = null; // { label, lat, lng } — Nominatim se chuni jagah
let placeMsgKey = '';
let listViewMode = 'list'; // 'list' | 'map'
let regLocation = null; // owner-captured salon location (register form)
let regPhoto = ''; // shrunk salon photo data URI (register form, optional)
let regPhotoStatus = '';
let editLocation = null; // owner-captured salon location (edit form)
const reducedMotion = () =>
  window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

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
  if (!res.ok) {
    const err = new Error('Request failed: ' + res.status);
    err.status = res.status; // callers branch on 403 (proof needed) etc.
    throw err;
  }
  const text = await res.text();
  return text ? JSON.parse(text) : {};
}
const apiGet = (path, token) => apiRequest('GET', path, null, token);
const apiPost = (path, body, token) => apiRequest('POST', path, body || {}, token);
const apiPut = (path, body, token) => apiRequest('PUT', path, body || {}, token);

const liveBackend = () => Boolean(API_BASE_URL && backendConnected);

// A coordinate is valid only as a finite number inside its range.
// (0, 0) is treated as "not set" by the caller pairing lat+lng.
function parseCoord(value, limit) {
  if (value == null || value === '') return null;
  const num = Number(value);
  if (!Number.isFinite(num) || Math.abs(num) > limit) return null;
  return num;
}
function salonCoords(salon) {
  if (!salon || salon.lat == null || salon.lng == null) return null;
  if (salon.lat === 0 && salon.lng === 0) return null;
  return { lat: salon.lat, lng: salon.lng };
}

// The API may use snake_case; normalise a salon object to the shape the
// site uses. Missing fields fall back to sensible defaults.
function toTime24(value, fallback) {
  const match = /^(\d{1,2}):(\d{2})\s*(AM|PM)?$/i.exec(String(value || '').trim());
  if (!match) return fallback;
  let hour = Number(match[1]);
  const period = (match[3] || '').toUpperCase();
  if (period === 'PM' && hour < 12) hour += 12;
  if (period === 'AM' && hour === 12) hour = 0;
  if (hour > 23) return fallback;
  return String(hour).padStart(2, '0') + ':' + match[2];
}
function normaliseOffer(offer) {
  if (!offer || typeof offer !== 'object') return null;
  const percent = Number(offer.percent);
  if (!percent || percent <= 0) return null;
  return { title: offer.title || '', percent: Math.min(90, percent) };
}
function normaliseWeekly(weekly, open, close) {
  const out = defaultWeekly(open, close, []);
  if (weekly && typeof weekly === 'object') {
    DAY_KEYS.forEach((day) => {
      const d = weekly[day];
      if (d && typeof d === 'object') {
        out[day] = {
          open: toTime24(d.open, open),
          close: toTime24(d.close, close),
          closed: Boolean(d.closed),
        };
      }
    });
  }
  return out;
}
function normaliseReview(r) {
  return {
    id: r.id != null ? r.id : '',
    name: r.name || r.customer_name || 'Guest',
    stars: r.stars || 0,
    text: r.text || '',
    barber: r.barber || r.barber_name || r.barberName || '',
    barberStars: r.barber_stars != null ? r.barber_stars
      : (r.barberStars != null ? r.barberStars : 0),
    ownerReply: r.owner_reply || r.ownerReply || r.reply || '',
  };
}
function normaliseSalon(s) {
  return {
    id: s.id,
    name: s.name || 'Salon',
    area: s.area || '',
    city: s.city || '',
    distanceKm: s.distance_km != null ? s.distance_km : (s.distanceKm || 0),
    rating: s.rating || 0,
    reviewCount: s.review_count != null ? s.review_count : (s.reviewCount || 0),
    phone: s.phone || '',
    whatsapp: s.whatsapp || s.whatsapp_number || s.whatsappNumber || '',
    isOpen: s.is_open != null ? s.is_open : !!s.isOpen,
    // Owner ka apna on/off switch. isOpen effective hai (raat/holiday par
    // band dikh sakta hai); edit/panel toggle manual se bharna chahiye,
    // warna raat ko koi edit save karte hi salon hamesha band save hoga.
    manualIsOpen: s.manual_is_open != null ? Boolean(s.manual_is_open)
      : (s.manualIsOpen != null ? Boolean(s.manualIsOpen)
        : (s.is_open != null ? Boolean(s.is_open) : !!s.isOpen)),
    currentNumber: s.current_number != null ? s.current_number : (s.currentNumber || 0),
    lastToken: s.last_token != null ? s.last_token : (s.lastToken || 0),
    openTime: toTime24(s.opening_time || s.open_time || s.openTime, '10:00'),
    closeTime: toTime24(s.closing_time || s.close_time || s.closeTime, '21:00'),
    // Backend may send lat/lng or latitude/longitude, as numbers or strings.
    lat: parseCoord(s.lat != null ? s.lat : s.latitude, 90),
    lng: parseCoord(
      s.lng != null ? s.lng : (s.longitude != null ? s.longitude : s.lon), 180),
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
      name: svc.name, price: svc.price,
      minutes: svc.duration_min != null ? svc.duration_min
        : (svc.minutes != null ? svc.minutes : 20),
      active: svc.active !== false,
    })),
    reviews: (s.reviews || []).map((r) => normaliseReview(r)),
    gallery: Array.isArray(s.gallery) ? s.gallery.filter(Boolean).slice(0, 5) : [],
    amenities: Array.isArray(s.amenities) ? s.amenities.filter(Boolean) : [],
    languages: Array.isArray(s.languages) ? s.languages.filter(Boolean) : [],
    offer: normaliseOffer(s.offer),
    weeklyHours: normaliseWeekly(s.weekly_hours || s.weeklyHours,
      toTime24(s.opening_time || s.open_time || s.openTime, '10:00'),
      toTime24(s.closing_time || s.close_time || s.closeTime, '21:00')),
    holidays: Array.isArray(s.holidays) ? s.holidays.filter(Boolean) : [],
    queuePaused: Boolean(s.queue_paused != null ? s.queue_paused : s.queuePaused),
    verified: s.verified === true,
  };
}

function normaliseBooking(b, salonId) {
  const services = Array.isArray(b.services)
    ? b.services.map((svc) => (typeof svc === 'string' ? svc : svc.name))
        .filter(Boolean)
    : [];
  const serviceName = b.service_name || b.serviceName || b.service ||
    services.join(' + ');
  return {
    id: b.id,
    salonId: b.salon_id || b.salonId || salonId,
    salonName: b.salon_name || b.salonName || '',
    serviceName,
    services: services.length ? services : (serviceName ? [serviceName] : []),
    token: b.token != null ? b.token : (b.token_number || 0),
    customerName: b.customer_name || b.customerName || 'Guest',
    customerPhone: b.customer_phone || b.customerPhone || b.phone || '',
    barber: b.barber || '',
    autoAssigned: Boolean(b.auto_assigned != null ? b.auto_assigned : b.autoAssigned),
    status: b.status || 'waiting',
    note: b.note || '',
    styleLink: b.style_link || b.styleLink || '',
    totalPrice: b.total_price != null ? b.total_price
      : (b.totalPrice != null ? b.totalPrice : null),
    estMinutes: b.est_minutes != null ? b.est_minutes
      : (b.estMinutes != null ? b.estMinutes : null),
    proofCode: b.proof_code || b.proofCode || b.proof || '',
    cancelReason: b.cancel_reason || b.cancelReason || '',
    source: b.source || 'online',
    peopleAhead: b.people_ahead != null ? b.people_ahead
      : (b.peopleAhead != null ? b.peopleAhead : null),
    isActive: b.is_active != null ? Boolean(b.is_active)
      : (b.isActive != null ? Boolean(b.isActive) : null),
    createdAt: b.created_at || b.createdAt || null,
  };
}

// Load salons from the backend when configured. On any failure, keep the
// local sample data and show the demo chip.
async function loadSalons() {
  if (!API_BASE_URL) { applyDemoOverrides(); updateBackendNote(); return; }
  try {
    const data = await apiGet('/api/salons');
    const list = Array.isArray(data) ? data : (data.salons || []);
    // Empty list is still a live backend (no salon registered yet):
    // show no salons and hide the sample chip, never fake sample data.
    salons = list.map(normaliseSalon);
    backendConnected = true;
    backendFailed = false;
  } catch (err) {
    backendConnected = false;
    backendFailed = true;
    salons = sampleSalons;
    applyDemoOverrides();
  }
  updateBackendNote();
}

// Demo mode: owner-uploaded salon photos live in localStorage on this
// device, so the card/detail cover shows the real photo without a backend.
function applyDemoPhotos() {
  sampleSalons.forEach((salon) => {
    try {
      const saved = localStorage.getItem('hc-demo-photo-' + salon.id);
      if (saved) salon.photoUrl = saved;
    } catch (err) { /* private mode / quota: gradient cover stays */ }
  });
}

function updateBackendNote() {
  const chip = $('demo-note');
  if (chip) chip.hidden = backendConnected;
  const banner = $('backend-banner');
  if (banner) banner.hidden = !(API_BASE_URL && backendFailed);
  const footer = $('footer-note');
  if (footer) footer.textContent = backendConnected ? t('footerLive') : t('footerDemo');
}

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------
function salonById(id) {
  return salons.find((s) => String(s.id) === String(id));
}
// Owner ka manual on/off (demo me isOpen hi manual hai).
function manualOpen(salon) {
  return salon.manualIsOpen != null ? salon.manualIsOpen : salon.isOpen;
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

// Freest barber from local queue data (demo auto-assign + detail hint).
// Fewest waiting wins; ties go to the earlier next token, then list order.
function freestBarber(salon) {
  if (!salon || !salon.barbers || !salon.barbers.length) return '';
  const queues = (salon.barberQueues || [])
    .filter((q) => q.barber && salon.barbers.includes(q.barber));
  if (!queues.length) return salon.barbers[0];
  return queues.slice().sort((a, b) =>
    (a.waiting - b.waiting) || ((a.nextToken || 0) - (b.nextToken || 0)))[0].barber;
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
  const period = lang === 'hi'
    ? (h24 < 12 ? 'सुबह' : h24 < 16 ? 'दोपहर' : h24 < 20 ? 'शाम' : 'रात')
    : (h24 >= 12 ? 'PM' : 'AM');
  const h12 = h24 % 12 || 12;
  return h12 + ':' + mins + ' ' + period;
}

function hoursText(salon) {
  if (salon.weeklyHours) {
    if (isHolidayToday(salon)) return t('holidayToday');
    const day = salonDay(salon);
    if (day.closed) return t('closedToday');
    return formatTime(day.open) + ' – ' + formatTime(day.close);
  }
  return formatTime(salon.openTime) + ' – ' + formatTime(salon.closeTime);
}

function mapsUrl(salon) {
  const dest = salonCoords(salon);
  if (!dest) return null;
  return googleDirectionsUrl(dest, userLocation);
}

// Google Maps directions deep link. Origin only when we really have it.
function googleDirectionsUrl(dest, origin) {
  let url = 'https://www.google.com/maps/dir/?api=1';
  if (origin) url += '&origin=' + origin.lat + ',' + origin.lng;
  url += '&destination=' + dest.lat + ',' + dest.lng + '&travelmode=driving';
  return url;
}

// Great-circle distance in km between two {lat,lng} points.
function haversineKm(a, b) {
  const R = 6371;
  const toRad = (deg) => deg * Math.PI / 180;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) *
    Math.sin(dLng / 2) * Math.sin(dLng / 2);
  return 2 * R * Math.asin(Math.min(1, Math.sqrt(h)));
}

// Distance ka aadhaar: chuni hui jagah (place search) sabse pehle, phir
// "near me" GPS, warna stored/sample distance. Jagah chuni ho aur salon
// ke coords na hon toh doori pata nahi (Infinity = sort me sabse peeche).
function displayDistanceKm(salon) {
  const coords = salonCoords(salon);
  if (placeSearch) return coords ? haversineKm(placeSearch, coords) : Infinity;
  if (nearMeActive && userLocation && coords) {
    return haversineKm(userLocation, coords);
  }
  return salon.distanceKm;
}
function distanceText(salon) {
  // Location band ho toh doori mat dikhao (sample doori jhooth lagegi).
  if (!placeSearch && !(nearMeActive && userLocation)) return '';
  const km = displayDistanceKm(salon);
  if (!Number.isFinite(km)) return '— ' + (lang === 'hi' ? 'किमी' : 'km');
  return km.toFixed(1) + ' ' + (lang === 'hi' ? 'किमी' : 'km') +
    (placeSearch
      ? ' ' + t('fromPlace', { place: placeSearch.label })
      : nearMeActive && userLocation && salonCoords(salon)
        ? ' ' + t('fromYou') : '');
}
// "Station Road, Aurangabad" jaisa chhota pata (jo field hai wahi).
function salonPlaceText(salon) {
  return [salon.area, salon.city].filter(Boolean).join(', ');
}
function formatDistanceKm(km) {
  if (km < 1) {
    return Math.max(10, Math.round(km * 1000 / 10) * 10) +
      ' ' + (lang === 'hi' ? 'मीटर' : 'm');
  }
  return km.toFixed(1) + ' ' + (lang === 'hi' ? 'किमी' : 'km');
}
function formatEtaMinutes(mins) {
  const total = Math.max(1, Math.round(mins));
  if (total < 60) return t('minutesShort', { n: total });
  return t('hoursMinutes', { h: Math.floor(total / 60), m: total % 60 });
}

// Animated queue progress bar (transform only). Fill starts at scaleX(0)
// and is eased to its value on the next frame by animateProgressBars().
function progressBarHtml(fraction) {
  const pct = Math.max(0, Math.min(1, fraction || 0));
  return '<div class="queue-progress" role="progressbar" aria-label="' +
    t('queueProgress') + '" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' +
    Math.round(pct * 100) + '"><span class="queue-progress-fill" data-progress="' +
    pct + '"></span></div>';
}
function queueFraction(salon) {
  if (!salon.isOpen || !salon.lastToken) return 0;
  return salon.currentNumber / salon.lastToken;
}
function animateProgressBars(root) {
  (root || document).querySelectorAll('.queue-progress-fill').forEach((fill) => {
    const target = 'scaleX(' + fill.dataset.progress + ')';
    if (reducedMotion()) { fill.style.transform = target; return; }
    requestAnimationFrame(() => requestAnimationFrame(() => {
      fill.style.transform = target;
    }));
  });
}

// Count a number up/down to its new value (hero queue numbers).
function animateCount(el, from, to) {
  if (!el || reducedMotion() || from === to) { if (el) el.textContent = to; return; }
  const start = performance.now();
  const duration = 650;
  const tick = (now) => {
    const p = Math.min(1, (now - start) / duration);
    const eased = 1 - Math.pow(1 - p, 3);
    el.textContent = Math.round(from + (to - from) * eased);
    if (p < 1) requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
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


// Cycle 2 visual helpers (pure presentation; no data or flow changes).
function scissorsSvg(size) {
  return '<svg viewBox="0 0 24 24" width="' + size + '" height="' + size +
    '" fill="none" stroke="currentColor" stroke-width="1.6" ' +
    'stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<circle cx="6" cy="6" r="3"></circle><circle cx="6" cy="18" r="3"></circle>' +
    '<line x1="20" y1="4" x2="8.12" y2="15.88"></line>' +
    '<line x1="14.47" y1="14.48" x2="20" y2="20"></line>' +
    '<line x1="8.12" y1="8.12" x2="12" y2="12"></line></svg>';
}
function emptyArtHtml() {
  return '<div class="empty-art" aria-hidden="true"><span class="empty-ring"></span>' +
    scissorsSvg(38) +
    '<span class="empty-dots"><i></i><i></i><i></i></span></div>';
}
// Count stat numbers up once when a screen renders (skips non-numeric cells).
function countUpAll(root) {
  if (!root || reducedMotion()) return;
  root.querySelectorAll('[data-count]').forEach((el) => {
    const to = Number(el.dataset.count);
    if (!Number.isFinite(to) || to <= 0 || el.dataset.counted) return;
    el.dataset.counted = '1';
    animateCount(el, 0, to);
  });
}
// Gentle 3D tilt + parallax on the hero art and the token ticket.
// Pointer only, rAF-throttled, fully off under prefers-reduced-motion.
function initTiltParallax() {
  if (reducedMotion() || !window.PointerEvent) return;
  let frame = 0;
  const apply = (zone, event) => {
    const rect = zone.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    const x = Math.max(-1, Math.min(1, ((event.clientX - rect.left) / rect.width) * 2 - 1));
    const y = Math.max(-1, Math.min(1, ((event.clientY - rect.top) / rect.height) * 2 - 1));
    zone.style.setProperty('--tilt-x', (x * 7).toFixed(2) + 'deg');
    zone.style.setProperty('--tilt-y', (y * -6).toFixed(2) + 'deg');
    zone.style.setProperty('--par-x', (x * 10).toFixed(1) + 'px');
    zone.style.setProperty('--par-y', (y * 8).toFixed(1) + 'px');
  };
  document.addEventListener('pointermove', (event) => {
    const hero = event.target.closest ? event.target.closest('.hero') : null;
    const ticket = event.target.closest ? event.target.closest('.token-card') : null;
    const zone = ticket || hero;
    if (!zone || frame) return;
    frame = requestAnimationFrame(() => { frame = 0; apply(zone, event); });
  }, { passive: true });
  document.addEventListener('pointerleave', (event) => {
    const zone = event.target && event.target.closest
      ? event.target.closest('.hero, .token-card') : null;
    if (!zone) return;
    zone.style.setProperty('--tilt-x', '0deg');
    zone.style.setProperty('--tilt-y', '0deg');
    zone.style.setProperty('--par-x', '0px');
    zone.style.setProperty('--par-y', '0px');
  }, true);
}

// Cover area: real photo when the salon has one, else gradient + big initial.
function coverHtml(salon, extraClass, statusOnly) {
  const inner = '<span class="cover-ring" aria-hidden="true"></span>' +
    '<span class="cover-scissors" aria-hidden="true">' + scissorsSvg(30) + '</span>' +
    '<span class="initial" aria-hidden="true">' +
      esc(salon.name.charAt(0)) + '</span>' +
    (salon.photoUrl
      ? '<img src="' + esc(salon.photoUrl) + '" alt="' + esc(salon.name) +
        '" loading="lazy" decoding="async" onerror="this.remove()">'
      : '');
  return '<div class="cover ' + (extraClass || '') + '" style="background:' +
    coverGradient(salon) + '">' + inner +
    '<div class="cover-badges">' + badge(salon) +
    (statusOnly ? '' : ratingBadge(salon)) + '</div></div>';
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

// Share-to-anyone WhatsApp link (opens the contact picker with ready text).
function waShareLink(message) {
  return 'https://wa.me/?text=' + encodeURIComponent(message);
}
function liveQueueUrl() {
  return location.origin && location.origin !== 'null'
    ? location.origin + location.pathname : location.href;
}

// Browser back/forward: har screen ek history entry hai, warna back
// dabane par grahak site se hi bahar chala jata tha. popstate par wahi
// screen dobara khulti hai (detail/direction salon ke saath).
let navFromPop = false;


// ---------------------------------------------------------------------------
// Account (naam + mobile + password, token). Backend contract:
//   POST /api/accounts/register {name, phone, password}
//     -> {token, account:{id,name,phone}}
//   POST /api/accounts/login {phone, password} -> wahi
//   GET  /api/accounts/me (Bearer) -> account
//   POST /api/accounts/logout
//   GET/PUT /api/accounts/me/favourites {salon_ids:[...]}
//   GET  /api/accounts/me/bookings -> list (salon_name, status, token,
//        people_ahead, is_active)
//   GET  /api/accounts/me/salon -> apna salon ya 404/null
// Backend URL na ho toh device-par demo account (UI me saaf note).
// Guest browse khula hai; favourite/My Bookings/List Salon/profile ke
// personal hisso par login manga jata hai, pending action yaad rehta hai.
// ---------------------------------------------------------------------------
let account = null; // {id, name, phone}
let accountToken = '';
let mySalonId = null;
let pendingAuthAction = null;
let guestAuthAction = null; // bina-account wala rasta (sirf booking/history)
let authMode = 'login'; // login | register
let authReasonKey = 'authReasonGeneric';
let authBusy = false;
let accountBookings = [];
try {
  accountToken = localStorage.getItem('hc-account-token') || '';
  const savedAccount = JSON.parse(localStorage.getItem('hc-account') || 'null');
  if (accountToken && savedAccount && savedAccount.phone) account = savedAccount;
} catch (err) { account = null; accountToken = ''; }
const isDemoAccountMode = () => !API_BASE_URL;

function persistAccount() {
  try {
    if (account && accountToken) {
      localStorage.setItem('hc-account-token', accountToken);
      localStorage.setItem('hc-account', JSON.stringify(account));
    } else {
      localStorage.removeItem('hc-account-token');
      localStorage.removeItem('hc-account');
    }
  } catch (err) { /* private mode */ }
  updateProfileAvatar();
}
function demoAccounts() {
  try { return JSON.parse(localStorage.getItem('hc-demo-accounts') || '{}'); }
  catch (err) { return {}; }
}
function saveDemoAccounts(all) {
  try { localStorage.setItem('hc-demo-accounts', JSON.stringify(all)); }
  catch (err) { /* ignore */ }
}
async function accountRegister(name, phone, password) {
  if (isDemoAccountMode()) {
    const all = demoAccounts();
    if (all[phone]) { const e = new Error('exists'); e.status = 409; throw e; }
    all[phone] = { id: 'demo-' + phone, name, pass: demoHash(password) };
    saveDemoAccounts(all);
    return { token: 'demo-token-' + phone,
      account: { id: all[phone].id, name, phone } };
  }
  return apiPost('/api/accounts/register', { name, phone, password });
}
async function accountLogin(phone, password) {
  if (isDemoAccountMode()) {
    const saved = demoAccounts()[phone];
    if (!saved || saved.pass !== demoHash(password)) {
      const e = new Error('wrong'); e.status = 401; throw e;
    }
    return { token: 'demo-token-' + phone,
      account: { id: saved.id, name: saved.name, phone } };
  }
  return apiPost('/api/accounts/login', { phone, password });
}
async function afterAccountLogin(data) {
  accountToken = data.token || data.access_token || '';
  const acc = data.account || data.user || {};
  account = {
    id: acc.id || null,
    name: acc.name || '',
    phone: cleanPhone(acc.phone || ''),
  };
  persistAccount();
  saveProfile(account.name, account.phone);
  await syncAccountData();
  profileSignature = '';
  renderAll();
}
async function syncAccountData() {
  if (!account) return;
  // Favourites: account wale hi sach hain.
  if (isDemoAccountMode()) {
    try {
      favourites = new Set(JSON.parse(
        localStorage.getItem('hc-demo-fav-' + account.phone) || '[]').map(String));
    } catch (err) { favourites = new Set(); }
    mySalonId = null;
    try {
      mySalonId = localStorage.getItem('hc-demo-my-salon-' + account.phone) || null;
    } catch (err) { /* ignore */ }
    accountBookings = localBookings.filter(
      (b) => cleanPhone(b.customerPhone) === account.phone);
  } else {
    try {
      const fav = await apiGet('/api/accounts/me/favourites', accountToken);
      const ids = Array.isArray(fav) ? fav
        : (fav.salon_ids || fav.favourites || []);
      favourites = new Set(ids.map(String));
    } catch (err) { /* purane local favourites rehne do */ }
    try {
      const mine = await apiGet('/api/accounts/me/salon', accountToken);
      const salonObj = mine && (mine.salon || mine);
      mySalonId = salonObj && salonObj.id ? salonObj.id : null;
      if (mySalonId && !salonById(mySalonId) && salonObj.name) {
        salons = [...salons, normaliseSalon(salonObj)];
      }
    } catch (err) { mySalonId = null; } // 404 = abhi salon nahi hai
    await loadAccountBookings();
  }
  if (mySalonId && salonById(mySalonId)) {
    owner = { salonId: mySalonId, token: accountToken };
  }
  listSignature = '';
}
async function loadAccountBookings() {
  if (!account) { accountBookings = []; return; }
  if (isDemoAccountMode()) {
    accountBookings = localBookings.filter(
      (b) => cleanPhone(b.customerPhone) === account.phone);
    return;
  }
  try {
    const data = await apiGet('/api/accounts/me/bookings', accountToken);
    const list = Array.isArray(data) ? data : (data.bookings || []);
    accountBookings = list.map((b) => normaliseBooking(b, b.salon_id));
    historyBookings = mergeHistory(accountBookings, historyBookings);
    const active = accountBookings.find((b) => b.isActive ||
      ['waiting', 'serving'].includes(b.status));
    if (active && !booking) booking = active;
    else if (active && booking && String(booking.id) === String(active.id)) {
      booking = { ...booking, ...active };
    }
  } catch (err) { /* polling par phir koshish */ }
}
async function saveAccountFavourites() {
  if (!account) return;
  if (isDemoAccountMode()) {
    try {
      localStorage.setItem('hc-demo-fav-' + account.phone,
        JSON.stringify([...favourites]));
    } catch (err) { /* ignore */ }
    return;
  }
  try {
    await apiPut('/api/accounts/me/favourites',
      { salon_ids: [...favourites] }, accountToken);
  } catch (err) { /* agle toggle par phir jayega */ }
}
async function signOut() {
  if (account && !isDemoAccountMode()) {
    try { await apiPost('/api/accounts/logout', {}, accountToken); }
    catch (err) { /* local sign out phir bhi */ }
  }
  account = null;
  accountToken = '';
  mySalonId = null;
  accountBookings = [];
  if (owner && owner.token && String(owner.token).startsWith('demo-token-')) {
    owner = null;
  } else if (owner) owner = null;
  try {
    favourites = new Set(JSON.parse(
      localStorage.getItem('hc-favourites') || '[]').map(String));
  } catch (err) { favourites = new Set(); }
  persistAccount();
  profileSignature = '';
  listSignature = '';
  renderAll();
  showView('salons');
}
// Login-gate: kaam yaad rakho, login ke baad wahi aage badhao.
function requireAccount(action, reasonKey, guestAction) {
  if (account) { if (action) action(); return true; }
  pendingAuthAction = action || null;
  guestAuthAction = guestAction || null;
  openAuthModal(reasonKey || 'authReasonGeneric');
  return false;
}
function closeAuthModal() {
  const box = $('auth-modal');
  if (box) box.remove();
}
function openAuthModal(reasonKey, mode, prefill) {
  authReasonKey = reasonKey || 'authReasonGeneric';
  authMode = mode || (account ? 'login' : 'login');
  closeAuthModal();
  const profile = loadProfile();
  const nameVal = (prefill && prefill.name) || profile.name || '';
  const phoneVal = (prefill && prefill.phone) || profile.phone || '';
  const box = document.createElement('div');
  box.id = 'auth-modal';
  box.className = 'auth-backdrop';
  box.innerHTML =
    '<div class="card form auth-card" role="dialog" aria-modal="true" aria-label="' +
      t(authMode === 'register' ? 'authRegisterTitle' : 'authLoginTitle') + '">' +
      '<button type="button" class="auth-close" id="auth-close" aria-label="Close">&times;</button>' +
      '<h2>' + t(authMode === 'register' ? 'authRegisterTitle' : 'authLoginTitle') + '</h2>' +
      '<p class="auth-reason">' + t(authReasonKey) + '</p>' +
      '<p class="geo-note">' + t('authSub') + '</p>' +
      (isDemoAccountMode()
        ? '<p class="auth-demo-note">' + t('authDemoNote') + '</p>' : '') +
      (authMode === 'register'
        ? '<label>' + t('yourName') +
          '<input id="auth-name" type="text" maxlength="60" autocomplete="name" value="' +
          esc(nameVal) + '" placeholder="' + t('yourNamePh') + '"></label>'
        : '') +
      '<label>' + t('mobileNumber') +
        '<input id="auth-phone" type="tel" inputmode="numeric" maxlength="13" autocomplete="tel" value="' +
        esc(phoneVal) + '" placeholder="' + t('mobilePh') + '"></label>' +
      '<label>' + t('password') +
        '<input id="auth-pass" type="password" autocomplete="' +
        (authMode === 'register' ? 'new-password' : 'current-password') +
        '" placeholder="' + t('passwordPh') + '"></label>' +
      '<p id="auth-error" class="error" role="alert" hidden></p>' +
      '<button id="auth-submit" class="primary" type="button">' +
        t(authMode === 'register' ? 'authCreate' : 'login') + '</button>' +
      '<button id="auth-switch" class="ghost" type="button">' +
        t(authMode === 'register' ? 'authHaveAccount' : 'authNoAccount') + '</button>' +
      (guestAuthAction
        ? '<button id="auth-guest-history" class="auth-guest-link" type="button">' +
          t(authReasonKey === 'authReasonBooking'
            ? 'guestTokenLink' : 'guestHistoryLink') + '</button>' +
          (authReasonKey === 'authReasonBooking'
            ? '<p class="auth-guest-note">' + t('guestTokenNote') + '</p>' : '')
        : '') +
      '<div class="auth-footer">' +
        '<span class="lang-toggle" role="group" aria-label="Language / भाषा">' +
          '<button type="button" data-auth-lang="en" class="lang-btn' +
            (lang === 'en' ? ' active' : '') + '">EN</button>' +
          '<button type="button" data-auth-lang="hi" class="lang-btn' +
            (lang === 'hi' ? ' active' : '') + '">हिं</button>' +
        '</span>' +
        '<button type="button" id="auth-theme" class="theme-btn" aria-label="' +
          t(document.documentElement.dataset.theme === 'dark'
            ? 'themeLight' : 'themeDark') + '">' +
          (document.documentElement.dataset.theme === 'dark' ? '☀' : '☾') +
        '</button>' +
      '</div>' +
    '</div>';
  document.body.appendChild(box);
  $('auth-close').addEventListener('click', () => {
    pendingAuthAction = null;
    guestAuthAction = null;
    closeAuthModal();
  });
  box.addEventListener('click', (event) => {
    if (event.target === box) { pendingAuthAction = null; guestAuthAction = null; closeAuthModal(); }
  });
  $('auth-switch').addEventListener('click', () => {
    const keepName = $('auth-name') ? $('auth-name').value : nameVal;
    const keepPhone = $('auth-phone').value;
    openAuthModal(authReasonKey,
      authMode === 'register' ? 'login' : 'register',
      { name: keepName, phone: keepPhone });
  });
  const guestLink = $('auth-guest-history');
  if (guestLink) {
    guestLink.addEventListener('click', () => {
      const guest = guestAuthAction;
      pendingAuthAction = null;
      guestAuthAction = null;
      closeAuthModal();
      if (guest) guest();
    });
  }
  box.querySelectorAll('[data-auth-lang]').forEach((btn) => {
    btn.addEventListener('click', () => {
      setLanguage(btn.dataset.authLang);
      openAuthModal(authReasonKey, authMode,
        { name: $('auth-name') ? $('auth-name').value : '',
          phone: $('auth-phone') ? $('auth-phone').value : '' });
    });
  });
  const authTheme = $('auth-theme');
  if (authTheme) {
    authTheme.addEventListener('click', () => {
      applyTheme(document.documentElement.dataset.theme === 'dark'
        ? 'light' : 'dark', true);
      openAuthModal(authReasonKey, authMode,
        { name: $('auth-name') ? $('auth-name').value : '',
          phone: $('auth-phone') ? $('auth-phone').value : '' });
    });
  }
  box.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      pendingAuthAction = null; guestAuthAction = null; closeAuthModal();
    }
  });
  $('auth-pass').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') submitAuth();
  });
  $('auth-submit').addEventListener('click', submitAuth);
  const first = $(authMode === 'register' ? 'auth-name' : 'auth-phone');
  if (first) first.focus();
}
async function submitAuth() {
  if (authBusy) return; // double-tap guard
  const name = $('auth-name') ? $('auth-name').value.trim() : '';
  const phone = cleanPhone($('auth-phone').value);
  const password = $('auth-pass').value;
  const errEl = $('auth-error');
  const showErr = (key) => {
    if (errEl) { errEl.textContent = t(key); errEl.hidden = false; }
  };
  if (authMode === 'register' &&
      (!name || !validPhone(phone) || password.length < 6)) {
    showErr('authErrFields'); return;
  }
  if (authMode === 'login' && (!validPhone(phone) || !password)) {
    showErr('authErrLoginFields'); return;
  }
  authBusy = true;
  const btn = $('auth-submit');
  if (btn) { btn.disabled = true; btn.textContent = t('authWorking'); }
  try {
    const data = authMode === 'register'
      ? await accountRegister(name, phone, password)
      : await accountLogin(phone, password);
    await afterAccountLogin(data);
    closeAuthModal();
    const action = pendingAuthAction;
    pendingAuthAction = null;
    guestAuthAction = null;
    if (action) action();
  } catch (err) {
    if (btn) {
      btn.disabled = false;
      btn.textContent = t(authMode === 'register' ? 'authCreate' : 'login');
    }
    if (err && err.status === 409) showErr('authErrExists');
    else if (err && (err.status === 401 || err.status === 403)) {
      showErr('authErrWrong');
    } else showErr('authErrBackend');
  } finally {
    authBusy = false;
  }
}

// Profile = name + phone remembered on THIS phone only (from a booking or
// typed here). No account is created anywhere.
function loadProfile() {
  if (account) return { name: account.name, phone: account.phone };
  try {
    const saved = JSON.parse(localStorage.getItem('hc-profile') || '{}');
    if (saved && (saved.name || saved.phone)) {
      return { name: saved.name || '', phone: saved.phone || '' };
    }
  } catch (err) { /* private mode */ }
  const fromBooking = booking ||
    (typeof localBookings !== 'undefined' ? localBookings[0] : null);
  if (fromBooking) {
    return {
      name: fromBooking.customerName || '',
      phone: fromBooking.customerPhone || '',
    };
  }
  return { name: '', phone: '' };
}
function saveProfile(name, phone) {
  try {
    localStorage.setItem('hc-profile',
      JSON.stringify({ name: name || '', phone: phone || '' }));
  } catch (err) { /* private mode */ }
  updateProfileAvatar();
}
function initialsOf(name) {
  const parts = String(name || '').trim().split(/\s+/).filter(Boolean);
  if (!parts.length) return 'HC';
  return (parts[0].charAt(0) +
    (parts[1] ? parts[1].charAt(0) : '')).toUpperCase();
}
function updateProfileAvatar() {
  const el = $('profile-avatar-text');
  if (!el) return;
  const profile = loadProfile();
  el.textContent = initialsOf(profile.name);
  const btn = $('profile-btn');
  if (btn) {
    btn.setAttribute('aria-label',
      t('profileTitle') + (profile.name ? ' — ' + profile.name : ''));
  }
}
let homeScrollY = 0;
function showView(name, salonId) {
  if (currentView === 'salons' && name !== 'salons') {
    homeScrollY = window.scrollY; // search/filter/scroll bacha rahe
  }
  if (currentView === 'direction' && name !== 'direction') teardownDirection();
  currentView = name;
  if (!navFromPop && window.history && history.pushState) {
    const state = {
      view: name,
      salonId: salonId || (name === 'detail' ? selectedSalonId : null),
    };
    const cur = history.state;
    if (!cur || cur.view !== state.view ||
        String(cur.salonId || '') !== String(state.salonId || '')) {
      try { history.pushState(state, ''); } catch (err) { /* file:// */ }
    }
  }
  for (const view of ['salons', 'detail', 'direction', 'booking', 'panel', 'register', 'profile', 'favourites']) {
    $('view-' + view).hidden = view !== name;
  }
  const activeFor = name === 'detail' || name === 'direction' ? 'salons'
    : name === 'panel' || name === 'profile' ? '' : name;
  document.querySelectorAll('.tab').forEach((tab) => {
    tab.classList.toggle('active', tab.dataset.view === activeFor);
  });
  moveNavPills(activeFor);
  const profileBtn = $('profile-btn');
  if (profileBtn) {
    profileBtn.classList.toggle('active', name === 'profile' || name === 'panel');
  }
  const section = $('view-' + name);
  if (section && !reducedMotion()) {
    section.classList.remove('view-enter');
    void section.offsetWidth; // restart the fade-slide
    section.classList.add('view-enter');
  }
  if (name === 'salons' && homeScrollY > 0) {
    window.scrollTo({ top: homeScrollY, behavior: 'auto' });
  } else {
    window.scrollTo({ top: 0, behavior: reducedMotion() ? 'auto' : 'smooth' });
  }
}

// Sliding soft pill behind the selected tab (bottom nav + desktop nav).
function moveNavPills(activeFor) {
  document.querySelectorAll('.bottom-nav, .desktop-tabs').forEach((nav) => {
    const pill = nav.querySelector('.nav-pill');
    const active = activeFor
      ? nav.querySelector('.tab[data-view="' + activeFor + '"]') : null;
    if (!pill) return;
    if (!active) { pill.style.opacity = '0'; return; }
    pill.style.opacity = '1';
    pill.style.width = active.offsetWidth + 'px';
    pill.style.transform = 'translateX(' + active.offsetLeft + 'px)';
  });
}
window.addEventListener('resize', () => {
  const active = document.querySelector('.bottom-nav .tab.active');
  moveNavPills(active ? active.dataset.view : '');
});

// Keep typed form values across re-renders (live polling, language switch).
function captureFormValues(root) {
  const values = {};
  if (!root) return values;
  root.querySelectorAll('input[id], textarea[id], select[id]').forEach((field) => {
    if (field.type === 'file') return; // file picks cannot be restored
    values[field.id] = field.type === 'checkbox' ? field.checked : field.value;
  });
  return values;
}
function restoreFormValues(values) {
  for (const id of Object.keys(values)) {
    const field = $(id);
    if (!field || field.type === 'file') continue;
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
// Cycle 1 helpers: favourites, offer maths, weekly hours/holidays, demo
// persistence (salon edits + booking history on this device), proof codes.
// ---------------------------------------------------------------------------
function isFavourite(id) { return favourites.has(String(id)); }
let lastFavPopId = '';
let lastFavPopAt = 0;
function toggleFavourite(id) {
  if (!account) {
    requireAccount(() => {
      toggleFavourite(id);
      const card = document.querySelector(
        '.listing-card[data-salon="' + CSS.escape(String(id)) + '"]');
      if (card) {
        card.classList.add('map-highlight');
        card.scrollIntoView({ behavior: 'smooth', block: 'center' });
        setTimeout(() => card.classList.remove('map-highlight'), 2200);
      }
    }, 'authReasonSave');
    return;
  }
  const key = String(id);
  lastFavPopId = key;
  lastFavPopAt = Date.now();
  if (favourites.has(key)) favourites.delete(key); else favourites.add(key);
  try {
    localStorage.setItem('hc-favourites', JSON.stringify([...favourites]));
  } catch (err) { /* private mode */ }
  saveAccountFavourites();
  listSignature = '';
  detailSignature = '';
  renderList();
  if (selectedSalonId) renderDetail();
}
function heartBtnHtml(salon, extraClass) {
  const fav = isFavourite(salon.id);
  const pop = String(salon.id) === lastFavPopId && Date.now() - lastFavPopAt < 900;
  return '<button type="button" class="fav-btn' + (fav ? ' active' : '') +
    (pop ? ' pop' : '') +
    (extraClass ? ' ' + extraClass : '') + '" data-fav="' + esc(salon.id) +
    '" aria-pressed="' + (fav ? 'true' : 'false') + '" aria-label="' +
    t(fav ? 'removeFavourite' : 'addFavourite') + '" title="' +
    t(fav ? 'removeFavourite' : 'addFavourite') + '">' +
    "<svg viewBox='0 0 24 24' width='20' height='20' fill='" +
    (fav ? 'currentColor' : 'none') +
    "' stroke='currentColor' stroke-width='2' stroke-linecap='round' stroke-linejoin='round' aria-hidden='true'><path d='M19.5 12.6 12 20l-7.5-7.4A5 5 0 1 1 12 6.2a5 5 0 1 1 7.5 6.4Z'/></svg></button>";
}
function verifiedBadgeHtml(salon) {
  return salon.verified
    ? '<span class="badge verified-badge">&#10003; ' + t('verified') + '</span>' : '';
}
function offerBannerHtml(salon) {
  if (!salon.offer) return '';
  return '<div class="offer-banner"><span class="offer-pct">' +
    t('offerOff', { percent: salon.offer.percent }) + '</span>' +
    (salon.offer.title
      ? '<span class="offer-title">' + esc(salon.offer.title) + '</span>' : '') +
    '</div>';
}
function chipsRowHtml(items, extraClass) {
  if (!items || !items.length) return '';
  return '<div class="info-chips ' + (extraClass || '') + '">' +
    items.map((item) => '<span class="info-chip">' + esc(item) + '</span>').join('') +
    '</div>';
}
function activeServices(salon) {
  return (salon.services || []).filter((svc) => svc.active !== false);
}
// Live totals for the picked services, offer discount applied.
function selectionTotals(salon, names) {
  const picked = activeServices(salon)
    .filter((svc) => (names || []).includes(svc.name));
  const subtotal = picked.reduce((sum, svc) => sum + (Number(svc.price) || 0), 0);
  const minutes = picked.reduce((sum, svc) => sum + (Number(svc.minutes) || 0), 0);
  const percent = salon.offer ? salon.offer.percent : 0;
  const discount = Math.round(subtotal * percent / 100);
  return { picked, subtotal, discount, total: subtotal - discount, minutes, percent };
}
function totalsHtml(salon, names) {
  const totals = selectionTotals(salon, names);
  if (!totals.picked.length) return '';
  return '<div class="totals-box" id="selection-totals">' +
    '<div class="row"><span>' + t('subtotal') + '</span><span>&#8377;' +
      totals.subtotal + '</span></div>' +
    (totals.discount
      ? '<div class="row discount"><span>' + t('offerDiscount') + ' (' +
        totals.percent + '%)</span><span>−&#8377;' + totals.discount + '</span></div>'
      : '') +
    '<div class="row total-row"><span>' + t('total') + '</span><span>&#8377;' +
      totals.total + '</span></div>' +
    '<div class="row"><span>' + t('estTime') + '</span><span>' +
      t('aboutMinutes', { n: totals.minutes }) + '</span></div></div>';
}
function makeProofCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  for (let i = 0; i < 5; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return 'HC-' + code;
}
// Booking proof codes on this phone: booking id -> { code, phone }.
// Sent with history/detail requests so the backend can confirm the
// booking is really this customer's (phone match or proof code).
function loadProofStore() {
  try {
    const data = JSON.parse(localStorage.getItem('hc-booking-proofs') || '{}');
    return data && typeof data === 'object' ? data : {};
  } catch (err) { return {}; }
}
function saveProofForBooking(entry) {
  if (!entry || entry.id == null || !entry.proofCode) return;
  try {
    const store = loadProofStore();
    store[String(entry.id)] = {
      code: entry.proofCode,
      phone: cleanPhone(entry.customerPhone || ''),
      salonId: entry.salonId || '',
      at: Date.now(),
    };
    // Keep the newest 50 proofs only.
    Object.keys(store)
      .sort((a, b) => (store[b].at || 0) - (store[a].at || 0))
      .slice(50).forEach((key) => delete store[key]);
    localStorage.setItem('hc-booking-proofs', JSON.stringify(store));
  } catch (err) { /* private mode: history still in memory */ }
}
function proofForBooking(id) {
  const hit = loadProofStore()[String(id)];
  return hit && hit.code ? hit.code : '';
}
function storedProofCodes(phone) {
  const wanted = cleanPhone(phone || '');
  return Object.values(loadProofStore())
    .filter((hit) => hit && hit.code &&
      (!wanted || !hit.phone || hit.phone === wanted))
    .sort((a, b) => (b.at || 0) - (a.at || 0))
    .map((hit) => hit.code);
}
// History/detail query: phone match and/or proof code(s), whichever we
// have. Unknown params are ignored by older backends; a stricter one
// gets exactly the proof it asks for.
function historyPath(phone, code) {
  const params = [];
  const clean = cleanPhone(phone || '');
  if (clean) params.push('phone=' + encodeURIComponent(clean));
  const codes = [...new Set([code, ...storedProofCodes(clean)]
    .map((c) => String(c || '').trim().toUpperCase()).filter(Boolean))];
  if (codes.length) {
    params.push('proof_code=' + encodeURIComponent(codes[0]));
    if (codes.length > 1) {
      params.push('proof_codes=' + encodeURIComponent(codes.join(',')));
    }
  }
  return '/api/bookings/history' + (params.length ? '?' + params.join('&') : '');
}
// Weekly hours: which day is today, is the salon shut today (weekly off
// or a holiday date)? The owner's open/close switch stays the master.
function todayKey() {
  return DAY_KEYS[(new Date().getDay() + 6) % 7];
}
function todayIso() {
  const now = new Date();
  return now.getFullYear() + '-' + String(now.getMonth() + 1).padStart(2, '0') +
    '-' + String(now.getDate()).padStart(2, '0');
}
function salonDay(salon) {
  return (salon.weeklyHours && salon.weeklyHours[todayKey()]) ||
    { open: salon.openTime, close: salon.closeTime, closed: false };
}
function isHolidayToday(salon) {
  return (salon.holidays || []).includes(todayIso());
}
function closedToday(salon) {
  return isHolidayToday(salon) || Boolean(salonDay(salon).closed);
}
function weeklyHoursHtml(salon) {
  const labels = { mon: 'dayMon', tue: 'dayTue', wed: 'dayWed', thu: 'dayThu',
    fri: 'dayFri', sat: 'daySat', sun: 'daySun' };
  const rows = DAY_KEYS.map((day) => {
    const d = (salon.weeklyHours || {})[day] ||
      { open: salon.openTime, close: salon.closeTime, closed: false };
    return '<div class="weekly-row' + (day === todayKey() ? ' today' : '') + '">' +
      '<span>' + t(labels[day]) + '</span><span>' +
      (d.closed ? t('dayClosed')
        : formatTime(d.open) + ' – ' + formatTime(d.close)) + '</span></div>';
  }).join('');
  const holidays = (salon.holidays || []).length
    ? '<p class="holiday-note">' + salon.holidays.map((date) =>
        t('holidayOn', { date: esc(date) })).join(' · ') + '</p>' : '';
  return '<h2>' + t('weeklyHours') + '</h2><div class="card weekly-card">' +
    rows + holidays + '</div>';
}
// Demo persistence: owner edits to a sample salon survive reload on this
// device (gallery photos included; quota errors just keep the session).
const DEMO_SALON_FIELDS = ['city', 'area', 'openTime', 'closeTime', 'isOpen',
  'upiId', 'whatsapp', 'photoUrl', 'services', 'barbers', 'gallery', 'amenities',
  'languages', 'offer', 'weeklyHours', 'holidays', 'queuePaused', 'verified',
  'reviews', 'currentNumber', 'lastToken', 'barberQueues'];
function persistDemoSalon(salon) {
  if (liveBackend() || !sampleSalons.includes(salon)) return;
  const data = {};
  DEMO_SALON_FIELDS.forEach((field) => { data[field] = salon[field]; });
  try {
    localStorage.setItem('hc-demo-salon-' + salon.id, JSON.stringify(data));
  } catch (err) { /* quota (big gallery): session-only */ }
}
function applyDemoOverrides() {
  applyDemoPhotos();
  sampleSalons.forEach((salon) => {
    try {
      const raw = localStorage.getItem('hc-demo-salon-' + salon.id);
      if (!raw) return;
      const data = JSON.parse(raw);
      DEMO_SALON_FIELDS.forEach((field) => {
        if (data[field] !== undefined) salon[field] = data[field];
      });
    } catch (err) { /* corrupted override: sample data stays */ }
  });
}
// Booking history on this device (demo + a local copy when live).
function saveHistory() {
  try {
    localStorage.setItem('hc-booking-history',
      JSON.stringify(localBookings.slice(0, 50)));
  } catch (err) { /* private mode / quota */ }
}
function loadPersistedHistory() {
  try {
    const raw = localStorage.getItem('hc-booking-history');
    if (!raw) return;
    const list = JSON.parse(raw);
    if (Array.isArray(list)) {
      localBookings = list
        .filter((b) => b && typeof b === 'object' && b.id != null)
        .map((b) => normaliseBooking(b, b.salonId));
      historyBookings = localBookings.slice();
      localBookings.forEach(saveProofForBooking);
      // Refresh ke baad aaj ki waiting booking ka token screen wapas:
      // warna grahak ko "No booking yet" dikhta tha, number history me
      // chhupa rehta tha.
      const today = new Date().toDateString();
      const active = localBookings.find((b) =>
        ['waiting', 'serving'].includes(b.status) && b.token &&
        b.createdAt && new Date(b.createdAt).toDateString() === today);
      if (active) booking = { ...active };
    }
  } catch (err) { /* corrupted history: start fresh */ }
}
function rememberBooking(entry) {
  localBookings = [entry, ...localBookings
    .filter((b) => String(b.id) !== String(entry.id))].slice(0, 50);
  historyBookings = mergeHistory(historyBookings, [entry]);
  saveProofForBooking(entry);
  saveHistory();
}
function mergeHistory(base, extra) {
  const byId = new Map();
  // Base first, then extra wins — but a backend row without the proof
  // code / phone must never erase the copy saved on this phone.
  [...base, ...extra].forEach((b) => {
    const key = String(b.id);
    const old = byId.get(key);
    byId.set(key, old ? {
      ...old, ...b,
      proofCode: b.proofCode || old.proofCode || proofForBooking(b.id),
      customerPhone: b.customerPhone || old.customerPhone || '',
    } : { ...b, proofCode: b.proofCode || proofForBooking(b.id) });
  });
  return [...byId.values()]
    .sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
}
// One save path for owner salon changes: live backend PUT, else demo local.
async function saveSalonPatch(salon, patch, applyLocal) {
  if (liveBackend()) {
    await apiPut('/api/salons/' + salon.id, patch, owner ? owner.token : '');
    await loadSalons();
    return true;
  }
  if (applyLocal) applyLocal();
  persistDemoSalon(salon);
  return false;
}
// Demo owner credentials on this device: password + recovery code are kept
// as a small hash (demo only — the live backend stores them properly).
function demoHash(text) {
  let hash = 5381;
  const value = 'hc-demo:' + String(text || '');
  for (let i = 0; i < value.length; i++) {
    hash = ((hash << 5) + hash + value.charCodeAt(i)) >>> 0;
  }
  return 'h' + hash.toString(36);
}
function demoAuth(salonId) {
  try {
    return JSON.parse(localStorage.getItem('hc-demo-auth-' + salonId) || '{}');
  } catch (err) { return {}; }
}
function saveDemoAuth(salonId, auth) {
  try {
    localStorage.setItem('hc-demo-auth-' + salonId, JSON.stringify(auth));
  } catch (err) { /* private mode */ }
}
function demoPasswordOk(salonId, password) {
  const auth = demoAuth(salonId);
  return auth.passwordHash
    ? auth.passwordHash === demoHash(password)
    : password === DEMO_PASSWORD;
}
// Gallery lightbox (simple overlay, tap/Esc to close).
function openLightbox(src, alt) {
  closeLightbox();
  const box = document.createElement('div');
  box.className = 'lightbox';
  box.id = 'lightbox';
  box.setAttribute('role', 'dialog');
  box.setAttribute('aria-label', alt || t('gallery'));
  box.innerHTML = '<button type="button" class="lightbox-close" aria-label="Close">&times;</button>' +
    '<img src="' + esc(src) + '" alt="' + esc(alt || '') + '">';
  box.addEventListener('click', closeLightbox);
  document.body.appendChild(box);
}
function closeLightbox() {
  const box = $('lightbox');
  if (box) box.remove();
}
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') closeLightbox();
});

// ---------------------------------------------------------------------------
// Hero live-queue glass card + salon list
// ---------------------------------------------------------------------------
let heroSignature = '';
let heroPrevNumbers = null;
function renderHeroQueue() {
  const el = $('hero-queue');
  if (!el) return;
  const open = salons.filter((s) => s.isOpen && !queueEmpty(s))
    .sort((a, b) => displayDistanceKm(a) - displayDistanceKm(b));
  const salon = open[0] || salons.find((s) => s.isOpen) || salons[0];
  if (!salon) { el.innerHTML = ''; heroSignature = ''; return; }
  const numbers = [
    queueEmpty(salon) ? null : salon.currentNumber,
    waiting(salon),
    salon.isOpen ? salon.lastToken + 1 : null,
  ];
  const signature = [salon.id, lang, distanceText(salon), hoursText(salon),
    numbers.join(','), queueFraction(salon).toFixed(3)].join('|');
  if (signature === heroSignature) return; // polling: nothing changed
  const prev = heroPrevNumbers;
  heroSignature = signature;
  heroPrevNumbers = numbers;
  el.innerHTML =
    '<div class="hq-label"><span class="live-dot"></span>' + t('liveNow') + '</div>' +
    '<div class="hq-salon">' + esc(salon.name) + '</div>' +
    '<div class="hq-area">' + esc(salonPlaceText(salon)) +
      (distanceText(salon) ? ' · ' + distanceText(salon) : '') +
      ' · ' + hoursText(salon) + '</div>' +
    '<div class="hq-numbers">' +
      '<div><div class="value gold" data-hq="0">' + (numbers[0] == null ? '—' : numbers[0]) +
        '</div><div class="label">' + t('nowServing') + '</div></div>' +
      '<div><div class="value" data-hq="1">' + numbers[1] +
        '</div><div class="label">' + t('waiting') + '</div></div>' +
      '<div><div class="value" data-hq="2">' + (numbers[2] == null ? '—' : numbers[2]) +
        '</div><div class="label">' + t('nextToken') + '</div></div>' +
    '</div>' +
    progressBarHtml(queueFraction(salon)) +
    '<p class="hq-note">' + t('heroQueueNote') + '</p>';
  animateProgressBars(el);
  // When a queue number changes, count to the new value with a soft pop.
  if (prev) {
    numbers.forEach((value, i) => {
      if (value == null || prev[i] == null || value === prev[i]) return;
      const cell = el.querySelector('[data-hq="' + i + '"]');
      if (!cell) return;
      cell.classList.add('count-pop');
      animateCount(cell, prev[i], value);
    });
  }
}

function queueLineHtml(salon) {
  if (salon.isOpen && salon.queuePaused) {
    return '<div class="queue-line quiet paused"><div class="q-num">&#10073;&#10073;</div>' +
      '<div class="q-text"><strong>' + t('queuePaused') + '</strong>' +
      '<span>' + t('nowServing') + ' ' +
      (queueEmpty(salon) ? '—' : salon.currentNumber) + '</span></div></div>';
  }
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
    cards += '<div class="card skeleton-card listing-card">' +
      '<div class="skeleton skeleton-cover"></div>' +
      '<div class="listing-body">' +
      '<div class="skeleton skeleton-line mid"></div>' +
      '<div class="skeleton skeleton-line short"></div>' +
      '<div class="skeleton skeleton-line"></div></div></div>';
  }
  return cards;
}

let listSignature = '';
let cardObserver = null;
function revealCards(root) {
  const cards = root.querySelectorAll('.salon-card');
  if (reducedMotion() || !('IntersectionObserver' in window)) {
    cards.forEach((card) => card.classList.add('in'));
    return;
  }
  if (cardObserver) cardObserver.disconnect();
  cardObserver = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (entry.isIntersecting) {
        entry.target.classList.add('in');
        cardObserver.unobserve(entry.target);
      }
    });
  }, { threshold: 0.12, rootMargin: '0px 0px -30px 0px' });
  cards.forEach((card) => cardObserver.observe(card));
}

// Filter + sort ek jagah: list aur map dono yahi list use karte hain,
// isliye filter badalte hi map ke pin bhi badal jate hain.
let lastFilteredSalons = [];
function cheapestPrice(salon) {
  const active = activeServices(salon);
  return active.length
    ? Math.min(...active.map((sv) => sv.price)) : Infinity;
}
function filteredSalons() {
  const query = $('search').value.trim().toLowerCase();
  const openOnly = $('open-only').checked;
  const rating4 = $('rating-4').checked;
  const freeOnly = $('free-only').checked;
  const favOnly = $('fav-only') && $('fav-only').checked;
  const sortMode = $('price-sort').value;
  const byDistance = (a, b) => {
    const da = displayDistanceKm(a);
    const db = displayDistanceKm(b);
    return da < db ? -1 : da > db ? 1 : 0;
  };
  return salons
    .filter((salon) => {
      if (openOnly && !salon.isOpen) return false;
      if (rating4 && !(salon.rating >= 4)) return false;
      if (freeOnly && !(salon.isOpen && waiting(salon) === 0)) return false;
      if (favOnly && !isFavourite(salon.id)) return false;
      if (!query) return true;
      return salon.name.toLowerCase().includes(query) ||
        (salon.city || '').toLowerCase().includes(query) ||
        salon.area.toLowerCase().includes(query) ||
        activeServices(salon).some((sv) => sv.name.toLowerCase().includes(query));
    })
    .sort((a, b) => {
      if (sortMode === 'rating') {
        const diff = b.rating - a.rating;
        if (diff) return diff;
      } else if (sortMode === 'low' || sortMode === 'high') {
        const pa = cheapestPrice(a);
        const pb = cheapestPrice(b);
        if (pa !== pb) return sortMode === 'low' ? pa - pb : pb - pa;
      }
      return byDistance(a, b);
    });
}

function renderList() {
  renderHeroQueue();
  const listEl = $('salon-list');
  if (listLoading) {
    if (listSignature !== 'loading') {
      listSignature = 'loading';
      $('empty-list').hidden = true;
      listEl.innerHTML = skeletonHtml();
    }
    return;
  }
  const list = filteredSalons();
  lastFilteredSalons = list;

  // Skip the rebuild when nothing visible changed, so scroll-reveal and
  // hover states survive the 5-second live polling.
  const signature = [lang, listViewMode,
    $('search').value, $('open-only').checked, $('rating-4').checked,
    $('free-only').checked, $('fav-only') && $('fav-only').checked,
    [...favourites].sort().join(','), $('price-sort').value, nearMeActive,
    placeSearch ? placeSearch.label + '@' + placeSearch.lat + ',' + placeSearch.lng : '',
    userLocation ? userLocation.lat.toFixed(4) + ',' + userLocation.lng.toFixed(4) : '',
    list.map((s) => [s.id, s.isOpen, s.currentNumber, s.lastToken, s.rating,
      cheapestPrice(s), s.city, s.area, s.lat, s.lng, s.verified, s.queuePaused,
      s.offer ? s.offer.percent : 0,
      distanceText(s), (s.photoUrl || '').length].join(':')).join('|')].join('#');
  if (signature === listSignature) return;
  listSignature = signature;

  $('empty-list').hidden = list.length > 0;
  listEl.hidden = false; // inline map opens above the list, list stays
  const countEl = $('salon-count');
  if (countEl) {
    countEl.textContent = list.length === 1
      ? t('salonCountOne') : t('salonCount', { n: list.length });
  }
  listEl.innerHTML = list.map((salon, index) => {
    const cheapest = salon.services.length ? cheapestPrice(salon) : 0;
    const hasCoords = Boolean(salonCoords(salon));
    const waitCount = salon.isOpen ? waiting(salon) : 0;
    // Live haal card ke upar: Khula/Band · waiting · ETA range.
    // ETA pakka number nahi: har grahak ~10-20 min maan kar range.
    const liveText = !salon.isOpen
      ? t('closed') + ' · ' + hoursText(salon)
      : salon.queuePaused
        ? t('open') + ' · ' + t('queuePaused')
        : queueEmpty(salon) || waitCount === 0
          ? t('open') + ' · ' + t('walkIn')
          : t('open') + ' · ' + t('waitingChip', { n: waitCount }) +
            ' · ' + t('etaRange',
              { low: waitCount * 10, high: waitCount * 20 });
    return '<article class="card salon-card listing-card reveal' +
      (salon.isOpen ? '' : ' is-closed') + '" tabindex="0" role="button" aria-label="' +
      esc(salon.name) + '" data-salon="' +
      esc(salon.id) + '" style="transition-delay:' + ((index % 6) * 70) + 'ms">' +
      coverHtml(salon, 'listing-photo', true).replace(/<div class="cover-badges">[\s\S]*?<\/div>/, '') +
      heartBtnHtml(salon, 'card-fav') +
      '<div class="card-body listing-body">' +
        '<p class="listing-live' + (salon.isOpen ? ' is-open' : ' is-closed') +
          '"><span class="live-dot" aria-hidden="true"></span>' +
          esc(liveText) + '</p>' +
        '<div class="listing-head">' +
          '<span class="listing-avatar" aria-hidden="true">' +
            esc(initialsOf(salon.name)) + '</span>' +
          '<h2>' + esc(salon.name) + ' ' + verifiedBadgeHtml(salon) + '</h2>' +
        '</div>' +
        '<p class="listing-area">' + esc(salonPlaceText(salon)) +
          (distanceText(salon)
            ? ' · <span class="nowrap">' + distanceText(salon) + '</span>' : '') +
          '</p>' +
        '<p class="listing-hours-line">' + esc(hoursText(salon)) + '</p>' +
        '<div class="listing-badges">' + ratingBadge(salon) +
          (salon.offer
            ? '<span class="badge offer-badge">' +
              t('offerOff', { percent: salon.offer.percent }) + '</span>' : '') +
        '</div>' +
        '<div class="listing-foot">' +
          (hasCoords
            ? '<button class="directions" type="button" data-direction="' +
              esc(salon.id) + '">' + t('directions') + ' →</button>'
            : '<span></span>') +
          '<span class="price listing-price">' +
            t('priceFrom', { n: cheapest }) + '</span>' +
        '</div>' +
      '</div></article>';
  }).join('');

  document.querySelectorAll('[data-salon]').forEach((el) => {
    el.addEventListener('click', (event) => {
      if (event.target.closest('a, button')) return;
      openDetail(el.dataset.salon);
    });
    el.addEventListener('keydown', (event) => {
      if ((event.key === 'Enter' || event.key === ' ') &&
          !event.target.closest('button')) {
        event.preventDefault(); // Space must open, not scroll the page
        openDetail(el.dataset.salon);
      }
    });
  });
  listEl.querySelectorAll('[data-fav]').forEach((btn) => {
    btn.addEventListener('click', (event) => {
      event.stopPropagation();
      toggleFavourite(btn.dataset.fav);
    });
  });
  listEl.querySelectorAll('[data-direction]').forEach((btn) => {
    btn.addEventListener('click', () => openDirection(btn.dataset.direction, 'salons'));
  });
  revealCards(listEl);
  renderSalonMap(list);
}

// ---------------------------------------------------------------------------
// City/place search: OpenStreetMap Nominatim suggestions (debounced).
// Sirf search text Nominatim ko jata hai; GPS location kabhi server par
// nahi jati. Jagah chunne par salon us jagah se doori ke order me aate
// hain aur map wahi center hota hai. Naam/city ka local match upar wale
// salon search box se bhi chalta rehta hai (backend/demo data par).
// ---------------------------------------------------------------------------
let placeTimer = null;
let placeAbort = null;
let placeSeq = 0;

function hidePlaceSuggestions() {
  const box = $('place-suggestions');
  if (box) { box.hidden = true; box.innerHTML = ''; }
}
function setPlaceMsg(key) {
  placeMsgKey = key;
  applyStaticStrings();
}
function clearPlaceSearch(shouldRender) {
  placeSearch = null;
  placeSeq += 1;
  if (placeAbort) placeAbort.abort();
  const input = $('place-search');
  if (input) input.value = '';
  hidePlaceSuggestions();
  placeMsgKey = '';
  listSignature = '';
  heroSignature = '';
  applyStaticStrings();
  if (shouldRender !== false) renderList();
}
function selectPlace(item) {
  placeSearch = { label: item.label, lat: item.lat, lng: item.lng };
  nearMeActive = false;
  nearMeMessageKey = '';
  const input = $('place-search');
  if (input) input.value = item.label;
  hidePlaceSuggestions();
  // Jagah chuni = sabse paas wale pehle (nearby sort).
  $('price-sort').value = 'default';
  placeMsgKey = 'placeSelected';
  setPlaceSearchOpen(false);
  listSignature = '';
  heroSignature = '';
  applyStaticStrings();
  renderList();
}
async function searchPlaces(query) {
  const seq = ++placeSeq;
  if (placeAbort) placeAbort.abort();
  placeAbort = 'AbortController' in window ? new AbortController() : null;
  const timer = placeAbort ? setTimeout(() => placeAbort.abort(), 9000) : null;
  setPlaceMsg('placeSearching');
  try {
    const url = 'https://nominatim.openstreetmap.org/search?format=jsonv2' +
      '&limit=5&countrycodes=in&q=' + encodeURIComponent(query);
    const res = await fetch(url, {
      headers: { 'Accept-Language': lang === 'hi' ? 'hi,en' : 'en' },
      signal: placeAbort ? placeAbort.signal : undefined,
    });
    if (!res.ok) throw new Error('Nominatim ' + res.status);
    const data = await res.json();
    if (seq !== placeSeq) return; // purana jawab, nayi search chal rahi hai
    const items = (Array.isArray(data) ? data : [])
      .map((item) => ({
        label: String(item.display_name || '').split(',')[0].trim(),
        full: String(item.display_name || ''),
        lat: parseCoord(item.lat, 90),
        lng: parseCoord(item.lon, 180),
      }))
      .filter((item) => item.label && item.lat != null && item.lng != null);
    if (!items.length) {
      hidePlaceSuggestions();
      setPlaceMsg('placeNoResults');
      return;
    }
    placeMsgKey = '';
    applyStaticStrings();
    const box = $('place-suggestions');
    box.innerHTML = '';
    items.forEach((item) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'place-suggestion';
      btn.setAttribute('role', 'option');
      btn.textContent = item.full;
      btn.addEventListener('click', () => selectPlace(item));
      box.appendChild(btn);
    });
    box.hidden = false;
  } catch (err) {
    if (seq !== placeSeq) return; // abort purani search ka tha
    hidePlaceSuggestions();
    setPlaceMsg('placeSearchFailed');
  } finally {
    if (timer) clearTimeout(timer);
  }
}
function onPlaceInput() {
  const query = $('place-search').value.trim();
  if (placeTimer) clearTimeout(placeTimer);
  if (!query) {
    if (placeSearch) clearPlaceSearch();
    else { hidePlaceSuggestions(); setPlaceMsg(''); }
    return;
  }
  if (query.length < 3) {
    hidePlaceSuggestions();
    setPlaceMsg('');
    return;
  }
  placeTimer = setTimeout(() => searchPlaces(query), 600);
}

// ---------------------------------------------------------------------------
// Map view: filter ke baad wale saare salon pin par. Leaflet sirf map
// view khulne par load hota hai (Direction view wala lazy pattern).
// Open pin sona/hara, closed grey; pin click par popup me Book +
// Directions (existing flow). User location ho toh neela gola.
// ---------------------------------------------------------------------------
let salonMap = null;
const salonMapMarkers = new Map();
let salonMapUserMarker = null;
let salonMapPlaceMarker = null;
let salonMapFitKey = '';

function mapPopupHtml(salon) {
  const cheapest = salon.services.length ? cheapestPrice(salon) : 0;
  return '<div class="map-popup">' +
    '<strong>' + esc(salon.name) + '</strong>' +
    '<div class="map-popup-meta">' + esc(salonPlaceText(salon)) +
      (distanceText(salon) ? ' · ' + distanceText(salon) : '') + '</div>' +
    '<div class="map-popup-meta">&#9733; ' + salon.rating.toFixed(1) +
      ' (' + salon.reviewCount + ') · ' + t('from') + ' &#8377;' + cheapest +
      ' · ' + (salon.isOpen ? t('open') : t('closed')) +
      (salon.isOpen ? ' · ' + waiting(salon) + ' ' + t('queueWaiting') : '') +
    '</div>' +
    '<div class="map-popup-actions">' +
      '<button type="button" class="map-popup-book" data-map-book="' +
        esc(salon.id) + '">' + t('bookBar') + '</button>' +
      '<button type="button" class="map-popup-dir" data-map-direction="' +
        esc(salon.id) + '">' + t('directions') + ' →</button>' +
    '</div></div>';
}
function placePinIcon() {
  return L.divIcon({
    className: 'pin-wrap',
    html: '<div class="place-pin" aria-hidden="true"></div>',
    iconSize: [26, 26], iconAnchor: [13, 13], popupAnchor: [0, -12],
  });
}
function renderSalonMap(list) {
  const wrap = $('salon-map-wrap');
  if (!wrap) return;
  wrap.hidden = listViewMode !== 'map';
  if (listViewMode !== 'map') return;
  const msg = $('salon-map-msg');
  if (typeof L === 'undefined') {
    if (msg) msg.textContent = leafletFailed ? t('mapFailed') : t('mapLoading');
    if (!leafletFailed) {
      ensureLeaflet().then(() => {
        if (listViewMode === 'map' && currentView === 'salons') {
          listSignature = '';
          renderList();
        }
      });
    }
    return;
  }
  if (!salonMap) {
    salonMap = L.map('salon-map', { zoomControl: true })
      .setView([22.5, 80.5], 5);
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" ' +
        'target="_blank" rel="noopener">OpenStreetMap</a> contributors',
    }).addTo(salonMap);
    $('salon-map').addEventListener('click', (event) => {
      const bookBtn = event.target.closest('[data-map-book]');
      const dirBtn = event.target.closest('[data-map-direction]');
      if (bookBtn) openDetail(bookBtn.dataset.mapBook);
      else if (dirBtn) openDirection(dirBtn.dataset.mapDirection, 'salons');
    });
  }
  const points = [];
  const seen = new Set();
  list.forEach((salon) => {
    const coords = salonCoords(salon);
    if (!coords) return;
    seen.add(String(salon.id));
    points.push([coords.lat, coords.lng]);
    const existing = salonMapMarkers.get(String(salon.id));
    if (existing) {
      existing.setLatLng([coords.lat, coords.lng]);
      existing.setIcon(salonPinIcon(salon.isOpen));
      existing.setPopupContent(mapPopupHtml(salon));
    } else {
      const marker = L.marker([coords.lat, coords.lng],
        { icon: salonPinIcon(salon.isOpen) })
        .addTo(salonMap)
        .bindPopup(mapPopupHtml(salon));
      salonMapMarkers.set(String(salon.id), marker);
    }
  });
  salonMapMarkers.forEach((marker, id) => {
    if (!seen.has(id)) {
      marker.remove();
      salonMapMarkers.delete(id);
    }
  });
  if (userLocation) {
    points.push([userLocation.lat, userLocation.lng]);
    if (salonMapUserMarker) {
      salonMapUserMarker.setLatLng([userLocation.lat, userLocation.lng]);
    } else {
      salonMapUserMarker = L.marker([userLocation.lat, userLocation.lng],
        { icon: userDotIcon(), zIndexOffset: 1000, interactive: false })
        .addTo(salonMap);
    }
  } else if (salonMapUserMarker) {
    salonMapUserMarker.remove();
    salonMapUserMarker = null;
  }
  if (placeSearch) {
    points.push([placeSearch.lat, placeSearch.lng]);
    if (salonMapPlaceMarker) {
      salonMapPlaceMarker.setLatLng([placeSearch.lat, placeSearch.lng]);
    } else {
      // interactive:false — jagah ka gola salon pin ke upar aa jaye toh
      // bhi salon pin click hota rahe (jagah ka naam chip me dikhta hai).
      salonMapPlaceMarker = L.marker([placeSearch.lat, placeSearch.lng],
        { icon: placePinIcon(), zIndexOffset: 900, interactive: false })
        .addTo(salonMap);
    }
  } else if (salonMapPlaceMarker) {
    salonMapPlaceMarker.remove();
    salonMapPlaceMarker = null;
  }
  if (msg) msg.textContent = seen.size ? '' : t('mapNoSalons');
  // Fit sirf tab jab pin/jagah/user set badle — polling par map uchhle nahi.
  const fitKey = points.map((pt) => pt[0].toFixed(4) + ',' + pt[1].toFixed(4))
    .join('|');
  if (fitKey !== salonMapFitKey) {
    salonMapFitKey = fitKey;
    if (points.length > 1) {
      salonMap.fitBounds(points, { padding: [44, 44], maxZoom: 15 });
    } else if (points.length === 1) {
      salonMap.setView(points[0], 14);
    } else if (placeSearch) {
      salonMap.setView([placeSearch.lat, placeSearch.lng], 12);
    }
  }
  setTimeout(() => { if (salonMap) salonMap.invalidateSize(); }, 60);
}
function setListViewMode(mode) {
  listViewMode = mode;
  const toggle = $('view-toggle');
  if (toggle) toggle.dataset.mode = mode;
  const listBtn = $('view-list-btn');
  const mapBtn = $('view-map-btn');
  if (listBtn) {
    listBtn.classList.toggle('active', mode === 'list');
    listBtn.setAttribute('aria-pressed', mode === 'list' ? 'true' : 'false');
  }
  if (mapBtn) {
    mapBtn.classList.toggle('active', mode === 'map');
    mapBtn.setAttribute('aria-pressed', mode === 'map' ? 'true' : 'false');
  }
  listSignature = '';
  renderList();
}

function statsHtml(nowServing, waitingCount, nextToken, thirdLabel) {
  return '<div class="stats">' +
    '<div><div class="value gold" data-count="' + nowServing + '">' + nowServing + '</div>' +
      '<div class="label">' + t('nowServing') + '</div></div>' +
    '<div><div class="value" data-count="' + waitingCount + '">' + waitingCount + '</div>' +
      '<div class="label">' + t('waiting') + '</div></div>' +
    '<div><div class="value" data-count="' + nextToken + '">' + nextToken + '</div>' +
      '<div class="label">' + t(thirdLabel || 'nextToken') + '</div></div>' +
    '</div>';
}

// Stats for the chosen barber when barber-wise queue exists, else salon-level.
function detailStatsHtml(salon) {
  if (selectedBarber === 'any') {
    const free = freestBarber(salon);
    const fq = barberQueue(salon, free);
    return statsHtml(
      queueEmpty(salon) ? '—' : salon.currentNumber,
      waiting(salon),
      salon.isOpen ? salon.lastToken + 1 : '—') +
      '<div class="detail-progress">' + progressBarHtml(queueFraction(salon)) + '</div>' +
      (free
        ? '<p class="barber-queue-note"><strong>' + t('anyBarberNote', {
            barber: esc(free), waiting: fq ? fq.waiting : waiting(salon),
          }) + '</strong></p>'
        : '');
  }
  const bq = barberQueue(salon, selectedBarber);
  if (bq && salon.isOpen) {
    const pickedMins = selectionTotals(salon, selectedServices).minutes ||
      (activeServices(salon)[0] || {}).minutes || 20;
    const mins = (bq.waiting + 1) * pickedMins;
    return statsHtml(bq.nowServing || '—', bq.waiting, bq.nextToken || '—') +
      '<div class="detail-progress">' +
      progressBarHtml(bq.nextToken > 1 ? bq.nowServing / (bq.nextToken - 1) : 0) +
      '</div>' +
      '<p class="barber-queue-note"><strong>' +
      t('barberQueueLine', {
        barber: esc(bq.barber), now: bq.nowServing,
        waiting: bq.waiting, mins,
      }) + '</strong></p>';
  }
  return statsHtml(
    queueEmpty(salon) ? '—' : salon.currentNumber,
    waiting(salon),
    salon.isOpen ? salon.lastToken + 1 : '—') +
    '<div class="detail-progress">' + progressBarHtml(queueFraction(salon)) + '</div>';
}

// ---------------------------------------------------------------------------
// Salon detail + booking form + reviews
// ---------------------------------------------------------------------------
function openDetail(id, preset) {
  selectedSalonId = id;
  const salon = salonById(id);
  if (!salon) return;
  const active = activeServices(salon);
  const wanted = preset && preset.services && preset.services.length
    ? preset.services.filter((name) => active.some((svc) => svc.name === name))
    : [];
  selectedServices = wanted.length ? wanted
    : (active[0] ? [active[0].name] : []);
  selectedServiceName = selectedServices[0] || '';
  selectedBarber = preset && preset.barber && salon.barbers.includes(preset.barber)
    ? preset.barber
    : (salon.barbers.length ? 'any' : '');
  rebookPrefill = preset && (preset.name || preset.phone)
    ? { name: preset.name || '', phone: preset.phone || '' } : null;
  showReportForm = false;
  reviewStars = 0;
  renderDetail(true);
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
      salon.reviews = list.map(normaliseReview);
      if (String(selectedSalonId) === String(salonId) && currentView === 'detail') {
        detailSignature = '';
        renderDetail();
      }
    }
  } catch (err) {
    // Keep the local reviews; the page still works.
  }
}

function galleryHtml(salon) {
  if (!salon.gallery || !salon.gallery.length) return '';
  return '<h2>' + t('gallery') + '</h2><div class="gallery-strip">' +
    salon.gallery.map((src, i) =>
      '<button type="button" class="gallery-thumb" data-gallery="' + i +
      '" aria-label="' + t('gallery') + ' ' + (i + 1) + '">' +
      '<img src="' + esc(src) + '" alt="' + esc(salon.name) + ' ' + (i + 1) +
      '" loading="lazy" decoding="async" onerror="this.closest(\'.gallery-thumb\').remove()">' +
      '</button>').join('') + '</div>';
}

function reportFormHtml(salon) {
  if (!showReportForm) {
    return '<button id="report-open" class="ghost small report-open" type="button">' +
      t('reportSalon') + '</button>';
  }
  const reasons = [
    ['wrong_info', 'reportWrongInfo'], ['closed', 'reportClosed'],
    ['behaviour', 'reportBehaviour'], ['price', 'reportPrice'],
    ['other', 'reportOther'],
  ];
  return '<div class="card form report-form"><h2 style="margin-top:0">' +
    t('reportSalon') + '</h2>' +
    '<label>' + t('reportReason') +
      '<select id="report-reason">' +
      reasons.map(([value, key]) =>
        '<option value="' + value + '">' + t(key) + '</option>').join('') +
      '</select></label>' +
    '<label>' + t('reportTextPh') +
      '<textarea id="report-text" rows="3" placeholder="' + t('reportTextPh') +
      '"></textarea></label>' +
    '<label>' + t('reportPhone') +
      '<input id="report-phone" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
      t('mobilePh') + '"></label>' +
    '<p id="report-msg" class="success-note" hidden></p>' +
    '<p id="report-error" class="error" hidden></p>' +
    '<button id="report-submit" class="primary" type="button">' +
      t('reportSubmit') + '</button></div>';
}

async function submitReport(salon) {
  const reason = $('report-reason') ? $('report-reason').value : 'other';
  const text = $('report-text') ? $('report-text').value.trim() : '';
  const phone = cleanPhone($('report-phone') ? $('report-phone').value : '');
  const btn = $('report-submit');
  if (btn) btn.disabled = true;
  let sent = false;
  if (liveBackend()) {
    try {
      await apiPost('/api/salons/' + salon.id + '/report',
        { reason, text, details: text, phone });
      sent = true;
    } catch (err) {
      if (btn) btn.disabled = false;
      showError('report-error', 'reportFailed');
      return;
    }
  }
  if (!sent) {
    try {
      const saved = JSON.parse(localStorage.getItem('hc-reports') || '[]');
      saved.unshift({ salonId: salon.id, reason, text, phone,
        at: new Date().toISOString() });
      localStorage.setItem('hc-reports', JSON.stringify(saved.slice(0, 50)));
    } catch (err) { /* private mode */ }
  }
  clearNote('report-error');
  stickyNotes['report-msg'] = sent ? 'reportThanks' : 'reportSavedDemo';
  const msg = $('report-msg');
  if (msg) { msg.textContent = t(stickyNotes['report-msg']); msg.hidden = false; }
  if (btn) btn.disabled = false;
}

let detailSignature = '';
function renderDetail(force) {
  const salon = salonById(selectedSalonId);
  if (!salon) return;
  const signature = [salon.id, lang, backendConnected,
    selectedServices.join(','), selectedBarber, salon.isOpen,
    salon.currentNumber, salon.lastToken, salon.queuePaused, salon.verified,
    salon.whatsapp || '', salon.phone || '',
    isFavourite(salon.id), showReportForm,
    salon.offer ? salon.offer.title + salon.offer.percent : '',
    (salon.gallery || []).length, (salon.amenities || []).join(','),
    (salon.languages || []).join(','), JSON.stringify(salon.weeklyHours || {}),
    (salon.holidays || []).join(','),
    distanceText(salon), JSON.stringify(salon.reviews || []),
    (salon.photoUrl || '').length,
    JSON.stringify(salon.barberQueues || []),
    JSON.stringify(activeServices(salon))].join('|');
  if (!force && signature === detailSignature) return;
  detailSignature = signature;
  const keep = captureFormValues($('detail'));
  const hasCoords = Boolean(salonCoords(salon));
  const totals = selectionTotals(salon, selectedServices);
  const bookBlocked = !salon.isOpen || salon.queuePaused || closedToday(salon);
  const bookLabel = !salon.isOpen ? t('salonIsClosed')
    : salon.queuePaused ? t('queuePausedBtn')
    : closedToday(salon) ? t('closedToday') : t('bookMyNumber');

  $('detail').innerHTML =
    '<div class="detail-cover" style="background:' + coverGradient(salon) + '">' +
      '<span class="cover-ring detail-ring" aria-hidden="true"></span>' +
      '<span class="cover-scissors detail-scissors" aria-hidden="true">' + scissorsSvg(44) + '</span>' +
      '<span class="initial" aria-hidden="true">' + esc(salon.name.charAt(0)) + '</span>' +
      (salon.photoUrl
        ? '<img src="' + esc(salon.photoUrl) + '" alt="' + esc(salon.name) +
          '" onerror="this.remove()">'
        : '') +
      heartBtnHtml(salon, 'detail-fav') +
      '<div class="detail-cover-text">' + badge(salon) + ' ' + ratingBadge(salon) +
        ' ' + verifiedBadgeHtml(salon) +
        '<h1>' + esc(salon.name) + '</h1>' +
        '<div class="meta">' + esc(salonPlaceText(salon)) +
          (distanceText(salon) ? ' · ' + distanceText(salon) : '') +
          ' · ' + hoursText(salon) + '<br>' +
          '<a href="tel:' + esc(salon.phone.replace(/ /g, '')) + '">' + esc(salon.phone) + '</a>' +
        '</div></div></div>' +
    offerBannerHtml(salon) +
    (salon.queuePaused && salon.isOpen
      ? '<div class="paused-banner" role="status">&#10073;&#10073; ' +
        t('queuePaused') + '</div>' : '') +
    (isHolidayToday(salon)
      ? '<div class="paused-banner" role="status">' + t('holidayToday') + '</div>' : '') +
    chipsRowHtml(salon.amenities) +
    ((salon.languages || []).length
      ? '<div class="lang-row"><span class="lang-label">' + t('languages') +
        ':</span>' + chipsRowHtml(salon.languages) + '</div>' : '') +
    ((salon.whatsapp || salon.phone)
      ? '<a class="wa-btn detail-wa" href="' +
        waLink(salon.whatsapp || salon.phone,
          'Namaste ' + salon.name + ', mujhe number book karna hai.') +
        '" target="_blank" rel="noopener">' + t('waSalon') + '</a>' : '') +
    (hasCoords
      ? '<button id="detail-direction" class="direction-cta" type="button">' +
        t('directionBtn') +
        (backendConnected ? '' : ' <span class="cta-sub">(' + t('sampleLocation') + ')</span>') +
        '</button>'
      : '') +
    '<div class="detail-grid">' +
      '<div class="detail-main">' +
        detailStatsHtml(salon) +
        galleryHtml(salon) +
        '<h2>' + t('chooseServices') + '</h2>' +
        activeServices(salon).map((svc) =>
          '<button class="card service' +
            (selectedServices.includes(svc.name) ? ' selected' : '') +
            '" type="button" aria-pressed="' +
            (selectedServices.includes(svc.name) ? 'true' : 'false') +
            '" data-service="' + esc(svc.name) + '">' +
            '<span><span class="name">' +
              (selectedServices.includes(svc.name) ? '&#10003; ' : '') +
              esc(svc.name) + '</span>' +
            '<div class="mins">' + t('aboutMinutes', { n: svc.minutes }) + '</div></span>' +
            '<span class="price">&#8377;' + svc.price + '</span></button>'
        ).join('') +
        totalsHtml(salon, selectedServices) +
        '<h2>' + t('chooseBarber') + '</h2>' +
        '<div class="chips">' +
        (salon.barbers.length
          ? '<button class="chip chip-any' + (selectedBarber === 'any' ? ' active' : '') +
            '" type="button" aria-pressed="' +
            (selectedBarber === 'any' ? 'true' : 'false') +
            '" data-barber="any">' + t('anyBarber') + '</button>'
          : '') +
        salon.barbers.map((barber) =>
          '<button class="chip' + (barber === selectedBarber ? ' active' : '') +
          '" type="button" aria-pressed="' +
          (barber === selectedBarber ? 'true' : 'false') +
          '" data-barber="' + esc(barber) + '">' + esc(barber) + '</button>'
        ).join('') + '</div>' +
        weeklyHoursHtml(salon) +
        '<h2>' + t('reviews') + '</h2>' +
        '<div id="reviews">' + reviewsHtml(salon) + '</div>' +
        '<p class="note" style="text-align:left">' + t('reviewAfterDone') + '</p>' +
        reportFormHtml(salon) +
      '</div>' +
      '<div class="detail-side" id="booking-form">' +
        '<div class="card">' +
          '<h2>' + t('yourDetails') + '</h2>' +
          '<div class="form">' +
            '<label>' + t('yourName') +
              '<input id="cust-name" type="text" maxlength="100" placeholder="' + t('yourNamePh') +
              '" autocomplete="name"></label>' +
            '<label>' + t('mobileNumber') +
              '<input id="cust-phone" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
              t('mobilePh') + '" autocomplete="tel"></label>' +
            '<label>' + t('bookingNote') +
              '<textarea id="cust-note" rows="2" maxlength="300" placeholder="' +
              t('bookingNotePh') + '"></textarea></label>' +
            '<label>' + t('styleLink') +
              '<input id="cust-style" type="url" maxlength="500" placeholder="' +
              t('styleLinkPh') + '"></label>' +
          '</div>' +
          totalsHtml(salon, selectedServices) +
          '<p id="book-error" class="error" hidden></p>' +
          '<button id="book" class="primary" type="button" style="margin-top:16px"' +
            (bookBlocked ? ' disabled' : '') + '>' + bookLabel + '</button>' +
          '<p class="note">' + t('payAtSalon') + '</p>' +
        '</div>' +
      '</div>' +
    '</div>' +
    '<div class="detail-spacer"></div>' +
    '<div class="sticky-book-bar">' +
      '<div><div class="sb-price">&#8377;' + totals.total + '</div>' +
      '<div class="sb-service">' + esc(selectedServices.join(' + ')) +
      (totals.minutes ? ' · ' + t('aboutMinutes', { n: totals.minutes }) : '') +
      '</div></div>' +
      '<button id="sticky-book" type="button"' + (bookBlocked ? ' disabled' : '') + '>' +
        t('bookBar') + '</button>' +
    '</div>';

  restoreFormValues(keep);
  if (account) {
    if ($('cust-name') && !$('cust-name').value) $('cust-name').value = account.name;
    if ($('cust-phone') && !$('cust-phone').value) $('cust-phone').value = account.phone;
  }
  if (rebookPrefill) {
    if (rebookPrefill.name && $('cust-name')) $('cust-name').value = rebookPrefill.name;
    if (rebookPrefill.phone && $('cust-phone')) $('cust-phone').value = rebookPrefill.phone;
    rebookPrefill = null;
  }
  const favBtn = $('detail').querySelector('[data-fav]');
  if (favBtn) {
    favBtn.addEventListener('click', () => toggleFavourite(favBtn.dataset.fav));
  }
  $('detail').querySelectorAll('[data-gallery]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const src = (salon.gallery || [])[Number(btn.dataset.gallery)];
      if (src) openLightbox(src, salon.name);
    });
  });
  document.querySelectorAll('[data-service]').forEach((el) => {
    el.addEventListener('click', () => {
      const name = el.dataset.service;
      selectedServices = selectedServices.includes(name)
        ? selectedServices.filter((item) => item !== name)
        : [...selectedServices, name];
      selectedServiceName = selectedServices[0] || '';
      renderDetail();
    });
  });
  document.querySelectorAll('[data-barber]').forEach((el) => {
    el.addEventListener('click', () => {
      selectedBarber = el.dataset.barber;
      renderDetail();
    });
  });
  const directionBtn = $('detail-direction');
  if (directionBtn) {
    directionBtn.addEventListener('click', () => openDirection(salon.id, 'detail'));
  }
  const reportOpen = $('report-open');
  if (reportOpen) {
    reportOpen.addEventListener('click', () => {
      showReportForm = true;
      renderDetail(true);
    });
  }
  const reportSubmit = $('report-submit');
  if (reportSubmit) {
    reportSubmit.addEventListener('click', () => submitReport(salon));
  }
  animateProgressBars($('detail'));
  countUpAll($('detail'));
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
      (review.barber
        ? '<p class="review-barber">' + t('reviewBarber') + ': ' + esc(review.barber) +
          (review.barberStars
            ? ' <span class="star">' + starsText(review.barberStars) + '</span>' : '') +
          '</p>' : '') +
      '<p>' + esc(review.text) + '</p>' +
      (review.ownerReply
        ? '<div class="owner-reply"><strong>' + t('ownerReply') + '</strong>' +
          '<p>' + esc(review.ownerReply) + '</p></div>' : '') +
    '</div>'
  ).join('');
}

// Form messages must survive the 5-second live re-render (which rebuilds
// panel/register HTML): remember the string key and re-apply after renders.
const stickyNotes = {}; // element id -> STRINGS key
function showError(id, key) {
  stickyNotes[id] = key;
  const el = $(id);
  if (!el) return;
  el.textContent = t(key);
  el.hidden = false;
}
function clearNote(id) { delete stickyNotes[id]; }
function restoreStickyNotes() {
  for (const id of Object.keys(stickyNotes)) {
    const el = $(id);
    if (el) { el.textContent = t(stickyNotes[id]); el.hidden = false; }
  }
}

let bookingInProgress = false;
// Demo token issue, shared by online booking and owner walk-in.
function issueDemoToken(salon, assignedBarber) {
  const bq = barberQueue(salon, assignedBarber);
  let token;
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
  persistDemoSalon(salon);
  return token;
}
let guestBookingAllowed = false;
async function book() {
  const salon = salonById(selectedSalonId);
  if (!salon || !salon.isOpen || salon.queuePaused || closedToday(salon) ||
      bookingInProgress) return;

  const name = $('cust-name').value.trim();
  const phone = cleanPhone($('cust-phone').value);
  const note = $('cust-note') ? $('cust-note').value.trim() : '';
  const styleLink = $('cust-style') ? $('cust-style').value.trim() : '';

  if (!name) { showError('book-error', 'errName'); return; }
  if (!validPhone(phone)) { showError('book-error', 'errPhone'); return; }
  if (!selectedServices.length) { showError('book-error', 'errService'); return; }
  if (styleLink && !/^https?:\/\//i.test(styleLink)) {
    showError('book-error', 'errStyleLink');
    return;
  }
  if (!account && !guestBookingAllowed) {
    // Form sahi hai, ab login gate; login ke baad yahi booking poori hogi,
    // ya chhota 'bina account token lo' rasta (account me save nahi hogi).
    requireAccount(() => book(), 'authReasonBooking', () => {
      guestBookingAllowed = true;
      book().finally(() => { guestBookingAllowed = false; });
    });
    return;
  }
  const totals = selectionTotals(salon, selectedServices);
  const wantAny = selectedBarber === 'any';
  const payload = {
    salon_id: salon.id,
    services: selectedServices.slice(),
    service: selectedServices[0],
    service_name: selectedServices.join(' + '),
    // 'any' (or ''): backend auto-assigns the freest barber.
    barber: wantAny ? 'any' : (selectedBarber || ''),
    customer_name: name,
    customer_phone: phone,
    note,
    style_link: styleLink,
    total_price: totals.total,
    est_minutes: totals.minutes,
    source: 'online',
  };

  bookingInProgress = true;
  const bookBtn = $('book');
  if (bookBtn) bookBtn.disabled = true;
  let created = null;
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/bookings', payload, accountToken || undefined);
      created = normaliseBooking(data.booking || data, salon.id);
      if (!created.token) created = null;
    } catch (err) {
      created = null;
    }
    if (!created) {
      // Live backend par booking fail = koi token nahi. Nakli local token
      // dene se grahak salon pahunchega aur salon ko pata hi nahi hoga.
      bookingInProgress = false;
      if (bookBtn) bookBtn.disabled = false;
      showError('book-error', 'errBookingFailed');
      return;
    }
  }
  let assignedBarber = wantAny ? '' : (selectedBarber || '');
  let autoAssigned = false;
  let token;
  let bookingId;
  let proofCode;
  if (created) {
    token = created.token;
    bookingId = created.id;
    proofCode = created.proofCode || makeProofCode();
    if (created.barber) assignedBarber = created.barber;
    autoAssigned = created.autoAssigned;
  } else {
    // Demo/offline: auto-assign the freest barber from local queue data.
    if (wantAny) {
      assignedBarber = freestBarber(salon);
      autoAssigned = Boolean(assignedBarber);
    }
    token = issueDemoToken(salon, assignedBarber);
    bookingId = 'local-' + salon.id + '-' + token + '-' + Date.now();
    proofCode = makeProofCode();
  }

  clearNote('book-error');
  booking = {
    id: bookingId,
    salonId: salon.id,
    salonName: salon.name,
    serviceName: selectedServices.join(' + '),
    services: selectedServices.slice(),
    token,
    customerName: name,
    customerPhone: phone,
    barber: assignedBarber || '',
    autoAssigned,
    status: 'waiting',
    note,
    styleLink,
    totalPrice: created && created.totalPrice != null
      ? created.totalPrice : totals.total,
    estMinutes: created && created.estMinutes != null
      ? created.estMinutes : totals.minutes,
    proofCode,
    cancelReason: '',
    source: 'online',
    createdAt: new Date().toISOString(),
  };
  rememberBooking({ ...booking });
  saveProfile(name, phone);
  if (account) loadAccountBookings();
  ratingGiven = false;
  reviewStars = 0;
  barberReviewStars = 0;
  showCancelForm = false;
  cancelReasonPick = '';
  notifiedForBookingId = null;
  beepedForBookingId = null;
  justBooked = true;
  askNotificationPermission();
  bookingInProgress = false;
  renderAll();
  showView('booking');
  launchConfetti();
  justBooked = false;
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
  const mins = booking.estMinutes ||
    selectionTotals(salon, booking.services || [booking.serviceName]).minutes ||
    (activeServices(salon)[0] || {}).minutes || 20;
  return (peopleAhead() + 1) * mins;
}

function askNotificationPermission() {
  try {
    if ('Notification' in window && Notification.permission === 'default') {
      Notification.requestPermission();
    }
  } catch (err) { /* notifications are a bonus, never block booking */ }
}

let audioCtx = null;
function playBeep() {
  // Two soft WebAudio tones; no audio file needed.
  try {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return;
    if (!audioCtx) audioCtx = new Ctx();
    if (audioCtx.state === 'suspended') audioCtx.resume();
    [0, 0.28].forEach((delay) => {
      const osc = audioCtx.createOscillator();
      const gain = audioCtx.createGain();
      const start = audioCtx.currentTime + delay;
      osc.type = 'sine';
      osc.frequency.value = 880;
      gain.gain.setValueAtTime(0.0001, start);
      gain.gain.exponentialRampToValueAtTime(0.22, start + 0.03);
      gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.22);
      osc.connect(gain).connect(audioCtx.destination);
      osc.start(start);
      osc.stop(start + 0.25);
    });
  } catch (err) { /* sound is a bonus, never block the page */ }
}

function maybeNotify(salon) {
  if (!booking || booking.status === 'cancelled' || isDone()) return;
  if (peopleAhead() > 2) return;
  // Optional sound reminder: once per booking, only if the user opted in.
  if (beepOn && String(beepedForBookingId) !== String(booking.id)) {
    beepedForBookingId = booking.id;
    playBeep();
  }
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

// Small hand-made gold confetti burst on booking success (no library).
function launchConfetti() {
  if (reducedMotion()) return;
  const host = $('booking');
  if (!host) return;
  const layer = document.createElement('div');
  layer.className = 'confetti-layer';
  layer.setAttribute('aria-hidden', 'true');
  const colors = ['#d9a84e', '#b07a3f', '#f0d9a8', '#fff3d6', '#8f5f2c'];
  for (let i = 0; i < 42; i++) {
    const piece = document.createElement('span');
    piece.className = 'confetti-piece' + (i % 3 === 0 ? ' round' : '');
    piece.style.left = (4 + Math.random() * 92) + '%';
    piece.style.background = colors[i % colors.length];
    piece.style.animationDelay = (Math.random() * 0.35) + 's';
    piece.style.setProperty('--drift', (Math.random() * 140 - 70) + 'px');
    piece.style.setProperty('--spin', (360 + Math.random() * 540) + 'deg');
    layer.appendChild(piece);
  }
  host.appendChild(layer);
  setTimeout(() => layer.remove(), 2800);
}

let bookingSignature = '';
function historyItemHtml(entry) {
  const salon = salonById(entry.salonId);
  const salonName = entry.salonName || (salon ? salon.name : '');
  const dateText = entry.createdAt
    ? new Date(entry.createdAt).toLocaleDateString(
        lang === 'hi' ? 'hi-IN' : 'en-IN',
        { day: 'numeric', month: 'short', year: 'numeric' }) : '';
  return '<div class="card booking-row history-row">' +
    '<div class="row" style="margin-top:0"><strong>' + esc(salonName) + '</strong>' +
      statusChip(entry.status || 'waiting') + '</div>' +
    '<div class="row"><span>' + esc(entry.serviceName) +
      (entry.barber ? ' · ' + esc(entry.barber) : '') + '</span>' +
      '<span class="meta">' + t('tokenLabel') + ' ' + entry.token +
      (entry.peopleAhead != null && ['waiting','serving'].includes(entry.status)
        ? ' · ' + t('peopleAheadShort', { n: entry.peopleAhead }) : '') +
      (dateText ? ' · ' + dateText : '') + '</span></div>' +
    '<div class="row"><span class="meta">' +
      (entry.totalPrice != null ? '&#8377;' + entry.totalPrice + ' · ' : '') +
      (entry.proofCode ? t('yourProof') + ': ' + esc(entry.proofCode) : '') +
      (entry.source === 'walk_in' ? ' · ' + t('sourceWalkIn') : '') +
      '</span>' +
      (salon
        ? '<button class="ghost small" type="button" data-rebook="' +
          esc(entry.id) + '">' + t('rebook') + '</button>' : '') +
    '</div>' +
    (entry.cancelReason
      ? '<p class="meta">' + t('cancelledBecause') + ': ' +
        esc(entry.cancelReason) + '</p>' : '') +
    '</div>';
}
function historyHtml() {
  const list = mergeHistory(mergeHistory(accountBookings, historyBookings), localBookings);
  const knownPhone = booking && booking.customerPhone
    ? booking.customerPhone
    : (localBookings[0] && localBookings[0].customerPhone) || '';
  return '<div class="panel-section history-section"><h2>' + t('history') + '</h2>' +
    '<p class="section-sub">' + t('historySub') +
      (liveBackend() ? '' : ' ' + t('historyDemoNote')) + '</p>' +
    '<p class="geo-note">' + t('historyProofNote') + '</p>' +
    '<div class="history-load' +
      (historyMsgKey === 'historyNeedProof' ? ' needs-proof' : '') + '">' +
      '<input id="history-phone" type="tel" inputmode="numeric" maxlength="13" value="' +
        esc(knownPhone) + '" placeholder="' +
        t('historyPhonePh') + '" aria-label="' + t('historyPhonePh') + '">' +
      '<input id="history-proof" type="text" maxlength="20" autocomplete="off" ' +
        'placeholder="' + t('historyProofPh') + '" aria-label="' +
        t('historyProofPh') + '">' +
      '<button id="history-load-btn" class="ghost" type="button">' +
        t('loadHistory') + '</button></div>' +
    '<p id="history-msg" class="geo-status" role="status">' +
      (historyMsgKey ? t(historyMsgKey) : '') + '</p>' +
    (list.length
      ? list.map(historyItemHtml).join('')
      : '<div class="empty empty-small">' + emptyArtHtml() + '<p class="empty-sub">' + t('noHistory') + '</p></div>') +
    '</div>';
}
async function loadBackendHistory() {
  const phone = cleanPhone($('history-phone') ? $('history-phone').value : '');
  const code = ($('history-proof') ? $('history-proof').value : '')
    .trim().toUpperCase();
  if (!validPhone(phone) && !code && !storedProofCodes(phone).length) {
    // No proof at all: ask clearly instead of sending a bare request
    // the backend would (rightly) refuse.
    historyMsgKey = 'historyNeedProof';
    renderBooking(true);
    const field = $('history-phone');
    if (field) field.focus();
    return;
  }
  if (phone && !validPhone(phone)) {
    historyMsgKey = 'errPhone';
    renderBooking(true);
    return;
  }
  if (!liveBackend()) {
    historyMsgKey = 'historyDemoNote';
    renderBooking(true);
    return;
  }
  historyMsgKey = 'historyLoading';
  renderBooking(true);
  try {
    const data = await apiGet(historyPath(phone, code));
    const list = (Array.isArray(data) ? data : (data.bookings || []))
      .map((b) => normaliseBooking(b, b.salon_id || b.salonId));
    historyBookings = mergeHistory(historyBookings, list);
    historyBookings.forEach(saveProofForBooking);
    historyMsgKey = 'historyLoaded';
  } catch (err) {
    // 401/403 = backend wants phone/proof match: keep local history on
    // screen and ask for it, never crash or blank the list.
    historyMsgKey = err && (err.status === 401 || err.status === 403)
      ? 'historyNeedProof' : 'historyFailed';
  }
  renderBooking(true);
  if (historyMsgKey === 'historyNeedProof') {
    const field = $('history-proof') || $('history-phone');
    if (field) field.focus();
  }
}
function bindHistory(el) {
  const loadBtn = $('history-load-btn');
  if (loadBtn) loadBtn.addEventListener('click', loadBackendHistory);
  el.querySelectorAll('[data-rebook]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const entry = mergeHistory(historyBookings, localBookings)
        .find((b) => String(b.id) === String(btn.dataset.rebook));
      if (!entry) return;
      openDetail(entry.salonId, {
        services: entry.services && entry.services.length
          ? entry.services : [entry.serviceName],
        barber: entry.barber,
        name: entry.customerName,
        phone: entry.customerPhone,
      });
    });
  });
}
function cancelFormHtml() {
  if (!showCancelForm) return '';
  const reasons = [
    ['reasonPlan', 'reasonPlan'], ['reasonLate', 'reasonLate'],
    ['reasonPrice', 'reasonPrice'], ['reasonOther', 'reasonOther'],
  ];
  return '<div class="cancel-backdrop"><div class="card form cancel-form" role="dialog" aria-modal="true" aria-label="' +
    t('cancelReasonTitle') + '"><h2 style="margin-top:0">' +
    t('cancelReasonTitle') + '</h2><div class="chips">' +
    reasons.map(([value, key]) =>
      '<button type="button" class="chip' +
      (cancelReasonPick === value ? ' active' : '') +
      '" aria-pressed="' + (cancelReasonPick === value ? 'true' : 'false') +
      '" data-cancel-reason="' + value + '">' + t(key) + '</button>').join('') +
    '</div>' +
    '<label>' + t('cancelReasonPh') +
      '<input id="cancel-reason-text" type="text" maxlength="200" placeholder="' +
      t('cancelReasonPh') + '"></label>' +
    '<p id="cancel-error" class="error" hidden></p>' +
    '<div class="action-row">' +
      '<button id="cancel-confirm" class="ghost danger" type="button">' +
        t('cancelConfirm') + '</button>' +
      '<button id="cancel-keep" class="ghost" type="button">' +
        t('cancelKeep') + '</button></div></div></div>';
}
function renderBooking(force) {
  const el = $('booking');
  if (!booking) {
    const sig = 'none|' + lang + '|' + (account ? account.phone : '') + '|' + accountBookings.length + '|' + historyBookings.length + '|' +
      localBookings.length + '|' + historyMsgKey + '|' +
      localBookings.map((b) => b.id + b.status).join(',');
    if (!force && sig === bookingSignature) return;
    bookingSignature = sig;
    const keepNone = captureFormValues(el);
    el.innerHTML = '<div class="empty">' + emptyArtHtml() + '<p class="empty-title">' + t('noBookingYet') +
      '</p><p class="empty-sub">' + t('noBookingSub') + '</p>' +
      '<button id="booking-go-home" class="primary empty-home-btn" type="button">' +
      t('goHome') + '</button></div>' + historyHtml();
    restoreFormValues(keepNone);
    bindHistory(el);
    const goHome = $('booking-go-home');
    if (goHome) goHome.addEventListener('click', () => showView('salons'));
    return;
  }
  const salon = salonById(booking.salonId);
  if (!salon) { booking = null; renderBooking(); return; }
  const keep = captureFormValues(el);
  const cancelled = booking.status === 'cancelled';
  const done = isDone();
  const ahead = peopleAhead();
  const queue = bookingQueue(salon);
  const signature = [booking.id, booking.status, lang, ahead, queue.nowServing,
    done, ratingGiven, reviewStars, barberReviewStars, backendConnected,
    booking.barber, booking.autoAssigned, beepOn, showCancelForm,
    cancelReasonPick, booking.proofCode, booking.totalPrice,
    historyBookings.length, localBookings.length, historyMsgKey, account ? account.phone : '', accountBookings.length,
    bookingProofNeeded, proofVerifyMsgKey,
    localBookings.map((b) => b.id + b.status).join(',')].join('|');
  if (!force && !justBooked && signature === bookingSignature) return;
  bookingSignature = signature;

  let status;
  if (cancelled) status = t('statusCancelled');
  else if (done) status = t('statusDone');
  else if (isMyTurn()) status = t('statusYourTurn');
  else if (ahead === 0) status = t('statusNext');
  else status = t('statusAhead', { n: ahead });

  const showAlert = !cancelled && !done && ahead <= 2;
  if (showAlert) maybeNotify(salon);

  const wa = waLink(salon.whatsapp || salon.phone,
    'Namaste ' + salon.name + ', mera token number ' + booking.token +
    ' hai (' + booking.serviceName + '). Main jald aa raha hoon.');
  const shareWa = waShareLink(booking.barber
    ? t('shareMsg', {
        token: booking.token, salon: salon.name, barber: booking.barber,
        mins: estimatedWait(), url: liveQueueUrl(),
      })
    : t('shareMsgNoBarber', {
        token: booking.token, salon: salon.name,
        mins: estimatedWait(), url: liveQueueUrl(),
      }));
  const upiLink = salon.upiId && !cancelled && !done
    ? 'upi://pay?pa=' + encodeURIComponent(salon.upiId) +
      '&pn=' + encodeURIComponent(salon.name) +
      '&am=20&cu=INR&tn=' + encodeURIComponent('Token ' + booking.token)
    : null;

  const starsRow = (attr, value) => '<div class="stars">' +
    [1, 2, 3, 4, 5].map((stars) =>
      '<button type="button" data-' + attr + '="' + stars +
      '" aria-pressed="' + (stars === value ? 'true' : 'false') +
      '" aria-label="' + t('starsAria', { n: stars }) + '">' +
      (stars <= value ? '&#9733;' : '&#9734;') + '</button>').join('') + '</div>';
  let reviewBlock = '';
  if (done && !cancelled) {
    reviewBlock = '<div class="card info"><h2 style="margin:0 0 4px">' + t('howWas') +
      '</h2>' + (ratingGiven
        ? '<p class="success-note">' + t('thanksReview') + '</p>'
        : starsRow('review-stars', reviewStars) +
          (booking.barber
            ? '<p class="barber-rating-label">' + t('barberRating') + ' (' +
              esc(booking.barber) + ')</p>' +
              starsRow('barber-stars', barberReviewStars) : '') +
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
    '<h2 class="booking-today-title">' + t('activeBookingTitle') + '</h2>' +
    '<div class="token-card' + (justBooked ? ' pop' : '') + '">' +
      '<span class="booking-status-pill' +
        (cancelled ? ' cancelled' : done ? ' done' : isMyTurn() ? ' turn' : '') +
        '">' + (cancelled ? t('statusCancelledChip')
          : done ? t('statusDoneChip')
          : isMyTurn() ? t('statusPillTurn') : t('statusPillWaiting')) +
        '</span>' +
      '<span class="ticket-notch notch-left" aria-hidden="true"></span>' +
      '<span class="ticket-notch notch-right" aria-hidden="true"></span>' +
      '<span class="ticket-perforation" aria-hidden="true"></span>' +
      (justBooked
        ? '<span class="token-shine" aria-hidden="true"></span>' +
          '<span class="booking-success" aria-hidden="true"><svg viewBox="0 0 24 24" ' +
          'width="26" height="26" fill="none" stroke="currentColor" stroke-width="2.6" ' +
          'stroke-linecap="round" stroke-linejoin="round"><path class="success-tick" ' +
          'd="M4 12.5 9.5 18 20 6.5"/></svg></span>'
        : '') +
      '<div class="salon">' + esc(salon.name) + '</div>' +
      '<div class="service-name">' + esc(booking.serviceName) + '</div>' +
      (booking.barber
        ? '<div class="assigned-barber">' + t('yourBarber') + ': <strong>' +
          esc(booking.barber) + '</strong>' +
          (booking.autoAssigned
            ? ' <span class="auto-note">' + t('autoAssignedNote') + '</span>' : '') +
          '</div>'
        : '') +
      '<div class="service-name">' + esc(booking.customerName) + '</div>' +
      '<div class="your">' + t('yourNumber') + '</div>' +
      "<div class='token' data-count='" + booking.token + "'>" + booking.token + '</div>' +
      '<div class="status">' + status + '</div>' +
      (booking.proofCode
        ? '<div class="proof-box"><div class="proof-label">' + t('proofCode') +
          '</div><div class="proof-code">' + esc(booking.proofCode) + '</div></div>'
        : '') +
    '</div>' +
    (bookingProofNeeded
      ? '<div class="card form proof-verify"><h2 style="margin-top:0">' +
        t('proofVerifyTitle') + '</h2>' +
        '<p class="section-sub">' + t('proofVerifySub') + '</p>' +
        '<label>' + t('mobileNumber') +
          '<input id="proof-phone" type="tel" inputmode="numeric" maxlength="13" value="' +
          esc(booking.customerPhone || '') + '" placeholder="' + t('mobilePh') +
          '"></label>' +
        '<label>' + t('yourProof') +
          '<input id="proof-code" type="text" maxlength="20" autocomplete="off" placeholder="' +
          t('historyProofPh') + '"></label>' +
        '<p id="proof-verify-msg" class="error" role="status">' +
          (proofVerifyMsgKey ? t(proofVerifyMsgKey) : '') + '</p>' +
        '<button id="proof-verify-btn" class="primary" type="button">' +
          t('proofVerifyBtn') + '</button></div>'
      : '') +
    (!account && !cancelled
      ? '<div class="card create-account-cta"><p>' + t('createAccountCta') +
        '</p><button id="booking-create-account" class="primary" type="button">' +
        t('createAccountBtn') + '</button>' +
        (isDemoAccountMode()
          ? '<p class="auth-demo-note">' + t('authDemoNote') + '</p>' : '') +
        '</div>'
      : '') +
    (!cancelled && salonCoords(salon)
      ? '<button id="booking-direction" class="direction-cta" type="button">' +
        t('directionBtn') +
        (backendConnected ? '' : ' <span class="cta-sub">(' + t('sampleLocation') + ')</span>') +
        '</button>'
      : '') +
    '<div class="card info">' +
      (!cancelled && !done && booking.token
        ? '<div class="booking-progress">' +
          progressBarHtml(queue.nowServing / booking.token) + '</div>'
        : '') +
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
      (booking.totalPrice != null
        ? '<div class="row"><span class="label">' + t('total') + '</span>' +
          '<span class="value">&#8377;' + booking.totalPrice +
          (booking.estMinutes
            ? ' · ' + t('aboutMinutes', { n: booking.estMinutes }) : '') +
          '</span></div>' : '') +
      (booking.note
        ? '<div class="row"><span class="label">' + t('bookingNote') + '</span>' +
          '<span class="value">' + esc(booking.note) + '</span></div>' : '') +
      (booking.styleLink
        ? '<div class="row"><span class="label">' + t('styleLink') + '</span>' +
          '<span class="value"><a href="' + esc(booking.styleLink) +
          '" target="_blank" rel="noopener">' + esc(booking.styleLink) +
          '</a></span></div>' : '') +
      (cancelled && booking.cancelReason
        ? '<div class="row"><span class="label">' + t('cancelledBecause') +
          '</span><span class="value">' + esc(booking.cancelReason) +
          '</span></div>' : '') +
      '<div class="row"><span class="label">' + t('salonPhone') + '</span>' +
        '<span class="value">' + esc(salon.phone) + '</span></div>' +
      '<div class="row"><span class="label">' + t('payment') + '</span>' +
        '<span class="value">' + t('payAtSalonShort') + '</span></div>' +
    '</div>' +
    (!cancelled && !done
      ? '<div class="action-row">' +
          '<a id="share-queue" class="wa-btn share-btn" href="' + shareWa +
            '" target="_blank" rel="noopener">' + t('shareQueue') + '</a>' +
          (wa ? '<a class="wa-btn" href="' + wa + '" target="_blank" rel="noopener">' +
            t('waSalon') + '</a>' : '') +
          (upiLink ? '<a class="upi-btn" href="' + upiLink + '">' +
            t('upiAdvance') + '</a>' : '') +
        '</div>' +
        '<p class="deep-link-note">' + t('waNote') + '</p>' +
        (upiLink ? '<p class="deep-link-note">' + t('upiNote') + '</p>' : '') +
        '<label class="switch-label beep-toggle">' +
          '<input id="beep-toggle" type="checkbox"' + (beepOn ? ' checked' : '') + '>' +
          '<span>' + t('beepLabel') + '</span></label>'
      : '') +
    reviewBlock +
    cancelFormHtml() +
    // Cancel form khula ho toh neeche wahi Cancel button dobara na dikhe.
    '<button id="cancel" class="ghost danger" type="button"' +
      (showCancelForm ? ' hidden' : '') + '>' +
      (done || cancelled ? t('clearBooking') : t('cancelBooking')) + '</button>' +
    historyHtml();

  restoreFormValues(keep);
  bindHistory(el);
  const proofBtn = $('proof-verify-btn');
  if (proofBtn) proofBtn.addEventListener('click', verifyBookingProof);
  document.querySelectorAll('[data-review-stars]').forEach((btn) => {
    btn.addEventListener('click', () => {
      reviewStars = Number(btn.dataset.reviewStars);
      renderBooking();
    });
  });
  document.querySelectorAll('[data-barber-stars]').forEach((btn) => {
    btn.addEventListener('click', () => {
      barberReviewStars = Number(btn.dataset.barberStars);
      renderBooking();
    });
  });
  const submitBtn = $('submit-review');
  if (submitBtn) submitBtn.addEventListener('click', submitReview);
  const createAccBtn = $('booking-create-account');
  if (createAccBtn) {
    createAccBtn.addEventListener('click', () => {
      pendingAuthAction = () => { loadAccountBookings().then(renderAll); };
      openAuthModal('authReasonBookings', 'register',
        { name: booking.customerName, phone: booking.customerPhone });
    });
  }
  const bookingDirectionBtn = $('booking-direction');
  if (bookingDirectionBtn) {
    bookingDirectionBtn.addEventListener('click',
      () => openDirection(salon.id, 'booking'));
  }
  animateProgressBars(el);
  if (justBooked) countUpAll(el);
  const beepToggle = $('beep-toggle');
  if (beepToggle) {
    beepToggle.addEventListener('change', () => {
      beepOn = beepToggle.checked;
      try { localStorage.setItem('hc-beep', beepOn ? '1' : '0'); } catch (err) { /* ignore */ }
      if (beepOn) {
        // Unlock audio inside the user's tap so the later beep can play.
        try {
          const Ctx = window.AudioContext || window.webkitAudioContext;
          if (Ctx && !audioCtx) audioCtx = new Ctx();
          if (audioCtx && audioCtx.state === 'suspended') audioCtx.resume();
        } catch (err) { /* ignore */ }
        const salonNow = salonById(booking.salonId);
        if (salonNow) maybeNotify(salonNow);
      }
    });
  }
  el.querySelectorAll('[data-cancel-reason]').forEach((btn) => {
    btn.addEventListener('click', () => {
      cancelReasonPick = btn.dataset.cancelReason;
      renderBooking(true);
    });
  });
  const cancelConfirm = $('cancel-confirm');
  if (cancelConfirm) cancelConfirm.addEventListener('click', cancelBooking);
  const cancelKeep = $('cancel-keep');
  if (cancelKeep) {
    cancelKeep.addEventListener('click', () => {
      showCancelForm = false;
      renderBooking(true);
    });
  }
  $('cancel').addEventListener('click', () => {
    if (isDone() || booking.status === 'cancelled') {
      booking = null;
      ratingGiven = false;
      showCancelForm = false;
      renderAll();
      return;
    }
    showCancelForm = !showCancelForm;
    renderBooking(true);
    const form = el.querySelector('.cancel-form');
    if (form) form.scrollIntoView({ behavior: 'smooth', block: 'center' });
  });
}

async function verifyBookingProof() {
  if (!booking) return;
  const phone = cleanPhone($('proof-phone') ? $('proof-phone').value : '');
  const code = ($('proof-code') ? $('proof-code').value : '')
    .trim().toUpperCase();
  if (!validPhone(phone) && !code) {
    proofVerifyMsgKey = 'historyNeedProof';
    renderBooking(true);
    return;
  }
  if (phone && !validPhone(phone)) {
    proofVerifyMsgKey = 'errPhone';
    renderBooking(true);
    return;
  }
  if (validPhone(phone)) booking.customerPhone = phone;
  if (code) booking.proofCode = code;
  saveProofForBooking(booking);
  const local = localBookings.find((b) => String(b.id) === String(booking.id));
  if (local) {
    local.customerPhone = booking.customerPhone;
    local.proofCode = booking.proofCode;
    saveHistory();
  }
  proofVerifyMsgKey = '';
  lastBookingSyncAt = 0; // retry the backend check right now
  await syncBookingStatus();
  if (bookingProofNeeded) proofVerifyMsgKey = 'proofVerifyFailed';
  bookingSignature = '';
  renderBooking(true);
}

async function cancelBooking() {
  if (!booking || isDone() || booking.status === 'cancelled') return;
  const picked = cancelReasonPick ? t(cancelReasonPick) : '';
  const written = $('cancel-reason-text')
    ? $('cancel-reason-text').value.trim() : '';
  const reason = [picked, written].filter(Boolean).join(' — ');
  const btn = $('cancel-confirm');
  if (btn) { btn.disabled = true; btn.textContent = t('cancelling'); }
  if (liveBackend()) {
    try {
      await apiPost('/api/bookings/' + booking.id + '/cancel', {
        phone: booking.customerPhone,
        proof_code: booking.proofCode || proofForBooking(booking.id),
        cancel_reason: reason, reason,
      });
    } catch (err) {
      // Live backend par cancel fail = cancel nahi hua; salon abhi bhi
      // grahak ka intezaar karega, isliye jhootha cancelled mat dikhao.
      if (btn) { btn.disabled = false; btn.textContent = t('cancelConfirm'); }
      showError('cancel-error', 'errCancelFailed');
      return;
    }
  }
  booking.status = 'cancelled';
  booking.cancelReason = reason;
  const local = localBookings.find((b) => String(b.id) === String(booking.id));
  if (local) { local.status = 'cancelled'; local.cancelReason = reason; }
  const hist = historyBookings.find((b) => String(b.id) === String(booking.id));
  if (hist) { hist.status = 'cancelled'; hist.cancelReason = reason; }
  saveHistory();
  showCancelForm = false;
  const salon = salonById(booking.salonId);
  const bq = salon ? barberQueue(salon, booking.barber) : null;
  if (bq && bq.waiting > 0) { bq.waiting -= 1; persistDemoSalon(salon); }
  renderAll();
  if (liveBackend()) loadSalons().then(renderAll);
}

async function submitReview() {
  if (!booking || !isDone() || ratingGiven) return;
  const salon = salonById(booking.salonId);
  const text = ($('review-text') ? $('review-text').value : '').trim();
  if (!reviewStars) { showError('review-error', 'errStars'); return; }
  if (!text) { showError('review-error', 'errReviewText'); return; }

  let saved = null;
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/salons/' + salon.id + '/reviews', {
        booking_id: booking.id,
        phone: booking.customerPhone,
        proof_code: booking.proofCode || proofForBooking(booking.id),
        stars: reviewStars,
        barber: booking.barber || '',
        barber_rating: barberReviewStars || undefined,
        text,
      });
      saved = normaliseReview((data && (data.review || data)) || {});
    } catch (err) {
      // Live backend par review fail = dhanyavaad mat dikhao, dobara try
      // karne do (ratingGiven abhi false hai).
      showError('review-error', 'errReviewFailed');
      return;
    }
  }
  salon.reviews = salon.reviews || [];
  salon.reviews.unshift(saved && saved.text ? saved : {
    id: 'local-r-' + Date.now(),
    name: booking.customerName, stars: reviewStars, text,
    barber: booking.barber || '', barberStars: barberReviewStars || 0,
    ownerReply: '',
  });
  salon.rating = (salon.rating * salon.reviewCount + reviewStars) /
    (salon.reviewCount + 1);
  salon.reviewCount += 1;
  persistDemoSalon(salon);
  detailSignature = '';
  clearNote('review-error');
  ratingGiven = true;
  reviewStars = 0;
  barberReviewStars = 0;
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
      (prefix === 'edit-svc'
        ? '<label class="svc-active"><input id="' + prefix + '-active-' + i +
          '" type="checkbox"' + (svc.active === false ? '' : ' checked') +
          '><span>' + t(svc.active === false ? 'serviceOff' : 'serviceOn') +
          '</span></label>'
        : '') +
    '</div>'
  ).join('');
}

// Naam bhari service ka price/minutes galat ho toh woh chup-chaap delete
// ho jati thi save par. Naam hai toh price>0 aur minutes>0 zaroori.
function serviceRowsInvalid(prefix, count) {
  for (let i = 0; i < count; i++) {
    const nameEl = $(prefix + '-name-' + i);
    if (!nameEl || !nameEl.value.trim()) continue;
    const price = Number($(prefix + '-price-' + i).value);
    const minutes = Number($(prefix + '-mins-' + i).value);
    if (!(price > 0) || !(minutes > 0)) return true;
  }
  return false;
}

function readServiceRows(prefix, count) {
  const services = [];
  for (let i = 0; i < count; i++) {
    const nameEl = $(prefix + '-name-' + i);
    if (!nameEl) continue;
    const name = nameEl.value.trim();
    const price = Number($(prefix + '-price-' + i).value);
    const minutes = Number($(prefix + '-mins-' + i).value) || 20;
    const activeEl = $(prefix + '-active-' + i);
    const active = activeEl ? activeEl.checked : true;
    if (name && price > 0) {
      services.push({ name, price, minutes, duration_min: minutes, active });
    }
  }
  return services;
}

let editServiceCount = 0;
let regServiceCount = 3;

let galleryMsg = '';
let panelExcludeBarberCapture = false;
function readBarberInputs() {
  const names = [];
  document.querySelectorAll('[data-barber-input]').forEach((input) => {
    names.push(input.value.trim());
  });
  return names;
}
async function saveBarbers(salon, names) {
  const old = salon.barbers.slice();
  await saveSalonPatch(salon, { barbers: names }, () => {
    salon.barbers = names.slice();
    // Keep barber queues + local bookings in step with renames/removals.
    if (salon.barberQueues && salon.barberQueues.length) {
      salon.barberQueues = names.map((name, i) => {
        const existing = salon.barberQueues.find((q) => q.barber === old[i]) ||
          salon.barberQueues.find((q) => q.barber === name);
        return existing
          ? { ...existing, barber: name }
          : { barber: name, nowServing: 0, waiting: 0, nextToken: 1 };
      });
    }
    localBookings.forEach((b) => {
      const idx = old.indexOf(b.barber);
      if (idx >= 0 && names[idx]) b.barber = names[idx];
    });
    if (booking) {
      const idx = old.indexOf(booking.barber);
      if (idx >= 0 && names[idx]) booking.barber = names[idx];
    }
    saveHistory();
  });
  detailSignature = '';
  listSignature = '';
}
async function ownerBarberAction(salon, names) {
  if (!names.length) { showError('barber-error', 'errBarberLast'); return; }
  if (names.some((name) => !name)) {
    showError('barber-error', 'errBarberName');
    return;
  }
  try {
    await saveBarbers(salon, names);
    clearNote('barber-error');
    stickyNotes['barber-saved'] = 'barbersSaved';
  } catch (err) {
    showError('barber-error', 'errSave');
  }
  panelExcludeBarberCapture = true;
  renderAll();
}
async function toggleQueuePause(salon, paused) {
  try {
    await saveSalonPatch(salon, { queue_paused: paused }, () => {
      salon.queuePaused = paused;
    });
  } catch (err) {
    // Live save fail: toggle wapas purani halat par, jhootha pause nahi.
    showError('panel-error', 'errSave');
  }
  detailSignature = '';
  listSignature = '';
  renderAll();
}
let walkInInProgress = false;
async function submitWalkIn(salon) {
  if (walkInInProgress) return;
  const name = $('walkin-name').value.trim();
  const phone = cleanPhone($('walkin-phone').value);
  const serviceName = $('walkin-service').value;
  const barberPick = $('walkin-barber').value;
  if (!name) { showError('walkin-error', 'errWalkInName'); return; }
  if (phone && !validPhone(phone)) {
    showError('walkin-error', 'errPhone');
    return;
  }
  const totals = selectionTotals(salon, [serviceName]);
  const wantAny = barberPick === 'any';
  walkInInProgress = true;
  const walkBtn = $('walkin-btn');
  if (walkBtn) walkBtn.disabled = true;
  let entry = null;
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/salons/' + salon.id + '/walk-in', {
        customer_name: name, customer_phone: phone,
        services: [serviceName], service: serviceName,
        service_name: serviceName,
        barber: wantAny ? 'any' : barberPick,
        total_price: totals.total, est_minutes: totals.minutes,
        source: 'walk_in',
      }, owner.token);
      entry = normaliseBooking(data.booking || data, salon.id);
      if (!entry.token) entry = null;
      await loadSalons();
    } catch (err) {
      entry = null;
    }
    if (!entry) {
      // Live walk-in fail: nakli token mat do.
      walkInInProgress = false;
      if (walkBtn) walkBtn.disabled = false;
      showError('walkin-error', 'errSave');
      return;
    }
  }
  if (!entry) {
    const assigned = wantAny ? freestBarber(salon) : barberPick;
    const token = issueDemoToken(salon, assigned);
    entry = {
      id: 'walkin-' + salon.id + '-' + token + '-' + Date.now(),
      salonId: salon.id, salonName: salon.name,
      serviceName, services: [serviceName], token,
      customerName: name, customerPhone: phone,
      barber: assigned || '', autoAssigned: wantAny && Boolean(assigned),
      status: 'waiting', note: '', styleLink: '',
      totalPrice: totals.total, estMinutes: totals.minutes,
      proofCode: makeProofCode(), cancelReason: '', source: 'walk_in',
      createdAt: new Date().toISOString(),
    };
  }
  entry.salonId = salon.id;
  entry.salonName = salon.name;
  entry.source = 'walk_in';
  if (!entry.proofCode) entry.proofCode = makeProofCode();
  rememberBooking({ ...entry });
  panelBookings = [entry, ...panelBookings
    .filter((b) => String(b.id) !== String(entry.id))];
  clearNote('walkin-error');
  if ($('walkin-name')) $('walkin-name').value = '';
  if ($('walkin-phone')) $('walkin-phone').value = '';
  walkInMsg = t('walkInDone', {
    token: entry.token, name: entry.customerName, code: entry.proofCode,
  });
  detailSignature = '';
  listSignature = '';
  walkInInProgress = false;
  renderAll();
}
async function submitOwnerReply(salon, index) {
  const review = (salon.reviews || [])[index];
  const field = $('reply-text-' + index);
  if (!review || !field) return;
  const reply = field.value.trim();
  if (!reply) return;
  try {
    if (liveBackend()) {
      await apiPut('/api/salons/' + salon.id + '/reviews/' + review.id + '/reply',
        { reply, owner_reply: reply }, owner.token);
      await loadReviews(salon.id);
    }
    review.ownerReply = reply;
    field.value = '';
    persistDemoSalon(salon);
    detailSignature = '';
    stickyNotes['reply-msg-' + index] = 'replySaved';
  } catch (err) {
    showError('reply-msg-' + index, 'errSave');
  }
  renderAll();
}
async function changeOwnerPassword(salon) {
  const current = $('change-pass-current').value;
  const next = $('change-pass-new').value;
  if (!current || !next) {
    showError('account-error', 'errPasswordFields');
    return;
  }
  if (next.length < 6) {
    showError('account-error', 'errPasswordShort');
    return;
  }
  if (liveBackend()) {
    try {
      await apiPost('/api/auth/change-password',
        { salon_id: salon.id, current_password: current, new_password: next }, owner.token);
    } catch (err) {
      showError('account-error', 'errPasswordWrong');
      return;
    }
  } else {
    if (!demoPasswordOk(salon.id, current)) {
      showError('account-error', 'errPasswordWrong');
      return;
    }
    const auth = demoAuth(salon.id);
    auth.passwordHash = demoHash(next);
    saveDemoAuth(salon.id, auth);
  }
  clearNote('account-error');
  $('change-pass-current').value = '';
  $('change-pass-new').value = '';
  stickyNotes['account-msg'] = 'passwordChanged';
  renderPanel();
  restoreStickyNotes();
}
function makeRecoveryCodeText() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const part = () => Array.from({ length: 4 },
    () => chars[Math.floor(Math.random() * chars.length)]).join('');
  return 'HC-' + part() + '-' + part();
}
async function makeOwnerRecoveryCode(salon) {
  let code = '';
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/auth/recovery-code', { salon_id: salon.id }, owner.token);
      code = data.recovery_code || data.recoveryCode || data.code || '';
    } catch (err) {
      showError('account-error', 'errSave');
      return;
    }
  } else {
    code = makeRecoveryCodeText();
    const auth = demoAuth(salon.id);
    auth.recoveryHash = demoHash(code.toUpperCase());
    saveDemoAuth(salon.id, auth);
  }
  if (!code) { showError('account-error', 'errSave'); return; }
  clearNote('account-error');
  recoveryCodeShown = code;
  renderPanel();
}
async function copyText(text, msgId) {
  try {
    await navigator.clipboard.writeText(text);
    stickyNotes[msgId] = 'copied';
  } catch (err) {
    stickyNotes[msgId] = 'copyFailed';
  }
  restoreStickyNotes();
}
async function submitForgotPassword() {
  const salonId = $('forgot-salon').value.trim();
  const code = $('forgot-code').value.trim();
  const next = $('forgot-new').value;
  if (!salonId || !code || !next) {
    showError('forgot-error', 'errResetFields');
    return;
  }
  if (next.length < 6) {
    showError('forgot-error', 'errPasswordShort');
    return;
  }
  if (liveBackend()) {
    try {
      await apiPost('/api/auth/reset-password', {
        salon_id: salonId, username: salonId,
        recovery_code: code, new_password: next,
      });
    } catch (err) {
      showError('forgot-error', 'resetFailed');
      return;
    }
  } else {
    const salon = salonById(salonId);
    const auth = salon ? demoAuth(salon.id) : {};
    if (!salon || !auth.recoveryHash ||
        auth.recoveryHash !== demoHash(code.toUpperCase())) {
      showError('forgot-error', 'resetFailed');
      return;
    }
    auth.passwordHash = demoHash(next);
    delete auth.recoveryHash; // one-time code
    saveDemoAuth(salon.id, auth);
  }
  clearNote('forgot-error');
  stickyNotes['forgot-msg'] = 'resetDone';
  showForgotForm = false;
  renderPanel();
  restoreStickyNotes();
}
function weeklyEditHtml(salon) {
  const labels = { mon: 'dayMon', tue: 'dayTue', wed: 'dayWed', thu: 'dayThu',
    fri: 'dayFri', sat: 'daySat', sun: 'daySun' };
  return '<label>' + t('weeklyHours') + '</label>' +
    '<p class="geo-note">' + t('weeklyEditNote') + '</p>' +
    '<div class="weekly-edit">' + DAY_KEYS.map((day) => {
      const d = (salon.weeklyHours || {})[day] ||
        { open: salon.openTime, close: salon.closeTime, closed: false };
      return '<div class="weekly-edit-row"><span class="weekly-day">' +
        t(labels[day]) + '</span>' +
        '<input id="wh-' + day + '-open" type="time" value="' + esc(d.open) +
          '" aria-label="' + t(labels[day]) + ' ' + t('openingTime') + '">' +
        '<input id="wh-' + day + '-close" type="time" value="' + esc(d.close) +
          '" aria-label="' + t(labels[day]) + ' ' + t('closingTime') + '">' +
        '<label class="svc-active"><input id="wh-' + day + '-closed" type="checkbox"' +
          (d.closed ? ' checked' : '') + '><span>' + t('dayClosed') +
          '</span></label></div>';
    }).join('') + '</div>';
}
function galleryEditHtml(salon) {
  const gallery = editGallery || salon.gallery || [];
  return '<label>' + t('galleryEdit') + '</label>' +
    '<div class="gallery-edit-grid">' +
    gallery.map((src, i) =>
      '<div class="gallery-edit-item"><img src="' + esc(src) + '" alt="">' +
      '<button type="button" class="ghost small" data-gallery-remove="' + i +
      '">' + t('galleryRemove') + '</button></div>').join('') +
    '</div>' +
    (gallery.length < 5
      ? '<label class="photo-file-label">' + t('galleryAdd') +
        '<input id="gallery-file" type="file" accept="image/*"></label>'
      : '<p class="geo-note">' + t('galleryFull') + '</p>') +
    '<p class="geo-note">' + t('galleryNote') + '</p>' +
    '<p id="gallery-msg" class="geo-status" role="status">' +
      esc(galleryMsg) + '</p>';
}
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
        '<p id="forgot-msg" class="success-note" hidden></p>' +
        '<button id="login" class="primary" type="button">' + t('login') + '</button>' +
        '<button id="forgot-open" class="ghost" type="button">' +
          t('forgotPassword') + '</button>' +
        (showForgotForm
          ? '<div class="forgot-form"><h2>' + t('forgotTitle') + '</h2>' +
            (liveBackend() ? ''
              : '<p class="geo-note">' + t('resetDemoNote') + '</p>') +
            '<label>' + t('salonIdLabel') +
              '<input id="forgot-salon" type="text" placeholder="' +
              t('salonIdPh') + '"></label>' +
            '<label>' + t('recoveryCodeLabel') +
              '<input id="forgot-code" type="text" placeholder="HC-XXXX-XXXX" ' +
              'autocomplete="off"></label>' +
            '<label>' + t('newPassword') +
              '<input id="forgot-new" type="password" placeholder="' +
              t('passwordPh') + '" autocomplete="new-password"></label>' +
            '<p id="forgot-error" class="error" hidden></p>' +
            '<button id="forgot-submit" class="primary" type="button">' +
              t('resetPasswordBtn') + '</button></div>'
          : '') +
      '</div>';
    restoreFormValues(keep);
    restoreStickyNotes();
    $('login').addEventListener('click', ownerLogin);
    $('owner-pass').addEventListener('keydown', (e) => {
      if (e.key === 'Enter') ownerLogin();
    });
    $('forgot-open').addEventListener('click', () => {
      showForgotForm = !showForgotForm;
      renderPanel();
    });
    const forgotSubmit = $('forgot-submit');
    if (forgotSubmit) forgotSubmit.addEventListener('click', submitForgotPassword);
    return;
  }

  const salon = salonById(owner.salonId);
  if (!salon) {
    owner = null;
    renderPanel();
    return;
  }
  const keep = captureFormValues(el);
  // Open/pause toggle hamesha salon ki asal halat dikhaye; purana tap
  // restore karne se fail hua save bhi chalu dikhta tha.
  delete keep['panel-open'];
  delete keep['panel-pause'];
  if (panelExcludeBarberCapture) {
    // Barber rows just changed count/order: restoring old row values by
    // index would resurrect a removed/renamed barber.
    Object.keys(keep).forEach((id) => {
      if (id.startsWith('barber-name-') || id === 'new-barber-name') delete keep[id];
    });
    panelExcludeBarberCapture = false;
  }
  if (!editServiceCount) editServiceCount = Math.max(1, salon.services.length);
  const editServices = [];
  for (let i = 0; i < editServiceCount; i++) {
    editServices.push(salon.services[i] || { name: '', price: '', minutes: '' });
  }
  if (String(editGallerySalonId) !== String(salon.id) || !editGallery) {
    editGallery = (salon.gallery || []).slice(0, 5);
    editGallerySalonId = salon.id;
  }

  el.innerHTML =
    '<div class="row"><span class="meta">' + t('loggedInAs') + ' <strong>' +
      esc(salon.name) + '</strong> ' + verifiedBadgeHtml(salon) + '</span>' +
      '<button id="logout" class="ghost small" type="button">' + t('logout') + '</button></div>' +
    '<nav class="owner-tabs" role="tablist" aria-label="' + t('salonPanel') + '">' +
      [['queue', 'ownerTabQueue'], ['salon', 'ownerTabSalon'],
       ['report', 'ownerTabReport'], ['settings', 'ownerTabSettings']]
        .map(([tab, key]) =>
          '<button type="button" role="tab" class="owner-tab' +
          (ownerTab === tab ? ' active' : '') + '" data-owner-tab="' + tab +
          '" aria-selected="' + (ownerTab === tab ? 'true' : 'false') + '">' +
          t(key) + '</button>').join('') +
    '</nav>' +
    '<div class="owner-pane" data-owner-pane="queue"' +
      (ownerTab === 'queue' ? '' : ' hidden') + '>' +
    '<label class="switch-label" style="margin-top:14px">' +
      '<input id="panel-open" type="checkbox"' + (manualOpen(salon) ? ' checked' : '') + '>' +
      '<span>' + (manualOpen(salon) ? t('salonIsOpen') : t('salonIsClosedToggle')) + '</span></label>' +
    '<label class="switch-label pause-toggle">' +
      '<input id="panel-pause" type="checkbox"' + (salon.queuePaused ? ' checked' : '') + '>' +
      '<span>' + (salon.queuePaused ? t('resumeQueue') : t('pauseQueue')) + '</span></label>' +
    (salon.queuePaused
      ? '<p class="geo-note">' + t('queuePausedNote') + '</p>' : '') +
    '<p id="panel-error" class="error" hidden></p>' +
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
      (salon.isOpen && !queueEmpty(salon) ? '' : ' disabled') + '>' +
      t('nextBtn') + '</button>' +
    '<p class="note">' + (!salon.isOpen
      ? t('nextHintClosed')
      : queueEmpty(salon) ? t('nextHintEmpty') : t('nextHint')) + '</p>' +

    '<div class="panel-section"><h2>' + t('walkInTitle') + '</h2>' +
      '<p class="section-sub">' + t('walkInSub') + '</p>' +
      '<div class="card form">' +
        '<div class="form-grid-2">' +
          '<label>' + t('walkInName') +
            '<input id="walkin-name" type="text" maxlength="100" placeholder="' + t('yourNamePh') +
            '"></label>' +
          '<label>' + t('walkInPhone') +
            '<input id="walkin-phone" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
            t('mobilePh') + '"></label>' +
        '</div>' +
        '<div class="form-grid-2">' +
          '<label>' + t('services') +
            '<select id="walkin-service">' +
            activeServices(salon).map((svc) =>
              '<option value="' + esc(svc.name) + '">' + esc(svc.name) +
              ' — ₹' + svc.price + '</option>').join('') +
            '</select></label>' +
          '<label>' + t('chooseBarber') +
            '<select id="walkin-barber">' +
            '<option value="any">' + t('anyBarber') + '</option>' +
            salon.barbers.map((barber) =>
              '<option value="' + esc(barber) + '">' + esc(barber) +
              '</option>').join('') +
            '</select></label>' +
        '</div>' +
        '<p id="walkin-error" class="error" hidden></p>' +
        '<p id="walkin-msg" class="success-note" role="status">' +
          esc(walkInMsg) + '</p>' +
        '<button id="walkin-btn" class="primary" type="button">' +
          t('walkInGive') + '</button>' +
      '</div></div>' +

    '<div class="panel-section"><h2>' + t('todayBookings') + '</h2>' +
      '<div id="panel-bookings">' + panelBookingsHtml(salon) + '</div>' +
      '<p class="deep-link-note" style="text-align:left">' + t('waOwnerNote') + '</p></div>' +

    '</div>' +
    '<div class="owner-pane" data-owner-pane="salon"' +
      (ownerTab === 'salon' ? '' : ' hidden') + '>' +
    '<div class="panel-section"><h2>' + t('barbersTitle') + '</h2>' +
      '<div class="card form">' +
        salon.barbers.map((barber, i) =>
          '<div class="barber-row">' +
            '<input id="barber-name-' + i + '" data-barber-input type="text" maxlength="100" value="' +
              esc(barber) + '" placeholder="' + t('barberNamePh') +
              '" aria-label="' + t('barberNamePh') + '">' +
            '<button type="button" class="ghost small" data-barber-remove="' + i +
              '">' + t('removeBarber') + '</button></div>').join('') +
        '<div class="barber-row">' +
          '<input id="new-barber-name" type="text" maxlength="100" placeholder="' +
            t('barberNamePh') + '" aria-label="' + t('barberNamePh') + '">' +
          '<button id="add-barber" type="button" class="ghost small">' +
            t('addBarber') + '</button></div>' +
        '<p id="barber-error" class="error" hidden></p>' +
        '<p id="barber-saved" class="success-note" hidden></p>' +
        '<button id="save-barbers" class="primary" type="button">' +
          t('saveBarbers') + '</button>' +
      '</div></div>' +

    '<div class="panel-section"><h2>' + t('ownerReviews') + '</h2>' +
      ((salon.reviews || []).length
        ? salon.reviews.map((review, i) =>
            '<div class="card review">' +
              '<div class="row" style="margin-top:0"><strong>' +
                esc(review.name) + '</strong>' +
                '<span class="rating"><span class="star">' +
                starsText(review.stars) + '</span></span></div>' +
              (review.barber
                ? '<p class="review-barber">' + t('reviewBarber') + ': ' +
                  esc(review.barber) +
                  (review.barberStars
                    ? ' <span class="star">' + starsText(review.barberStars) +
                      '</span>' : '') + '</p>' : '') +
              '<p>' + esc(review.text) + '</p>' +
              (review.ownerReply
                ? '<div class="owner-reply"><strong>' + t('ownerReply') +
                  '</strong><p>' + esc(review.ownerReply) + '</p></div>' : '') +
              '<div class="reply-row">' +
                '<textarea id="reply-text-' + i + '" rows="2" placeholder="' +
                  t('reviewReplyPh') + '"></textarea>' +
                '<button type="button" class="ghost small" data-reply="' + i +
                  '">' + t('replyBtn') + '</button></div>' +
              '<p id="reply-msg-' + i + '" class="success-note" hidden></p>' +
            '</div>').join('')
        : '<p class="empty-sub">' + t('noReviews') + '</p>') +
      '</div>' +

    '<div class="panel-section"><h2>' + t('editSalon') + '</h2>' +
      '<p class="section-sub">' + t('editSalonSub') + '</p>' +
      '<div class="card form">' +
        '<div class="form-grid-2">' +
          '<label>' + t('regCity') +
            '<input id="edit-city" type="text" value="' + esc(salon.city || '') +
            '" placeholder="' + t('regCityPh') + '"></label>' +
          '<label>' + t('regArea') +
            '<input id="edit-area" type="text" value="' + esc(salon.area || '') +
            '" placeholder="' + t('regAreaPh') + '"></label>' +
        '</div>' +
        '<div class="form-grid-2">' +
          '<label>' + t('openingTime') +
            '<input id="edit-open" type="time" value="' + esc(salon.openTime) + '"></label>' +
          '<label>' + t('closingTime') +
            '<input id="edit-close" type="time" value="' + esc(salon.closeTime) + '"></label>' +
        '</div>' +
        '<label class="switch-label"><input id="edit-is-open" type="checkbox"' +
          (manualOpen(salon) ? ' checked' : '') + '><span>' +
          (manualOpen(salon) ? t('salonIsOpen') : t('salonIsClosedToggle')) + '</span></label>' +
        '<label>' + t('upiId') +
          '<input id="edit-upi" type="text" value="' + esc(salon.upiId) +
          '" placeholder="' + t('upiIdPh') + '"></label>' +
        '<label>' + t('whatsappLabel') +
          '<input id="edit-whatsapp" type="tel" inputmode="numeric" maxlength="13" value="' +
          esc(salon.whatsapp || '') + '" placeholder="' + t('whatsappPh') +
          '"></label>' +
        '<p class="geo-note">' + t('whatsappNote') + '</p>' +
        '<div class="photo-edit">' +
          '<label>' + t('salonPhoto') +
            '<input id="edit-photo-url" type="url" value="' +
            esc(editPhotoValue != null && !editPhotoValue.startsWith('data:')
              ? editPhotoValue
              : (salon.photoUrl && !salon.photoUrl.startsWith('data:')
                  ? salon.photoUrl : '')) +
            '" placeholder="' + t('photoUrlPh') + '"></label>' +
          '<label class="photo-file-label">' + t('choosePhoto') +
            '<input id="edit-photo-file" type="file" accept="image/*"></label>' +
          '<img id="edit-photo-preview" class="photo-preview" alt="' +
            esc(salon.name) + '"' +
            ((editPhotoValue || salon.photoUrl)
              ? ' src="' + esc(editPhotoValue || salon.photoUrl) + '"'
              : ' hidden') + ' onerror="this.hidden=true">' +
          '<p class="geo-note">' + t('photoNote') + '</p>' +
          '<p id="edit-photo-status" class="geo-status" role="status">' +
            esc(editPhotoStatus) + '</p>' +
        '</div>' +
        '<div class="geo-capture">' +
          '<button id="edit-geo" class="geo-btn" type="button">' + t('useMyLocation') + '</button>' +
          '<p class="geo-note">' + t('locationPublicNote') + '</p>' +
          '<p id="edit-geo-status" class="geo-status" role="status">' +
            (editLocation
              ? t('locationCaptured', {
                  lat: editLocation.lat.toFixed(5), lng: editLocation.lng.toFixed(5) })
              : salonCoords(salon)
                ? t('locationSavedAlready', {
                    lat: salon.lat.toFixed(5), lng: salon.lng.toFixed(5) })
                : '') + '</p>' +
        '</div>' +
        '<label>' + t('services') + '</label>' +
        '<div class="form" id="edit-services">' +
          serviceRowsHtml(editServices, 'edit-svc') + '</div>' +
        '<button id="edit-add-service" class="ghost" type="button" style="margin-top:0">' +
          t('addServiceRow') + '</button>' +
        '<label>' + t('amenitiesEdit') +
          '<input id="edit-amenities" type="text" value="' +
            esc((salon.amenities || []).join(', ')) + '" placeholder="' +
            t('amenitiesPh') + '"></label>' +
        '<label>' + t('languagesEdit') +
          '<input id="edit-languages" type="text" value="' +
            esc((salon.languages || []).join(', ')) + '" placeholder="' +
            t('languagesPh') + '"></label>' +
        '<label>' + t('offerTitle') + '</label>' +
        '<p class="geo-note">' + t('offerNote') + '</p>' +
        '<div class="form-grid-2">' +
          '<label>' + t('offerName') +
            '<input id="edit-offer-title" type="text" value="' +
              esc(salon.offer ? salon.offer.title : '') + '" placeholder="' +
              t('offerNamePh') + '"></label>' +
          '<label>' + t('offerPercent') +
            '<input id="edit-offer-percent" type="number" min="0" max="90" inputmode="numeric" value="' +
              (salon.offer ? salon.offer.percent : '') + '" placeholder="20"></label>' +
        '</div>' +
        '<button id="edit-offer-remove" class="ghost small" type="button">' +
          t('offerRemove') + '</button>' +
        weeklyEditHtml(salon) +
        '<label>' + t('holidaysEdit') +
          '<input id="edit-holidays" type="text" value="' +
            esc((salon.holidays || []).join(', ')) + '" placeholder="' +
            t('holidaysPh') + '"></label>' +
        galleryEditHtml(salon) +
        '<p id="edit-error" class="error" hidden></p>' +
        '<p id="edit-saved" class="success-note" hidden></p>' +
        '<button id="edit-save" class="primary" type="button">' + t('saveChanges') + '</button>' +
      '</div></div>' +

    '</div>' +
    '<div class="owner-pane" data-owner-pane="report"' +
      (ownerTab === 'report' ? '' : ' hidden') + '>' +
    '<div class="panel-section"><h2>' + t('report') + '</h2>' +
      '<p class="section-sub">' + t('reportSub') +
        (liveBackend() ? '' : ' ' + t('reportDemoNote')) + '</p>' +
      reportHtml(salon) + '</div>' +

    '</div>' +
    '<div class="owner-pane" data-owner-pane="settings"' +
      (ownerTab === 'settings' ? '' : ' hidden') + '>' +
    '<div class="panel-section"><h2>' + t('accountTitle') + '</h2>' +
      '<div class="card form">' +
        '<h3>' + t('changePassword') + '</h3>' +
        '<label>' + t('currentPassword') +
          '<input id="change-pass-current" type="password" autocomplete="current-password"></label>' +
        '<label>' + t('newPassword') +
          '<input id="change-pass-new" type="password" autocomplete="new-password"></label>' +
        '<button id="change-pass-btn" class="ghost" type="button">' +
          t('changePassword') + '</button>' +
        '<h3>' + t('recoveryTitle') + '</h3>' +
        '<p class="geo-note">' + t('recoverySub') + '</p>' +
        (recoveryCodeShown
          ? '<div class="recovery-box"><div class="proof-code">' +
            esc(recoveryCodeShown) + '</div>' +
            '<p class="error">' + t('recoveryOnce') + '</p>' +
            '<button id="recovery-copy" class="ghost small" type="button">' +
              t('copyCode') + '</button>' +
            '<p id="recovery-copy-msg" class="success-note" hidden></p></div>'
          : '') +
        '<button id="recovery-make" class="ghost" type="button">' +
          t('recoveryMake') + '</button>' +
        '<p id="account-error" class="error" hidden></p>' +
        '<p id="account-msg" class="success-note" hidden></p>' +
      '</div></div>' +
    '</div>';

  restoreFormValues(keep);
  restoreStickyNotes();

  countUpAll(el);
  el.querySelectorAll('[data-owner-tab]').forEach((btn) => {
    btn.addEventListener('click', () => {
      ownerTab = btn.dataset.ownerTab;
      el.querySelectorAll('[data-owner-tab]').forEach((b) => {
        const active = b.dataset.ownerTab === ownerTab;
        b.classList.toggle('active', active);
        b.setAttribute('aria-selected', active ? 'true' : 'false');
      });
      el.querySelectorAll('[data-owner-pane]').forEach((pane) => {
        pane.hidden = pane.dataset.ownerPane !== ownerTab;
      });
      const tabs = el.querySelector('.owner-tabs');
      if (tabs) {
        const y = tabs.getBoundingClientRect().top + window.scrollY - 76;
        if (window.scrollY > y) {
          window.scrollTo({ top: y, behavior: reducedMotion() ? 'auto' : 'smooth' });
        }
      }
    });
  });
  $('logout').addEventListener('click', () => {
    ownerTab = 'queue';
    owner = null;
    editLocation = null;
    editPhotoValue = null;
    editPhotoStatus = '';
    panelBookings = [];
    ownerReport = null;
    editServiceCount = 0;
    editGallery = null;
    editGallerySalonId = null;
    recoveryCodeShown = '';
    walkInMsg = '';
    renderPanel();
  });
  $('panel-open').addEventListener('change', (event) => {
    setSalonOpen(salon, event.target.checked);
  });
  $('panel-pause').addEventListener('change', (event) => {
    toggleQueuePause(salon, event.target.checked);
  });
  const nextBtn = $('next');
  if (nextBtn) nextBtn.addEventListener('click', () => ownerNext(salon));
  document.querySelectorAll('[data-skip]').forEach((btn) => {
    btn.addEventListener('click', () => ownerSkip(salon, btn.dataset.skip));
  });
  document.querySelectorAll('[data-noshow]').forEach((btn) => {
    btn.addEventListener('click', () => ownerNoShow(salon, btn.dataset.noshow));
  });
  $('walkin-btn').addEventListener('click', () => submitWalkIn(salon));
  $('save-barbers').addEventListener('click', () => {
    ownerBarberAction(salon, readBarberInputs());
  });
  $('add-barber').addEventListener('click', () => {
    const name = $('new-barber-name').value.trim();
    if (!name) { showError('barber-error', 'errBarberName'); return; }
    ownerBarberAction(salon, [...readBarberInputs(), name]);
  });
  document.querySelectorAll('[data-barber-remove]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const names = readBarberInputs();
      names.splice(Number(btn.dataset.barberRemove), 1);
      ownerBarberAction(salon, names);
    });
  });
  document.querySelectorAll('[data-reply]').forEach((btn) => {
    btn.addEventListener('click', () => {
      submitOwnerReply(salon, Number(btn.dataset.reply));
    });
  });
  $('edit-geo').addEventListener('click', () => {
    captureSalonLocation((coords) => {
      editLocation = coords;
      const status = $('edit-geo-status');
      if (status) {
        status.textContent = t('locationCaptured', {
          lat: coords.lat.toFixed(5), lng: coords.lng.toFixed(5) });
      }
    }, () => {
      const status = $('edit-geo-status');
      if (status) status.textContent = t('locationCaptureFailed');
    });
  });
  const photoUrlInput = $('edit-photo-url');
  if (photoUrlInput) {
    photoUrlInput.addEventListener('input', () => {
      editPhotoValue = photoUrlInput.value.trim();
      editPhotoStatus = '';
      const preview = $('edit-photo-preview');
      if (preview) {
        if (editPhotoValue) { preview.src = editPhotoValue; preview.hidden = false; }
        else preview.hidden = true;
      }
      const status = $('edit-photo-status');
      if (status) status.textContent = '';
    });
  }
  const photoFileInput = $('edit-photo-file');
  if (photoFileInput) {
    photoFileInput.addEventListener('change', () => {
      const file = photoFileInput.files && photoFileInput.files[0];
      if (file) handlePhotoFile(file);
    });
  }
  $('edit-add-service').addEventListener('click', () => {
    editServiceCount += 1;
    renderPanel();
  });
  $('edit-offer-remove').addEventListener('click', () => {
    $('edit-offer-title').value = '';
    $('edit-offer-percent').value = '';
  });
  document.querySelectorAll('[data-gallery-remove]').forEach((btn) => {
    btn.addEventListener('click', () => {
      editGallery.splice(Number(btn.dataset.galleryRemove), 1);
      galleryMsg = '';
      renderPanel();
    });
  });
  const galleryFile = $('gallery-file');
  if (galleryFile) {
    galleryFile.addEventListener('change', async () => {
      const file = galleryFile.files && galleryFile.files[0];
      if (!file) return;
      if ((editGallery || []).length >= 5) {
        galleryMsg = t('galleryFull');
        renderPanel();
        return;
      }
      try {
        const dataUri = await shrinkPhoto(file);
        if (!dataUri) throw new Error('too big');
        editGallery.push(dataUri);
        galleryMsg = t('photoReady',
          { kb: Math.round(dataUriBytes(dataUri) / 1024) });
      } catch (err) {
        galleryMsg = t('errPhoto');
      }
      renderPanel();
    });
  }
  $('edit-save').addEventListener('click', () => saveSalonEdit(salon));
  $('change-pass-btn').addEventListener('click', () => changeOwnerPassword(salon));
  $('recovery-make').addEventListener('click', () => makeOwnerRecoveryCode(salon));
  const recoveryCopy = $('recovery-copy');
  if (recoveryCopy) {
    recoveryCopy.addEventListener('click',
      () => copyText(recoveryCodeShown, 'recovery-copy-msg'));
  }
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
  const today = new Date().toDateString();
  const list = panelBookings.filter((b) =>
    String(b.salonId) === String(salon.id) &&
    (!b.createdAt || new Date(b.createdAt).toDateString() === today));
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
      '<div class="row"><span class="meta">' +
        (b.source === 'walk_in' ? t('sourceWalkIn') : t('sourceOnline')) +
        (b.totalPrice != null ? ' · ₹' + b.totalPrice : '') +
        (b.estMinutes ? ' · ' + t('aboutMinutes', { n: b.estMinutes }) : '') +
        (b.proofCode ? ' · ' + t('yourProof') + ': ' + esc(b.proofCode) : '') +
        '</span></div>' +
      (b.note ? '<p class="meta">' + t('bookingNote') + ': ' + esc(b.note) + '</p>' : '') +
      (b.styleLink
        ? '<p class="meta">' + t('styleLink') + ': <a href="' + esc(b.styleLink) +
          '" target="_blank" rel="noopener">' + esc(b.styleLink) + '</a></p>' : '') +
      (b.cancelReason
        ? '<p class="meta">' + t('cancelledBecause') + ': ' +
          esc(b.cancelReason) + '</p>' : '') +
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
    if (b.totalPrice != null) return b.totalPrice;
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
  const reportShare = '<div class="report-share">' +
    '<a id="share-report" class="wa-btn share-btn" href="' +
    waShareLink(t('reportMsg', {
      salon: salon.name, total: r.total, done: r.done, earnings: r.earnings,
    })) + '" target="_blank" rel="noopener">' + t('shareReport') + '</a></div>';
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
  return cards + reportShare + reminders;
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

// Shrink a picked photo on-device: max ~800px wide, JPEG quality stepped
// down (then width stepped down) until the decoded size is ~200KB or less,
// matching the backend limit for photo_url data URIs.
function dataUriBytes(dataUri) {
  const comma = dataUri.indexOf(',');
  return Math.floor((dataUri.length - comma - 1) * 3 / 4);
}
async function shrinkPhoto(file) {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise((resolve, reject) => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = reject;
      image.src = url;
    });
    let width = Math.min(800, img.naturalWidth || 800);
    for (let attempt = 0; attempt < 6; attempt++) {
      const scale = width / (img.naturalWidth || width);
      const canvas = document.createElement('canvas');
      canvas.width = Math.max(1, Math.round(width));
      canvas.height = Math.max(1, Math.round((img.naturalHeight || width) * scale));
      canvas.getContext('2d').drawImage(img, 0, 0, canvas.width, canvas.height);
      for (const quality of [0.85, 0.72, 0.6, 0.48, 0.36]) {
        const dataUri = canvas.toDataURL('image/jpeg', quality);
        if (dataUriBytes(dataUri) <= 190 * 1024) return dataUri;
      }
      width = Math.round(width * 0.75);
    }
    return null;
  } finally {
    URL.revokeObjectURL(url);
  }
}
async function handlePhotoFile(file) {
  const status = $('edit-photo-status');
  try {
    const dataUri = await shrinkPhoto(file);
    if (!dataUri) throw new Error('too big');
    editPhotoValue = dataUri;
    editPhotoStatus = t('photoReady', { kb: Math.round(dataUriBytes(dataUri) / 1024) });
    const urlInput = $('edit-photo-url');
    if (urlInput) urlInput.value = '';
    const preview = $('edit-photo-preview');
    if (preview) { preview.src = dataUri; preview.hidden = false; }
    if (status) status.textContent = editPhotoStatus;
  } catch (err) {
    editPhotoStatus = t('errPhoto');
    if (status) status.textContent = editPhotoStatus;
  }
}

function parseCommaList(value) {
  return String(value || '').split(',').map((item) => item.trim())
    .filter(Boolean);
}
async function saveSalonEdit(salon) {
  if (serviceRowsInvalid('edit-svc', editServiceCount)) {
    showError('edit-error', 'errServicePrice');
    return;
  }
  const services = readServiceRows('edit-svc', editServiceCount);
  if (!services.length) { showError('edit-error', 'errRegService'); return; }
  const city = $('edit-city').value.trim();
  const area = $('edit-area').value.trim();
  if (!city || !area) { showError('edit-error', 'errCityArea'); return; }
  const whatsappRaw = $('edit-whatsapp') ? $('edit-whatsapp').value.trim() : '';
  const whatsapp = whatsappRaw ? cleanPhone(whatsappRaw) : '';
  if (whatsappRaw && !validPhone(whatsapp)) {
    showError('edit-error', 'errWhatsapp');
    return;
  }
  const amenities = parseCommaList($('edit-amenities').value);
  const languages = parseCommaList($('edit-languages').value);
  const offerRaw = $('edit-offer-percent').value.trim();
  const offerPercent = offerRaw === '' ? 0 : Number(offerRaw);
  if (!Number.isFinite(offerPercent) || offerPercent < 0 || offerPercent > 90) {
    showError('edit-error', 'errOfferPercent');
    return;
  }
  const offer = offerPercent > 0
    ? { title: $('edit-offer-title').value.trim(), percent: offerPercent }
    : null;
  const weeklyHours = {};
  let weeklyBad = false;
  DAY_KEYS.forEach((day) => {
    weeklyHours[day] = {
      open: $('wh-' + day + '-open').value || salon.openTime,
      close: $('wh-' + day + '-close').value || salon.closeTime,
      closed: $('wh-' + day + '-closed').checked,
    };
    if (!weeklyHours[day].closed &&
        weeklyHours[day].close <= weeklyHours[day].open) weeklyBad = true;
  });
  if (weeklyBad) { showError('edit-error', 'errWeeklyHours'); return; }
  const holidayList = parseCommaList($('edit-holidays').value);
  const holidays = holidayList.filter((date) => {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return false;
    const [y, m, d] = date.split('-').map(Number);
    const parsed = new Date(y, m - 1, d);
    return parsed.getFullYear() === y && parsed.getMonth() === m - 1 &&
      parsed.getDate() === d;
  });
  if (holidays.length !== holidayList.length) {
    showError('edit-error', 'errHolidayDate');
    return;
  }
  const gallery = (editGallery || salon.gallery || []).slice(0, 5);
  const payload = {
    city,
    area,
    opening_time: $('edit-open').value || salon.openTime,
    closing_time: $('edit-close').value || salon.closeTime,
    is_open: $('edit-is-open').checked,
    upi_id: $('edit-upi').value.trim(),
    whatsapp,
    whatsapp_number: whatsapp,
    // Only sent when the owner changed the photo (file pick or URL edit).
    ...(editPhotoValue != null ? { photo_url: editPhotoValue } : {}),
    services,
    amenities,
    languages,
    offer,
    weekly_hours: weeklyHours,
    holidays,
    gallery,
    // Only sent when the owner pressed "use my current location".
    ...(editLocation
      ? { latitude: editLocation.lat, longitude: editLocation.lng } : {}),
  };
  if (editPhotoValue != null && editPhotoValue.startsWith('data:') &&
      (!/^data:image\/(jpeg|png|webp);base64,/.test(editPhotoValue) ||
        dataUriBytes(editPhotoValue) > 200 * 1024)) {
    showError('edit-error', 'errPhotoSave');
    return;
  }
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
      // Backend rejects a bad/oversize photo_url with 400.
      showError('edit-error',
        editPhotoValue != null && /400/.test(err.message) ? 'errPhotoSave' : 'errSave');
      return;
    }
  }
  if (!savedOnServer) {
    salon.city = payload.city;
    salon.area = payload.area;
    salon.openTime = payload.opening_time;
    salon.closeTime = payload.closing_time;
    salon.isOpen = payload.is_open;
    salon.manualIsOpen = payload.is_open;
    salon.upiId = payload.upi_id;
    salon.whatsapp = payload.whatsapp;
    salon.services = services.map((svc) => ({
      name: svc.name, price: svc.price, minutes: svc.minutes,
      active: svc.active !== false,
    }));
    salon.amenities = amenities;
    salon.languages = languages;
    salon.offer = offer;
    salon.weeklyHours = weeklyHours;
    salon.holidays = holidays;
    salon.gallery = gallery;
    if (payload.photo_url != null) {
      salon.photoUrl = payload.photo_url;
      try {
        if (payload.photo_url) {
          localStorage.setItem('hc-demo-photo-' + salon.id, payload.photo_url);
        } else {
          localStorage.removeItem('hc-demo-photo-' + salon.id);
        }
      } catch (err) { /* quota: photo still shows this session */ }
    }
    if (editLocation) { salon.lat = editLocation.lat; salon.lng = editLocation.lng; }
    persistDemoSalon(salon);
  }
  editLocation = null;
  editPhotoValue = null;
  editPhotoStatus = '';
  editServiceCount = 0;
  editGallery = null;
  editGallerySalonId = null;
  galleryMsg = '';
  detailSignature = '';
  listSignature = '';
  clearNote('edit-error');
  stickyNotes['edit-saved'] = savedOnServer ? 'savedOk' : 'savedDemo';
  renderAll();
}

async function setSalonOpen(salon, open) {
  if (liveBackend()) {
    try {
      await apiPut('/api/salons/' + salon.id, { is_open: open }, owner.token);
      await loadSalons();
      renderAll();
      return;
    } catch (err) {
      showError('panel-error', 'errSave');
      renderAll();
      return;
    }
  }
  salon.isOpen = open;
  salon.manualIsOpen = open;
  if (!salon.isOpen) {
    salon.currentNumber = 0;
    salon.lastToken = 0;
  }
  persistDemoSalon(salon);
  detailSignature = '';
  listSignature = '';
  renderAll();
}

async function ownerLogin() {
  const username = $('owner-user').value.trim();
  const password = $('owner-pass').value;
  if (!username || !password) {
    showError('login-error', 'errLoginFields');
    return;
  }
  if (liveBackend()) {
    try {
      const data = await apiPost('/api/auth/login', { username, password });
      clearNote('login-error');
    owner = { salonId: data.salon_id || data.salonId, token: data.token };
      ownerTab = 'queue';
      editServiceCount = 0;
      recoveryCodeShown = '';
      editGallery = null;
      editGallerySalonId = null;
      await refreshPanelBookings();
      await refreshReport();
      renderPanel();
      return;
    } catch (err) {
      showError('login-error', 'errLoginWrong');
      return;
    }
  }
  // Demo mode login (sample salons only; a password changed on this
  // device replaces the sample password).
  const salon = salonById(username);
  if (salon && demoPasswordOk(salon.id, password)) {
    clearNote('login-error');
    owner = { salonId: salon.id, token: 'demo' };
    ownerTab = 'queue';
    editServiceCount = 0;
    recoveryCodeShown = '';
    editGallery = null;
    editGallerySalonId = null;
    await refreshPanelBookings();
    renderPanel();
  } else {
    showError('login-error', 'errLoginWrong');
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
  for (const list of [panelBookings, localBookings, historyBookings]) {
    const found = list.find((b) => String(b.id) === String(bookingId));
    if (found) found.status = status;
  }
  if (booking && String(booking.id) === String(bookingId)) {
    booking.status = status;
  }
  saveHistory();
}

let nextInProgress = false;
async function ownerNext(salon) {
  if (!salon.isOpen || queueEmpty(salon) || nextInProgress) return;
  nextInProgress = true;
  try { await ownerNextInner(salon); } finally { nextInProgress = false; }
}
async function ownerNextInner(salon) {
  if (liveBackend()) {
    try {
      await apiPost('/api/salons/' + salon.id + '/next', {}, owner.token);
      await loadSalons();
      await refreshPanelBookings();
      await refreshReport();
      renderAll();
      return;
    } catch (err) {
      // Live next fail: number aage mat badhao, grahakon ko galat
      // number dikhega aur poll par wapas bhi aayega.
      showError('panel-error', 'errSave');
      renderAll();
      return;
    }
  }
  const finishedToken = salon.currentNumber;
  salon.currentNumber += 1;
  const finished = panelBookings.find(
    (b) => b.token === finishedToken && (!b.status || b.status === 'waiting'));
  if (finished) markLocalStatus(finished.id, 'done');
  if (salon.barberQueues) {
    salon.barberQueues.forEach((q) => {
      // nowServing may reach nextToken: every issued token is done.
      // Capping at nextToken - 1 left the last customer stuck on
      // "your turn" forever, so the rating step never appeared.
      if (q.nowServing < q.nextToken) {
        q.nowServing += 1;
        if (q.waiting > 0) q.waiting -= 1;
      }
    });
    // Barber-queue tokens live in their own number space, so the
    // salon-level finishedToken match above never marks them done;
    // do it from the barber queue so panel/report agree with the
    // customer's booking screen.
    localBookings
      .filter((b) => String(b.salonId) === String(salon.id) &&
        (!b.status || b.status === 'waiting'))
      .forEach((b) => {
        const bq = barberQueue(salon, b.barber);
        if (bq && bq.nowServing > b.token) markLocalStatus(b.id, 'done');
      });
  }
  persistDemoSalon(salon);
  detailSignature = '';
  listSignature = '';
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
    } catch (err) {
      showError('panel-error', 'errSave');
      renderAll();
      return;
    }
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
    } catch (err) {
      showError('panel-error', 'errSave');
      renderAll();
      return;
    }
  }
  markLocalStatus(bookingId, 'no_show');
  renderAll();
}

// ---------------------------------------------------------------------------
// Salon onboarding (register) — real submit only with a live backend.
// ---------------------------------------------------------------------------

// Demo mode me account ka salon device par live rehta hai (saaf demo note
// UI me hai); backend judte hi wahi form asli backend par jata hai.
function demoAccountSalons() {
  try { return JSON.parse(localStorage.getItem('hc-demo-account-salons') || '[]'); }
  catch (err) { return []; }
}
function applyDemoAccountSalons() {
  if (!isDemoAccountMode()) return;
  demoAccountSalons().forEach((saved) => {
    if (!salonById(saved.id)) salons = [...salons, saved];
  });
}
function persistDemoAccountSalon(salon) {
  const all = demoAccountSalons().filter((x) => String(x.id) !== String(salon.id));
  all.push(salon);
  try { localStorage.setItem('hc-demo-account-salons', JSON.stringify(all)); }
  catch (err) { /* photo badi ho toh bhi salon is session me live hai */ }
}
function mySalon() {
  return mySalonId ? salonById(mySalonId) : null;
}

function renderRegister() {
  const el = $('register');
  if (registerRecoveryCode) {
    el.innerHTML =
      '<div class="card form" style="max-width:680px">' +
        '<h2>' + t('registerRecoveryTitle') + '</h2>' +
        '<div class="recovery-box"><div class="proof-code">' +
          esc(registerRecoveryCode) + '</div>' +
          '<p class="error">' + t('registerRecoveryNote') + '</p>' +
          '<button id="reg-recovery-copy" class="ghost small" type="button">' +
            t('copyCode') + '</button>' +
          '<p id="reg-recovery-msg" class="success-note" hidden></p></div>' +
        '<button id="reg-go-panel" class="primary" type="button">' +
          t('goToPanel') + '</button>' +
      '</div>';
    $('reg-recovery-copy').addEventListener('click',
      () => copyText(registerRecoveryCode, 'reg-recovery-msg'));
    $('reg-go-panel').addEventListener('click', () => {
      registerRecoveryCode = '';
      renderAll();
      showView('panel');
    });
    return;
  }
  const mine = account ? mySalon() : null;
  if (mine) {
    el.innerHTML =
      '<div class="reg-form">' +
      '<section class="card reg-section my-salon-card">' +
        '<h2>' + esc(mine.name) + '</h2>' +
        '<p class="geo-note">' + esc(salonPlaceText(mine)) + ' · ' +
          t('salonLiveNote') + '</p>' +
        (isDemoAccountMode()
          ? '<p class="auth-demo-note">' + t('authDemoNote') + '</p>' : '') +
        '<label class="switch-label">' +
          '<input id="my-salon-open" type="checkbox"' +
            (manualOpen(mine) ? ' checked' : '') + '>' +
          '<span>' + t('openCloseSalon') + ' — ' +
            (manualOpen(mine) ? t('open') : t('closed')) + '</span></label>' +
        '<div class="action-row">' +
          '<button id="my-salon-edit" class="primary" type="button">' +
            t('editMySalon') + '</button>' +
          '<button id="my-salon-queue" class="ghost" type="button">' +
            t('ownerQueue') + '</button>' +
        '</div>' +
        '<button id="my-salon-report" class="ghost" type="button">' +
          t('ownerReport') + '</button>' +
      '</section></div>';
    const openToggle = $('my-salon-open');
    if (openToggle) {
      openToggle.addEventListener('change', async () => {
        owner = { salonId: mine.id, token: accountToken };
        await setSalonOpen(mine, openToggle.checked);
        if (isDemoAccountMode()) persistDemoAccountSalon(mine);
        listSignature = '';
        renderAll();
      });
    }
    const goPanel = (tab) => {
      owner = { salonId: mine.id, token: accountToken };
      ownerTab = tab;
      editServiceCount = 0;
      renderPanel();
      showView('panel');
      if (liveBackend()) refreshPanelBookings().then(refreshReport).then(renderPanel);
    };
    $('my-salon-edit').addEventListener('click', () => goPanel('salon'));
    $('my-salon-queue').addEventListener('click', () => goPanel('queue'));
    $('my-salon-report').addEventListener('click', () => goPanel('report'));
    return;
  }
  const keep = captureFormValues(el);
  const rows = [];
  for (let i = 0; i < regServiceCount; i++) {
    rows.push({ name: '', price: '', minutes: '' });
  }
  el.innerHTML =
    '<div class="reg-form">' +
    '<section class="card form reg-section"><h2>' + t('secSalonDetails') + '</h2>' +
      '<div class="form-grid-2">' +
        '<label>' + t('regSalonName') +
          '<input id="reg-name" type="text" maxlength="100" placeholder="' + t('regSalonNamePh') + '"></label>' +
        '<label>' + t('regArea') +
          '<input id="reg-area" type="text" placeholder="' + t('regAreaPh') + '"></label>' +
      '</div>' +
      '<div class="form-grid-2">' +
        '<label>' + t('regCity') +
          '<input id="reg-city" type="text" placeholder="' + t('regCityPh') + '"></label>' +
        '<label>' + t('regPhone') +
          '<input id="reg-phone" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
          t('mobilePh') + '"></label>' +
      '</div>' +
      '<label>' + t('whatsappLabel') +
        '<input id="reg-whatsapp" type="tel" inputmode="numeric" maxlength="13" placeholder="' +
        t('whatsappPh') + '"></label>' +
      '<p class="geo-note">' + t('whatsappNote') + '</p>' +
    '</section>' +
    '<section class="card form reg-section"><h2>' + t('secLocation') + '</h2>' +
      '<div class="geo-capture">' +
        '<button id="reg-geo" class="geo-btn" type="button">' + t('useMyLocation') + '</button>' +
        '<p class="geo-note">' + t('locationPublicNote') + '</p>' +
        '<p id="reg-geo-status" class="geo-status" role="status">' +
          (regLocation
            ? t('locationCaptured', {
                lat: regLocation.lat.toFixed(5), lng: regLocation.lng.toFixed(5) })
            : '') + '</p>' +
      '</div>' +
    '</section>' +
    '<section class="card form reg-section"><h2>' + t('secServices') + '</h2>' +
      '<div class="form" id="reg-services">' + serviceRowsHtml(rows, 'reg-svc') + '</div>' +
      '<button id="reg-add-service" class="ghost" type="button">' +
        t('addServiceRow') + '</button>' +
    '</section>' +
    '<section class="card form reg-section"><h2>' + t('secBarberTiming') + '</h2>' +
      '<label>' + t('regBarbers') +
        '<input id="reg-barbers" type="text" placeholder="' + t('regBarbersPh') + '"></label>' +
      '<div class="form-grid-2">' +
        '<label>' + t('openingTime') +
          '<input id="reg-open" type="time" value="10:00"></label>' +
        '<label>' + t('closingTime') +
          '<input id="reg-close" type="time" value="21:00"></label>' +
      '</div>' +
    '</section>' +
    '<section class="card form reg-section"><h2>' + t('secPhoto') + '</h2>' +
      '<p class="geo-note">' + t('regPhotoNote') + '</p>' +
      '<label class="photo-file-label">' + t('choosePhoto') +
        '<input id="reg-photo" type="file" accept="image/*"></label>' +
      '<p id="reg-photo-status" class="geo-status" role="status">' +
        esc(regPhotoStatus) + '</p>' +
    '</section>' +
    '<section class="card form reg-section"><h2>' + t('secOwner') + '</h2>' +
      '<label>' + t('regPassword') +
        '<input id="reg-pass" type="password" placeholder="' + t('regPasswordPh') +
        '" autocomplete="new-password"></label>' +
      '<label>' + t('upiId') +
        '<input id="reg-upi" type="text" placeholder="' + t('upiIdPh') + '"></label>' +
      '<p id="reg-error" class="error" hidden></p>' +
      '<p id="reg-info" class="info-note" hidden></p>' +
    '</section>' +
    '<div class="reg-save-bar">' +
      '<button id="reg-submit" class="primary" type="button">' + t('regSubmit') + '</button>' +
    '</div>' +
    '</div>';
  restoreFormValues(keep);
  $('reg-geo').addEventListener('click', () => {
    captureSalonLocation((coords) => {
      regLocation = coords;
      const status = $('reg-geo-status');
      if (status) {
        status.textContent = t('locationCaptured', {
          lat: coords.lat.toFixed(5), lng: coords.lng.toFixed(5) });
      }
    }, () => {
      const status = $('reg-geo-status');
      if (status) status.textContent = t('locationCaptureFailed');
    });
  });
  $('reg-add-service').addEventListener('click', () => {
    regServiceCount += 1;
    renderRegister();
  });
  const regPhotoInput = $('reg-photo');
  if (regPhotoInput) {
    regPhotoInput.addEventListener('change', async () => {
      const file = regPhotoInput.files && regPhotoInput.files[0];
      if (!file) return;
      try {
        const dataUri = await shrinkPhoto(file);
        if (!dataUri) throw new Error('too big');
        regPhoto = dataUri;
        regPhotoStatus = t('photoReady',
          { kb: Math.round(dataUriBytes(dataUri) / 1024) });
      } catch (err) {
        regPhoto = '';
        regPhotoStatus = t('errPhoto');
      }
      const status = $('reg-photo-status');
      if (status) status.textContent = regPhotoStatus;
    });
  }
  $('reg-submit').addEventListener('click', submitRegister);
}

let regBusy = false;
async function submitRegister() {
  if (regBusy) return;
  const name = $('reg-name').value.trim();
  const area = $('reg-area').value.trim();
  const city = $('reg-city').value.trim();
  const phone = cleanPhone($('reg-phone').value);
  const password = $('reg-pass').value;
  const services = readServiceRows('reg-svc', regServiceCount);
  const barbers = $('reg-barbers').value.split(',')
    .map((b) => b.trim()).filter(Boolean);

  const whatsappRaw = $('reg-whatsapp') ? $('reg-whatsapp').value.trim() : '';
  const whatsapp = whatsappRaw ? cleanPhone(whatsappRaw) : '';
  if (whatsappRaw && !validPhone(whatsapp)) {
    showError('reg-error', 'errWhatsapp');
    return;
  }
  if (!name || !city || !area || !validPhone(phone) || !password) {
    showError('reg-error', 'errRegFields');
    return;
  }
  if (serviceRowsInvalid('reg-svc', regServiceCount)) {
    showError('reg-error', 'errServicePrice');
    return;
  }
  if (!services.length) {
    showError('reg-error', 'errRegService');
    return;
  }
  if (!account) {
    // Save gate: account nahi toh salon save NAHI hoga; form data DOM me
    // bacha rahega, login ke baad wahi save apne aap poora hoga.
    requireAccount(() => { showView('register'); submitRegister(); },
      'authReasonSave');
    return;
  }
  if (isDemoAccountMode()) {
    // Demo account salon: device par live (UI me demo note saaf hai).
    regBusy = true;
    const slug = name.toLowerCase().replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '') || 'salon';
    const salon = normaliseSalon({
      id: slug + '-' + phone.slice(-4),
      name, area, city, phone,
      whatsapp_number: whatsapp,
      opening_time: $('reg-open').value || '10:00',
      closing_time: $('reg-close').value || '21:00',
      services, barbers,
      upi_id: $('reg-upi').value.trim(),
      photo_url: regPhoto || '',
      latitude: regLocation ? regLocation.lat : null,
      longitude: regLocation ? regLocation.lng : null,
      is_open: true, current_number: 0, last_token: 0,
      rating: 0, review_count: 0,
    });
    salon.distanceKm = 0.5;
    salons = [...salons.filter((x) => String(x.id) !== String(salon.id)), salon];
    persistDemoAccountSalon(salon);
    mySalonId = salon.id;
    try {
      localStorage.setItem('hc-demo-my-salon-' + account.phone, salon.id);
      localStorage.setItem('hc-demo-auth-' + salon.id, JSON.stringify(
        { pass: demoHash(password) }));
    } catch (err) { /* ignore */ }
    owner = { salonId: salon.id, token: accountToken };
    regBusy = false;
    listSignature = '';
    renderAll();
    showView('register');
    return;
  }
  if (!liveBackend()) {
    showError('reg-info', 'authErrBackend');
    return;
  }
  regBusy = true;
  const btn = $('reg-submit');
  btn.disabled = true;
  btn.textContent = t('regSubmitting');
  try {
    const data = await apiPost('/api/salons/register', {
      name,
      area,
      city,
      phone,
      password,
      opening_time: $('reg-open').value || '10:00',
      closing_time: $('reg-close').value || '21:00',
      services,
      barbers,
      upi_id: $('reg-upi').value.trim(),
      whatsapp,
      whatsapp_number: whatsapp,
      // Only sent when the owner pressed "use my current location".
      ...(regLocation
        ? { latitude: regLocation.lat, longitude: regLocation.lng } : {}),
      ...(regPhoto ? { photo_url: regPhoto } : {}),
    }, accountToken || undefined);
    const salonId = data.salon_id || data.salonId ||
      (data.salon && data.salon.id) || data.id;
    const token = data.token || data.access_token || '';
    // Shown exactly once: keep it on screen until the owner moves on.
    registerRecoveryCode = data.recovery_code || data.recoveryCode || '';
    await loadSalons();
    if (salonId) mySalonId = salonId;
    if (salonId && salonById(salonId)) {
      owner = { salonId, token: token || accountToken };
      editServiceCount = 0;
      await refreshPanelBookings();
      await refreshReport();
    }
    renderAll();
    showView(registerRecoveryCode ? 'register' : 'panel');
  } catch (err) {
    btn.disabled = false;
    btn.textContent = t('regSubmit');
    showError('reg-error', 'errRegFailed');
  } finally {
    regBusy = false;
  }
}

// ---------------------------------------------------------------------------
// Directions: Leaflet + OpenStreetMap map, live user dot, OSRM road route.
// The user's location is used only inside this browser tab — it is never
// sent to our server. (Route lookup sends the two points to the public
// OSRM router; Google Maps opens only when the user taps that button.)
// ---------------------------------------------------------------------------
const dirState = {
  salonId: null, returnView: 'salons', map: null,
  salonMarker: null, userMarker: null, routeCasing: null, routeLine: null,
  watchId: null, mode: 'foot', route: null, routeNoteKey: '',
  statusKey: '', errorKey: '', lastRouteAt: 0, lastRouteFrom: null,
  routeBusy: false, fitted: false, expanded: false, liveOn: false,
  routeLang: '',
};

function geoErrorKey(err) {
  if (!err) return 'geoUnavailable';
  if (err.code === 1) return 'geoDenied'; // PERMISSION_DENIED
  if (err.code === 3) return 'geoTimeout'; // TIMEOUT
  return 'geoUnavailable'; // POSITION_UNAVAILABLE
}

// Owner salon-location capture: runs only from the owner's button press.
function captureSalonLocation(onOk, onErr) {
  if (!navigator.geolocation) { onErr(); return; }
  navigator.geolocation.getCurrentPosition(
    (pos) => onOk({ lat: pos.coords.latitude, lng: pos.coords.longitude }),
    () => onErr(),
    { enableHighAccuracy: true, timeout: 15000, maximumAge: 0 });
}

// Leaflet (CSS+JS, ~160 KB) loads only when the Direction view first opens,
// so the home page never pays for the map. SRI hashes match leaflet@1.9.4.
let leafletPromise = null;
let leafletFailed = false;
function ensureLeaflet() {
  if (typeof L !== 'undefined') return Promise.resolve(true);
  if (leafletPromise) return leafletPromise;
  leafletPromise = new Promise((resolve) => {
    const css = document.createElement('link');
    css.rel = 'stylesheet';
    css.href = 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.css';
    css.integrity = 'sha256-p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY=';
    css.crossOrigin = '';
    document.head.appendChild(css);
    const script = document.createElement('script');
    script.src = 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.js';
    script.integrity = 'sha256-20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo=';
    script.crossOrigin = '';
    script.onload = () => resolve(true);
    script.onerror = () => {
      leafletFailed = true;
      leafletPromise = null; // allow a retry on the next Direction open
      resolve(false);
    };
    document.head.appendChild(script);
  });
  return leafletPromise;
}

function openDirection(salonId, returnView) {
  const salon = salonById(salonId);
  if (!salon) return;
  if (String(dirState.salonId) !== String(salonId)) {
    teardownDirection();
    dirState.salonId = salonId;
    dirState.route = null;
    dirState.routeNoteKey = '';
    dirState.statusKey = '';
    dirState.errorKey = '';
    dirState.fitted = false;
  }
  dirState.returnView = returnView || 'salons';
  renderDirection();
  showView('direction', salonId);
  // Leaflet needs the container visible to size itself correctly.
  if (dirState.map) setTimeout(() => dirState.map.invalidateSize(), 60);
  // Location already granted earlier this session (near-me / directions):
  // resume the live dot without asking again.
  if (userLocation && !dirState.liveOn) startLiveLocation();
}

function teardownDirection() {
  stopLiveLocation();
  if (dirState.map) { dirState.map.remove(); dirState.map = null; }
  dirState.salonMarker = null;
  dirState.userMarker = null;
  dirState.routeCasing = null;
  dirState.routeLine = null;
  dirState.expanded = false;
  dirState.liveOn = false;
  document.body.classList.remove('map-expanded');
}

function salonPinIcon(isOpen) {
  return L.divIcon({
    className: 'pin-wrap',
    html: '<div class="salon-pin' + (isOpen === false ? ' closed' : ' open') + '"><svg viewBox="0 0 24 24" width="17" height="17" ' +
      'fill="none" stroke="#fff7e8" stroke-width="2.2" stroke-linecap="round">' +
      '<circle cx="6" cy="6" r="3"></circle><circle cx="6" cy="18" r="3"></circle>' +
      '<line x1="20" y1="4" x2="8.12" y2="15.88"></line>' +
      '<line x1="14.47" y1="14.48" x2="20" y2="20"></line>' +
      '<line x1="8.12" y1="8.12" x2="12" y2="12"></line></svg></div>',
    iconSize: [42, 50], iconAnchor: [21, 48], popupAnchor: [0, -46],
  });
}
function userDotIcon() {
  return L.divIcon({
    className: 'pin-wrap',
    html: '<div class="user-dot-wrap"><span class="user-halo"></span>' +
      '<span class="user-dot"></span></div>',
    iconSize: [40, 40], iconAnchor: [20, 20],
  });
}

function renderDirection() {
  const salon = salonById(dirState.salonId);
  const el = $('direction');
  if (!salon || !el) return;
  const coords = salonCoords(salon);
  const leafletReady = typeof L !== 'undefined';
  if (coords && !leafletReady && !leafletFailed) {
    // First Direction open: fetch Leaflet now, re-render when it lands
    // (only if the user is still looking at this salon's directions).
    const forSalon = dirState.salonId;
    ensureLeaflet().then(() => {
      if (currentView === 'direction' &&
          String(dirState.salonId) === String(forSalon)) {
        renderDirection();
        if (dirState.map) setTimeout(() => dirState.map.invalidateSize(), 60);
      }
    });
  }
  if (dirState.map) { dirState.map.remove(); dirState.map = null; }
  dirState.salonMarker = null;
  dirState.userMarker = null;
  dirState.routeCasing = null;
  dirState.routeLine = null;

  el.innerHTML =
    '<div class="direction-head">' +
      '<div><p class="hero-kicker" style="margin-bottom:6px">' + t('directionTitle') + '</p>' +
      '<h1>' + esc(salon.name) + '</h1>' +
      '<p class="direction-meta">' + esc(salonPlaceText(salon)) + ' · ' + distanceText(salon) +
        ' · ' + hoursText(salon) + ' · ' +
        (salon.isOpen
          ? t('nowServing') + ' ' + (queueEmpty(salon) ? '—' : salon.currentNumber) +
            ' · ' + waiting(salon) + ' ' + t('queueWaiting')
          : t('closedNow')) + '</p></div>' +
      badge(salon) +
    '</div>' +
    '<div class="directions-card">' +
      '<div class="dir-mode-row" role="group" aria-label="' + t('directionTitle') + '">' +
        '<button type="button" class="dir-mode' + (dirState.mode === 'foot' ? ' active' : '') +
          '" aria-pressed="' + (dirState.mode === 'foot' ? 'true' : 'false') +
          '" data-dir-mode="foot">' + t('walking') + '</button>' +
        '<button type="button" class="dir-mode' + (dirState.mode === 'driving' ? ' active' : '') +
          '" aria-pressed="' + (dirState.mode === 'driving' ? 'true' : 'false') +
          '" data-dir-mode="driving">' + t('driving') + '</button>' +
      '</div>' +
      (coords
        ? '<div id="dir-map-wrap" class="dir-map-wrap' +
            (dirState.expanded ? ' expanded' : '') + '">' +
            (leafletReady
              ? '<div id="dir-map" class="dir-map"></div>' +
                '<button type="button" id="dir-expand" class="dir-expand">' +
                (dirState.expanded ? t('shrinkMap') : t('expandMap')) + '</button>'
              : '<div class="dir-map dir-map-failed"><p>' +
                (leafletFailed ? t('mapFailed') : t('mapLoading')) +
                '</p></div>') +
            '<div id="dir-away" class="dir-away" hidden></div>' +
          '</div>'
        : '<p class="info-note">' + t('noSalonLocation') + '</p>') +
      '<div class="dir-summary">' +
        '<div><div class="dir-summary-value" id="dir-distance">—</div>' +
          '<div class="dir-summary-label">' + t('distanceLabel') + '</div></div>' +
        '<div><div class="dir-summary-value" id="dir-eta">—</div>' +
          '<div class="dir-summary-label">' + t('etaLabel') + '</div></div>' +
      '</div>' +
      '<p id="dir-status" class="dir-status" role="status"></p>' +
      '<p id="dir-error" class="error dir-error" role="alert" hidden></p>' +
      '<p id="dir-route-note" class="dir-route-note" hidden></p>' +
      '<div class="dir-actions">' +
        '<button id="dir-live-btn" class="primary dir-live-btn" type="button">' +
          (dirState.errorKey ? t('retryLocation') : t('liveLocationBtn')) + '</button>' +
        (coords
          ? '<a id="dir-google" class="dir-google-btn" target="_blank" rel="noopener" href="' +
            googleDirectionsUrl(coords, userLocation) + '">' + t('openGoogleMaps') + '</a>'
          : '') +
      '</div>' +
      '<div id="dir-steps"></div>' +
      '<p class="dir-privacy">' + t('privacyNote') + '</p>' +
      (backendConnected ? '' : '<p class="dir-sample-note">' + t('sampleLocationNote') + '</p>') +
    '</div>';

  el.querySelectorAll('[data-dir-mode]').forEach((btn) => {
    btn.addEventListener('click', () => {
      if (dirState.mode === btn.dataset.dirMode) return;
      dirState.mode = btn.dataset.dirMode;
      dirState.route = null;
      dirState.routeNoteKey = '';
      renderDirection();
      if (dirState.map) setTimeout(() => dirState.map.invalidateSize(), 60);
      if (userLocation) fetchRoute();
    });
  });
  const expandBtn = $('dir-expand');
  if (expandBtn) expandBtn.addEventListener('click', toggleMapExpand);
  const liveBtn = $('dir-live-btn');
  if (liveBtn) liveBtn.addEventListener('click', () => {
    stopLiveLocation();
    startLiveLocation();
  });

  if (coords && leafletReady) {
    dirState.map = L.map('dir-map', { zoomControl: true })
      .setView([coords.lat, coords.lng], 15);
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" ' +
        'target="_blank" rel="noopener">OpenStreetMap</a> contributors',
    }).addTo(dirState.map);
    dirState.salonMarker = L.marker([coords.lat, coords.lng], { icon: salonPinIcon(salon.isOpen) })
      .addTo(dirState.map)
      .bindPopup('<strong>' + esc(salon.name) + '</strong><br>' + esc(salonPlaceText(salon)));
    if (userLocation) {
      updateUserMarker();
      fitBoth(); // fresh map: always frame both pins
      dirState.fitted = true;
    }
    if (dirState.route) drawRouteLine();
  }
  updateDirectionTexts();
}

function toggleMapExpand() {
  dirState.expanded = !dirState.expanded;
  const wrap = $('dir-map-wrap');
  if (wrap) wrap.classList.toggle('expanded', dirState.expanded);
  document.body.classList.toggle('map-expanded', dirState.expanded);
  const btn = $('dir-expand');
  if (btn) btn.textContent = dirState.expanded ? t('shrinkMap') : t('expandMap');
  if (dirState.map) {
    setTimeout(() => dirState.map.invalidateSize(), 80);
    setTimeout(() => dirState.map.invalidateSize(), 380);
  }
}

function startLiveLocation() {
  if (!navigator.geolocation) {
    dirState.errorKey = 'geoUnsupported';
    dirState.statusKey = '';
    updateDirectionTexts();
    return;
  }
  dirState.errorKey = '';
  dirState.statusKey = userLocation ? 'liveLocationOn' : 'locating';
  updateDirectionTexts();
  dirState.watchId = navigator.geolocation.watchPosition(
    onDirectionPosition, onDirectionError,
    { enableHighAccuracy: true, timeout: 20000, maximumAge: 5000 });
}
function stopLiveLocation() {
  if (dirState.watchId != null && navigator.geolocation) {
    navigator.geolocation.clearWatch(dirState.watchId);
  }
  dirState.watchId = null;
}

function onDirectionPosition(pos) {
  userLocation = {
    lat: pos.coords.latitude, lng: pos.coords.longitude,
    accuracy: pos.coords.accuracy,
  };
  dirState.liveOn = true;
  dirState.errorKey = '';
  const salon = salonById(dirState.salonId);
  const coords = salonCoords(salon);
  const straightKm = coords ? haversineKm(userLocation, coords) : null;
  dirState.statusKey = straightKm != null && straightKm < 0.05
    ? 'arrivedNear' : 'liveLocationOn';
  if (currentView !== 'direction') return;
  updateUserMarker();
  if (!dirState.fitted) { fitBoth(); dirState.fitted = true; }
  updateDirectionTexts();
  // Re-route only when the user moved 80 m+ or 30 s passed — not on
  // every GPS tick.
  const movedKm = dirState.lastRouteFrom
    ? haversineKm(dirState.lastRouteFrom, userLocation) : Infinity;
  const staleMs = Date.now() - dirState.lastRouteAt;
  if (!dirState.routeBusy &&
      (!dirState.route || dirState.routeLang !== lang ||
        movedKm >= 0.08 || staleMs >= 30000)) {
    fetchRoute();
  }
}

function onDirectionError(err) {
  dirState.errorKey = geoErrorKey(err);
  dirState.statusKey = '';
  if (currentView === 'direction') updateDirectionTexts();
}

function updateUserMarker() {
  if (!dirState.map || !userLocation) return;
  const latlng = [userLocation.lat, userLocation.lng];
  if (dirState.userMarker) dirState.userMarker.setLatLng(latlng);
  else {
    dirState.userMarker = L.marker(latlng, { icon: userDotIcon(), zIndexOffset: 500 })
      .addTo(dirState.map);
  }
}

function fitBoth() {
  const salon = salonById(dirState.salonId);
  const coords = salonCoords(salon);
  if (!dirState.map || !coords) return;
  if (userLocation) {
    dirState.map.fitBounds(
      [[userLocation.lat, userLocation.lng], [coords.lat, coords.lng]],
      { padding: [56, 56], maxZoom: 16 });
  } else {
    dirState.map.setView([coords.lat, coords.lng], 15);
  }
}

function updateDirectionTexts() {
  const salon = salonById(dirState.salonId);
  if (!salon) return;
  const coords = salonCoords(salon);
  const status = $('dir-status');
  if (status) status.textContent = dirState.statusKey ? t(dirState.statusKey) : '';
  const error = $('dir-error');
  if (error) {
    error.textContent = dirState.errorKey ? t(dirState.errorKey) : '';
    error.hidden = !dirState.errorKey;
  }
  const liveBtn = $('dir-live-btn');
  if (liveBtn) {
    liveBtn.textContent = dirState.errorKey ? t('retryLocation') : t('liveLocationBtn');
  }
  const away = $('dir-away');
  if (away) {
    if (userLocation && coords) {
      away.hidden = false;
      away.textContent = t('awayLive', {
        dist: formatDistanceKm(haversineKm(userLocation, coords)) });
    } else away.hidden = true;
  }
  const google = $('dir-google');
  if (google && coords) google.href = googleDirectionsUrl(coords, userLocation);
  renderRouteInfo();
}

function renderRouteInfo() {
  const salon = salonById(dirState.salonId);
  const distEl = $('dir-distance');
  const etaEl = $('dir-eta');
  const noteEl = $('dir-route-note');
  const stepsEl = $('dir-steps');
  if (!salon || !distEl) return;
  const route = dirState.route;
  if (route) {
    distEl.textContent = formatDistanceKm(route.distanceKm);
    etaEl.textContent = formatEtaMinutes(route.durationMin);
  } else if (userLocation && salonCoords(salon)) {
    distEl.textContent = formatDistanceKm(
      haversineKm(userLocation, salonCoords(salon)));
    etaEl.textContent = '—';
  } else {
    distEl.textContent = distanceText(salon);
    etaEl.textContent = '—';
  }
  if (noteEl) {
    noteEl.textContent = dirState.routeNoteKey ? t(dirState.routeNoteKey) : '';
    noteEl.hidden = !dirState.routeNoteKey;
  }
  if (stepsEl) {
    stepsEl.innerHTML = route && route.steps.length
      ? '<h2 class="dir-steps-title">' + t('routeSteps') + '</h2>' +
        '<ol class="dir-steps-list">' + route.steps.map((step) =>
          '<li><span class="step-text">' + esc(step.text) + '</span>' +
          (step.distanceKm >= 0.01
            ? '<span class="step-dist">' + formatDistanceKm(step.distanceKm) + '</span>'
            : '') + '</li>').join('') + '</ol>'
      : '';
  }
}

// One OSRM lookup. Throws on any failure so the caller can fall back.
async function osrmRoute(profile, from, to) {
  const url = 'https://router.project-osrm.org/route/v1/' + profile + '/' +
    from.lng + ',' + from.lat + ';' + to.lng + ',' + to.lat +
    '?overview=full&geometries=geojson&steps=true';
  const controller = 'AbortController' in window ? new AbortController() : null;
  const timer = controller ? setTimeout(() => controller.abort(), 9000) : null;
  try {
    const res = await fetch(url, controller ? { signal: controller.signal } : {});
    if (!res.ok) throw new Error('OSRM ' + res.status);
    const data = await res.json();
    if (!data || data.code !== 'Ok' || !data.routes || !data.routes.length) {
      throw new Error('OSRM no route');
    }
    const route = data.routes[0];
    const steps = [];
    (route.legs || []).forEach((leg) => {
      (leg.steps || []).forEach((step) => {
        steps.push({
          text: stepInstruction(step),
          distanceKm: (step.distance || 0) / 1000,
        });
      });
    });
    return {
      latlngs: route.geometry.coordinates.map((c) => [c[1], c[0]]),
      distanceKm: route.distance / 1000,
      durationMin: route.duration / 60,
      steps: steps.slice(0, 30),
      straight: false,
    };
  } finally {
    if (timer) clearTimeout(timer);
  }
}

function stepInstruction(step) {
  const maneuver = step.maneuver || {};
  const type = maneuver.type || '';
  const modifier = maneuver.modifier || '';
  const road = step.name || '';
  let text;
  if (type === 'depart') text = t('stepDepart');
  else if (type === 'arrive') text = t('stepArrive');
  else if (type === 'roundabout' || type === 'rotary' || type === 'roundabout turn') {
    text = t('stepRoundabout', { n: maneuver.exit || 1 });
  } else if (type === 'merge' || type === 'on ramp') text = t('stepMerge');
  else if (type === 'fork') {
    text = modifier.includes('left') ? t('stepForkLeft') : t('stepForkRight');
  } else if (modifier === 'left' || modifier === 'uturn') text = t('stepTurnLeft');
  else if (modifier === 'right') text = t('stepTurnRight');
  else if (modifier === 'slight left') text = t('stepSlightLeft');
  else if (modifier === 'slight right') text = t('stepSlightRight');
  else if (modifier === 'sharp left') text = t('stepSharpLeft');
  else if (modifier === 'sharp right') text = t('stepSharpRight');
  else if (modifier === 'straight') text = t('stepStraight');
  else text = t('stepContinue');
  if (road && type !== 'arrive') {
    text += ' ' + t(type === 'depart' || type === 'continue' || type === 'new name'
      ? 'stepOnRoad' : 'stepOnto', { road });
  }
  return text;
}

async function fetchRoute() {
  const salon = salonById(dirState.salonId);
  const coords = salonCoords(salon);
  if (!coords || !userLocation || dirState.routeBusy) return;
  dirState.routeBusy = true;
  const from = { lat: userLocation.lat, lng: userLocation.lng };
  if (!dirState.route) {
    dirState.statusKey = 'routeLoading';
    updateDirectionTexts();
  }
  const profiles = dirState.mode === 'foot' ? ['foot', 'driving'] : ['driving'];
  let found = null;
  let usedProfile = null;
  for (const profile of profiles) {
    try {
      found = await osrmRoute(profile, from, coords);
      usedProfile = profile;
      break;
    } catch (err) { /* try the next profile, then the straight line */ }
  }
  dirState.routeBusy = false;
  dirState.routeLang = lang;
  dirState.lastRouteAt = Date.now();
  dirState.lastRouteFrom = from;
  if (found) {
    dirState.route = found;
    dirState.routeNoteKey =
      dirState.mode === 'foot' && usedProfile === 'driving'
        ? 'routeFootFallback' : '';
  } else {
    // Offline / OSRM down: honest straight dashed line + straight distance.
    const straightKm = haversineKm(from, coords);
    const speedKmh = dirState.mode === 'foot' ? 5 : 28;
    dirState.route = {
      latlngs: [[from.lat, from.lng], [coords.lat, coords.lng]],
      distanceKm: straightKm,
      durationMin: straightKm / speedKmh * 60,
      steps: [],
      straight: true,
    };
    dirState.routeNoteKey = 'routeStraightNote';
  }
  if (dirState.statusKey === 'routeLoading') dirState.statusKey = 'liveLocationOn';
  if (currentView === 'direction') {
    drawRouteLine();
    updateDirectionTexts();
  }
}

function drawRouteLine() {
  if (!dirState.map || !dirState.route) return;
  if (dirState.routeCasing) dirState.routeCasing.remove();
  if (dirState.routeLine) dirState.routeLine.remove();
  const straight = dirState.route.straight;
  dirState.routeCasing = L.polyline(dirState.route.latlngs, {
    color: '#fff7e8', weight: 9, opacity: 0.85, lineCap: 'round',
  }).addTo(dirState.map);
  dirState.routeLine = L.polyline(dirState.route.latlngs, {
    color: '#c98a2d', weight: 5, opacity: 0.95, lineCap: 'round',
    dashArray: straight ? '2 10' : null,
  }).addTo(dirState.map);
  // L.marker has no bringToFront(); z-index offset keeps pins above the route.
  if (dirState.salonMarker) dirState.salonMarker.setZIndexOffset(900);
  if (dirState.userMarker) dirState.userMarker.setZIndexOffset(1000);
}

// Home: sort by real GPS distance. Asked only on the button press;
// the location never leaves the browser.
function nearMe() {
  if (!navigator.geolocation) {
    nearMeMessageKey = 'nearMeUnsupported';
    applyStaticStrings();
    return;
  }
  nearMeMessageKey = 'nearMeLocating';
  applyStaticStrings();
  navigator.geolocation.getCurrentPosition(
    (pos) => {
      userLocation = {
        lat: pos.coords.latitude, lng: pos.coords.longitude,
        accuracy: pos.coords.accuracy,
      };
      nearMeActive = true;
      nearMeMessageKey = 'nearMeOn';
      if (placeSearch) clearPlaceSearch(false);
      listSignature = '';
      heroSignature = '';
      renderAll();
    },
    (err) => {
      nearMeActive = false;
      nearMeMessageKey = err && err.code === 1 ? 'nearMeDenied' : 'nearMeFailed';
      listSignature = '';
      renderAll();
    },
    { enableHighAccuracy: true, timeout: 15000, maximumAge: 60000 });
}

// ---------------------------------------------------------------------------
// Live auto-refresh: poll every 5 seconds while a live view is open.
// Pauses when the tab is hidden, and never re-renders over someone typing.
// ---------------------------------------------------------------------------
// Apni booking ka asal status backend se milao. Aakhri grahak done hone
// par current_number token par hi rukta hai, isliye sirf number dekh kar
// "done" kabhi nahi banta tha aur review form aata hi nahi tha.
let lastBookingSyncAt = 0;
async function syncBookingStatus() {
  if (!liveBackend() || !booking ||
      !['waiting', 'serving'].includes(booking.status)) return;
  if (Date.now() - lastBookingSyncAt < 12000) return;
  lastBookingSyncAt = Date.now();
  try {
    const data = await apiGet(historyPath(booking.customerPhone,
      booking.proofCode || proofForBooking(booking.id)));
    const list = (Array.isArray(data) ? data : (data.bookings || []))
      .map((b) => normaliseBooking(b, b.salon_id || b.salonId));
    if (bookingProofNeeded) {
      bookingProofNeeded = false;
      proofVerifyMsgKey = '';
      bookingSignature = '';
    }
    const mine = list.find((b) => String(b.id) === String(booking.id));
    if (mine && mine.status && mine.status !== booking.status) {
      booking.status = mine.status;
      if (mine.cancelReason) booking.cancelReason = mine.cancelReason;
      const local = localBookings.find(
        (b) => String(b.id) === String(booking.id));
      if (local) { local.status = mine.status; saveHistory(); }
      bookingSignature = '';
    }
  } catch (err) {
    if (err && (err.status === 401 || err.status === 403) &&
        !bookingProofNeeded) {
      // Backend wants phone/proof match for this booking: show the
      // confirm box once; local token screen keeps working meanwhile.
      bookingProofNeeded = true;
      bookingSignature = '';
      if (currentView === 'booking') {
        renderBooking(true);
        const box = document.querySelector('.proof-verify');
        if (box) box.scrollIntoView({
          behavior: reducedMotion() ? 'auto' : 'smooth', block: 'center' });
      }
    }
    /* baaki error: agle poll par phir koshish */
  }
}

async function pollLive() {
  if (document.hidden) return;
  if (!['salons', 'detail', 'booking', 'panel', 'favourites'].includes(currentView)) return;
  if (liveBackend()) {
    await loadSalons();
    await syncBookingStatus();
    if (currentView === 'panel' && owner) {
      await refreshPanelBookings();
      await refreshReport();
    }
  }
  if (account && currentView === 'booking') await loadAccountBookings();
  if (userIsTyping()) return;
  renderAll();
}
setInterval(pollLive, 5000);

// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Profile screen: grouped white-card menu (title + subtitle + chevron).
// Name/phone live on this phone only; language + dark mode live here too.
// ---------------------------------------------------------------------------
let deferredInstallPrompt = null;
let profileSignature = '';
let profileHelpOpen = false;
function profileMenuRow(action, title, sub, extra) {
  return '<button type="button" class="profile-row" data-profile-go="' +
    action + '"><span class="profile-row-text"><strong>' + title +
    '</strong><span>' + sub + '</span></span>' + (extra || '') +
    '<span class="profile-chevron" aria-hidden="true">&#8250;</span></button>';
}
function renderProfile(force) {
  const el = $('profile');
  if (!el) return;
  const profile = loadProfile();
  const theme = document.documentElement.dataset.theme === 'dark'
    ? 'dark' : 'light';
  const signature = [lang, theme, profile.name, profile.phone,
    account ? account.phone : '', favourites.size,
    owner ? owner.salonId : '', profileHelpOpen,
    deferredInstallPrompt ? 'install' : ''].join('|');
  if (!force && signature === profileSignature) return;
  profileSignature = signature;
  const displayName = profile.name || t('guestName');
  el.innerHTML =
    '<div class="profile-head card">' +
      '<span class="profile-head-avatar" aria-hidden="true">' +
        esc(initialsOf(profile.name)) + '</span>' +
      '<div><h2>' + esc(displayName) + '</h2>' +
      '<p>' + (profile.phone ? esc(profile.phone) + ' · ' : '') +
        t(account ? 'accountSub'
          : profile.name || profile.phone
            ? 'profileSavedSub' : 'profileGuestSub') + '</p></div>' +
    '</div>' +
    (account ? '' :
    '<section class="card form profile-edit"><h2>' +
      t('profileEditTitle') + '</h2>' +
      '<label>' + t('yourName') +
        '<input id="profile-name" type="text" maxlength="60" value="' +
        esc(profile.name) + '" placeholder="' + t('yourNamePh') + '"></label>' +
      '<label>' + t('mobileNumber') +
        '<input id="profile-phone" type="tel" inputmode="numeric" maxlength="13" value="' +
        esc(profile.phone) + '" placeholder="' + t('mobilePh') + '"></label>' +
      '<p id="profile-msg" class="geo-status" role="status"></p>' +
      '<button id="profile-save" class="primary" type="button">' +
        t('saveProfile') + '</button>' +
    '</section>') +
    '<nav class="card profile-menu" aria-label="' + t('profileTitle') + '">' +
      profileMenuRow('booking', t('tabBooking'), t('menuBookingsSub')) +
      profileMenuRow('favourites', t('menuFav'),
        t('menuFavSub') + (favourites.size
          ? ' · ' + favourites.size : '')) +
      profileMenuRow('register', t('tabList'), t('menuListSub')) +
      profileMenuRow('panel', t('menuOwner'), t('menuOwnerSub')) +
    '</nav>' +
    '<div class="card profile-menu">' +
      '<div class="profile-row static"><span class="profile-row-text">' +
        '<strong>' + t('menuLang') + '</strong><span>' + t('menuLangSub') +
        '</span></span>' +
        '<span class="lang-toggle" role="group" aria-label="Language / भाषा">' +
          '<button type="button" data-lang="en" class="lang-btn' +
            (lang === 'en' ? ' active' : '') + '" aria-pressed="' +
            (lang === 'en') + '" aria-label="English">EN</button>' +
          '<button type="button" data-lang="hi" class="lang-btn' +
            (lang === 'hi' ? ' active' : '') + '" aria-pressed="' +
            (lang === 'hi') + '" aria-label="हिंदी">हिं</button>' +
        '</span></div>' +
      '<div class="profile-row static"><span class="profile-row-text">' +
        '<strong>' + t('menuDark') + '</strong><span>' + t('menuDarkSub') +
        '</span></span>' +
        '<button id="theme-btn" class="theme-btn" type="button" aria-pressed="' +
          (theme === 'dark') + '" aria-label="' +
          t(theme === 'dark' ? 'themeLight' : 'themeDark') + '">' +
          (theme === 'dark' ? '☀' : '☾') + '</button></div>' +
      (deferredInstallPrompt
        ? '<div class="profile-row static"><span class="profile-row-text">' +
          '<strong>' + t('installApp') + '</strong><span>Haircutting</span>' +
          '</span><button id="install-btn" class="ghost small" type="button">' +
          t('installApp') + '</button></div>'
        : '') +
      profileMenuRow('help', t('menuHelp'), t('menuHelpSub')) +
      (account
        ? profileMenuRow('signout', t('signOut'), t('signOutSub')) : '') +
    '</div>' +
    (profileHelpOpen
      ? '<section class="card profile-help"><h2>' + t('menuHelp') + '</h2>' +
        '<p>' + t('helpStep1') + '</p><p>' + t('helpStep2') + '</p>' +
        '<p>' + t('helpStep3') + '</p><p>' + t('helpOwner') + '</p></section>'
      : '');
  const profileSaveBtn = $('profile-save');
  if (profileSaveBtn) profileSaveBtn.addEventListener('click', () => {
    const name = $('profile-name').value.trim();
    const phoneRaw = $('profile-phone').value.trim();
    const phone = phoneRaw ? cleanPhone(phoneRaw) : '';
    const msg = $('profile-msg');
    if (phoneRaw && !validPhone(phone)) {
      if (msg) msg.textContent = t('errProfilePhone');
      return;
    }
    saveProfile(name, phone);
    profileSignature = '';
    renderProfile(true);
    const savedMsg = $('profile-msg');
    if (savedMsg) savedMsg.textContent = t('profileSaved');
  });
  el.querySelectorAll('[data-profile-go]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const go = btn.dataset.profileGo;
      if (go === 'signout') { signOut(); return; }
      if (go === 'help') {
        profileHelpOpen = !profileHelpOpen;
        profileSignature = '';
        renderProfile(true);
        return;
      }
      if (go === 'favourites') {
        const fav = $('fav-only');
        if (fav) fav.checked = true;
        listSignature = '';
        renderList();
        showView('salons');
        return;
      }
      showView(go);
      if (go === 'panel' && owner) {
        refreshPanelBookings().then(refreshReport).then(renderPanel);
      }
    });
  });
  el.querySelectorAll('.lang-btn').forEach((btn) => {
    btn.addEventListener('click', () => setLanguage(btn.dataset.lang));
  });
  const themeBtn = $('theme-btn');
  if (themeBtn) {
    themeBtn.addEventListener('click', () => {
      applyTheme(document.documentElement.dataset.theme === 'dark'
        ? 'light' : 'dark', true);
      profileSignature = '';
      renderProfile(true);
    });
  }
  const installBtn = $('install-btn');
  if (installBtn) installBtn.addEventListener('click', promptInstall);
}

function renderAll() {
  applyStaticStrings();
  updateBackendNote();
  renderList();
  if (selectedSalonId) renderDetail();
  renderBooking();
  renderPanel();
  renderRegister();
  renderProfile();
  restoreStickyNotes();
}

document.querySelectorAll('.tab').forEach((tab) => {
  tab.addEventListener('click', () => {
    const view = tab.dataset.view;
    if (view === 'booking' && !account) {
      requireAccount(() => { loadAccountBookings().then(renderAll); showView('booking'); },
        'authReasonBookings');
      return;
    }
    if (view === 'booking') loadAccountBookings().then(() => renderBooking(true));
    showView(view);
  });
});
$('search').addEventListener('input', renderList);
$('open-only').addEventListener('change', renderList);
$('rating-4').addEventListener('change', renderList);
$('free-only').addEventListener('change', renderList);
if ($('fav-only')) $('fav-only').addEventListener('change', (event) => {
  if (event.target.checked && !account) {
    event.target.checked = false;
    requireAccount(() => {
      $('fav-only').checked = true;
      listSignature = '';
      renderList();
    }, 'authReasonSave');
    return;
  }
  renderList();
});
$('price-sort').addEventListener('change', renderList);
$('place-search').addEventListener('input', onPlaceInput);
$('place-search').addEventListener('keydown', (event) => {
  if (event.key === 'Escape') hidePlaceSuggestions();
});
$('place-clear').addEventListener('click', () => clearPlaceSearch());
// Shahar/jagah search toggle ke peeche: upar sirf ek bada search dikhe,
// jagah badalna ho toh kholo (function waisa hi, bheed kam).
function setPlaceSearchOpen(open) {
  const wrap = $('place-search-wrap');
  const toggle = $('place-toggle');
  if (!wrap || !toggle) return;
  wrap.hidden = !open;
  toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
  if (!open) hidePlaceSuggestions();
}
$('place-toggle').addEventListener('click', () => {
  const open = $('place-search-wrap').hidden;
  setPlaceSearchOpen(open);
  if (open) $('place-search').focus();
});
document.addEventListener('click', (event) => {
  if (!event.target.closest('.place-search')) hidePlaceSuggestions();
});
$('view-list-btn').addEventListener('click', () => setListViewMode('list'));
$('view-map-btn').addEventListener('click', () => setListViewMode('map'));
function clearAllFilters() {
  $('search').value = '';
  $('open-only').checked = false;
  $('rating-4').checked = false;
  $('free-only').checked = false;
  if ($('fav-only')) $('fav-only').checked = false;
  $('price-sort').value = 'default';
  nearMeActive = false;
  nearMeMessageKey = '';
  clearPlaceSearch(false);
  listSignature = '';
  heroSignature = '';
  applyStaticStrings();
  renderList();
}
$('clear-filters').addEventListener('click', clearAllFilters);
$('clear-filters-bar').addEventListener('click', clearAllFilters);

// Dark mode: saved choice wins, else system preference (set pre-paint in
// index.html). Toggling remembers the choice on this device.
function applyTheme(theme, remember) {
  document.documentElement.dataset.theme = theme;
  const btn = $('theme-btn');
  if (btn) {
    btn.textContent = theme === 'dark' ? '☀' : '☾';
    btn.setAttribute('aria-pressed', theme === 'dark' ? 'true' : 'false');
    btn.setAttribute('aria-label', t(theme === 'dark' ? 'themeLight' : 'themeDark'));
  }
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute('content', theme === 'dark' ? '#14110d' : '#17140f');
  if (remember) {
    try { localStorage.setItem('hc-theme', theme); } catch (err) { /* ignore */ }
  }
}
applyTheme(document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light', false);
$('near-me-btn').addEventListener('click', nearMe);
const backendRetryBtn = $('backend-retry');
if (backendRetryBtn) {
  backendRetryBtn.addEventListener('click', async () => {
    if (backendRetryBtn.disabled) return; // double-tap guard
    backendRetryBtn.disabled = true;
    try {
      await loadSalons();
      listSignature = '';
      renderAll();
      if (account) syncAccountData().then(renderAll);
    } finally { backendRetryBtn.disabled = false; }
  });
}
$('back').addEventListener('click', () => showView('salons'));
$('direction-back').addEventListener('click', () => {
  const target = dirState.returnView || 'salons';
  if (target === 'detail' && selectedSalonId) renderDetail(true);
  if (target === 'booking') renderBooking(true);
  showView(target);
});
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape' && currentView === 'direction' && dirState.expanded) {
    toggleMapExpand();
  }
});
$('add-salon-footer').addEventListener('click', () => showView('register'));
$('profile-btn').addEventListener('click', () => {
  if (!account) {
    requireAccount(() => {
      profileSignature = '';
      renderProfile(true);
      showView('profile');
    }, 'authReasonProfile');
    return;
  }
  profileSignature = '';
  renderProfile(true);
  showView('profile');
});
$('brand-home').addEventListener('click', () => showView('salons'));
function setLanguage(next) {
  lang = next;
  try { localStorage.setItem('hc-lang', lang); } catch (err) { /* ignore */ }
  profileSignature = '';
  applyTheme(document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light', false);
  renderAll();
  moveNavPills(currentView === 'detail' || currentView === 'direction'
    ? 'salons' : currentView);
  if (currentView === 'direction') {
    renderDirection();
    if (dirState.map) setTimeout(() => dirState.map.invalidateSize(), 60);
    if (userLocation) fetchRoute(); // steps in the new language
  }
}

initTiltParallax();

// Pehli history entry = salon list; back/forward isi se chalta hai.
if (window.history && history.replaceState) {
  try { history.replaceState({ view: 'salons', salonId: null }, ''); }
  catch (err) { /* file:// */ }
}
window.addEventListener('popstate', (event) => {
  const state = event.state || { view: 'salons', salonId: null };
  navFromPop = true;
  try {
    if (state.view === 'detail' && state.salonId && salonById(state.salonId)) {
      openDetail(state.salonId);
    } else if (state.view === 'direction' && state.salonId &&
               salonById(state.salonId)) {
      openDirection(state.salonId, 'salons');
    } else if (state.view === 'profile' && !account) {
      showView('salons');
      requireAccount(() => {
        profileSignature = ''; renderProfile(true); showView('profile');
      }, 'authReasonProfile');
    } else if (state.view === 'booking' && !account && !booking) {
      showView('salons');
      requireAccount(() => {
        loadAccountBookings().then(renderAll); showView('booking');
      }, 'authReasonBookings');
    } else if (state.view === 'favourites') {
      if (account) {
        const fav = $('fav-only');
        if (fav) fav.checked = true;
        listSignature = ''; renderList();
      }
      showView('salons');
    } else if (['salons', 'booking', 'panel', 'register', 'profile'].includes(state.view)) {
      showView(state.view);
    } else {
      showView('salons');
    }
  } finally {
    navFromPop = false;
  }
});

// Skeleton first, then real (or sample) data.
loadPersistedHistory();
applyDemoOverrides();
applyDemoAccountSalons();
renderAll();
if (account) syncAccountData().then(renderAll);
requestAnimationFrame(() => moveNavPills('salons'));
Promise.all([
  loadSalons(),
  new Promise((resolve) => setTimeout(resolve, 450)),
]).then(() => {
  listLoading = false;
  renderAll();
});

// ---------------------------------------------------------------------------
// PWA: install prompt + service worker (app shell only; sw.js keeps every
// /api/ request network-only so queue numbers are never stale).
// The install button stays hidden until the browser says install is
// possible; its label follows the Hindi/English toggle via data-i18n.
// ---------------------------------------------------------------------------
/* deferredInstallPrompt declared with profile screen above */
window.addEventListener('beforeinstallprompt', (event) => {
  event.preventDefault();
  deferredInstallPrompt = event;
  profileSignature = '';
  renderProfile();
});
window.addEventListener('appinstalled', () => {
  deferredInstallPrompt = null;
  profileSignature = '';
  renderProfile();
});
async function promptInstall() {
  if (!deferredInstallPrompt) return;
  deferredInstallPrompt.prompt();
  try { await deferredInstallPrompt.userChoice; } catch (err) { /* dismissed */ }
  deferredInstallPrompt = null;
  profileSignature = '';
  renderProfile(true);
}
if ('serviceWorker' in navigator &&
    (location.protocol === 'https:' || location.hostname === 'localhost' ||
     location.hostname === '127.0.0.1')) {
  window.addEventListener('load', () => {
    // Relative path: scope follows the /Haircutting/ sub-path automatically.
    navigator.serviceWorker.register('sw.js?v=14').catch(() => { /* offline is a bonus, never a blocker */ });
  });
}
