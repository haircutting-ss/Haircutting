import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'store.dart';

const ink = Color(0xFF1C2321);
const copper = Color(0xFF9A6B3F);
const cream = Color(0xFFFAF7F2);

class OpenBadge extends StatelessWidget {
  const OpenBadge({super.key, required this.isOpen});

  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final color = isOpen ? const Color(0xFF1E7A46) : const Color(0xFFB3261E);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            isOpen ? 'Open' : 'Closed',
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Round salon photo. Sample salons have no photo, so a tasteful coloured
/// circle with the salon's initial is shown instead. No AI images are used.
class SalonAvatar extends StatelessWidget {
  const SalonAvatar({super.key, required this.salon, this.radius = 26});

  final Salon salon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (salon.photoUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          salon.photoUrl,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _InitialCircle(salon: salon, radius: radius),
        ),
      );
    }
    return _InitialCircle(salon: salon, radius: radius);
  }
}

class _InitialCircle extends StatelessWidget {
  const _InitialCircle({required this.salon, required this.radius});

  final Salon salon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initial = salon.name.isNotEmpty ? salon.name[0] : 'H';
    return CircleAvatar(
      radius: radius,
      backgroundColor: copper.withValues(alpha: 0.15),
      child: Text(
        initial,
        style: TextStyle(
          color: copper,
          fontSize: radius * 0.9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class RatingText extends StatelessWidget {
  const RatingText({super.key, required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star, size: 18, color: Color(0xFFE3A008)),
        const SizedBox(width: 4),
        Text(
          '${salon.rating.toStringAsFixed(1)} (${salon.reviewCount})',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

String queueText(Salon salon) {
  if (!salon.isOpen) return 'Closed now';
  if (salon.queueEmpty) return 'No one waiting — walk in';
  return 'Now serving ${salon.currentNumber} · ${salon.waiting} waiting';
}

/// Opens Google Maps directions to the salon. Shows a message when the
/// salon has no coordinates or Maps cannot be opened.
Future<void> openDirections(BuildContext context, Salon salon) async {
  final lat = salon.latitude;
  final lng = salon.longitude;
  if (lat == null || lng == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No location saved for this salon.')),
    );
    return;
  }
  final uri = Uri.parse(
    'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
  );
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Maps.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Maps.')),
      );
    }
  }
}

class SalonListScreen extends StatefulWidget {
  const SalonListScreen({
    super.key,
    required this.store,
    required this.onBooked,
  });

  final HaircuttingStore store;
  final VoidCallback onBooked;

  @override
  State<SalonListScreen> createState() => _SalonListScreenState();
}

class _SalonListScreenState extends State<SalonListScreen> {
  String _query = '';
  bool _openOnly = false;

  @override
  void initState() {
    super.initState();
    // Ask for location once so distances are real GPS distances when the
    // user allows it. Denied permission just keeps the sample distances.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.store.refreshLocation(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salons = widget.store.salons.where((salon) {
          if (_openOnly && !salon.isOpen) return false;
          final q = _query.trim().toLowerCase();
          if (q.isEmpty) return true;
          return salon.name.toLowerCase().contains(q) ||
              salon.area.toLowerCase().contains(q) ||
              salon.services.any((s) => s.name.toLowerCase().contains(q));
        }).toList()
          ..sort(
            (a, b) => widget.store
                .distanceKmTo(a)
                .compareTo(widget.store.distanceKmTo(b)),
          );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const Text(
              'Nearby salons',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Book your number and watch it live. No waiting at the salon.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search salon, area or service',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Open only'),
              value: _openOnly,
              onChanged: (value) => setState(() => _openOnly = value),
            ),
            if (salons.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: Text('No salon found.')),
              ),
            for (final salon in salons)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFE7DFD3)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SalonDetailScreen(
                          store: widget.store,
                          salon: salon,
                          onBooked: widget.onBooked,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SalonAvatar(salon: salon),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                salon.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            OpenBadge(isOpen: salon.isOpen),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${salon.area} · ${widget.store.distanceKmTo(salon).toStringAsFixed(1)} km',
                              style: const TextStyle(color: Colors.black54),
                            ),
                            const Spacer(),
                            RatingText(salon: salon),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_outlined,
                              size: 16,
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              salon.hoursText,
                              style: const TextStyle(color: Colors.black54),
                            ),
                            const Spacer(),
                            Text(
                              'From ₹${salon.cheapestPrice}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: copper,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.phone_outlined,
                              size: 16,
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 4),
                            Text(salon.phone),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: cream,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            queueText(salon),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class SalonDetailScreen extends StatefulWidget {
  const SalonDetailScreen({
    super.key,
    required this.store,
    required this.salon,
    required this.onBooked,
  });

  final HaircuttingStore store;
  final Salon salon;
  final VoidCallback onBooked;

  @override
  State<SalonDetailScreen> createState() => _SalonDetailScreenState();
}

class _SalonDetailScreenState extends State<SalonDetailScreen> {
  SalonService? _selected;
  String? _barber;
  String? _slot;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _reviewNameController = TextEditingController();
  final _reviewTextController = TextEditingController();
  int _reviewStars = 5;
  String? _formError;
  bool _booking = false;
  bool _reviewPosted = false;

  @override
  void initState() {
    super.initState();
    widget.store.loadReviews(widget.salon);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _reviewNameController.dispose();
    _reviewTextController.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    final nameError = validateCustomerName(_nameController.text);
    final phoneError = validateCustomerPhone(_phoneController.text);
    final error = nameError ?? phoneError;
    if (error != null) {
      setState(() => _formError = error);
      return;
    }
    setState(() {
      _formError = null;
      _booking = true;
    });
    final booking = await widget.store.bookOnline(
      widget.salon,
      _selected!,
      customerName: _nameController.text,
      customerPhone: _phoneController.text,
      barber: _barber ?? '',
      timeSlot: _slot ?? '',
    );
    if (!mounted) return;
    setState(() => _booking = false);
    if (booking == null) {
      setState(() => _formError = 'This salon is closed right now.');
      return;
    }
    Navigator.of(context).pop();
    widget.onBooked();
  }

  Future<void> _postReview() async {
    final text = _reviewTextController.text.trim();
    if (text.isEmpty) {
      setState(() => _formError = 'Please write your review first.');
      return;
    }
    await widget.store.postReview(
      widget.salon,
      stars: _reviewStars,
      text: text,
      name: _reviewNameController.text,
    );
    if (!mounted) return;
    setState(() {
      _reviewPosted = true;
      _reviewTextController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salon = widget.salon;
        _selected ??= salon.services.first;
        _barber ??= salon.barbers.isNotEmpty ? salon.barbers.first : '';
        _slot ??= bookingTimeSlots.first;
        final reviews = widget.store.reviewsFor(salon);

        return Scaffold(
          appBar: AppBar(title: Text(salon.name)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  SalonAvatar(salon: salon, radius: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RatingText(salon: salon),
                        const SizedBox(height: 4),
                        Text(
                          '${salon.area} · ${widget.store.distanceKmTo(salon).toStringAsFixed(1)} km',
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  OpenBadge(isOpen: salon.isOpen),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.schedule_outlined, size: 18),
                  const SizedBox(width: 6),
                  Text('Open ${salon.hoursText}'),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 18),
                  const SizedBox(width: 6),
                  SelectableText(salon.phone),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => openDirections(context, salon),
                    icon: const Icon(Icons.directions_outlined, size: 18),
                    label: const Text('Directions'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _QueueStat(
                      label: 'Now serving',
                      value: salon.queueEmpty ? '—' : '${salon.currentNumber}',
                    ),
                    _QueueStat(label: 'Waiting', value: '${salon.waiting}'),
                    _QueueStat(
                      label: 'Next token',
                      value: salon.isOpen ? '${salon.lastToken + 1}' : '—',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Choose a service',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (final service in salon.services)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _selected == service
                          ? copper
                          : const Color(0xFFE7DFD3),
                      width: _selected == service ? 2 : 1,
                    ),
                  ),
                  child: ListTile(
                    title: Text(
                      service.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('About ${service.minutes} minutes'),
                    trailing: Text(
                      '₹${service.price}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: copper,
                      ),
                    ),
                    onTap: () => setState(() => _selected = service),
                  ),
                ),
              const SizedBox(height: 10),
              const Text(
                'Choose a barber',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final barber in salon.barbers)
                    ChoiceChip(
                      label: Text(barber),
                      selected: _barber == barber,
                      onSelected: (_) => setState(() => _barber = barber),
                    ),
                  if (salon.barbers.isEmpty)
                    const Text('No barber list yet.'),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Choose a time slot',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in bookingTimeSlots)
                    ChoiceChip(
                      label: Text(slot),
                      selected: _slot == slot,
                      onSelected: (_) => setState(() => _slot = slot),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Your details',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  hintText: '10-digit mobile number',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _formError!,
                  style: const TextStyle(color: Color(0xFFB3261E)),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: salon.isOpen && !_booking ? _book : null,
                style: FilledButton.styleFrom(
                  backgroundColor: ink,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _booking
                      ? 'Booking...'
                      : salon.isOpen
                      ? 'Book my number'
                      : 'Salon is closed',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                salon.upiId.isNotEmpty
                    ? 'Pay at the salon. No advance payment. UPI ID: ${salon.upiId}'
                    : 'Pay at the salon. No advance payment.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 24),
              const Text(
                'Reviews',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (reviews.isEmpty)
                const Text(
                  'No reviews yet. Be the first to write one.',
                  style: TextStyle(color: Colors.black54),
                ),
              for (final review in reviews)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFE7DFD3)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              review.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              children: [
                                for (var i = 1; i <= 5; i++)
                                  Icon(
                                    i <= review.stars
                                        ? Icons.star
                                        : Icons.star_border,
                                    size: 16,
                                    color: const Color(0xFFE3A008),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        if (review.text.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(review.text),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              const Text(
                'Write a review',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              _StarPicker(
                stars: _reviewStars,
                onChanged: (value) => setState(() => _reviewStars = value),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reviewNameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _reviewTextController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Your review',
                  hintText: 'How was your haircut?',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _postReview,
                child: const Text('Post review'),
              ),
              if (_reviewPosted)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Thanks for your review.',
                    style: TextStyle(color: Color(0xFF1E7A46)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StarPicker extends StatelessWidget {
  const _StarPicker({required this.stars, required this.onChanged});

  final int stars;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            iconSize: 32,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => onChanged(i),
            icon: Icon(
              i <= stars ? Icons.star : Icons.star_border,
              color: const Color(0xFFE3A008),
            ),
          ),
      ],
    );
  }
}

class _QueueStat extends StatelessWidget {
  const _QueueStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ],
    );
  }
}

class MyBookingScreen extends StatefulWidget {
  const MyBookingScreen({super.key, required this.store});

  final HaircuttingStore store;

  @override
  State<MyBookingScreen> createState() => _MyBookingScreenState();
}

class _MyBookingScreenState extends State<MyBookingScreen> {
  int _stars = 5;
  final _reviewTextController = TextEditingController();

  @override
  void dispose() {
    _reviewTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final booking = widget.store.booking;
        final salon = widget.store.bookedSalon;
        if (booking == null || salon == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.confirmation_number_outlined, size: 56),
                  SizedBox(height: 12),
                  Text(
                    'No booking yet',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Pick a nearby salon and book your number.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
          );
        }

        final status = widget.store.isDone
            ? 'Done. Thank you!'
            : widget.store.isMyTurn
            ? 'Your turn now. Please go in.'
            : widget.store.peopleAhead() == 0
            ? 'You are next after the current customer.'
            : '${widget.store.peopleAhead()} people ahead of you.';

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const Text(
              'My booking',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text(
                    salon.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    booking.serviceName,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  if (booking.barber.isNotEmpty)
                    Text(
                      'Barber: ${booking.barber}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  if (booking.timeSlot.isNotEmpty)
                    Text(
                      'Slot: ${booking.timeSlot}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  if (booking.customerName.isNotEmpty)
                    Text(
                      booking.customerName,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  const SizedBox(height: 16),
                  const Text(
                    'YOUR NUMBER',
                    style: TextStyle(
                      color: Colors.white70,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${booking.token}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE7DFD3)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _InfoRow(
                      label: 'Now serving',
                      value: salon.queueEmpty ? '—' : '${salon.currentNumber}',
                    ),
                    _InfoRow(
                      label: 'People ahead',
                      value: '${widget.store.peopleAhead()}',
                    ),
                    _InfoRow(
                      label: 'Estimated wait',
                      value: widget.store.isDone || widget.store.isMyTurn
                          ? '—'
                          : 'About ${widget.store.estimatedWaitMinutes()} minutes',
                    ),
                    _InfoRow(label: 'Salon phone', value: salon.phone),
                    _InfoRow(label: 'Hours', value: salon.hoursText),
                  ],
                ),
              ),
            ),
            if (widget.store.isDone) ...[
              const SizedBox(height: 20),
              const Text(
                'How was your haircut?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (widget.store.ratingGiven)
                const Text('Thanks for your rating.')
              else ...[
                _StarPicker(
                  stars: _stars,
                  onChanged: (value) => setState(() => _stars = value),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _reviewTextController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Write a few words (optional)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => widget.store.giveRating(
                    _stars,
                    text: _reviewTextController.text,
                    name: booking.customerName,
                  ),
                  style: FilledButton.styleFrom(backgroundColor: ink),
                  child: const Text('Submit rating'),
                ),
              ],
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: widget.store.cancelBooking,
              child: Text(
                widget.store.isDone ? 'Clear booking' : 'Cancel booking',
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: Colors.black54)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class OwnerLoginScreen extends StatefulWidget {
  const OwnerLoginScreen({super.key, required this.store});

  final HaircuttingStore store;

  @override
  State<OwnerLoginScreen> createState() => _OwnerLoginScreenState();
}

class _OwnerLoginScreenState extends State<OwnerLoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    final ok = await widget.store.loginOwner(
      _usernameController.text,
      _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      setState(() => _error = 'Wrong username or password. Please try again.');
    }
    // On success the store notifies and HomeShell swaps in the panel.
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        const Icon(Icons.admin_panel_settings_outlined, size: 56, color: copper),
        const SizedBox(height: 12),
        const Text(
          'Salon owner login',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Log in to manage your salon queue. Your username is your salon id.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _usernameController,
          decoration: const InputDecoration(
            labelText: 'Username (salon id)',
            hintText: 'e.g. royal-look',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Password',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: const TextStyle(color: Color(0xFFB3261E)),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _login,
          style: FilledButton.styleFrom(
            backgroundColor: ink,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            _busy ? 'Logging in...' : 'Log in',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class SalonPanelScreen extends StatefulWidget {
  const SalonPanelScreen({
    super.key,
    required this.store,
    required this.salon,
  });

  final HaircuttingStore store;

  /// Only the logged-in owner's salon is ever passed here.
  final Salon salon;

  @override
  State<SalonPanelScreen> createState() => _SalonPanelScreenState();
}

class _SalonPanelScreenState extends State<SalonPanelScreen> {
  @override
  void initState() {
    super.initState();
    widget.store.refreshOwnerBookings();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salon = widget.salon;
        final bookings =
            widget.store.todayBookings
                .where((b) => b.salonId == salon.id)
                .toList()
              ..sort((a, b) => a.token.compareTo(b.token));
        final current = bookings.where(
          (b) => b.token == salon.currentNumber && b.status == 'waiting',
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    salon.name,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: widget.store.logoutOwner,
                  child: const Text('Log out'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'For the salon owner. One tap on Next and every customer sees the new number live.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(salon.isOpen ? 'Salon is Open' : 'Salon is Closed'),
              value: salon.isOpen,
              onChanged: (value) => widget.store.setOpen(salon, value),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _QueueStat(
                    label: 'Now serving',
                    value: salon.queueEmpty ? '—' : '${salon.currentNumber}',
                  ),
                  _QueueStat(label: 'Waiting', value: '${salon.waiting}'),
                  _QueueStat(
                    label: 'Last token',
                    value: salon.isOpen ? '${salon.lastToken}' : '—',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: salon.isOpen && !salon.queueEmpty
                  ? () => widget.store.queueActionOnline(salon, 'next')
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: copper,
                padding: const EdgeInsets.symmetric(vertical: 22),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'NEXT',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              !salon.isOpen
                  ? 'Open the salon to start the queue.'
                  : salon.queueEmpty
                  ? 'No one is waiting right now.'
                  : 'Tap NEXT when the current customer is done.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 24),
            const Text(
              "Today's bookings",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (bookings.isEmpty)
              const Text(
                'No bookings yet today.',
                style: TextStyle(color: Colors.black54),
              ),
            for (final b in bookings)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE7DFD3)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: copper.withValues(alpha: 0.15),
                            child: Text(
                              '${b.token}',
                              style: const TextStyle(
                                color: copper,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.customerName.isEmpty
                                      ? 'Customer'
                                      : b.customerName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  [
                                    b.serviceName,
                                    if (b.barber.isNotEmpty)
                                      'Barber: ${b.barber}',
                                    if (b.timeSlot.isNotEmpty)
                                      'Slot: ${b.timeSlot}',
                                  ].join(' · '),
                                  style: const TextStyle(
                                    color: Colors.black54,
                                  ),
                                ),
                                if (b.customerPhone.isNotEmpty)
                                  Text(
                                    b.customerPhone,
                                    style: const TextStyle(
                                      color: Colors.black54,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          _BookingStatusChip(status: b.status),
                        ],
                      ),
                      if (current.any((c) => c.token == b.token)) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => widget.store
                                    .queueActionOnline(salon, 'skip'),
                                child: const Text('Skip'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => widget.store
                                    .queueActionOnline(salon, 'no-show'),
                                child: const Text('No-show'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BookingStatusChip extends StatelessWidget {
  const _BookingStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'done' => 'Done',
      'skipped' => 'Skipped',
      'no-show' => 'No-show',
      _ => 'Waiting',
    };
    final color = switch (status) {
      'done' => const Color(0xFF1E7A46),
      'skipped' => const Color(0xFF8A6D00),
      'no-show' => const Color(0xFFB3261E),
      _ => copper,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
