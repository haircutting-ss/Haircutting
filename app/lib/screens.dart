import 'package:flutter/material.dart';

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
        }).toList()..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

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
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${salon.area} · ${salon.distanceKm.toStringAsFixed(1)} km',
                              style: const TextStyle(color: Colors.black54),
                            ),
                            const Spacer(),
                            RatingText(salon: salon),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.phone_outlined,
                              size: 16,
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 4),
                            Text(salon.phone),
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salon = widget.salon;
        _selected ??= salon.services.first;
        return Scaffold(
          appBar: AppBar(title: Text(salon.name)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  RatingText(salon: salon),
                  const SizedBox(width: 16),
                  Text(
                    '${salon.area} · ${salon.distanceKm.toStringAsFixed(1)} km',
                    style: const TextStyle(color: Colors.black54),
                  ),
                  const Spacer(),
                  OpenBadge(isOpen: salon.isOpen),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 18),
                  const SizedBox(width: 6),
                  SelectableText(salon.phone),
                ],
              ),
              const SizedBox(height: 16),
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
              const SizedBox(height: 8),
              FilledButton(
                onPressed: salon.isOpen
                    ? () {
                        final navigator = Navigator.of(context);
                        final booking = widget.store.book(salon, _selected!);
                        if (booking != null) {
                          navigator.pop();
                          widget.onBooked();
                        }
                      }
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: ink,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  salon.isOpen ? 'Book my number' : 'Salon is closed',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pay at the salon. No advance payment.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        );
      },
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

class MyBookingScreen extends StatelessWidget {
  const MyBookingScreen({super.key, required this.store});

  final HaircuttingStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final booking = store.booking;
        final salon = store.bookedSalon;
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

        final status = store.isDone
            ? 'Done. Thank you!'
            : store.isMyTurn
            ? 'Your turn now. Please go in.'
            : store.peopleAhead() == 0
            ? 'You are next after the current customer.'
            : '${store.peopleAhead()} people ahead of you.';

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
                      value: '${store.peopleAhead()}',
                    ),
                    _InfoRow(
                      label: 'Estimated wait',
                      value: store.isDone || store.isMyTurn
                          ? '—'
                          : 'About ${store.estimatedWaitMinutes()} minutes',
                    ),
                    _InfoRow(label: 'Salon phone', value: salon.phone),
                  ],
                ),
              ),
            ),
            if (store.isDone) ...[
              const SizedBox(height: 20),
              const Text(
                'How was your haircut?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (store.ratingGiven)
                const Text('Thanks for your rating.')
              else
                Row(
                  children: [
                    for (var stars = 1; stars <= 5; stars++)
                      IconButton(
                        iconSize: 36,
                        onPressed: () => store.giveRating(stars),
                        icon: const Icon(
                          Icons.star_border,
                          color: Color(0xFFE3A008),
                        ),
                      ),
                  ],
                ),
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: store.cancelBooking,
              child: Text(store.isDone ? 'Clear booking' : 'Cancel booking'),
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

class SalonPanelScreen extends StatefulWidget {
  const SalonPanelScreen({super.key, required this.store});

  final HaircuttingStore store;

  @override
  State<SalonPanelScreen> createState() => _SalonPanelScreenState();
}

class _SalonPanelScreenState extends State<SalonPanelScreen> {
  String? _salonId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        _salonId ??= widget.store.salons.first.id;
        final salon = widget.store.salonById(_salonId!);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const Text(
              'Salon panel',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'For the salon owner. One tap on Next and every customer sees the new number live.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in widget.store.salons)
                  ChoiceChip(
                    label: Text(s.name),
                    selected: s.id == salon.id,
                    onSelected: (_) => setState(() => _salonId = s.id),
                  ),
              ],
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
                  ? () => widget.store.nextNumber(salon)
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
          ],
        );
      },
    );
  }
}
