'use strict';

// ---------------------------------------------------------------------------
// Backend setup
// Set API_BASE_URL to your FastAPI backend, e.g. 'http://localhost:8000'.
// Leave it as '' to run in demo mode with the sample data below.
// When a backend is configured but cannot be reached, the site falls back
// to the sample data and shows a "Demo data — backend not connected" note.
// ---------------------------------------------------------------------------
const API_BASE_URL = '';
const DEMO_PASSWORD = 'demo1234';

let backendConnected = false;
let backendFailed = false;

// Sample demo data. This is not real salon data yet — a backend with real
// salons, real location and live updates is the next step.
// lat/lng are approximate sample locations, not real salon addresses.
const sampleSalons = [
  {
    id: 'royal-look', name: 'Royal Look Salon', area: 'Station Road',
    distanceKm: 0.4, rating: 4.6, reviewCount: 212, phone: '+91 98765 43210',
    isOpen: true, currentNumber: 7, lastToken: 11,
    openTime: '10:00', closeTime: '21:00',
    lat: 25.5941, lng: 85.1376, photoUrl: '', upiId: '',
    barbers: ['Ramesh Kumar', 'Imran Khan', 'Sunil Verma'],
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
let booking = null; // { id, salonId, serviceName, token, customerName, customerPhone, timeSlot, barber }
let ratingGiven = false;
let selectedSalonId = null;
let selectedServiceName = null;
let selectedBarber = null;
let selectedSlot = null;
let reviewStars = 0;
let owner = null; // { salonId, token } after login
let localBookings = []; // demo-mode bookings, newest first
let panelBookings = []; // bookings shown in the owner panel

const $ = (id) => document.getElementById(id);

// ---------------------------------------------------------------------------
// Backend helpers
// ---------------------------------------------------------------------------
function apiUrl(path) {
  return API_BASE_URL.replace(/\/$/, '') + path;
}

async function apiGet(path, token) {
  const headers = {};
  if (token) headers.Authorization = 'Bearer ' + token;
  const res = await fetch(apiUrl(path), { headers });
  if (!res.ok) throw new Error('Request failed: ' + res.status);
  return res.json();
}

async function apiPost(path, body, token) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = 'Bearer ' + token;
  const res = await fetch(apiUrl(path), {
    method: 'POST', headers, body: JSON.stringify(body),
  });
  if (!res.ok) throw new Error('Request failed: ' + res.status);
  return res.json();
}

async function apiPut(path, body, token) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = 'Bearer ' + token;
  const res = await fetch(apiUrl(path), {
    method: 'PUT', headers, body: JSON.stringify(body),
  });
  if (!res.ok) throw new Error('Request failed: ' + res.status);
  return res.json();
}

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
    timeSlot: b.time_slot || b.timeSlot || '',
    barber: b.barber || '',
    status: b.status || 'waiting',
  };
}

// Load salons from the backend when configured. On any failure, keep the
// local sample data and show the demo note.
async function loadSalons() {
  if (!API_BASE_URL) return;
  try {
    const data = await apiGet('/api/salons');
    const list = Array.isArray(data) ? data : (data.salons || []);
    if (!list.length) throw new Error('Empty salon list');
    salons = list.map(normaliseSalon);
    backendConnected = true;
  } catch (err) {
    backendConnected = false;
    backendFailed = true;
    salons = sampleSalons;
  }
  updateBackendNote();
}

function updateBackendNote() {
  const note = $('demo-note');
  if (!note) return;
  note.hidden = !backendFailed;
  const footer = document.querySelector('.footer p');
  if (footer) {
    footer.textContent = backendConnected
      ? 'Connected to the live backend. Salons, queue and reviews are real.'
      : 'Demo with sample salon data. Real salons, real location and live updates across phones come with the backend.';
  }
}

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------
function salonById(id) {
  return salons.find((s) => s.id === id);
}

function waiting(salon) {
  if (!salon.isOpen || salon.currentNumber === 0) return 0;
  return Math.max(0, salon.lastToken - salon.currentNumber);
}

function queueEmpty(salon) {
  return !salon.isOpen || salon.currentNumber === 0 ||
    salon.currentNumber > salon.lastToken;
}

function queueText(salon) {
  if (!salon.isOpen) return 'Closed now';
  if (queueEmpty(salon)) return 'No one waiting — walk in';
  return 'Now serving ' + salon.currentNumber + ' · ' + waiting(salon) + ' waiting';
}

function badge(salon) {
  return '<span class="badge ' + (salon.isOpen ? 'open' : 'closed') + '">' +
    (salon.isOpen ? 'Open' : 'Closed') + '</span>';
}

function ratingHtml(salon) {
  return '<span class="rating"><span class="star">&#9733;</span> ' +
    salon.rating.toFixed(1) + ' (' + salon.reviewCount + ')</span>';
}

// "10:00" (24h) -> "10:00 AM"
function formatTime(time24) {
  const parts = String(time24).split(':');
  const h24 = Number(parts[0]);
  const mins = parts[1] || '00';
  const period = h24 >= 12 ? 'PM' : 'AM';
  const h12 = h24 % 12 || 12;
  return h12 + ':' + mins + ' ' + period;
}

function hoursText(salon) {
  return formatTime(salon.openTime) + ' – ' + formatTime(salon.closeTime);
}

// 30-minute slots between opening and closing time.
function timeSlots(salon) {
  const slots = [];
  const toMins = (t) => {
    const p = String(t).split(':');
    return Number(p[0]) * 60 + Number(p[1] || 0);
  };
  let t = toMins(salon.openTime);
  const end = toMins(salon.closeTime);
  while (t + 30 <= end) {
    slots.push(formatTime(Math.floor(t / 60) + ':' + String(t % 60).padStart(2, '0')));
    t += 30;
  }
  return slots;
}

function mapsUrl(salon) {
  if (salon.lat == null || salon.lng == null) return null;
  return 'https://www.google.com/maps?q=' + salon.lat + ',' + salon.lng;
}

// Salon photo when set, otherwise a coloured circle with the first letter.
function photoHtml(salon) {
  if (salon.photoUrl) {
    return '<img class="photo" src="' + salon.photoUrl + '" alt="' +
      salon.name + ' photo">';
  }
  return '<span class="avatar" aria-hidden="true">' +
    salon.name.charAt(0) + '</span>';
}

function starsText(stars) {
  let out = '';
  for (let i = 1; i <= 5; i++) out += i <= stars ? '&#9733;' : '&#9734;';
  return out;
}

function showView(name) {
  for (const view of ['salons', 'detail', 'booking', 'panel']) {
    $('view-' + view).hidden = view !== name;
  }
  document.querySelectorAll('.tab').forEach((tab) => {
    tab.classList.toggle('active', tab.dataset.view === name);
  });
}

// ---------------------------------------------------------------------------
// Salon list
// ---------------------------------------------------------------------------
function renderList() {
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
  $('salon-list').innerHTML = list.map((salon) => {
    const cheapest = Math.min(...salon.services.map((s) => s.price));
    const directions = mapsUrl(salon);
    return '<article class="card salon-card" tabindex="0" data-salon="' + salon.id + '">' +
      '<div class="card-top">' + photoHtml(salon) +
        '<div class="card-head"><h2>' + salon.name + '</h2>' + badge(salon) + '</div></div>' +
      '<div class="row"><span class="meta">' + salon.area + ' · ' +
        salon.distanceKm.toFixed(1) + ' km</span>' + ratingHtml(salon) + '</div>' +
      '<div class="row"><span>' + salon.phone + '</span>' +
        '<span class="price">From &#8377;' + cheapest + '</span></div>' +
      '<div class="row"><span class="meta">Open ' + hoursText(salon) + '</span>' +
        (directions
          ? '<a class="directions" href="' + directions + '" target="_blank" rel="noopener">Directions</a>'
          : '') +
      '</div>' +
      '<div class="queue">' + queueText(salon) + '</div>' +
      '</article>';
  }).join('');

  document.querySelectorAll('[data-salon]').forEach((el) => {
    el.addEventListener('click', (event) => {
      if (event.target.closest('a')) return; // directions link handles itself
      openDetail(el.dataset.salon);
    });
    el.addEventListener('keydown', (event) => {
      if (event.key === 'Enter') openDetail(el.dataset.salon);
    });
  });
}

function statsHtml(salon) {
  return '<div class="stats">' +
    '<div><div class="value">' + (queueEmpty(salon) ? '—' : salon.currentNumber) +
      '</div><div class="label">Now serving</div></div>' +
    '<div><div class="value">' + waiting(salon) +
      '</div><div class="label">Waiting</div></div>' +
    '<div><div class="value">' + (salon.isOpen ? salon.lastToken + 1 : '—') +
      '</div><div class="label">Next token</div></div>' +
    '</div>';
}

// ---------------------------------------------------------------------------
// Salon detail + booking form + reviews
// ---------------------------------------------------------------------------
function openDetail(id) {
  selectedSalonId = id;
  const salon = salonById(id);
  selectedServiceName = salon.services[0] ? salon.services[0].name : '';
  selectedBarber = salon.barbers[0] || '';
  selectedSlot = null;
  reviewStars = 0;
  renderDetail();
  showView('detail');
  loadReviews(id);
}

async function loadReviews(salonId) {
  if (!API_BASE_URL || !backendConnected) return;
  try {
    const data = await apiGet('/api/salons/' + salonId + '/reviews');
    const list = Array.isArray(data) ? data : (data.reviews || []);
    const salon = salonById(salonId);
    if (salon && list.length) {
      salon.reviews = list.map((r) => ({
        name: r.name || 'Guest', stars: r.stars, text: r.text || '',
      }));
      if (selectedSalonId === salonId) renderDetail();
    }
  } catch (err) {
    // Keep the local reviews; the page still works.
  }
}

function renderDetail() {
  const salon = salonById(selectedSalonId);
  if (!salon) return;
  // Keep what the user already typed when the view re-renders
  // (for example after picking a star rating).
  const keep = {};
  for (const id of ['cust-name', 'cust-phone', 'review-name', 'review-text']) {
    const field = $(id);
    if (field) keep[id] = field.value;
  }
  const directions = mapsUrl(salon);
  const slots = timeSlots(salon);
  $('detail').innerHTML =
    '<div class="detail-head">' + photoHtml(salon) +
      '<div><div class="card-head"><h1>' + salon.name + '</h1>' + badge(salon) + '</div>' +
      '<div class="row"><span class="meta">' + salon.area + ' · ' +
        salon.distanceKm.toFixed(1) + ' km</span>' + ratingHtml(salon) + '</div></div></div>' +
    '<p class="meta">Phone: <a href="tel:' + salon.phone.replace(/ /g, '') + '">' +
      salon.phone + '</a> · Open ' + hoursText(salon) +
      (directions
        ? ' · <a href="' + directions + '" target="_blank" rel="noopener">Directions (sample location)</a>'
        : '') + '</p>' +
    statsHtml(salon) +
    '<h2>Choose a service</h2>' +
    salon.services.map((service) =>
      '<button class="card service' +
        (service.name === selectedServiceName ? ' selected' : '') +
        '" type="button" data-service="' + service.name + '">' +
        '<span><span class="name">' + service.name + '</span>' +
        '<div class="mins">About ' + service.minutes + ' minutes</div></span>' +
        '<span class="price">&#8377;' + service.price + '</span></button>'
    ).join('') +
    '<h2>Choose a barber</h2>' +
    '<div class="chips">' + salon.barbers.map((barber) =>
      '<button class="chip' + (barber === selectedBarber ? ' active' : '') +
      '" type="button" data-barber="' + barber + '">' + barber + '</button>'
    ).join('') + '</div>' +
    '<h2>Your details</h2>' +
    '<div class="form">' +
      '<label>Your name<input id="cust-name" type="text" placeholder="Your full name" autocomplete="name"></label>' +
      '<label>Mobile number<input id="cust-phone" type="tel" placeholder="10-digit mobile number" autocomplete="tel"></label>' +
      '<label>Time slot<select id="cust-slot">' +
        '<option value="">Pick a time</option>' +
        slots.map((slot) =>
          '<option value="' + slot + '"' + (slot === selectedSlot ? ' selected' : '') +
          '>' + slot + '</option>').join('') +
      '</select></label>' +
    '</div>' +
    '<p id="book-error" class="error" hidden></p>' +
    '<button id="book" class="primary" type="button"' +
      (salon.isOpen ? '' : ' disabled') + '>' +
      (salon.isOpen ? 'Book my number' : 'Salon is closed') + '</button>' +
    '<p class="note">Pay at the salon. No advance payment.' +
      (salon.upiId ? '<br>UPI ID: <strong>' + salon.upiId + '</strong>' : '') +
      '</p>' +
    '<h2>Reviews</h2>' +
    '<div id="reviews">' + reviewsHtml(salon) + '</div>' +
    '<h2>Write a review</h2>' +
    '<div class="form">' +
      '<label>Your name<input id="review-name" type="text" placeholder="Your name"></label>' +
      '<div class="stars" id="review-stars">' + [1, 2, 3, 4, 5].map((stars) =>
          '<button type="button" data-review-stars="' + stars +
          '" aria-label="' + stars + ' stars">' +
          (stars <= reviewStars ? '&#9733;' : '&#9734;') + '</button>').join('') + '</div>' +
      '<label>Your review<textarea id="review-text" rows="3" placeholder="How was your haircut?"></textarea></label>' +
      '<p id="review-error" class="error" hidden></p>' +
      '<button id="submit-review" class="primary" type="button">Submit review</button>' +
    '</div>';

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
  $('cust-slot').addEventListener('change', (event) => {
    selectedSlot = event.target.value || null;
  });
  for (const id of Object.keys(keep)) {
    const field = $(id);
    if (field) field.value = keep[id];
  }
  const bookBtn = $('book');
  if (bookBtn) bookBtn.addEventListener('click', book);
  document.querySelectorAll('[data-review-stars]').forEach((btn) => {
    btn.addEventListener('click', () => {
      reviewStars = Number(btn.dataset.reviewStars);
      renderDetail();
    });
  });
  $('submit-review').addEventListener('click', submitReview);
}

function reviewsHtml(salon) {
  if (!salon.reviews || !salon.reviews.length) {
    return '<p class="empty">No reviews yet. Be the first to review.</p>';
  }
  return salon.reviews.map((review) =>
    '<div class="card review">' +
      '<div class="row"><strong>' + review.name + '</strong>' +
        '<span class="rating"><span class="star">' + starsText(review.stars) +
        '</span></span></div>' +
      '<p>' + review.text + '</p>' +
    '</div>'
  ).join('');
}

function showError(id, message) {
  const el = $(id);
  el.textContent = message;
  el.hidden = false;
}

async function book() {
  const salon = salonById(selectedSalonId);
  if (!salon || !salon.isOpen) return;

  const name = $('cust-name').value.trim();
  let phone = $('cust-phone').value.replace(/\D/g, '');
  if (phone.length === 12 && phone.startsWith('91')) phone = phone.slice(2);

  if (!name) { showError('book-error', 'Please enter your name.'); return; }
  if (phone.length !== 10) {
    showError('book-error', 'Please enter a 10-digit mobile number.');
    return;
  }
  if (!selectedSlot) {
    showError('book-error', 'Please pick a time slot.');
    return;
  }

  const payload = {
    salon_id: salon.id,
    service_name: selectedServiceName,
    barber: selectedBarber || '',
    customer_name: name,
    customer_phone: phone,
    time_slot: selectedSlot,
  };

  let token = null;
  let bookingId = null;
  if (API_BASE_URL && backendConnected) {
    try {
      const data = await apiPost('/api/bookings', payload);
      const created = data.booking || data;
      token = created.token;
      bookingId = created.id || null;
    } catch (err) {
      // Backend call failed: fall through to a local demo booking.
      backendFailed = true;
      updateBackendNote();
    }
  }
  if (token == null) {
    salon.lastToken += 1;
    if (salon.currentNumber === 0) salon.currentNumber = salon.lastToken;
    token = salon.lastToken;
    bookingId = 'local-' + salon.id + '-' + token;
  }

  booking = {
    id: bookingId,
    salonId: salon.id,
    serviceName: selectedServiceName,
    token,
    customerName: name,
    customerPhone: phone,
    timeSlot: selectedSlot,
    barber: selectedBarber || '',
  };
  localBookings.unshift({ ...booking, status: 'waiting' });
  ratingGiven = false;
  renderAll();
  showView('booking');
  // Sync the live queue numbers from the backend after a real booking.
  if (API_BASE_URL && backendConnected) loadSalons().then(renderAll);
}

async function submitReview() {
  const salon = salonById(selectedSalonId);
  if (!salon) return;
  const name = $('review-name').value.trim() || 'Guest';
  const text = $('review-text').value.trim();
  if (!reviewStars) {
    showError('review-error', 'Please pick a star rating first.');
    return;
  }
  if (!text) {
    showError('review-error', 'Please write a few words about your visit.');
    return;
  }

  if (API_BASE_URL && backendConnected) {
    try {
      await apiPost('/api/salons/' + salon.id + '/reviews',
        { stars: reviewStars, text, name });
    } catch (err) {
      // Fall through to saving the review locally.
    }
  }
  salon.reviews = salon.reviews || [];
  salon.reviews.unshift({ name, stars: reviewStars, text });
  salon.rating = (salon.rating * salon.reviewCount + reviewStars) /
    (salon.reviewCount + 1);
  salon.reviewCount += 1;
  reviewStars = 0;
  renderAll();
}

// ---------------------------------------------------------------------------
// My booking
// ---------------------------------------------------------------------------
function peopleAhead() {
  if (!booking) return 0;
  const salon = salonById(booking.salonId);
  return Math.max(0, booking.token - salon.currentNumber - 1);
}

function isMyTurn() {
  return booking && salonById(booking.salonId).currentNumber === booking.token;
}

function isDone() {
  return booking && salonById(booking.salonId).currentNumber > booking.token;
}

function estimatedWait() {
  if (!booking || isMyTurn() || isDone()) return 0;
  const salon = salonById(booking.salonId);
  const service = salon.services.find((s) => s.name === booking.serviceName) ||
    salon.services[0];
  return (peopleAhead() + 1) * service.minutes;
}

function renderBooking() {
  const el = $('booking');
  if (!booking) {
    el.innerHTML = '<p class="empty">No booking yet.<br>' +
      'Pick a nearby salon and book your number.</p>';
    return;
  }
  const salon = salonById(booking.salonId);
  let status;
  if (isDone()) status = 'Done. Thank you!';
  else if (isMyTurn()) status = 'Your turn now. Please go in.';
  else if (peopleAhead() === 0) status = 'You are next after the current customer.';
  else status = peopleAhead() + ' people ahead of you.';

  let ratingHtmlBlock = '';
  if (isDone()) {
    ratingHtmlBlock = '<h2>How was your haircut?</h2>' + (ratingGiven
      ? '<p>Thanks for your rating.</p>'
      : '<div class="stars">' + [1, 2, 3, 4, 5].map((stars) =>
          '<button type="button" data-stars="' + stars +
          '" aria-label="' + stars + ' stars">&#9734;</button>').join('') + '</div>' +
        '<p class="note">You can also write a full review on the salon page.</p>');
  }

  el.innerHTML =
    '<div class="token-card">' +
      '<div class="salon">' + salon.name + '</div>' +
      '<div class="service-name">' + booking.serviceName +
        (booking.barber ? ' · ' + booking.barber : '') + '</div>' +
      '<div class="service-name">' + booking.customerName +
        (booking.timeSlot ? ' · ' + booking.timeSlot : '') + '</div>' +
      '<div class="your">YOUR NUMBER</div>' +
      '<div class="token">' + booking.token + '</div>' +
      '<div class="status">' + status + '</div>' +
    '</div>' +
    '<div class="card info">' +
      '<div class="row"><span class="label">Now serving</span>' +
        '<span class="value">' + (queueEmpty(salon) ? '—' : salon.currentNumber) + '</span></div>' +
      '<div class="row"><span class="label">People ahead</span>' +
        '<span class="value">' + peopleAhead() + '</span></div>' +
      '<div class="row"><span class="label">Estimated wait</span>' +
        '<span class="value">' +
          (isDone() || isMyTurn() ? '—' : 'About ' + estimatedWait() + ' minutes') +
        '</span></div>' +
      '<div class="row"><span class="label">Salon phone</span>' +
        '<span class="value">' + salon.phone + '</span></div>' +
      (salon.upiId
        ? '<div class="row"><span class="label">UPI ID</span>' +
          '<span class="value">' + salon.upiId + '</span></div>'
        : '') +
      '<div class="row"><span class="label">Payment</span>' +
        '<span class="value">Pay at the salon</span></div>' +
    '</div>' +
    ratingHtmlBlock +
    '<button id="cancel" class="ghost" type="button">' +
      (isDone() ? 'Clear booking' : 'Cancel booking') + '</button>';

  document.querySelectorAll('[data-stars]').forEach((btn) => {
    btn.addEventListener('click', () => giveRating(Number(btn.dataset.stars)));
  });
  $('cancel').addEventListener('click', () => {
    booking = null;
    ratingGiven = false;
    renderAll();
  });
}

function giveRating(stars) {
  if (!booking || ratingGiven) return;
  const salon = salonById(booking.salonId);
  salon.rating = (salon.rating * salon.reviewCount + stars) /
    (salon.reviewCount + 1);
  salon.reviewCount += 1;
  ratingGiven = true;
  renderAll();
}

// ---------------------------------------------------------------------------
// Salon panel (owner login + booking list)
// ---------------------------------------------------------------------------
function renderPanel() {
  const el = $('panel');
  if (!owner) {
    el.innerHTML =
      '<div class="card form">' +
        '<h2>Owner login</h2>' +
        '<p class="note">Log in to manage your salon queue.</p>' +
        '<label>Username<input id="owner-user" type="text" placeholder="Salon id, e.g. royal-look" autocomplete="username"></label>' +
        '<label>Password<input id="owner-pass" type="password" placeholder="Password" autocomplete="current-password"></label>' +
        '<p id="login-error" class="error" hidden></p>' +
        '<button id="login" class="primary" type="button">Log in</button>' +
        '<p class="note">Demo login: username is the salon id, password is demo1234.</p>' +
      '</div>';
    $('login').addEventListener('click', ownerLogin);
    return;
  }

  const salon = salonById(owner.salonId);
  if (!salon) {
    owner = null;
    renderPanel();
    return;
  }
  el.innerHTML =
    '<div class="row"><span class="meta">Logged in as <strong>' +
      salon.name + '</strong></span>' +
      '<button id="logout" class="ghost small" type="button">Log out</button></div>' +
    '<label class="switch-label"><input id="panel-open" type="checkbox"' +
      (salon.isOpen ? ' checked' : '') + '><span>Salon is ' +
      (salon.isOpen ? 'Open' : 'Closed') + '</span></label>' +
    '<div class="stats">' +
      '<div><div class="value">' + (queueEmpty(salon) ? '—' : salon.currentNumber) +
        '</div><div class="label">Now serving</div></div>' +
      '<div><div class="value">' + waiting(salon) +
        '</div><div class="label">Waiting</div></div>' +
      '<div><div class="value">' + (salon.isOpen ? salon.lastToken : '—') +
        '</div><div class="label">Last token</div></div>' +
    '</div>' +
    '<button id="next" class="next-btn" type="button"' +
      (salon.isOpen && !queueEmpty(salon) ? '' : ' disabled') + '>NEXT</button>' +
    '<p class="note">' + (!salon.isOpen
      ? 'Open the salon to start the queue.'
      : queueEmpty(salon)
        ? 'No one is waiting right now.'
        : 'Tap NEXT when the current customer is done.') + '</p>' +
    '<h2>Bookings</h2>' +
    '<div id="panel-bookings">' + panelBookingsHtml(salon) + '</div>';

  $('logout').addEventListener('click', () => {
    owner = null;
    panelBookings = [];
    renderPanel();
  });
  $('panel-open').addEventListener('change', async (event) => {
    const open = event.target.checked;
    if (API_BASE_URL && backendConnected) {
      try {
        await apiPut('/api/salons/' + salon.id, { is_open: open }, owner.token);
      } catch (err) {
        // Keep the local change below even if the API call fails.
      }
    }
    salon.isOpen = open;
    if (!salon.isOpen) {
      salon.currentNumber = 0;
      salon.lastToken = 0;
    }
    renderAll();
  });
  const nextBtn = $('next');
  if (nextBtn) nextBtn.addEventListener('click', () => ownerNext(salon));
  document.querySelectorAll('[data-skip]').forEach((btn) => {
    btn.addEventListener('click', () => ownerSkip(salon, btn.dataset.skip));
  });
  document.querySelectorAll('[data-noshow]').forEach((btn) => {
    btn.addEventListener('click', () => ownerNoShow(salon, btn.dataset.noshow));
  });
}

function panelBookingsHtml(salon) {
  const list = panelBookings.filter((b) => b.salonId === salon.id);
  if (!list.length) {
    return '<p class="empty">No bookings yet for this salon.</p>';
  }
  return list.map((b) =>
    '<div class="card booking-row">' +
      '<div class="row"><strong>#' + b.token + ' ' + b.customerName + '</strong>' +
        '<span class="meta">' + b.timeSlot + '</span></div>' +
      '<div class="row"><span>' + b.serviceName +
        (b.barber ? ' · ' + b.barber : '') + '</span>' +
        '<span>' + b.customerPhone + '</span></div>' +
      '<div class="row actions">' +
        '<button class="ghost small" type="button" data-skip="' + b.id + '">Skip</button>' +
        '<button class="ghost small" type="button" data-noshow="' + b.id + '">No-show</button>' +
      '</div>' +
    '</div>'
  ).join('');
}

async function ownerLogin() {
  const username = $('owner-user').value.trim();
  const password = $('owner-pass').value;
  if (!username || !password) {
    showError('login-error', 'Please enter your username and password.');
    return;
  }
  if (API_BASE_URL && backendConnected) {
    try {
      const data = await apiPost('/api/auth/login', { username, password });
      owner = { salonId: data.salon_id || data.salonId, token: data.token };
      await refreshPanelBookings();
      renderPanel();
      return;
    } catch (err) {
      showError('login-error', 'Login failed. Please check your username and password.');
      return;
    }
  }
  // Demo mode: username is the salon id, password is demo1234.
  const salon = salonById(username);
  if (salon && password === DEMO_PASSWORD) {
    owner = { salonId: salon.id, token: 'demo' };
    await refreshPanelBookings();
    renderPanel();
  } else {
    showError('login-error',
      'Wrong username or password. Demo: username is the salon id, password is demo1234.');
  }
}

async function refreshPanelBookings() {
  if (!owner) return;
  if (API_BASE_URL && backendConnected) {
    try {
      const data = await apiGet('/api/salons/' + owner.salonId + '/bookings', owner.token);
      const list = Array.isArray(data) ? data : (data.bookings || []);
      panelBookings = list.map((b) => normaliseBooking(b, owner.salonId));
      return;
    } catch (err) {
      // Fall through to the local list.
    }
  }
  panelBookings = localBookings.filter((b) => b.salonId === owner.salonId);
}

async function ownerNext(salon) {
  if (!salon.isOpen || queueEmpty(salon)) return;
  if (API_BASE_URL && backendConnected) {
    try {
      await apiPost('/api/salons/' + salon.id + '/next', {}, owner.token);
      await loadSalons();
      await refreshPanelBookings();
      renderAll();
      return;
    } catch (err) {
      // Fall through to the local update.
    }
  }
  salon.currentNumber += 1;
  const current = panelBookings.find((b) => b.token === salon.currentNumber - 1);
  if (current) current.status = 'done';
  renderAll();
}

async function ownerSkip(salon, bookingId) {
  if (API_BASE_URL && backendConnected) {
    try {
      await apiPost('/api/salons/' + salon.id + '/skip', { booking_id: bookingId }, owner.token);
      await refreshPanelBookings();
      renderAll();
      return;
    } catch (err) {
      // Fall through to the local update.
    }
  }
  panelBookings = panelBookings.filter((b) => String(b.id) !== String(bookingId));
  localBookings = localBookings.filter((b) => String(b.id) !== String(bookingId));
  renderAll();
}

async function ownerNoShow(salon, bookingId) {
  if (API_BASE_URL && backendConnected) {
    try {
      await apiPost('/api/salons/' + salon.id + '/no-show', { booking_id: bookingId }, owner.token);
      await refreshPanelBookings();
      renderAll();
      return;
    } catch (err) {
      // Fall through to the local update.
    }
  }
  panelBookings = panelBookings.filter((b) => String(b.id) !== String(bookingId));
  localBookings = localBookings.filter((b) => String(b.id) !== String(bookingId));
  renderAll();
}

// ---------------------------------------------------------------------------
function renderAll() {
  renderList();
  if (selectedSalonId) renderDetail();
  renderBooking();
  renderPanel();
}

document.querySelectorAll('.tab').forEach((tab) => {
  tab.addEventListener('click', () => {
    showView(tab.dataset.view);
    if (tab.dataset.view === 'panel' && owner) refreshPanelBookings().then(renderPanel);
  });
});
$('search').addEventListener('input', renderList);
$('open-only').addEventListener('change', renderList);
$('back').addEventListener('click', () => showView('salons'));

renderAll();
loadSalons().then(renderAll);
