import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'directions.dart';
import 'models.dart';
import 'store.dart';

const ink = Color(0xFF1C2321);
const copper = Color(0xFF9A6B3F);
const gold = Color(0xFFC9A227);
const cream = Color(0xFFFAF7F2);

/// Theme-aware colours so every screen works in light and dark mode.
/// (Fixed white/black would stay glaring in the charcoal dark theme.)
Color _muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;
Color _border(BuildContext context) =>
    Theme.of(context).colorScheme.outlineVariant;
Color _surface(BuildContext context) =>
    Theme.of(context).colorScheme.surface;

/// Royal cover gradients, picked per salon so cards differ without photos.
const _coverGradients = <List<Color>>[
  [Color(0xFF1C2321), Color(0xFF3A2E22)],
  [Color(0xFF2B2118), Color(0xFF9A6B3F)],
  [Color(0xFF1F2A2E), Color(0xFF47635F)],
  [Color(0xFF33231F), Color(0xFF7A4A2B)],
  [Color(0xFF23201C), Color(0xFF6B5B2E)],
];

List<Color> _gradientFor(Salon salon) =>
    _coverGradients[salon.id.hashCode.abs() % _coverGradients.length];

/// Premium salon cover: real photo when photo_url exists (with fallback),
/// otherwise a charcoal/copper gradient with a big initial. No fake photos.
class SalonCover extends StatelessWidget {
  const SalonCover({super.key, required this.salon, this.height = 112});

  final Salon salon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final gradient = _gradientFor(salon);
    final fallback = Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        Positioned(
          right: -14,
          top: -26,
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gold.withValues(alpha: 0.16),
            ),
          ),
        ),
        Positioned(
          left: 16,
          bottom: 6,
          child: Text(
            salon.name.isNotEmpty ? salon.name[0] : 'H',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: height * 0.52,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
        ),
        const Positioned(
          right: 14,
          bottom: 12,
          child: Icon(Icons.content_cut, color: gold, size: 22),
        ),
      ],
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: _photoWidget(salon.photoUrl, fallback),
    );
  }
}

/// Decoded data-URI photos, cached so list scrolling does not re-decode
/// a ~200 KB image on every rebuild. Keyed by the data URI itself.
final Map<String, Uint8List?> _photoBytesCache = {};

/// Real salon photo for both kinds of photo_url: an http(s) link loads
/// with Image.network, an uploaded data URI (data:image/...;base64,...)
/// is decoded and shown with Image.memory — Image.network cannot open
/// data URIs. Anything broken falls back to the gradient cover.
Widget _photoWidget(String photoUrl, Widget fallback) {
  final url = photoUrl.trim();
  if (url.isEmpty) return fallback;
  if (url.startsWith('data:')) {
    if (!_photoBytesCache.containsKey(url)) {
      if (_photoBytesCache.length > 24) _photoBytesCache.clear();
      _photoBytesCache[url] = _decodeDataUri(url);
    }
    final bytes = _photoBytesCache[url];
    if (bytes == null) return fallback;
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
  return Image.network(
    url,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
    loadingBuilder: (_, child, progress) =>
        progress == null ? child : fallback,
  );
}

Uint8List? _decodeDataUri(String url) {
  final comma = url.indexOf(',');
  if (comma < 0 || !url.substring(0, comma).contains(';base64')) {
    return null;
  }
  try {
    return base64Decode(url.substring(comma + 1).trim());
  } catch (_) {
    return null;
  }
}

/// Small clean chip shown only in offline demo mode.
class DemoChip extends StatelessWidget {
  const DemoChip({super.key, required this.store});

  final HaircuttingStore store;

  @override
  Widget build(BuildContext context) {
    if (store.api.isOnline) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: gold.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.science_outlined, size: 14, color: copper),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              store.strings.demoChip,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: copper,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Friendly empty / error state: copper icon in a soft gold circle,
/// title, one-line hint and an optional retry / action button.
/// Used for no salons, no booking, no reviews, no bookings today.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: subtitle == null ? title : '$title. $subtitle',
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: compact ? 14 : 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 52 : 72,
              height: compact ? 52 : 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: gold.withValues(alpha: 0.16),
                border: Border.all(color: gold.withValues(alpha: 0.45)),
              ),
              child: Icon(icon, size: compact ? 26 : 34, color: copper),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 16 : 19,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted(context)),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: copper,
                  side: const BorderSide(color: copper),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens a WhatsApp chat (deep link only — nothing is sent automatically;
/// the user still taps send inside WhatsApp).
Future<void> openWhatsApp(
  BuildContext context,
  String phone, {
  String message = '',
  bool hindi = false,
}) async {
  final number = whatsappNumber(phone);
  if (number.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hindi
              ? 'WhatsApp नंबर सेव नहीं है।'
              : 'No WhatsApp number saved.',
        ),
      ),
    );
    return;
  }
  final uri = Uri.parse(
    'https://wa.me/$number?text=${Uri.encodeComponent(message)}',
  );
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              hindi ? 'WhatsApp लिंक कॉपी हो गया।' : 'WhatsApp link copied.',
            ),
          ),
        );
      }
    }
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hindi ? 'WhatsApp लिंक कॉपी हो गया।' : 'WhatsApp link copied.',
          ),
        ),
      );
    }
  }
}

/// Shares a ready-made [message] through WhatsApp's share link
/// (wa.me/?text=... opens WhatsApp's contact picker; nothing is sent
/// until the user picks a chat and taps send). When WhatsApp cannot
/// open, the message is copied so it can be pasted anywhere.
Future<void> shareOnWhatsApp(
  BuildContext context,
  String message, {
  bool hindi = false,
}) async {
  final uri = Uri.parse(
    'https://wa.me/?text=${Uri.encodeComponent(message)}',
  );
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened) return;
  } catch (_) {
    // Fall through to copying the message.
  }
  await Clipboard.setData(ClipboardData(text: message));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hindi
              ? 'WhatsApp नहीं खुला। Message copy हो गया, कहीं भी paste कर दो।'
              : 'WhatsApp did not open. Message copied — paste it anywhere.',
        ),
      ),
    );
  }
}

class OpenBadge extends StatelessWidget {
  const OpenBadge({super.key, required this.isOpen, this.hindi = false});

  final bool isOpen;
  final bool hindi;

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
            isOpen ? (hindi ? 'खुला' : 'Open') : (hindi ? 'बंद' : 'Closed'),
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

String queueText(Salon salon, {bool hindi = false}) {
  if (!salon.isOpen) return hindi ? 'अभी बंद है' : 'Closed now';
  if (salon.queueEmpty) {
    return hindi ? 'कोई इंतज़ार में नहीं — सीधे आओ' : 'No one waiting — walk in';
  }
  return hindi
      ? 'अभी ${salon.currentNumber} चल रहा है · ${salon.waiting} इंतज़ार में'
      : 'Now serving ${salon.currentNumber} · ${salon.waiting} waiting';
}

/// Fade + gentle slide page transition (detail / directions pushes).
Route<void> fadeSlideRoute(Widget page) {
  return PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.04, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Card entrance: fade + rise, delayed a little by list index so cards
/// arrive one after another. Instant when reduced motion is on.
class StaggerIn extends StatelessWidget {
  const StaggerIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delayMs = (index * 70).clamp(0, 420);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        // Hold at 0 for this card's share of the timeline, then rise.
        final start = delayMs / (420 + delayMs);
        final t = ((value - start) / (1 - start)).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Number that counts up (and animates when the value changes, e.g. the
/// now-serving token moving). Instant with reduced motion.
class CountUpText extends StatelessWidget {
  const CountUpText(this.value, {super.key, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text('$value', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) =>
          Text('${animated.round()}', style: style),
    );
  }
}

/// Press feedback: the wrapped button scales down a touch while touched.
/// Uses a Listener so the button underneath keeps its own tap handling.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});

  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: (_down && !reduce) ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// One gentle shine sweep across the hero card when home first opens.
/// Runs once (not a loop) and not at all with reduced motion.
class HeroShine extends StatefulWidget {
  const HeroShine({super.key});

  @override
  State<HeroShine> createState() => _HeroShineState();
}

class _HeroShineState extends State<HeroShine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) &&
        _controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            if (t == 0 || t == 1) return const SizedBox.shrink();
            final x = -1.2 + 2.4 * t;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(x - 0.6, -1),
                  end: Alignment(x + 0.6, 1),
                  colors: [
                    Colors.transparent,
                    gold.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}


/// Owner-only: capture this phone's current GPS once, after the owner
/// taps the button. Returns (access, latitude, longitude); coordinates
/// are null unless access is granted. Nothing is captured silently.
Future<(LocationAccess, double?, double?)> captureOwnerLocation() async {
  final access = await ensureLocationAccess();
  if (access != LocationAccess.granted) return (access, null, null);
  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return (access, position.latitude, position.longitude);
  } catch (_) {
    return (LocationAccess.unavailable, null, null);
  }
}

String ownerLocationError(LocationAccess access, bool hindi) {
  return switch (access) {
    LocationAccess.serviceOff =>
      hindi
          ? 'फ़ोन की Location (GPS) बंद है। चालू करके फिर दबाओ।'
          : 'Phone Location (GPS) is off. Turn it on and tap again.',
    LocationAccess.deniedForever =>
      hindi
          ? 'Location की इजाज़त बंद है। Settings में Haircutting को Location दो।'
          : 'Location is blocked. Allow Location for Haircutting in Settings.',
    _ =>
      hindi
          ? 'Location नहीं मिली। इजाज़त देकर फिर कोशिश करो।'
          : 'Location not captured. Allow permission and try again.',
  };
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
  bool _rating4Plus = false;
  bool _emptyNow = false;
  bool _priceLowFirst = false;
  bool _locating = false;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// "Meri location" tap: ask permission, then distances + sorting use
  /// real GPS. Denied states get a clear message, sample distances stay.
  Future<void> _useMyLocation() async {
    if (_locating) return; // Double-tap must not stack permission dialogs.
    setState(() => _locating = true);
    final access = await widget.store.refreshLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    final hindi = widget.store.hindi;
    final message = switch (access) {
      LocationAccess.granted =>
        hindi
            ? 'GPS मिल गया — अब दूरी असली है और पास वाला सैलून सबसे ऊपर है।'
            : 'GPS found — distances are real now, nearest salon first.',
      LocationAccess.serviceOff =>
        hindi
            ? 'फ़ोन की Location (GPS) बंद है। चालू करके फिर दबाओ।'
            : 'Phone Location (GPS) is off. Turn it on and tap again.',
      LocationAccess.deniedForever =>
        hindi
            ? 'Location की इजाज़त बंद है। Settings में Haircutting को Location दो।'
            : 'Location is blocked. Allow Location for Haircutting in Settings.',
      LocationAccess.denied =>
        hindi
            ? 'Location की इजाज़त नहीं मिली, नमूना दूरी दिख रही है।'
            : 'Location permission not given; sample distances shown.',
      LocationAccess.unavailable =>
        hindi
            ? 'अभी location नहीं मिल पाई, फिर कोशिश करो।'
            : 'Location not available right now; try again.',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salons = widget.store.salons.where((salon) {
          if (_openOnly && !salon.isOpen) return false;
          if (_rating4Plus && salon.rating < 4) return false;
          // "Abhi khaali hai": open and nobody waiting.
          if (_emptyNow && !(salon.isOpen && salon.waiting == 0)) {
            return false;
          }
          final q = _query.trim().toLowerCase();
          if (q.isEmpty) return true;
          return salon.name.toLowerCase().contains(q) ||
              salon.area.toLowerCase().contains(q) ||
              salon.services.any((s) => s.name.toLowerCase().contains(q));
        }).toList()
          ..sort((a, b) {
            if (_priceLowFirst) {
              final byPrice = a.cheapestPrice.compareTo(b.cheapestPrice);
              if (byPrice != 0) return byPrice;
            }
            return widget.store
                .distanceKmTo(a)
                .compareTo(widget.store.distanceKmTo(b));
          });

        final store = widget.store;
        final strings = store.strings;
        final openSalons = store.salons.where((s) => s.isOpen).toList();
        final totalWaiting = openSalons.fold<int>(
          0,
          (sum, s) => sum + s.waiting,
        );
        Salon? shortest;
        for (final salon in openSalons) {
          if (shortest == null || salon.waiting < shortest.waiting) {
            shortest = salon;
          }
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // ---- Royal hero header ----
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1C2321), Color(0xFF3A2E22)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  children: [
                    const HeroShine(),
                    Positioned(
                      right: -30,
                      top: -40,
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: gold.withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 34,
                      bottom: -52,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: gold.withValues(alpha: 0.35),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  strings.nearbySalons,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Spacer(),
                              Flexible(child: DemoChip(store: store)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            strings.heroTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            strings.heroSub,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 16),
                          // Glass-style live queue summary.
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.groups_outlined,
                                  color: gold,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    store.hindi
                                        ? '${openSalons.length} सैलून खुले · $totalWaiting इंतज़ार में'
                                        : '${openSalons.length} salons open · $totalWaiting waiting',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (shortest != null)
                                  Flexible(
                                    child: Text(
                                      store.hindi
                                          ? 'सबसे छोटी लाइन: ${shortest.name}'
                                          : 'Shortest line: ${shortest.name}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: strings.searchHint,
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(strings.openOnly),
              value: _openOnly,
              onChanged: (value) => setState(() => _openOnly = value),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  avatar: const Icon(Icons.star, size: 16, color: gold),
                  label: Text(strings.rating4Plus),
                  selected: _rating4Plus,
                  onSelected: (value) =>
                      setState(() => _rating4Plus = value),
                ),
                FilterChip(
                  avatar: const Icon(Icons.event_available_outlined, size: 16),
                  label: Text(strings.emptyNow),
                  selected: _emptyNow,
                  onSelected: (value) => setState(() => _emptyNow = value),
                ),
                FilterChip(
                  avatar: const Icon(Icons.sort_outlined, size: 16),
                  label: Text(strings.priceLowFirst),
                  selected: _priceLowFirst,
                  onSelected: (value) =>
                      setState(() => _priceLowFirst = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Flexible(
                  child: PressScale(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: _locating ? null : _useMyLocation,
                    icon: _locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            store.hasRealLocation
                                ? Icons.my_location
                                : Icons.location_searching,
                            size: 18,
                          ),
                    label: Text(
                      store.hindi ? 'मेरी location' : 'My location',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    store.hasRealLocation
                        ? (store.hindi
                              ? 'GPS दूरी चालू है · पास वाला सबसे ऊपर'
                              : 'Real GPS distance on · nearest first')
                        : (store.hindi
                              ? 'दबाओ तो असली GPS दूरी से क्रम लगेगा'
                              : 'Tap for real GPS distance sorting'),
                    style: TextStyle(
                      color: _muted(context),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            if (store.serverUnreachable) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFB3261E).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFB3261E).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.wifi_off_outlined,
                      color: Color(0xFFB3261E),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.serverUnreachable,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: store.refreshFromServer,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(strings.retry),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (salons.isEmpty)
              EmptyState(
                icon: Icons.search_off_outlined,
                title: strings.noSalonFound,
                subtitle: strings.noSalonHint,
                actionLabel: strings.clearSearch,
                onAction: () => setState(() {
                  _query = '';
                  _openOnly = false;
                  _rating4Plus = false;
                  _emptyNow = false;
                  _priceLowFirst = false;
                  _searchController.clear();
                }),
              ),
            for (final (index, salon) in salons.indexed)
              StaggerIn(
                index: index,
                child: Card(
                key: ValueKey(salon.id),
                margin: const EdgeInsets.only(bottom: 16),
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: _border(context)),
                ),
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      fadeSlideRoute(
                        SalonDetailScreen(
                          store: store,
                          salon: salon,
                          onBooked: widget.onBooked,
                        ),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          SalonCover(salon: salon),
                          Positioned(
                            left: 12,
                            top: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star,
                                    size: 15,
                                    color: gold,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${salon.rating.toStringAsFixed(1)} (${salon.reviewCount})',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            right: 12,
                            top: 12,
                            child: OpenBadge(
                              isOpen: salon.isOpen,
                              hindi: store.hindi,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    salon.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    store.hindi
                                        ? '₹${salon.cheapestPrice} से'
                                        : 'From ₹${salon.cheapestPrice}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: copper,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.place_outlined,
                                  size: 16,
                                  color: _muted(context),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '${salon.area} · ${store.distanceKmTo(salon).toStringAsFixed(1)} km',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _muted(context),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(
                                  Icons.schedule_outlined,
                                  size: 16,
                                  color: _muted(context),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    salon.hoursText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _muted(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _border(context)),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    salon.isOpen
                                        ? Icons.confirmation_number_outlined
                                        : Icons.schedule_outlined,
                                    size: 18,
                                    color: copper,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      queueText(salon, hindi: store.hindi),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (salon.isOpen)
                                    Text(
                                      '${strings.nextToken} ${salon.lastToken + 1}',
                                      style: const TextStyle(
                                        color: copper,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (salon.barberQueues.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                salon.barberQueues
                                    .map(
                                      (q) =>
                                          '${q.barber}: ${q.waiting} ${store.hindi ? 'इंतज़ार में' : 'waiting'}',
                                    )
                                    .join(' · '),
                                style: TextStyle(
                                  color: _muted(context),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ],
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

  /// Default choice: any barber — the least busy one is auto-assigned.
  String _barber = anyBarber;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _reviewNameController = TextEditingController();
  final _reviewTextController = TextEditingController();
  int _reviewStars = 5;
  String? _formError;
  bool _booking = false;
  bool _reviewPosted = false;
  bool _postingReview = false;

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
    if (_booking) return; // Double-tap must not book two tokens.
    final selected = _selected;
    if (selected == null) return;
    final nameError = validateCustomerName(
      _nameController.text,
      hindi: widget.store.hindi,
    );
    final phoneError = validateCustomerPhone(
      _phoneController.text,
      hindi: widget.store.hindi,
    );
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
      selected,
      customerName: _nameController.text,
      customerPhone: _phoneController.text,
      barber: _barber,
    );
    if (!mounted) return;
    setState(() => _booking = false);
    if (booking == null) {
      setState(
        () => _formError = widget.store.hindi
            ? 'ये सैलून अभी बंद है।'
            : 'This salon is closed right now.',
      );
      return;
    }
    Navigator.of(context).pop();
    widget.onBooked();
  }

  Future<void> _postReview() async {
    if (_postingReview) return;
    final text = _reviewTextController.text.trim();
    if (text.isEmpty) {
      setState(
        () => _formError = widget.store.hindi
            ? 'पहले अपना रिव्यू लिखो।'
            : 'Please write your review first.',
      );
      return;
    }
    setState(() => _postingReview = true);
    final accepted = await widget.store.postReview(
      widget.salon,
      stars: _reviewStars,
      text: text,
      name: _reviewNameController.text,
    );
    if (!mounted) return;
    setState(() {
      _postingReview = false;
      _reviewPosted = accepted;
      if (accepted) _reviewTextController.clear();
      if (!accepted) {
        _formError = widget.store.hindi
            ? 'रिव्यू सिर्फ़ पूरी हुई बुकिंग पर दिया जा सकता है।'
            : 'Reviews are only for a finished booking.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salon = widget.salon;
        final store = widget.store;
        final strings = store.strings;
        // A server refresh replaces salon.services with new objects, so
        // a previously selected service may no longer be in the list
        // (no chip looked selected, yet booking used the stale object).
        // Re-select by name, else fall back to the first service.
        if (salon.services.isEmpty) {
          _selected = null;
        } else if (_selected == null ||
            !salon.services.contains(_selected)) {
          _selected = salon.services.firstWhere(
            (s) => s.name == _selected?.name,
            orElse: () => salon.services.first,
          );
        }
        final reviews = store.reviewsFor(salon);
        // Barber-wise numbers when the backend sends them, else salon-level.
        // 'any' shows the salon-level queue; a named barber shows theirs.
        final barberQueue = _barber == anyBarber
            ? null
            : salon.queueForBarber(_barber);

        return Scaffold(
          appBar: AppBar(title: Text(salon.name)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SalonCover(salon: salon, height: 150),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RatingText(salon: salon),
                        const SizedBox(height: 4),
                        Text(
                          '${salon.area} · ${store.distanceKmTo(salon).toStringAsFixed(1)} km',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _muted(context)),
                        ),
                      ],
                    ),
                  ),
                  OpenBadge(isOpen: salon.isOpen, hindi: store.hindi),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.schedule_outlined, size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      store.hindi
                          ? 'समय ${salon.hoursText}'
                          : 'Open ${salon.hoursText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  const Icon(Icons.phone_outlined, size: 18),
                  SelectableText(salon.phone),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => openWhatsApp(
                      context,
                      salon.whatsapp.isNotEmpty
                          ? salon.whatsapp
                          : salon.phone,
                      hindi: store.hindi,
                      message: store.hindi
                          ? 'नमस्ते, मुझे ${salon.name} में नंबर बुक करना है।'
                          : 'Hello, I want to book a number at ${salon.name}.',
                    ),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: const Text('WhatsApp'),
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
                  children: [
                    Expanded(
                      child: _QueueStat(
                        label: strings.nowServing,
                        value: !salon.isOpen
                            ? '—'
                            : '${barberQueue?.nowServing ?? salon.currentNumber}',
                      ),
                    ),
                    Expanded(
                      child: _QueueStat(
                        label: strings.waiting,
                        value: '${barberQueue?.waiting ?? salon.waiting}',
                      ),
                    ),
                    Expanded(
                      child: _QueueStat(
                        label: strings.nextToken,
                        value: salon.isOpen
                            ? '${barberQueue?.nextToken ?? salon.lastToken + 1}'
                            : '—',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DirectionsCard(store: store, salon: salon),
              const SizedBox(height: 20),
              Text(
                strings.chooseService,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              for (final service in salon.services)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _selected == service
                          ? copper
                          : _border(context),
                      width: _selected == service ? 2 : 1,
                    ),
                  ),
                  child: ListTile(
                    title: Text(
                      service.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(store.hindi ? 'लगभग ${service.minutes} मिनट' : 'About ${service.minutes} minutes'),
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
              Text(
                strings.chooseBarber,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (salon.barbers.isNotEmpty)
                    ChoiceChip(
                      avatar: const Icon(Icons.bolt_outlined, size: 16),
                      label: Text(strings.anyBarberLabel),
                      selected: _barber == anyBarber,
                      onSelected: (_) =>
                          setState(() => _barber = anyBarber),
                    ),
                  for (final barber in salon.barbers)
                    ChoiceChip(
                      label: Text(
                        salon.queueForBarber(barber) == null
                            ? barber
                            : '$barber · ${salon.queueForBarber(barber)!.waiting} ${strings.waiting}',
                      ),
                      selected: _barber == barber,
                      onSelected: (_) => setState(() => _barber = barber),
                    ),
                  if (salon.barbers.isEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.content_cut,
                          size: 18,
                          color: copper,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Text(
                            store.hindi
                                ? 'अभी बार्बर की सूची नहीं है।'
                                : 'No barber list yet.',
                            style: TextStyle(color: _muted(context)),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (_barber == anyBarber && salon.barbers.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  store.leastBusyBarber(salon).isEmpty
                      ? strings.anyBarberHint
                      : (store.hindi
                            ? 'अभी सबसे खाली: ${store.leastBusyBarber(salon)}। ${strings.anyBarberHint}'
                            : 'Least busy right now: ${store.leastBusyBarber(salon)}. ${strings.anyBarberHint}'),
                  style: TextStyle(color: _muted(context), fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                strings.yourDetails,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: strings.yourName,
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: strings.phoneNumber,
                  hintText: strings.phoneHint,
                  filled: true,
                  border: const OutlineInputBorder(),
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
              PressScale(
                child: FilledButton(
                onPressed: salon.isOpen && !_booking && _selected != null
                    ? _book
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: ink,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _booking
                      ? strings.booking
                      : salon.isOpen
                      ? strings.bookMyNumber
                      : strings.salonClosed,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.payAtSalon,
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted(context)),
              ),
              const SizedBox(height: 24),
              Text(
                strings.reviews,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (reviews.isEmpty)
                EmptyState(
                  compact: true,
                  icon: Icons.rate_review_outlined,
                  title: store.hindi ? 'अभी कोई रिव्यू नहीं' : 'No reviews yet',
                  subtitle: store.hindi
                      ? 'पहला रिव्यू तुम लिखो।'
                      : 'Be the first to write one.',
                ),
              for (final review in reviews)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: _border(context)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                review.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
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
              if (!store.canReview(salon) && !_reviewPosted)
                Text(
                  store.hindi
                      ? 'बुकिंग पूरी होने के बाद यहाँ रिव्यू दे सकते हो।'
                      : 'You can write a review here after your booking is done.',
                  style: TextStyle(color: _muted(context)),
                ),
              if (store.canReview(salon)) ...[
              Text(
                store.hindi ? 'रिव्यू लिखो' : 'Write a review',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              _StarPicker(
                stars: _reviewStars,
                hindi: store.hindi,
                onChanged: (value) => setState(() => _reviewStars = value),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reviewNameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: strings.yourName,
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _reviewTextController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: store.hindi ? 'तुम्हारा रिव्यू' : 'Your review',
                  hintText: store.hindi
                      ? 'हेयरकट कैसा रहा?'
                      : 'How was your haircut?',
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _postingReview ? null : _postReview,
                child: Text(store.hindi ? 'रिव्यू भेजो' : 'Post review'),
              ),
              ],
              if (_reviewPosted)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    store.hindi
                        ? 'रिव्यू के लिए धन्यवाद।'
                        : 'Thanks for your review.',
                    style: const TextStyle(color: Color(0xFF1E7A46)),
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
  const _StarPicker({
    required this.stars,
    required this.onChanged,
    this.hindi = false,
  });

  final int stars;
  final ValueChanged<int> onChanged;
  final bool hindi;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            iconSize: 32,
            padding: EdgeInsets.zero,
            // 48dp minimum touch target (was shrink-wrapped to the icon).
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: hindi ? '$i स्टार' : '$i star${i == 1 ? '' : 's'}',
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
    const style = TextStyle(
      color: Colors.white,
      fontSize: 24,
      fontWeight: FontWeight.w800,
    );
    final numeric = int.tryParse(value);
    return Column(
      children: [
        if (numeric != null)
          CountUpText(numeric, style: style)
        else
          Text(value, style: style),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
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
  String _upiLink(Salon salon, Booking booking) {
    final params = <String, String>{
      'pa': salon.upiId,
      'pn': salon.name,
      'am': '20',
      'cu': 'INR',
      'tn': 'Token ${booking.token} advance',
    };
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    return 'upi://pay?$query';
  }

  Future<void> _payAdvance(
    BuildContext context,
    Salon salon,
    Booking booking,
  ) async {
    final link = _upiLink(salon, booking);
    try {
      final opened = await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw Exception('no UPI app');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: link));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.store.hindi
                  ? 'UPI ऐप नहीं खुला। UPI लिंक कॉपी कर दिया है।'
                  : 'No UPI app opened. UPI link copied instead.',
            ),
          ),
        );
      }
    }
  }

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
        final store = widget.store;
        final strings = store.strings;
        if (booking == null || salon == null) {
          return Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EmptyState(
                    icon: Icons.confirmation_number_outlined,
                    title: strings.noBookingYet,
                    subtitle: store.hindi
                        ? 'पास का सैलून चुनो और अपना नंबर बुक करो।'
                        : 'Pick a nearby salon and book your number.',
                  ),
                  DemoChip(store: store),
                ],
              ),
            ),
          );
        }

        final status = store.isDone
            ? (store.hindi ? 'हो गया। धन्यवाद!' : 'Done. Thank you!')
            : store.isMyTurn
            ? (store.hindi
                  ? 'आपकी बारी है। अंदर जाओ।'
                  : 'Your turn now. Please go in.')
            : store.peopleAhead() == 0
            ? (store.hindi
                  ? 'मौजूदा ग्राहक के बाद आप हो।'
                  : 'You are next after the current customer.')
            : (store.hindi
                  ? 'आपसे आगे ${store.peopleAhead()} लोग हैं।'
                  : '${store.peopleAhead()} people ahead of you.');

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.myBooking,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: DemoChip(store: store)),
              ],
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
                  if (booking.barber.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.content_cut,
                            size: 16,
                            color: gold,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              booking.autoAssigned
                                  ? (store.hindi
                                        ? 'आपका बार्बर: ${booking.barber} (सबसे खाली मिला)'
                                        : 'Your barber: ${booking.barber} (least busy, auto-assigned)')
                                  : (store.hindi
                                        ? 'आपका बार्बर: ${booking.barber}'
                                        : 'Your barber: ${booking.barber}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: gold,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (booking.customerName.isNotEmpty)
                    Text(
                      booking.customerName,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    store.hindi ? 'आपका नंबर' : 'YOUR NUMBER',
                    style: TextStyle(
                      color: Colors.white70,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  CountUpText(
                    booking.token,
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
                  const SizedBox(height: 16),
                  // Queue progress: now-serving moving toward my token.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final token = booking.token;
                      final current = store.myCurrentNumber;
                      final fraction = store.isDone || store.isMyTurn
                          ? 1.0
                          : token <= 0
                          ? 0.0
                          : (current / token).clamp(0.0, 1.0);
                      final reduce = MediaQuery.disableAnimationsOf(context);
                      return Column(
                        children: [
                          Stack(
                            children: [
                              Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              AnimatedContainer(
                                duration: reduce
                                    ? Duration.zero
                                    : const Duration(milliseconds: 700),
                                curve: Curves.easeOutCubic,
                                height: 8,
                                width: constraints.maxWidth * fraction,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [copper, gold],
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${strings.nowServing} ${current == 0 ? '—' : current}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  store.hindi
                                      ? 'आपका नंबर ${booking.token}'
                                      : 'Your number ${booking.token}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _border(context)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _InfoRow(
                      label: strings.nowServing,
                      value: salon.queueEmpty && store.myCurrentNumber == 0
                          ? '—'
                          : '${store.myCurrentNumber}',
                    ),
                    _InfoRow(
                      label: store.hindi ? 'आगे लोग' : 'People ahead',
                      value: '${store.peopleAhead()}',
                    ),
                    _InfoRow(
                      label: store.hindi ? 'अंदाज़ इंतज़ार' : 'Estimated wait',
                      value: store.isDone || store.isMyTurn
                          ? '—'
                          : store.hindi
                          ? 'लगभग ${store.estimatedWaitMinutes()} मिनट'
                          : 'About ${store.estimatedWaitMinutes()} minutes',
                    ),
                    _InfoRow(
                      label: store.hindi ? 'सैलून फ़ोन' : 'Salon phone',
                      value: salon.phone,
                    ),
                    _InfoRow(
                      label: store.hindi ? 'समय' : 'Hours',
                      value: salon.hoursText,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            DirectionsCard(store: store, salon: salon),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => openWhatsApp(
                context,
                salon.whatsapp.isNotEmpty ? salon.whatsapp : salon.phone,
                hindi: store.hindi,
                message: store.hindi
                    ? 'नमस्ते, मेरा टोकन नंबर ${booking.token} है (${booking.serviceName})।'
                    : 'Hello, my token number is ${booking.token} (${booking.serviceName}).',
              ),
              icon: const Icon(Icons.chat_outlined),
              label: Text(
                store.hindi ? 'सैलून को WhatsApp करो' : 'WhatsApp the salon',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => shareOnWhatsApp(
                context,
                store.hindi
                    ? 'मेरा Haircutting नंबर: टोकन ${booking.token}, ${salon.name}'
                          '${booking.barber.isEmpty ? '' : ', बार्बर ${booking.barber}'}'
                          ' (${booking.serviceName})। आगे ${store.peopleAhead()} लोग, '
                          'अंदाज़ इंतज़ार ${store.estimatedWaitMinutes()} मिनट।'
                    : 'My Haircutting number: token ${booking.token} at ${salon.name}'
                          '${booking.barber.isEmpty ? '' : ', barber ${booking.barber}'}'
                          ' (${booking.serviceName}). ${store.peopleAhead()} people ahead, '
                          'about ${store.estimatedWaitMinutes()} minutes wait.',
                hindi: store.hindi,
              ),
              icon: const Icon(Icons.share_outlined),
              label: Text(strings.shareOnWhatsApp),
            ),
            if (salon.upiId.isNotEmpty && !store.isDone) ...[
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: _border(context)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.hindi
                            ? 'चाहो तो ₹20 एडवांस (वैकल्पिक)'
                            : 'Optional ₹20 advance',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        store.hindi
                            ? 'डिफ़ॉल्ट: सैलून पर पैसे दो। एडवांस भेजो तो सैलून कन्फर्म करेगा।'
                            : 'Default is pay at the salon. If you send the advance, the salon will confirm it.',
                        style: TextStyle(color: _muted(context)),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () => _payAdvance(context, salon, booking),
                              style: FilledButton.styleFrom(
                                backgroundColor: ink,
                              ),
                              child: Text(
                                store.hindi ? 'UPI से ₹20 भेजो' : 'Pay ₹20 by UPI',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: _upiLink(salon, booking)),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      store.hindi
                                          ? 'UPI लिंक कॉपी हो गया।'
                                          : 'UPI link copied.',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: Text(
                              store.hindi ? 'लिंक कॉपी' : 'Copy link',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (store.isDone) ...[
              const SizedBox(height: 20),
              Text(
                store.hindi ? 'हेयरकट कैसा रहा?' : 'How was your haircut?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (widget.store.ratingGiven)
                Text(store.hindi ? 'रेटिंग के लिए धन्यवाद।' : 'Thanks for your rating.')
              else ...[
                _StarPicker(
                  stars: _stars,
                  hindi: store.hindi,
                  onChanged: (value) => setState(() => _stars = value),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _reviewTextController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: store.hindi
                        ? 'कुछ शब्द लिखो (वैकल्पिक)'
                        : 'Write a few words (optional)',
                    filled: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => store.giveRating(
                    _stars,
                    text: _reviewTextController.text,
                    name: booking.customerName,
                  ),
                  style: FilledButton.styleFrom(backgroundColor: ink),
                  child: Text(store.hindi ? 'रेटिंग भेजो' : 'Submit rating'),
                ),
              ],
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: store.cancelBooking,
              child: Text(
                store.isDone ? strings.clearBooking : strings.cancelBooking,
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
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _muted(context)),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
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
  final _regNameController = TextEditingController();
  final _regAreaController = TextEditingController();
  final _regPhoneController = TextEditingController();
  final _regUsernameController = TextEditingController();
  final _regPasswordController = TextEditingController();
  final _regUpiController = TextEditingController();
  String? _error;
  String? _registerMessage;
  bool _busy = false;
  bool _registerBusy = false;
  double? _regLatitude;
  double? _regLongitude;
  bool _capturingLocation = false;

  Future<void> _captureRegisterLocation() async {
    if (_capturingLocation) return;
    setState(() => _capturingLocation = true);
    final (access, lat, lng) = await captureOwnerLocation();
    if (!mounted) return;
    setState(() {
      _capturingLocation = false;
      if (lat != null && lng != null) {
        _regLatitude = lat;
        _regLongitude = lng;
        _registerMessage = widget.store.hindi
            ? 'सैलून की location जुड़ गई। ग्राहकों को यही pin दिखेगा।'
            : 'Salon location added. Customers will see this pin.';
      } else {
        _registerMessage = ownerLocationError(access, widget.store.hindi);
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _regNameController.dispose();
    _regAreaController.dispose();
    _regPhoneController.dispose();
    _regUsernameController.dispose();
    _regPasswordController.dispose();
    _regUpiController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_registerBusy) return;
    setState(() {
      _registerBusy = true;
      _registerMessage = null;
    });
    final error = await widget.store.registerSalon(
      name: _regNameController.text,
      area: _regAreaController.text,
      phone: _regPhoneController.text,
      username: _regUsernameController.text,
      password: _regPasswordController.text,
      upiId: _regUpiController.text,
      latitude: _regLatitude,
      longitude: _regLongitude,
    );
    if (!mounted) return;
    setState(() {
      _registerBusy = false;
      _registerMessage =
          error ??
          (widget.store.hindi
              ? 'सैलून जुड़ गया। अब ऊपर लॉगिन करो।'
              : 'Salon added. Now log in above.');
      if (error == null) {
        _usernameController.text = _regUsernameController.text.trim();
      }
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool obscure = false,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Future<void> _login() async {
    if (_busy) return;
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
      setState(
        () => _error = widget.store.hindi
            ? 'यूज़रनेम या पासवर्ड ग़लत है। फिर कोशिश करो।'
            : 'Wrong username or password. Please try again.',
      );
    }
    // On success the store notifies and HomeShell swaps in the panel.
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final strings = store.strings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        const Icon(Icons.admin_panel_settings_outlined, size: 56, color: copper),
        const SizedBox(height: 12),
        Text(
          strings.ownerLogin,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          store.hindi
              ? 'अपने सैलून की कतार संभालने के लिए लॉगिन करो।'
              : 'Log in to manage your salon queue.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted(context)),
        ),
        const SizedBox(height: 10),
        Center(child: DemoChip(store: store)),
        const SizedBox(height: 24),
        TextField(
          controller: _usernameController,
          decoration: InputDecoration(
            labelText: store.hindi ? 'यूज़रनेम' : 'Username',
            filled: true,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: true,
          decoration: InputDecoration(
            labelText: store.hindi ? 'पासवर्ड' : 'Password',
            filled: true,
            border: const OutlineInputBorder(),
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
            _busy
                ? (store.hindi ? 'लॉगिन हो रहा है...' : 'Logging in...')
                : strings.logIn,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _border(context)),
          ),
          child: ExpansionTile(
            title: Text(
              strings.addSalon,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              store.hindi
                  ? 'नया सैलून है? यहाँ जोड़ो।'
                  : 'New salon? Register it here.',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              _field(
                _regNameController,
                store.hindi ? 'सैलून का नाम' : 'Salon name',
              ),
              _field(_regAreaController, store.hindi ? 'इलाका' : 'Area'),
              _field(
                _regPhoneController,
                strings.phoneNumber,
                keyboardType: TextInputType.phone,
              ),
              _field(
                _regUsernameController,
                store.hindi ? 'यूज़रनेम चुनो' : 'Choose a username',
              ),
              _field(
                _regPasswordController,
                store.hindi ? 'पासवर्ड चुनो' : 'Choose a password',
                obscure: true,
              ),
              _field(
                _regUpiController,
                store.hindi
                    ? 'UPI ID (वैकल्पिक, ₹20 एडवांस के लिए)'
                    : 'UPI ID (optional, for ₹20 advance)',
              ),
              OutlinedButton.icon(
                onPressed:
                    _capturingLocation ? null : _captureRegisterLocation,
                icon: _capturingLocation
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location, size: 18),
                label: Text(
                  _regLatitude == null
                      ? (store.hindi
                            ? 'सैलून पर खड़े होकर मेरी current location use करो'
                            : 'Use my current location (stand at the salon)')
                      : (store.hindi
                            ? 'Location जुड़ी है · फिर से लो'
                            : 'Location added · capture again'),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _regLatitude == null
                    ? (store.hindi
                          ? 'सिर्फ़ बटन दबाने पर location ली जाएगी और सैलून की public location बनेगी — ग्राहक इसी pin तक रास्ता देखेंगे। घर की location मत जोड़ो, सैलून पर खड़े होकर ही दबाओ।'
                          : 'Location is taken only when you tap, and becomes the salon public location — customers navigate to this pin. Stand at the salon, not at home.')
                    : '${_regLatitude!.toStringAsFixed(5)}, ${_regLongitude!.toStringAsFixed(5)}',
                style: TextStyle(color: _muted(context), fontSize: 12),
              ),
              if (_regLatitude != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() {
                      _regLatitude = null;
                      _regLongitude = null;
                    }),
                    child: Text(
                      store.hindi ? 'Location हटाओ' : 'Remove location',
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              if (_registerMessage != null) ...[
                Text(
                  _registerMessage!,
                  style: const TextStyle(color: copper),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: _registerBusy ? null : _register,
                style: FilledButton.styleFrom(
                  backgroundColor: copper,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  _registerBusy
                      ? strings.registering
                      : (store.hindi ? 'सैलून जोड़ो' : 'Register salon'),
                ),
              ),
            ],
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
  /// '' means all barbers / salon-level queue.
  String _barber = '';
  bool _capturingLocation = false;

  /// True while a NEXT/skip/no-show request is in flight. Without this a
  /// double-tap online sends two queue actions and skips a customer.
  bool _queueBusy = false;

  Future<void> _queueAction(String action) async {
    if (_queueBusy) return;
    setState(() => _queueBusy = true);
    try {
      await widget.store.queueActionOnline(
        widget.salon,
        action,
        barber: _barber,
      );
    } finally {
      if (mounted) setState(() => _queueBusy = false);
    }
  }
  String? _locationMessage;
  final _photoController = TextEditingController();
  String? _photoMessage;
  bool _photoSaving = false;

  /// Saves the photo link from the text field. An empty field keeps an
  /// already-uploaded (data URI) photo; "remove" clears it explicitly.
  Future<void> _savePhoto({bool remove = false}) async {
    final salon = widget.salon;
    final hindi = widget.store.hindi;
    final value = remove ? '' : _photoController.text.trim();
    if (!remove && value.isEmpty && salon.photoUrl.startsWith('data:')) {
      setState(
        () => _photoMessage = hindi
            ? 'Upload वाली फ़ोटो पहले से लगी है। बदलने के लिए नया link डालो, हटाने के लिए "फ़ोटो हटाओ" दबाओ।'
            : 'An uploaded photo is already set. Paste a new link to change it, or tap "Remove photo".',
      );
      return;
    }
    setState(() {
      _photoSaving = true;
      _photoMessage = null;
    });
    final error = await widget.store.updateSalonPhoto(salon, value);
    if (!mounted) return;
    setState(() {
      _photoSaving = false;
      _photoMessage =
          error ??
          (value.isEmpty
              ? (hindi ? 'फ़ोटो हट गई।' : 'Photo removed.')
              : (hindi
                    ? 'फ़ोटो लग गई। ग्राहकों को यही दिखेगी।'
                    : 'Photo saved. Customers will see this.'));
      if (error == null && value.isEmpty) _photoController.clear();
    });
  }

  Future<void> _captureSalonLocation() async {
    if (_capturingLocation) return;
    setState(() {
      _capturingLocation = true;
      _locationMessage = null;
    });
    final (access, lat, lng) = await captureOwnerLocation();
    if (!mounted) return;
    if (lat != null && lng != null) {
      await widget.store.updateSalonLocation(widget.salon, lat, lng);
      if (!mounted) return;
      setState(() {
        _capturingLocation = false;
        _locationMessage = widget.store.hindi
            ? 'सैलून की location update हो गई। ग्राहकों को नया pin दिखेगा।'
            : 'Salon location updated. Customers will see the new pin.';
      });
    } else {
      setState(() {
        _capturingLocation = false;
        _locationMessage = ownerLocationError(access, widget.store.hindi);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // Prefill only a normal link; a data URI is far too long for a field.
    final photo = widget.salon.photoUrl;
    if (photo.startsWith('http://') || photo.startsWith('https://')) {
      _photoController.text = photo;
    }
    // Starts 5-second live polling + loads bookings and today's report.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // If the panel was closed before the first frame, dispose() has
      // already run; opening polling now would leak the 5s timer.
      if (mounted) widget.store.setOwnerPanelOpen(true);
    });
  }

  @override
  void dispose() {
    _photoController.dispose();
    widget.store.setOwnerPanelOpen(false);
    super.dispose();
  }

  Widget _statCard(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _surface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _muted(context), fontSize: 12),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salon = widget.salon;
        final store = widget.store;
        final strings = store.strings;
        final report = store.ownerReport ?? store.localReport(salon);
        // If a refresh removed the selected barber, fall back to all.
        if (_barber.isNotEmpty && !salon.barbers.contains(_barber)) {
          _barber = '';
        }
        final barberQueue = _barber.isEmpty
            ? null
            : salon.queueForBarber(_barber);
        final currentNumber = barberQueue?.nowServing ?? salon.currentNumber;
        final queueEmpty = barberQueue != null
            ? barberQueue.nowServing == 0
            : salon.queueEmpty;
        final bookings =
            widget.store.todayBookings
                .where((b) => b.salonId == salon.id)
                .toList()
              ..sort((a, b) => a.token.compareTo(b.token));
        final current = bookings.where(
          (b) =>
              b.token == currentNumber &&
              b.status == 'waiting' &&
              (_barber.isEmpty || b.barber == _barber),
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    salon.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: DemoChip(store: store)),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: store.logoutOwner,
                  child: Text(strings.logOut),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              store.hindi
                  ? 'अगला दबाओ, हर ग्राहक को नया नंबर लाइव दिखेगा।'
                  : 'One tap on NEXT and every customer sees the new number live.',
              style: TextStyle(color: _muted(context)),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                salon.isOpen
                    ? (store.hindi ? 'सैलून खुला है' : 'Salon is Open')
                    : (store.hindi ? 'सैलून बंद है' : 'Salon is Closed'),
              ),
              value: salon.isOpen,
              onChanged: (value) => store.setOpen(salon, value),
            ),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _border(context)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, color: copper),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.hindi
                                ? 'सैलून की map location'
                                : 'Salon map location',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      // Both coordinates must exist; latitude alone made
                      // longitude! throw for a half-set backend location.
                      salon.latitude == null || salon.longitude == null
                          ? (store.hindi
                                ? 'अभी कोई pin नहीं है — ग्राहक रास्ता नहीं देख पाएँगे।'
                                : 'No pin yet — customers cannot see directions.')
                          : '${salon.latitude!.toStringAsFixed(5)}, ${salon.longitude!.toStringAsFixed(5)}',
                      style: TextStyle(color: _muted(context)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      store.hindi
                          ? 'सैलून पर खड़े होकर बटन दबाओ। यही location ग्राहकों को public दिखेगी; घर की location मत जोड़ो।'
                          : 'Stand at the salon and tap. This location is public to customers; do not add your home.',
                      style: TextStyle(
                        color: _muted(context),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed:
                          _capturingLocation ? null : _captureSalonLocation,
                      icon: _capturingLocation
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location, size: 18),
                      label: Text(
                        store.hindi
                            ? 'मेरी current location use करो'
                            : 'Use my current location',
                      ),
                    ),
                    if (_locationMessage != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _locationMessage!,
                        style: const TextStyle(color: copper),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _border(context)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.photo_outlined, color: copper),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.hindi ? 'सैलून की फ़ोटो' : 'Salon photo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SalonCover(salon: salon, height: 110),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      salon.photoUrl.startsWith('data:')
                          ? (store.hindi
                                ? 'Upload वाली फ़ोटो लगी है। बदलने के लिए नया link डालो।'
                                : 'An uploaded photo is set. Paste a new link to change it.')
                          : (store.hindi
                                ? 'फ़ोटो का link (https://...) डालो। फ़ोन gallery से चुनना अभी app में नहीं है — website से फ़ोटो upload कर सकते हो।'
                                : 'Paste a photo link (https://...). Picking from the phone gallery is not in the app yet — upload a photo from the website instead.'),
                      style: TextStyle(color: _muted(context), fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _photoController,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: store.hindi
                            ? 'फ़ोटो का link (URL)'
                            : 'Photo link (URL)',
                        hintText: 'https://...',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _photoSaving ? null : _savePhoto,
                            style: FilledButton.styleFrom(
                              backgroundColor: ink,
                              minimumSize: const Size(0, 48),
                            ),
                            child: Text(
                              _photoSaving
                                  ? (store.hindi
                                        ? 'Save हो रहा है...'
                                        : 'Saving...')
                                  : (store.hindi
                                        ? 'फ़ोटो save करो'
                                        : 'Save photo'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (salon.photoUrl.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _photoSaving
                                  ? null
                                  : () => _savePhoto(remove: true),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              child: Text(
                                store.hindi
                                    ? 'फ़ोटो हटाओ'
                                    : 'Remove photo',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_photoMessage != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _photoMessage!,
                        style: const TextStyle(color: copper),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _QueueStat(
                      label: strings.nowServing,
                      value: queueEmpty ? '—' : '$currentNumber',
                    ),
                  ),
                  Expanded(
                    child: _QueueStat(
                      label: strings.waiting,
                      value: '${barberQueue?.waiting ?? salon.waiting}',
                    ),
                  ),
                  Expanded(
                    child: _QueueStat(
                      label: store.hindi ? 'आखिरी टोकन' : 'Last token',
                      value: salon.isOpen
                          ? '${barberQueue != null ? barberQueue.nextToken - 1 : salon.lastToken}'
                          : '—',
                    ),
                  ),
                ],
              ),
            ),
            if (salon.barbers.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(store.hindi ? 'सभी बार्बर' : 'All barbers'),
                    selected: _barber.isEmpty,
                    onSelected: (_) => setState(() => _barber = ''),
                  ),
                  for (final barber in salon.barbers)
                    ChoiceChip(
                      label: Text(
                        salon.queueForBarber(barber) == null
                            ? barber
                            : '$barber · ${salon.queueForBarber(barber)!.waiting} ${strings.waiting}',
                      ),
                      selected: _barber == barber,
                      onSelected: (_) => setState(() => _barber = barber),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            PressScale(
              child: FilledButton(
              onPressed: salon.isOpen && !queueEmpty && !_queueBusy
                  ? () => _queueAction('next')
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: copper,
                padding: const EdgeInsets.symmetric(vertical: 22),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                store.hindi ? 'अगला' : 'NEXT',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              !salon.isOpen
                  ? (store.hindi
                        ? 'कतार शुरू करने के लिए सैलून खोलो।'
                        : 'Open the salon to start the queue.')
                  : queueEmpty
                  ? (store.hindi
                        ? 'अभी कोई इंतज़ार में नहीं है।'
                        : 'No one is waiting right now.')
                  : (store.hindi
                        ? 'मौजूदा ग्राहक हो जाए तो अगला दबाओ।'
                        : 'Tap NEXT when the current customer is done.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted(context)),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    store.hindi ? 'आज का हिसाब' : "Today's report",
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: store.hindi ? 'ताज़ा करो' : 'Refresh',
                  onPressed: () {
                    store.refreshOwnerBookings();
                    store.loadOwnerReport();
                  },
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (!store.api.isOnline)
              Text(
                store.hindi
                    ? 'डेमो: इस फ़ोन की बुकिंग से अंदाज़ हिसाब।'
                    : 'Demo: estimated from bookings on this device.',
                style: TextStyle(color: _muted(context), fontSize: 12),
              ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              // Taller cards when the user has large system text, so the
              // stat labels do not overflow.
              childAspectRatio:
                  MediaQuery.textScalerOf(context).scale(10) > 13
                  ? 0.95
                  : 1.35,
              children: [
                _statCard(
                  store.hindi ? 'आज कुल' : 'Total today',
                  '${report.total}',
                ),
                _statCard(store.hindi ? 'हो गया' : 'Done', '${report.done}'),
                _statCard(
                  store.hindi ? 'आया नहीं' : 'No-show',
                  '${report.noShow}',
                ),
                _statCard(
                  store.hindi ? 'रद्द' : 'Cancelled',
                  '${report.cancelled}',
                ),
                _statCard(
                  store.hindi ? 'अंदाज़ कमाई' : 'Est. earnings',
                  '₹${report.estimatedEarnings}',
                ),
                _statCard(
                  store.hindi ? 'व्यस्त घंटा' : 'Busiest hour',
                  report.busiestHour,
                ),
                _statCard(
                  store.hindi ? 'दोबारा आए' : 'Repeat customers',
                  '${report.repeatCustomers}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => shareOnWhatsApp(
                context,
                store.hindi
                    ? '${salon.name} — आज का हिसाब: कुल ${report.total}, '
                          'हो गया ${report.done}, आया नहीं ${report.noShow}, '
                          'रद्द ${report.cancelled}, अंदाज़ कमाई '
                          '₹${report.estimatedEarnings}, व्यस्त घंटा '
                          '${report.busiestHour}, दोबारा आए '
                          '${report.repeatCustomers}।'
                    : '${salon.name} — today: total ${report.total}, '
                          'done ${report.done}, no-show ${report.noShow}, '
                          'cancelled ${report.cancelled}, est. earnings '
                          '₹${report.estimatedEarnings}, busiest hour '
                          '${report.busiestHour}, repeat customers '
                          '${report.repeatCustomers}.',
                hindi: store.hindi,
              ),
              icon: const Icon(Icons.share_outlined),
              label: Text(strings.shareReport),
            ),
            const SizedBox(height: 24),
            Text(
              strings.todaysBookings,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (bookings.isEmpty)
              EmptyState(
                compact: true,
                icon: Icons.event_busy_outlined,
                title: store.hindi
                    ? 'आज अभी कोई बुकिंग नहीं'
                    : 'No bookings yet today',
                subtitle: store.hindi
                    ? 'नई बुकिंग आते ही यहाँ दिखेगी।'
                    : 'New bookings will appear here.',
                actionLabel: strings.retry,
                onAction: () {
                  store.refreshOwnerBookings();
                  store.loadOwnerReport();
                },
              ),
            for (final b in bookings)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: _border(context)),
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
                                      ? (store.hindi ? 'ग्राहक' : 'Customer')
                                      : b.customerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  [
                                    b.serviceName,
                                    if (b.barber.isNotEmpty)
                                      store.hindi
                                          ? 'बार्बर: ${b.barber}'
                                          : 'Barber: ${b.barber}',
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _muted(context),
                                  ),
                                ),
                                if (b.customerPhone.isNotEmpty)
                                  Text(
                                    b.customerPhone,
                                    style: TextStyle(
                                      color: _muted(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (whatsappNumber(b.customerPhone).isNotEmpty)
                            IconButton(
                              tooltip: store.hindi
                                  ? 'WhatsApp करो'
                                  : 'WhatsApp',
                              onPressed: () => openWhatsApp(
                                context,
                                b.customerPhone,
                                hindi: store.hindi,
                                message: store.hindi
                                    ? 'नमस्ते ${b.customerName}, ${salon.name} में आपका टोकन नंबर ${b.token} है।'
                                    : 'Hello ${b.customerName}, your token at ${salon.name} is ${b.token}.',
                              ),
                              icon: const Icon(
                                Icons.chat_outlined,
                                color: Color(0xFF1E7A46),
                              ),
                            ),
                          _BookingStatusChip(status: b.status, hindi: store.hindi),
                        ],
                      ),
                      if (current.any((c) => c.token == b.token)) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                  ),
                                  onPressed: _queueBusy
                                      ? null
                                      : () => _queueAction('skip'),
                                  child: Text(
                                    store.hindi ? 'छोड़ो' : 'Skip',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                  ),
                                  onPressed: _queueBusy
                                      ? null
                                      : () => _queueAction('no-show'),
                                  child: Text(
                                    store.hindi ? 'आया नहीं' : 'No-show',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
  const _BookingStatusChip({required this.status, this.hindi = false});

  final String status;
  final bool hindi;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'done' => hindi ? 'हो गया' : 'Done',
      'skipped' => hindi ? 'छोड़ा' : 'Skipped',
      'no-show' => hindi ? 'आया नहीं' : 'No-show',
      'cancelled' => hindi ? 'रद्द' : 'Cancelled',
      _ => hindi ? 'इंतज़ार में' : 'Waiting',
    };
    final color = switch (status) {
      'done' => const Color(0xFF1E7A46),
      'skipped' => const Color(0xFF8A6D00),
      'no-show' => const Color(0xFFB3261E),
      'cancelled' => const Color(0xFFB3261E),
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
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
