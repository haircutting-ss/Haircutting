import 'models.dart';

/// Sample demo data. This is not real salon data yet — a backend with real
/// salons, real location and live updates is the next step.
///
/// Every sample salon is in Aurangabad (city field) with its own area.
/// The latitude/longitude values below are APPROXIMATE SAMPLE coordinates
/// around Aurangabad, Bihar (a small town), used for GPS distance and the
/// Directions link until real salon locations come from the backend.
List<Salon> sampleSalons() {
  return [
    Salon(
      id: 'royal-look',
      name: 'Royal Look Salon',
      area: 'Station Road',
      city: 'Aurangabad',
      distanceKm: 0.4,
      rating: 4.6,
      reviewCount: 212,
      phone: '+91 98765 43210',
      isOpen: true,
      currentNumber: 7,
      lastToken: 11,
      photoUrl: '',
      openTime: '9:00 AM',
      closeTime: '9:00 PM',
      barbers: const ['Ramesh', 'Suresh', 'Amit'],
      // Demo per-barber queues so the barber-wise UI is visible offline.
      barberQueues: [
        BarberQueue(barber: 'Ramesh', nowServing: 7, waiting: 2, nextToken: 12),
        BarberQueue(barber: 'Suresh', nowServing: 7, waiting: 1, nextToken: 12),
        BarberQueue(barber: 'Amit', nowServing: 7, waiting: 1, nextToken: 12),
      ],
      latitude: 24.7521,
      longitude: 84.3743,
      upiId: '',
      verified: false,
      offer: const SalonOffer(title: 'Weekday offer', percent: 10),
      amenities: const ['AC', 'Parking', 'UPI', 'Waiting chair'],
      languages: const ['Hindi', 'English', 'Magahi'],
      weeklyHours: const {
        'mon': DayHours(open: '9:00 AM', close: '9:00 PM'),
        'tue': DayHours(open: '9:00 AM', close: '9:00 PM'),
        'wed': DayHours(open: '9:00 AM', close: '9:00 PM'),
        'thu': DayHours(open: '9:00 AM', close: '9:00 PM'),
        'fri': DayHours(open: '9:00 AM', close: '9:00 PM'),
        'sat': DayHours(open: '9:00 AM', close: '9:30 PM'),
        'sun': DayHours(open: '10:00 AM', close: '2:00 PM'),
      },
      services: const [
        SalonService(name: 'Haircut', price: 150, minutes: 20),
        SalonService(name: 'Beard Trim', price: 80, minutes: 10),
        SalonService(name: 'Haircut + Beard', price: 200, minutes: 30),
        SalonService(name: 'Hair Colour', price: 499, minutes: 45),
        // Switched off by the owner: shown greyed, cannot be booked.
        SalonService(name: 'Hair Spa', price: 599, minutes: 50, active: false),
      ],
    ),
    Salon(
      id: 'style-point',
      name: 'Style Point',
      area: 'Main Market',
      city: 'Aurangabad',
      distanceKm: 0.8,
      rating: 4.3,
      reviewCount: 148,
      phone: '+91 98765 43211',
      isOpen: true,
      currentNumber: 3,
      lastToken: 5,
      photoUrl: '',
      openTime: '9:00 AM',
      closeTime: '9:00 PM',
      barbers: const ['Vikash', 'Rohit'],
      latitude: 24.7502,
      longitude: 84.3711,
      upiId: '',
      amenities: const ['AC', 'UPI'],
      languages: const ['Hindi', 'English'],
      services: const [
        SalonService(name: 'Haircut', price: 120, minutes: 20),
        SalonService(name: 'Beard Trim', price: 60, minutes: 10),
        SalonService(name: 'Facial', price: 399, minutes: 40),
      ],
    ),
    Salon(
      id: 'new-fashion',
      name: 'New Fashion Hair Dresser',
      area: 'Bus Stand Road',
      city: 'Aurangabad',
      distanceKm: 1.2,
      rating: 4.1,
      reviewCount: 96,
      phone: '+91 98765 43212',
      isOpen: true,
      currentNumber: 12,
      lastToken: 12,
      photoUrl: '',
      openTime: '9:00 AM',
      closeTime: '9:00 PM',
      barbers: const ['Deepak', 'Manoj', 'Karan'],
      latitude: 24.7550,
      longitude: 84.3780,
      upiId: '',
      services: const [
        SalonService(name: 'Haircut', price: 100, minutes: 15),
        SalonService(name: 'Beard Trim', price: 50, minutes: 10),
        SalonService(name: 'Head Massage', price: 150, minutes: 20),
      ],
    ),
    Salon(
      id: 'classic-cuts',
      name: 'Classic Cuts',
      area: 'College Road',
      city: 'Aurangabad',
      distanceKm: 1.6,
      rating: 4.8,
      reviewCount: 324,
      phone: '+91 98765 43213',
      isOpen: false,
      currentNumber: 0,
      lastToken: 0,
      photoUrl: '',
      openTime: '9:00 AM',
      closeTime: '9:00 PM',
      barbers: const ['Sanjay', 'Pankaj'],
      latitude: 24.7480,
      longitude: 84.3690,
      upiId: '',
      verified: false,
      amenities: const ['Parking', 'UPI'],
      languages: const ['Hindi'],
      services: const [
        SalonService(name: 'Haircut', price: 180, minutes: 25),
        SalonService(name: 'Beard Trim', price: 100, minutes: 10),
        SalonService(name: 'Hair Spa', price: 599, minutes: 50),
      ],
    ),
    Salon(
      id: 'smart-look',
      name: 'Smart Look Salon',
      area: 'Cinema Road',
      city: 'Aurangabad',
      distanceKm: 2.1,
      rating: 4.4,
      reviewCount: 187,
      phone: '+91 98765 43214',
      isOpen: true,
      currentNumber: 5,
      lastToken: 9,
      photoUrl: '',
      openTime: '9:00 AM',
      closeTime: '9:00 PM',
      barbers: const ['Arun', 'Nitesh'],
      latitude: 24.7530,
      longitude: 84.3800,
      upiId: '',
      services: const [
        SalonService(name: 'Haircut', price: 140, minutes: 20),
        SalonService(name: 'Beard Trim', price: 70, minutes: 10),
        SalonService(name: 'Haircut + Beard', price: 190, minutes: 30),
      ],
    ),
    Salon(
      id: 'golden-scissors',
      name: 'Golden Scissors',
      area: 'Old Town',
      city: 'Aurangabad',
      distanceKm: 2.8,
      rating: 3.9,
      reviewCount: 74,
      phone: '+91 98765 43215',
      isOpen: false,
      currentNumber: 0,
      lastToken: 0,
      photoUrl: '',
      openTime: '10:00 AM',
      closeTime: '8:00 PM',
      barbers: const ['Raju', 'Chotu'],
      latitude: 24.7460,
      longitude: 84.3660,
      upiId: '',
      services: const [
        SalonService(name: 'Haircut', price: 90, minutes: 15),
        SalonService(name: 'Beard Trim', price: 50, minutes: 10),
      ],
    ),
  ];
}

/// A few sample written reviews shown on the salon detail page in demo mode.
Map<String, List<Review>> sampleReviews() {
  return {
    'royal-look': const [
      Review(
        id: 'demo-review-1',
        name: 'Rahul',
        stars: 5,
        text: 'Best haircut in the area. Ramesh knows exactly what suits you.',
        barber: 'Ramesh',
        barberStars: 5,
        ownerReply: 'Dhanyavaad Rahul ji, phir aaiye!',
      ),
      Review(
        id: 'demo-review-2',
        name: 'Ankit',
        stars: 4,
        text: 'Good service, a little waiting on Sundays but worth it.',
        barber: 'Suresh',
        barberStars: 4,
      ),
    ],
    'style-point': const [
      Review(
        id: 'demo-review-3',
        name: 'Vivek',
        stars: 5,
        text: 'Clean shop and quick beard trim. Fair price.',
      ),
    ],
    'new-fashion': const [
      Review(
        id: 'demo-review-4',
        name: 'Saurabh',
        stars: 4,
        text: 'Head massage is very relaxing. Will come again.',
      ),
    ],
    'classic-cuts': const [
      Review(
        id: 'demo-review-5',
        name: 'Mohit',
        stars: 5,
        text: 'Old style barber, very careful work. Best hair spa here.',
      ),
    ],
    'smart-look': const [
      Review(
        id: 'demo-review-6',
        name: 'Kunal',
        stars: 4,
        text: 'Good haircut, staff is friendly.',
      ),
    ],
    'golden-scissors': const [
      Review(
        id: 'demo-review-7',
        name: 'Aman',
        stars: 4,
        text: 'Cheap and decent haircut for daily use.',
      ),
    ],
  };
}

/// Demo names used to fill the queue of already-waiting customers in the
/// local demo store, so the owner panel has a booking list to show.
const List<String> demoCustomerNames = [
  'Rahul',
  'Amit',
  'Vikash',
  'Rohit',
  'Deepak',
  'Sanjay',
  'Kunal',
  'Ankit',
  'Mohit',
  'Saurabh',
];
