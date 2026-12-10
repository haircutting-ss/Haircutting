'use strict';

// Sample demo data. This is not real salon data yet — a backend with real
// salons, real location and live updates is the next step.
const salons = [
  {
    id: 'royal-look', name: 'Royal Look Salon', area: 'Station Road',
    distanceKm: 0.4, rating: 4.6, reviewCount: 212, phone: '+91 98765 43210',
    isOpen: true, currentNumber: 7, lastToken: 11,
    services: [
      { name: 'Haircut', price: 150, minutes: 20 },
      { name: 'Beard Trim', price: 80, minutes: 10 },
      { name: 'Haircut + Beard', price: 200, minutes: 30 },
      { name: 'Hair Colour', price: 499, minutes: 45 },
    ],
  },
  {
    id: 'style-point', name: 'Style Point', area: 'Main Market',
    distanceKm: 0.8, rating: 4.3, reviewCount: 148, phone: '+91 98765 43211',
    isOpen: true, currentNumber: 3, lastToken: 5,
    services: [
      { name: 'Haircut', price: 120, minutes: 20 },
      { name: 'Beard Trim', price: 60, minutes: 10 },
      { name: 'Facial', price: 399, minutes: 40 },
    ],
  },
  {
    id: 'new-fashion', name: 'New Fashion Hair Dresser', area: 'Bus Stand Road',
    distanceKm: 1.2, rating: 4.1, reviewCount: 96, phone: '+91 98765 43212',
    isOpen: true, currentNumber: 12, lastToken: 12,
    services: [
      { name: 'Haircut', price: 100, minutes: 15 },
      { name: 'Beard Trim', price: 50, minutes: 10 },
      { name: 'Head Massage', price: 150, minutes: 20 },
    ],
  },
  {
    id: 'classic-cuts', name: 'Classic Cuts', area: 'College Road',
    distanceKm: 1.6, rating: 4.8, reviewCount: 324, phone: '+91 98765 43213',
    isOpen: false, currentNumber: 0, lastToken: 0,
    services: [
      { name: 'Haircut', price: 180, minutes: 25 },
      { name: 'Beard Trim', price: 100, minutes: 10 },
      { name: 'Hair Spa', price: 599, minutes: 50 },
    ],
  },
  {
    id: 'smart-look', name: 'Smart Look Salon', area: 'Cinema Road',
    distanceKm: 2.1, rating: 4.4, reviewCount: 187, phone: '+91 98765 43214',
    isOpen: true, currentNumber: 5, lastToken: 9,
    services: [
      { name: 'Haircut', price: 140, minutes: 20 },
      { name: 'Beard Trim', price: 70, minutes: 10 },
      { name: 'Haircut + Beard', price: 190, minutes: 30 },
    ],
  },
  {
    id: 'golden-scissors', name: 'Golden Scissors', area: 'Old Town',
    distanceKm: 2.8, rating: 3.9, reviewCount: 74, phone: '+91 98765 43215',
    isOpen: false, currentNumber: 0, lastToken: 0,
    services: [
      { name: 'Haircut', price: 90, minutes: 15 },
      { name: 'Beard Trim', price: 50, minutes: 10 },
    ],
  },
];

let booking = null; // { salonId, serviceName, token }
let ratingGiven = false;
let selectedSalonId = null;
let selectedServiceName = null;
let panelSalonId = salons[0].id;

const $ = (id) => document.getElementById(id);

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

function showView(name) {
  for (const view of ['salons', 'detail', 'booking', 'panel']) {
    $('view-' + view).hidden = view !== name;
  }
  document.querySelectorAll('.tab').forEach((tab) => {
    tab.classList.toggle('active', tab.dataset.view === name);
  });
}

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
    return '<button class="card" type="button" data-salon="' + salon.id + '">' +
      '<div class="card-head"><h2>' + salon.name + '</h2>' + badge(salon) + '</div>' +
      '<div class="row"><span class="meta">' + salon.area + ' · ' +
        salon.distanceKm.toFixed(1) + ' km</span>' + ratingHtml(salon) + '</div>' +
      '<div class="row"><span>' + salon.phone + '</span>' +
        '<span class="price">From &#8377;' + cheapest + '</span></div>' +
      '<div class="queue">' + queueText(salon) + '</div>' +
      '</button>';
  }).join('');

  document.querySelectorAll('[data-salon]').forEach((el) => {
    el.addEventListener('click', () => openDetail(el.dataset.salon));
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

function openDetail(id) {
  selectedSalonId = id;
  const salon = salonById(id);
  selectedServiceName = salon.services[0].name;
  renderDetail();
  showView('detail');
}

function renderDetail() {
  const salon = salonById(selectedSalonId);
  if (!salon) return;
  $('detail').innerHTML =
    '<div class="card-head"><h1>' + salon.name + '</h1>' + badge(salon) + '</div>' +
    '<div class="row"><span class="meta">' + salon.area + ' · ' +
      salon.distanceKm.toFixed(1) + ' km</span>' + ratingHtml(salon) + '</div>' +
    '<p class="meta">Phone: <a href="tel:' + salon.phone.replace(/ /g, '') + '">' +
      salon.phone + '</a></p>' +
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
    '<button id="book" class="primary" type="button"' +
      (salon.isOpen ? '' : ' disabled') + '>' +
      (salon.isOpen ? 'Book my number' : 'Salon is closed') + '</button>' +
    '<p class="note">Pay at the salon. No advance payment.</p>';

  document.querySelectorAll('[data-service]').forEach((el) => {
    el.addEventListener('click', () => {
      selectedServiceName = el.dataset.service;
      renderDetail();
    });
  });
  const bookBtn = $('book');
  if (bookBtn) bookBtn.addEventListener('click', book);
}

function book() {
  const salon = salonById(selectedSalonId);
  if (!salon || !salon.isOpen) return;
  salon.lastToken += 1;
  if (salon.currentNumber === 0) salon.currentNumber = salon.lastToken;
  booking = {
    salonId: salon.id,
    serviceName: selectedServiceName,
    token: salon.lastToken,
  };
  ratingGiven = false;
  renderAll();
  showView('booking');
}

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
          '" aria-label="' + stars + ' stars">&#9734;</button>').join('') + '</div>');
  }

  el.innerHTML =
    '<div class="token-card">' +
      '<div class="salon">' + salon.name + '</div>' +
      '<div class="service-name">' + booking.serviceName + '</div>' +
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

function renderPanel() {
  const salon = salonById(panelSalonId);
  $('panel').innerHTML =
    '<div class="chips">' + salons.map((s) =>
      '<button class="chip' + (s.id === salon.id ? ' active' : '') +
      '" type="button" data-panel-salon="' + s.id + '">' + s.name + '</button>'
    ).join('') + '</div>' +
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
        : 'Tap NEXT when the current customer is done.') + '</p>';

  document.querySelectorAll('[data-panel-salon]').forEach((el) => {
    el.addEventListener('click', () => {
      panelSalonId = el.dataset.panelSalon;
      renderPanel();
    });
  });
  $('panel-open').addEventListener('change', (event) => {
    salon.isOpen = event.target.checked;
    if (!salon.isOpen) {
      salon.currentNumber = 0;
      salon.lastToken = 0;
    }
    renderAll();
  });
  const nextBtn = $('next');
  if (nextBtn) {
    nextBtn.addEventListener('click', () => {
      if (!salon.isOpen || queueEmpty(salon)) return;
      salon.currentNumber += 1;
      renderAll();
    });
  }
}

function renderAll() {
  renderList();
  if (selectedSalonId) renderDetail();
  renderBooking();
  renderPanel();
}

document.querySelectorAll('.tab').forEach((tab) => {
  tab.addEventListener('click', () => showView(tab.dataset.view));
});
$('search').addEventListener('input', renderList);
$('open-only').addEventListener('change', renderList);
$('back').addEventListener('click', () => showView('salons'));

renderAll();
