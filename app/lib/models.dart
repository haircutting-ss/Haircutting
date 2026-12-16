/// Tolerant JSON readers: the backend (or an old saved booking) may send
/// a number where a string is expected, "1" for a bool, etc. A hard
/// `as String?` cast throws on that and takes the whole list down, so
/// every fromJson below goes through these instead.
String _jsonString(Object? value, [String fallback = '']) =>
    value == null ? fallback : value.toString();

int _jsonInt(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _jsonDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

double? _jsonDoubleOrNull(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

bool _jsonBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    if (value.toLowerCase() == 'true' || value == '1') return true;
    if (value.toLowerCase() == 'false' || value == '0') return false;
  }
  return fallback;
}

List<Map<String, dynamic>> _jsonMapList(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
      .toList();
}

List<String> _jsonStringList(Object? value) {
  if (value is! List) return const [];
  return value.map((e) => e.toString()).toList();
}

/// "9:00 AM" / "09:00" / "21:30" -> minutes since midnight, null when
/// the text is not a time. The backend stores weekly_hours in 24-hour
/// HH:MM (and rejects AM/PM there), while the app shows AM/PM, so both
/// directions go through this.
int? timeToMinutes(String value) {
  final match = RegExp(
    r'^\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])?\s*$',
  ).firstMatch(value);
  if (match == null) return null;
  var hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  final suffix = match.group(3)?.toUpperCase();
  if (minute > 59) return null;
  if (suffix != null) {
    if (hour < 1 || hour > 12) return null;
    if (suffix == 'PM' && hour != 12) hour += 12;
    if (suffix == 'AM' && hour == 12) hour = 0;
  } else if (hour > 24 || (hour == 24 && minute != 0)) {
    return null;
  }
  return hour * 60 + minute;
}

/// Minutes since midnight -> backend HH:MM ("09:00", "21:30", "24:00").
String minutesToHhmm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Any accepted time text -> display form "9:00 AM". Unparseable text
/// is returned as-is so an odd backend value still shows something.
String displayTime(String value) {
  final minutes = timeToMinutes(value);
  if (minutes == null) return value;
  final hour24 = (minutes ~/ 60) % 24;
  final suffix = hour24 < 12 ? 'AM' : 'PM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:${(minutes % 60).toString().padLeft(2, '0')} $suffix';
}

/// True when closing is after midnight, e.g. open 6:00 PM, close
/// 2:00 AM. Equal open/close is NOT overnight (that would be 24h,
/// which the backend does not accept as a day's hours).
bool isOvernightHours(String open, String close) {
  final o = timeToMinutes(open);
  final c = timeToMinutes(close);
  return o != null && c != null && c < o;
}

/// "6:00 PM – 2:00 AM (next day)" / Hindi "(अगले दिन)" so a customer
/// never reads a night salon's close time as the same afternoon.
String hoursRangeText(String open, String close, {bool hindi = false}) {
  final base = '${displayTime(open)} – ${displayTime(close)}';
  if (!isOvernightHours(open, close)) return base;
  return hindi ? '$base (अगले दिन)' : '$base (next day)';
}

/// Coordinate guard: a backend value outside the valid range (or NaN)
/// becomes null instead of crashing the map with a bad LatLng.
double? _jsonCoordinate(Object? value, double limit) {
  final number = _jsonDoubleOrNull(value);
  if (number == null || !number.isFinite || number.abs() > limit) {
    return null;
  }
  return number;
}

/// Barber choice meaning "any barber — whoever is free first". Sent to
/// POST /api/bookings as-is; the backend auto-assigns the least busy
/// barber and returns the assigned name in the booking. Offline, the
/// local store picks the least busy barber itself.
const String anyBarber = 'any';

/// Legacy time-slot strings. Booking is token-based now and the form no
/// longer asks for a slot; kept only so old saved bookings still parse.
const List<String> bookingTimeSlots = [
  '10:00 AM',
  '11:00 AM',
  '12:00 PM',
  '2:00 PM',
  '4:00 PM',
  '6:00 PM',
];

/// Returns an error message when [value] is not a usable customer name,
/// otherwise null.
String? validateCustomerName(String value, {bool hindi = false}) {
  if (value.trim().isEmpty) {
    return hindi ? 'अपना नाम लिखो।' : 'Please enter your name.';
  }
  if (value.trim().length < 2) {
    return hindi ? 'पूरा नाम लिखो।' : 'Please enter your full name.';
  }
  return null;
}

/// Returns an error message when [value] is not a usable phone number,
/// otherwise null. Accepts numbers with spaces, dashes or a +91 prefix.
String? validateCustomerPhone(String value, {bool hindi = false}) {
  final digits = normalizeIndianPhone(value);
  if (digits.isEmpty) {
    return hindi ? 'अपना फ़ोन नंबर लिखो।' : 'Please enter your phone number.';
  }
  if (digits.length != 10) {
    return hindi
        ? 'सही 10 अंकों का मोबाइल नंबर लिखो।'
        : 'Please enter a valid 10-digit phone number.';
  }
  return null;
}

/// Digits only, with a leading 91 (country code) or 0 removed, so a valid
/// Indian mobile is exactly 10 digits. Returns '' for masked numbers.
String normalizeIndianPhone(String value) {
  if (value.contains('X') || value.contains('x')) return '';
  var digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}

/// wa.me-ready number (country code + 10 digits), '' when not usable.
String whatsappNumber(String value) {
  final digits = normalizeIndianPhone(value);
  return digits.length == 10 ? '91$digits' : '';
}

class SalonService {
  const SalonService({
    required this.name,
    required this.price,
    required this.minutes,
    this.active = true,
  });

  final String name;
  final int price;

  /// Duration in minutes. Backend key is 'duration_min'; old JSON used
  /// 'minutes', so both are read and both are written.
  final int minutes;
  int get durationMin => minutes;

  /// Owner can switch a service off without deleting it. Old backend
  /// JSON has no key, so the default is on.
  final bool active;

  SalonService copyWith({String? name, int? price, int? minutes, bool? active}) {
    return SalonService(
      name: name ?? this.name,
      price: price ?? this.price,
      minutes: minutes ?? this.minutes,
      active: active ?? this.active,
    );
  }

  factory SalonService.fromJson(Map<String, dynamic> json) {
    return SalonService(
      name: _jsonString(json['name']),
      price: _jsonInt(json['price']),
      minutes: _jsonInt(
        json['duration_min'] ?? json['minutes'] ?? json['duration'],
        20,
      ),
      active: _jsonBool(json['active'] ?? json['is_active'], true),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price,
    'minutes': minutes,
    'duration_min': minutes,
    'active': active,
  };
}

/// Salon offer, e.g. {title: 'Sunday offer', percent: 20}. Null on a
/// salon means no offer running.
class SalonOffer {
  const SalonOffer({required this.title, required this.percent});

  final String title;
  final int percent;

  Map<String, dynamic> toJson() => {'title': title, 'percent': percent};
}

SalonOffer? _parseOffer(Object? value) {
  if (value is! Map) return null;
  final map = value.map((k, v) => MapEntry(k.toString(), v));
  final percent = _jsonInt(map['percent'] ?? map['discount_percent']);
  if (percent <= 0) return null;
  return SalonOffer(
    title: _jsonString(map['title'] ?? map['name'], 'Offer'),
    percent: percent > 90 ? 90 : percent,
  );
}

/// One day's opening hours inside weekly_hours.
class DayHours {
  const DayHours({this.open = '9:00 AM', this.close = '9:00 PM', this.closed = false});

  final String open;
  final String close;
  final bool closed;

  bool get overnight => !closed && isOvernightHours(open, close);

  String text({bool hindi = false}) =>
      closed ? (hindi ? 'बंद' : 'Closed') : hoursRangeText(open, close, hindi: hindi);

  /// Backend weekly_hours wants 24-hour HH:MM; the fields above hold
  /// the AM/PM display form. Unparseable text is sent as-is and the
  /// backend answers 400, which the store surfaces as an error.
  Map<String, dynamic> toJson() => {
    'open': _hhmmOrRaw(open),
    'close': _hhmmOrRaw(close),
    'closed': closed,
  };

  static String _hhmmOrRaw(String value) {
    final minutes = timeToMinutes(value);
    return minutes == null ? value : minutesToHhmm(minutes);
  }
}

/// Week day keys used in weekly_hours, Monday first.
const List<String> weekDayKeys = [
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];

DayHours _parseDayHours(Object? value) {
  if (value is Map) {
    final map = value.map((k, v) => MapEntry(k.toString(), v));
    final closed =
        _jsonBool(map['closed'] ?? map['is_closed']) ||
        (map.containsKey('is_open') && !_jsonBool(map['is_open'], true));
    return DayHours(
      // Backend sends HH:MM; show AM/PM like the rest of the app.
      open: displayTime(
        _jsonString(map['open'] ?? map['open_time'], '9:00 AM'),
      ),
      close: displayTime(
        _jsonString(map['close'] ?? map['close_time'], '9:00 PM'),
      ),
      closed: closed,
    );
  }
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower.contains('closed') || lower.contains('band')) {
      return const DayHours(closed: true);
    }
    final parts = value.split(RegExp(r'[-–]'));
    if (parts.length == 2) {
      return DayHours(open: parts[0].trim(), close: parts[1].trim());
    }
  }
  return const DayHours();
}

/// weekly_hours may arrive as a map {mon: {...}, ...} or a list of
/// {day: 'mon', open: ..., close: ...}. Both become a day-keyed map;
/// anything else (old backend: key missing) becomes an empty map.
Map<String, DayHours> _parseWeeklyHours(Object? value) {
  final result = <String, DayHours>{};
  if (value is Map) {
    value.forEach((k, v) {
      final key = k.toString().toLowerCase();
      final short = key.length >= 3 ? key.substring(0, 3) : key;
      if (weekDayKeys.contains(short)) {
        result[short] = _parseDayHours(v);
      }
    });
  } else if (value is List) {
    for (final entry in value) {
      if (entry is Map) {
        final map = entry.map((k, v) => MapEntry(k.toString(), v));
        final day = _jsonString(map['day'] ?? map['weekday']).toLowerCase();
        final short = day.length >= 3 ? day.substring(0, 3) : day;
        if (weekDayKeys.contains(short)) {
          result[short] = _parseDayHours(map);
        }
      }
    }
  }
  return result;
}

/// Booking services may be a list of names or a list of {name: ...}.
List<String> _parseServiceNames(Object? value) {
  if (value is! List) return const [];
  final names = <String>[];
  for (final entry in value) {
    if (entry is Map) {
      final name = _jsonString(entry['name']);
      if (name.isNotEmpty) names.add(name);
    } else if (entry.toString().trim().isNotEmpty) {
      names.add(entry.toString());
    }
  }
  return names;
}

/// One barber's live queue, from salon.barber_queues in the API.
/// Empty list on a salon means: use the salon-level queue instead.
/// Backend semantics: now_serving is the token being served (null ->
/// 0 here), waiting is the count behind them, and next_token is the
/// FIRST WAITING token (null -> 0) — not the next token to issue,
/// which is salon-level (lastToken + 1) because tokens are salon-wide.
class BarberQueue {
  BarberQueue({
    required this.barber,
    required this.nowServing,
    required this.waiting,
    required this.nextToken,
  });

  final String barber;
  int nowServing;
  int waiting;
  int nextToken;

  factory BarberQueue.fromJson(Map<String, dynamic> json) {
    return BarberQueue(
      barber: _jsonString(json['barber']),
      nowServing: _jsonInt(json['now_serving']),
      waiting: _jsonInt(json['waiting']),
      nextToken: _jsonInt(json['next_token']),
    );
  }

  Map<String, dynamic> toJson() => {
    'barber': barber,
    'now_serving': nowServing,
    'waiting': waiting,
    'next_token': nextToken,
  };
}

/// One repeat-customer reminder from the owner report: last done visit
/// was 25+ days ago. The owner can WhatsApp them from the panel.
class RepeatReminder {
  const RepeatReminder({
    required this.name,
    required this.phone,
    required this.lastVisit,
    required this.daysAgo,
  });

  final String name;
  final String phone;
  final String lastVisit;
  final int daysAgo;

  factory RepeatReminder.fromJson(Map<String, dynamic> json) {
    return RepeatReminder(
      name: _jsonString(json['name']),
      phone: _jsonString(json['phone']),
      lastVisit: _jsonString(json['last_visit']),
      daysAgo: _jsonInt(json['days_ago']),
    );
  }
}

/// Owner report for today, from GET /api/salons/{id}/report. The
/// backend nests the numbers under 'today' and sends repeat reminders
/// beside them: {today: {total, done, no_show, cancelled,
/// estimated_earnings, busiest_hour, repeat_customers},
/// repeat_reminders: [{name, phone, last_visit, days_ago}]}.
/// A flat shape is also read, for older backends.
class SalonReport {
  const SalonReport({
    required this.total,
    required this.done,
    required this.noShow,
    required this.cancelled,
    required this.estimatedEarnings,
    required this.busiestHour,
    required this.repeatCustomers,
    this.repeatReminders = const [],
  });

  final int total;
  final int done;
  final int noShow;
  final int cancelled;
  final int estimatedEarnings;
  final String busiestHour;
  final int repeatCustomers;
  final List<RepeatReminder> repeatReminders;

  factory SalonReport.fromJson(Map<String, dynamic> json) {
    // Numbers live under 'today' on the current backend; reading only
    // the top level made every online report show zeros.
    final nested = json['today'];
    final source = nested is Map
        ? nested.map((k, v) => MapEntry(k.toString(), v))
        : json;
    int pick(List<String> keys) {
      for (final key in keys) {
        final value = source[key];
        if (value is num) return value.toInt();
      }
      return 0;
    }

    final busy = source['busiest_hour'] ?? source['busy_hour'];
    return SalonReport(
      total: pick(['total', 'total_today', 'today_total', 'bookings']),
      done: pick(['done', 'completed']),
      noShow: pick(['no_show', 'no-show', 'noshow']),
      cancelled: pick(['cancelled', 'canceled']),
      estimatedEarnings: pick([
        'estimated_earnings',
        'earnings',
        'estimated_income',
        'income',
      ]),
      // Backend sends the hour as a number (17); show "5 PM".
      busiestHour: busy is num
          ? displayTime('${busy.toInt()}:00').replaceAll(':00', '')
          : (busy == null ? '—' : busy.toString()),
      repeatCustomers: pick(['repeat_customers', 'repeat', 'repeats']),
      repeatReminders: _jsonMapList(
        json['repeat_reminders'] ?? json['repeatReminders'],
      ).map(RepeatReminder.fromJson).toList(),
    );
  }
}

class Salon {
  Salon({
    required this.id,
    required this.name,
    required this.area,
    this.city = '',
    required this.distanceKm,
    required this.rating,
    required this.reviewCount,
    required this.phone,
    required this.isOpen,
    this.manualIsOpen,
    required this.currentNumber,
    required this.lastToken,
    required this.services,
    this.photoUrl = '',
    this.openTime = '9:00 AM',
    this.closeTime = '9:00 PM',
    this.barbers = const [],
    this.latitude,
    this.longitude,
    this.upiId = '',
    this.whatsapp = '',
    this.barberQueues = const [],
    this.gallery = const [],
    this.amenities = const [],
    this.languages = const [],
    this.offer,
    this.weeklyHours = const {},
    this.holidays = const [],
    this.queuePaused = false,
    this.verified = false,
  });

  final String id;
  /// Mutable so a server refresh (owner renamed the salon on the
  /// website) updates open screens too.
  String name;

  /// Neighbourhood / road inside the city. Mutable so the owner panel
  /// can correct it; old backend JSON may not send it ('' then).
  String area;

  /// City the salon is in (backend key 'city'). '' when unknown — old
  /// JSON without the key must still parse, hence the '' default.
  String city;

  /// Sample distance in km, used when the user's real location is not
  /// available (permission denied or unavailable).
  final double distanceKm;
  double rating;
  int reviewCount;
  String phone;

  /// Effective open state: manual switch AND not a holiday AND inside
  /// weekly hours (the backend computes this as `is_open`).
  bool isOpen;

  /// The owner's own open/closed switch (backend `manual_is_open`).
  /// Null on old JSON / demo data, where [isOpen] is the switch.
  /// The owner-panel toggle must use this, not [isOpen]: on a holiday
  /// or outside hours the salon reads closed even though the owner's
  /// switch is on, and toggling from the effective value would send
  /// the wrong `is_open` to the backend.
  bool? manualIsOpen;

  /// What the owner-panel switch shows / flips.
  bool get manualOpen => manualIsOpen ?? isOpen;

  /// Token number being served right now. 0 means nobody is being served.
  int currentNumber;

  /// Last token number issued for today.
  int lastToken;

  List<SalonService> services;

  /// Photo URL, or a data URI (data:image/jpeg;base64,...) when the owner
  /// uploaded a photo through the backend. Empty for the sample salons —
  /// the UI shows a gradient cover with the salon's initial instead.
  /// Mutable so the owner panel can change it.
  String photoUrl;

  String openTime;
  String closeTime;

  /// Barbers working at this salon. A customer picks one when booking.
  List<String> barbers;

  /// Approximate sample coordinates (small-town area). Marked sample in
  /// data.dart; used for GPS distance and the Directions link. Mutable so
  /// the owner can set the real shop location from the panel.
  double? latitude;
  double? longitude;

  /// UPI ID for the optional advance. Empty means pay-at-salon only.
  String upiId;

  /// WhatsApp number for the salon. Falls back to [phone] in the UI.
  String whatsapp;

  /// Per-barber queues from the backend; empty = salon-level queue only.
  List<BarberQueue> barberQueues;

  /// Extra salon photo URLs (gallery strip on the detail page).
  List<String> gallery;

  /// Facilities, e.g. ['AC', 'Parking', 'UPI'] — shown as chips.
  List<String> amenities;

  /// Languages spoken at the salon, e.g. ['Hindi', 'English'].
  List<String> languages;

  /// Running offer, null when none.
  SalonOffer? offer;

  /// Day-keyed opening hours (see [weekDayKeys]); empty = use
  /// [openTime]/[closeTime] for every day (old backend).
  Map<String, DayHours> weeklyHours;

  /// Holiday dates as 'YYYY-MM-DD' strings; booking is off that day.
  List<String> holidays;

  /// Owner paused new tokens for a while (salon stays open).
  bool queuePaused;

  /// Verified badge is shown only when this is true.
  bool verified;

  /// Services a customer can book right now (switched on).
  List<SalonService> get activeServices =>
      services.where((s) => s.active).toList();

  int get offerPercent => offer?.percent ?? 0;

  /// Price after the running offer (rounded to whole rupees).
  int priceAfterOffer(int total) {
    if (offerPercent <= 0) return total;
    return (total * (100 - offerPercent) / 100).round();
  }

  bool get isHolidayToday {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return holidays.contains(today);
  }

  /// Today's hours from weekly_hours, null when not set / closed today.
  DayHours? get todayHours {
    if (weeklyHours.isEmpty) return null;
    return weeklyHours[weekDayKeys[DateTime.now().weekday - 1]];
  }

  BarberQueue? queueForBarber(String barber) {
    for (final queue in barberQueues) {
      if (queue.barber == barber) return queue;
    }
    return null;
  }

  /// People still waiting. When somebody is being served
  /// (currentNumber > 0) that person is not counted; when nobody is
  /// serving yet (currentNumber == 0, e.g. the day's first bookings
  /// on a fresh backend salon) every issued token is waiting.
  int get waiting {
    if (!isOpen) return 0;
    final count = lastToken - currentNumber;
    return count < 0 ? 0 : count;
  }

  /// No token can be called next. A queue whose first customer has
  /// not been called yet (currentNumber == 0, lastToken > 0) is NOT
  /// empty — NEXT must stay tappable to start serving.
  bool get queueEmpty =>
      !isOpen || lastToken == 0 || currentNumber > lastToken;

  int get cheapestPrice {
    final pool = activeServices.isNotEmpty ? activeServices : services;
    if (pool.isEmpty) return 0;
    return pool.map((s) => s.price).reduce((a, b) => a < b ? a : b);
  }

  String get hoursText => hoursRangeText(openTime, closeTime);

  String hoursTextFor({bool hindi = false}) =>
      hoursRangeText(openTime, closeTime, hindi: hindi);

  bool get overnight => isOvernightHours(openTime, closeTime);

  /// Number the customer WhatsApp button opens: the salon's own
  /// WhatsApp number when set, otherwise its phone.
  String get whatsappOrPhone =>
      whatsapp.trim().isNotEmpty ? whatsapp.trim() : phone;

  /// "Station Road, Aurangabad" — whichever parts are known.
  String get placeText =>
      [area, city].where((part) => part.trim().isNotEmpty).join(', ');

  factory Salon.fromJson(Map<String, dynamic> json) {
    return Salon(
      id: _jsonString(json['id']),
      name: _jsonString(json['name']),
      area: _jsonString(json['area']),
      city: _jsonString(json['city']),
      distanceKm: _jsonDouble(json['distance_km']),
      rating: _jsonDouble(json['rating']),
      reviewCount: _jsonInt(json['review_count']),
      phone: _jsonString(json['phone']),
      isOpen: _jsonBool(json['is_open'], true),
      manualIsOpen: json.containsKey('manual_is_open')
          ? _jsonBool(json['manual_is_open'], true)
          : null,
      currentNumber: _jsonInt(json['current_number']),
      lastToken: _jsonInt(json['last_token']),
      services: _jsonMapList(json['services'])
          .map(SalonService.fromJson)
          .toList(),
      photoUrl: _jsonString(json['photo_url']),
      // Backend key is opening_time/closing_time; open_time is the
      // older alias. Reading only the alias pinned every online
      // salon to the 9 AM - 9 PM fallback.
      openTime: displayTime(
        _jsonString(json['opening_time'] ?? json['open_time'], '9:00 AM'),
      ),
      closeTime: displayTime(
        _jsonString(json['closing_time'] ?? json['close_time'], '9:00 PM'),
      ),
      barbers: _jsonStringList(json['barbers']),
      latitude: _jsonCoordinate(json['latitude'], 90),
      longitude: _jsonCoordinate(json['longitude'], 180),
      upiId: _jsonString(json['upi_id']),
      whatsapp: _jsonString(
        json['whatsapp'] ?? json['whatsapp_number'],
      ),
      barberQueues: _jsonMapList(json['barber_queues'])
          .map(BarberQueue.fromJson)
          .toList(),
      gallery: _jsonStringList(json['gallery'])
          .where((url) => url.trim().isNotEmpty)
          .toList(),
      amenities: _jsonStringList(json['amenities']),
      languages: _jsonStringList(json['languages']),
      offer: _parseOffer(json['offer']),
      weeklyHours: _parseWeeklyHours(json['weekly_hours']),
      holidays: _jsonStringList(json['holidays']),
      queuePaused: _jsonBool(json['queue_paused']),
      verified: _jsonBool(json['verified'] ?? json['is_verified']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'area': area,
    'city': city,
    'distance_km': distanceKm,
    'rating': rating,
    'review_count': reviewCount,
    'phone': phone,
    'is_open': isOpen,
    'manual_is_open': manualOpen,
    'current_number': currentNumber,
    'last_token': lastToken,
    'services': services.map((s) => s.toJson()).toList(),
    'photo_url': photoUrl,
    'opening_time': openTime,
    'closing_time': closeTime,
    'open_time': openTime,
    'close_time': closeTime,
    'barbers': barbers,
    'latitude': latitude,
    'longitude': longitude,
    'upi_id': upiId,
    'whatsapp': whatsapp,
    'barber_queues': barberQueues.map((q) => q.toJson()).toList(),
    'gallery': gallery,
    'amenities': amenities,
    'languages': languages,
    'offer': offer?.toJson(),
    'weekly_hours': weeklyHours.map((k, v) => MapEntry(k, v.toJson())),
    'holidays': holidays,
    'queue_paused': queuePaused,
    'verified': verified,
  };
}

class Booking {
  const Booking({
    this.id = '',
    required this.salonId,
    required this.serviceName,
    required this.token,
    this.customerName = '',
    this.customerPhone = '',
    this.barber = '',
    this.timeSlot = '',
    this.status = 'waiting',
    this.autoAssigned = false,
    this.services = const [],
    this.note = '',
    this.styleLink = '',
    this.totalPrice = 0,
    this.estMinutes = 0,
    this.proofCode = '',
    this.cancelReason = '',
    this.createdAt = '',
    this.salonName = '',
    this.isWalkIn = false,
  });

  /// Server id when the booking came from the backend, '' for local demo.
  final String id;
  final String salonId;

  /// First / joined service name, kept for old saved bookings and lists.
  final String serviceName;
  final int token;
  final String customerName;
  final String customerPhone;
  final String barber;
  final String timeSlot;

  /// waiting, done, skipped, no-show or cancelled.
  final String status;

  /// True when the customer picked "any barber" and [barber] was assigned
  /// automatically (by the backend, or locally in demo mode).
  final bool autoAssigned;

  /// All chosen services (multi-service booking). Empty on old bookings,
  /// where [serviceName] alone describes the booking.
  final List<String> services;

  /// Customer note for the barber, e.g. "side short rakho".
  final String note;

  /// Link to a style photo the customer wants copied.
  final String styleLink;

  /// Total price in rupees after any offer. 0 = unknown (old booking).
  final int totalPrice;

  /// Estimated minutes for all chosen services together.
  final int estMinutes;

  /// Short code shown on the token; the salon asks for it at the chair
  /// so nobody else takes the number. '' when the backend sent none.
  final String proofCode;

  /// Why the customer cancelled, '' when not cancelled / not given.
  final String cancelReason;

  /// Booking date/time as sent by the backend (history list), '' locally
  /// until the store stamps it.
  final String createdAt;

  /// Salon name denormalised by the history endpoint, '' otherwise.
  final String salonName;

  /// True when the owner added this customer at the shop (walk-in).
  final bool isWalkIn;

  String get serviceLabel =>
      services.isNotEmpty ? services.join(' + ') : serviceName;

  Booking copyWith({
    String? status,
    String? barber,
    bool? autoAssigned,
    List<String>? services,
    String? note,
    String? styleLink,
    int? totalPrice,
    int? estMinutes,
    String? proofCode,
    String? cancelReason,
    String? createdAt,
    String? salonName,
    bool? isWalkIn,
  }) {
    return Booking(
      id: id,
      salonId: salonId,
      serviceName: serviceName,
      token: token,
      customerName: customerName,
      customerPhone: customerPhone,
      barber: barber ?? this.barber,
      timeSlot: timeSlot,
      status: status ?? this.status,
      autoAssigned: autoAssigned ?? this.autoAssigned,
      services: services ?? this.services,
      note: note ?? this.note,
      styleLink: styleLink ?? this.styleLink,
      totalPrice: totalPrice ?? this.totalPrice,
      estMinutes: estMinutes ?? this.estMinutes,
      proofCode: proofCode ?? this.proofCode,
      cancelReason: cancelReason ?? this.cancelReason,
      createdAt: createdAt ?? this.createdAt,
      salonName: salonName ?? this.salonName,
      isWalkIn: isWalkIn ?? this.isWalkIn,
    );
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    // The assigned barber normally comes back in 'barber'; accept
    // 'assigned_barber' too so the name shows either way.
    final rawBarber = _jsonString(json['barber']);
    final barber = (rawBarber.isEmpty || rawBarber == anyBarber)
        ? _jsonString(json['assigned_barber'], rawBarber)
        : rawBarber;
    final services = _parseServiceNames(json['services']);
    var serviceName = _jsonString(json['service_name'] ?? json['service']);
    if (serviceName.isEmpty && services.isNotEmpty) {
      serviceName = services.join(' + ');
    }
    return Booking(
      id: _jsonString(json['id']),
      salonId: _jsonString(json['salon_id']),
      serviceName: serviceName,
      // Backend sends both 'token' and the DB name 'token_number'.
      token: _jsonInt(json['token'] ?? json['token_number']),
      customerName: _jsonString(json['customer_name'] ?? json['name']),
      customerPhone: _jsonString(json['customer_phone'] ?? json['phone']),
      barber: barber,
      timeSlot: _jsonString(json['time_slot']),
      // Backend statuses: waiting / serving / done / skipped /
      // no_show / cancelled. Normalise the underscore form (and the
      // old 'served') so every UI check uses one spelling.
      status: switch (_jsonString(json['status'], 'waiting')) {
        'no_show' => 'no-show',
        'served' => 'done',
        final other => other,
      },
      autoAssigned: _jsonBool(json['auto_assigned']),
      services: services,
      note: _jsonString(json['note']),
      styleLink: _jsonString(json['style_link'] ?? json['style_url']),
      totalPrice: _jsonInt(
        json['total_price'] ?? json['price'] ?? json['amount'],
      ),
      estMinutes: _jsonInt(
        json['est_minutes'] ?? json['estimated_minutes'] ?? json['duration_min'],
      ),
      proofCode: _jsonString(json['proof_code'] ?? json['proofCode']),
      cancelReason: _jsonString(
        json['cancel_reason'] ?? json['cancellation_reason'],
      ),
      createdAt: _jsonString(json['created_at'] ?? json['date']),
      salonName: _jsonString(json['salon_name']),
      // Backend source is 'walk_in' (underscore); 'walk-in' was the
      // app's guess, so online walk-ins never showed the label.
      isWalkIn:
          _jsonBool(json['is_walk_in'] ?? json['walk_in']) ||
          _jsonString(json['source']) == 'walk_in' ||
          _jsonString(json['source']) == 'walk-in',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'salon_id': salonId,
    'salon_name': salonName,
    'service_name': serviceName,
    'services': services,
    'token': token,
    'customer_name': customerName,
    'customer_phone': customerPhone,
    'barber': barber,
    'time_slot': timeSlot,
    'status': status,
    'auto_assigned': autoAssigned,
    'note': note,
    'style_link': styleLink,
    'total_price': totalPrice,
    'est_minutes': estMinutes,
    'proof_code': proofCode,
    'cancel_reason': cancelReason,
    'created_at': createdAt,
    'is_walk_in': isWalkIn,
  };
}

class Review {
  const Review({
    this.id = '',
    required this.name,
    required this.stars,
    required this.text,
    this.barber = '',
    this.barberStars = 0,
    this.ownerReply = '',
  });

  /// Server id, needed for the owner-reply endpoint. '' in demo mode
  /// until the store stamps a local id.
  final String id;
  final String name;
  final int stars;
  final String text;

  /// Barber who served this customer, when known.
  final String barber;

  /// Separate rating for the barber (1-5); 0 = not rated.
  final int barberStars;

  /// Owner's reply shown under the review, '' when none.
  final String ownerReply;

  Review copyWith({String? ownerReply}) {
    return Review(
      id: id,
      name: name,
      stars: stars,
      text: text,
      barber: barber,
      barberStars: barberStars,
      ownerReply: ownerReply ?? this.ownerReply,
    );
  }

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      id: _jsonString(json['id']),
      name: _jsonString(json['name'] ?? json['customer_name']),
      stars: _jsonInt(json['stars'] ?? json['rating'], 5),
      text: _jsonString(json['text'] ?? json['review']),
      // Backend may name it barber, barber_name or assigned_barber
      // depending on the endpoint; show whichever arrives.
      barber: _jsonString(
        json['barber'] ?? json['barber_name'] ?? json['assigned_barber'],
      ),
      barberStars: _jsonInt(json['barber_stars'] ?? json['barber_rating']),
      ownerReply: _jsonString(
        json['owner_reply'] ?? json['reply'] ?? json['owner_response'],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'stars': stars,
    'text': text,
    'barber': barber,
    'barber_stars': barberStars,
    'owner_reply': ownerReply,
  };
}

/// Customer account (mobile + password, no OTP/Google). Returned by
/// POST /api/accounts/register|login and GET /api/accounts/me as
/// {id, name, phone}; the id may arrive as a number or a string.
class CustomerAccount {
  const CustomerAccount({
    required this.id,
    required this.name,
    required this.phone,
  });

  final String id;
  final String name;
  final String phone;

  factory CustomerAccount.fromJson(Map<String, dynamic> json) {
    return CustomerAccount(
      id: _jsonString(json['id']),
      name: _jsonString(json['name']),
      phone: _jsonString(json['phone']),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone};
}
