import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'directions.dart';
import 'map_view.dart';
import 'shell_ui.dart';
import 'models.dart';
import 'store.dart';

const ink = Color(0xFF1B1F1E);
const copper = Color(0xFF8F5E33);
const gold = Color(0xFFC9A227);
const cream = Color(0xFFF7F1E7);

/// Shared design tokens (Cycle 2): one radius / spacing / shadow /
/// gradient language for every screen, matching the web palette.
/// Charcoal + gold + cream; no stock imagery anywhere.
abstract final class Hc {
  static const double rCard = 20;
  static const double rInner = 14;
  static const double rPill = 999;
  static const double pagePad = 16;
  static const double gap = 12;
  static const double gapLarge = 20;

  /// Deep charcoal panel gradient (hero, token ticket, queue strip).
  static const LinearGradient charcoalGradient = LinearGradient(
    colors: [Color(0xFF232927), Color(0xFF1B1F1E), Color(0xFF332619)],
    stops: [0, 0.55, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Brushed-gold gradient for progress fills and premium accents.
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFF8F5E33), Color(0xFFC9A227), Color(0xFFE8C877)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Soft warm shadow under raised cards/tiles (lighter in dark mode,
  /// where the border carries the separation instead).
  static List<BoxShadow> softShadow(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: const Color(0xFF2A1E05).withValues(alpha: dark ? 0.35 : 0.10),
        blurRadius: 18,
        offset: const Offset(0, 6),
      ),
    ];
  }

  /// Hairline gold edge used on charcoal panels.
  static Border goldEdge([double alpha = 0.45]) =>
      Border.all(color: gold.withValues(alpha: alpha));
}

/// Opens the profile screen (header avatar, every screen). [onOpenTab]
/// switches the shell's bottom tab (0 Home, 1 My Bookings, 2 List
/// Salon) and [onShowFavourites] jumps Home with the favourites filter
/// on; both are null on standalone pushed pages, where Profile pushes
/// its own page instead.
///
/// Save-gate (user rule): a guest tapping Profile gets the
/// login/create page first; Profile opens only after login.
Future<void> openProfile(
  BuildContext context,
  HaircuttingStore store, {
  ValueChanged<int>? onOpenTab,
  VoidCallback? onShowFavourites,
}) async {
  if (!store.isLoggedIn) {
    final loggedIn = await ensureAccount(context, store);
    if (!loggedIn || !context.mounted) return;
  }
  Navigator.of(context).push(
    fadeSlideRoute(
      ProfileScreen(
        store: store,
        onOpenTab: onOpenTab,
        onShowFavourites: onShowFavourites,
      ),
    ),
  );
}

/// What the login gate returned: logged in, chose the guest-token
/// option (booking only), or backed out.
enum AccountGateResult { loggedIn, guest, cancelled }

/// Save-gate: already logged in -> true at once. Guest -> the
/// login/create page opens on top of the current screen (the screen
/// underneath keeps its state, so form text never flies away) and
/// this returns true only after a successful login, letting the
/// caller finish the pending save by itself.
Future<bool> ensureAccount(
  BuildContext context,
  HaircuttingStore store, {
  String? reason,
}) async {
  if (store.isLoggedIn) return true;
  final result = await Navigator.of(context).push<AccountGateResult>(
    fadeSlideRoute(AccountLoginScreen(store: store, reason: reason)),
  );
  return result == AccountGateResult.loggedIn && store.isLoggedIn;
}

/// Booking gate: like [ensureAccount] but with the small
/// "get token without account" option, clearly labelled that the
/// booking will not be saved in an account.
Future<AccountGateResult> ensureAccountForBooking(
  BuildContext context,
  HaircuttingStore store,
) async {
  if (store.isLoggedIn) return AccountGateResult.loggedIn;
  final result = await Navigator.of(context).push<AccountGateResult>(
    fadeSlideRoute(AccountLoginScreen(store: store, allowGuest: true)),
  );
  return result ?? AccountGateResult.cancelled;
}

/// Customer login / create-account page (mobile + password).
/// Pops [AccountGateResult.loggedIn] on success so the pending work
/// underneath resumes; with [allowGuest] also offers the guest-token
/// option for booking.
class AccountLoginScreen extends StatefulWidget {
  const AccountLoginScreen({
    super.key,
    required this.store,
    this.reason,
    this.allowGuest = false,
  });

  final HaircuttingStore store;

  /// Why login is needed right now (shown under the title).
  final String? reason;
  final bool allowGuest;

  @override
  State<AccountLoginScreen> createState() => _AccountLoginScreenState();
}

class _AccountLoginScreenState extends State<AccountLoginScreen> {
  bool _createMode = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _phoneController.text = widget.store.displayPhone;
    _nameController.text = widget.store.displayName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // Double-tap guard.
    setState(() {
      _busy = true;
      _error = null;
    });
    final store = widget.store;
    final error = _createMode
        ? await store.registerAccount(
            name: _nameController.text,
            phone: _phoneController.text,
            password: _passwordController.text,
          )
        : await store.loginAccount(
            phone: _phoneController.text,
            password: _passwordController.text,
          );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      // Error stays on the page with the form intact; the same
      // button retries (backend down -> error + retry, no fake save).
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(AccountGateResult.loggedIn);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final strings = store.strings;
    final hindi = store.hindi;
    return Scaffold(
      appBar: AppHeader(
        initials: initialsFor(store.displayName),
        hindi: hindi,
        showBack: true,
        onProfileTap: () {},
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            Text(
              _createMode ? strings.createAccount : strings.loginTitle,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.reason ?? strings.loginNeededSave,
              style: TextStyle(color: _muted(context), height: 1.45),
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(strings.loginTitle),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(strings.createAccount),
                ),
              ],
              selected: {_createMode},
              onSelectionChanged: _busy
                  ? null
                  : (selection) => setState(() {
                      _createMode = selection.first;
                      _error = null;
                    }),
            ),
            const SizedBox(height: 16),
            SectionCard(
              icon: Icons.person_outline,
              title: _createMode
                  ? strings.createAccount
                  : strings.loginTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_createMode)
                    LabelledField(
                      label: strings.yourName,
                      controller: _nameController,
                      hint: hindi ? 'तुम्हारा नाम' : 'Your name',
                      textCapitalization: TextCapitalization.words,
                    ),
                  LabelledField(
                    label: strings.phoneNumber,
                    controller: _phoneController,
                    hint: strings.phoneHint,
                    keyboardType: TextInputType.phone,
                  ),
                  LabelledField(
                    label: strings.accountPassword,
                    controller: _passwordController,
                    hint: strings.accountPasswordHint,
                    obscureText: !_showPassword,
                    suffixIcon: IconButton(
                      tooltip: _showPassword
                          ? (hindi ? 'पासवर्ड छुपाओ' : 'Hide password')
                          : (hindi ? 'पासवर्ड दिखाओ' : 'Show password'),
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                      icon: Icon(
                        _showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB3261E).withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFB3261E).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                    ),
                    onPressed: _busy ? null : _submit,
                    icon: _busy
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_open_outlined),
                    label: Text(
                      _busy
                          ? (hindi ? 'रुको...' : 'Please wait...')
                          : (_error != null
                                ? strings.retry
                                : (_createMode
                                      ? strings.createAccount
                                      : strings.loginTitle)),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.allowGuest) ...[
              const SizedBox(height: 18),
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(
                          context,
                        ).pop(AccountGateResult.guest),
                  child: Text(strings.guestTokenOption),
                ),
              ),
              Center(
                child: Text(
                  strings.guestTokenNote,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _muted(context),
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Picks a salon photo from the gallery and compresses it to a JPEG
/// data URI the backend accepts (decoded photo max 200 KB): resize to
/// at most 1024px, then step quality/size down until it fits.
/// Returns (dataUri, error); both null when the picker was cancelled.
Future<(String?, String?)> pickAndCompressSalonPhoto({
  required bool hindi,
}) async {
  try {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (picked == null) return (null, null);
    final bytes = await picked.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return (
        null,
        hindi
            ? 'ये फ़ोटो नहीं खुली। दूसरी फ़ोटो चुनो।'
            : 'This photo could not be opened. Pick another photo.',
      );
    }
    var image = decoded;
    if (image.width > 1024 || image.height > 1024) {
      image = img.copyResize(
        image,
        width: image.width >= image.height ? 1024 : null,
        height: image.height > image.width ? 1024 : null,
      );
    }
    // Backend limit is 200 KB decoded; aim under 190 KB.
    const maxBytes = 190 * 1024;
    for (final quality in [82, 72, 62, 52, 42]) {
      final jpg = img.encodeJpg(image, quality: quality);
      if (jpg.length <= maxBytes) {
        return ('data:image/jpeg;base64,${base64Encode(jpg)}', null);
      }
    }
    final smaller = img.copyResize(
      image,
      width: (image.width * 0.7).round(),
      height: (image.height * 0.7).round(),
    );
    final jpg = img.encodeJpg(smaller, quality: 55);
    if (jpg.length <= maxBytes) {
      return ('data:image/jpeg;base64,${base64Encode(jpg)}', null);
    }
    return (
      null,
      hindi
          ? 'फ़ोटो बहुत बड़ी है। छोटी फ़ोटो चुनो।'
          : 'Photo is too large. Pick a smaller photo.',
    );
  } catch (_) {
    return (
      null,
      hindi
          ? 'फ़ोटो नहीं जुड़ी। फिर कोशिश करो।'
          : 'Photo was not added. Please try again.',
    );
  }
}

/// Section heading: small gold rule + title, same on every screen.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            gradient: Hc.goldGradient,
            borderRadius: BorderRadius.circular(Hc.rPill),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Gentle 3D tilt on mouse hover (desktop/web); on touch screens it is
/// a plain pass-through so scrolling is never fought. Reduced-motion
/// users get no transform at all.
class TiltCard extends StatefulWidget {
  const TiltCard({super.key, required this.child});

  final Widget child;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  Offset _tilt = Offset.zero;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return MouseRegion(
      onHover: (event) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || !box.hasSize) return;
        final local = box.globalToLocal(event.position);
        final dx = (local.dx / box.size.width - 0.5).clamp(-0.5, 0.5);
        final dy = (local.dy / box.size.height - 0.5).clamp(-0.5, 0.5);
        setState(() => _tilt = Offset(dx, dy));
      },
      onExit: (_) => setState(() => _tilt = Offset.zero),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transformAlignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0009)
          ..rotateX(-_tilt.dy * 0.07)
          ..rotateY(_tilt.dx * 0.07),
        child: widget.child,
      ),
    );
  }
}

/// Ticket perforation: dashed line with punched side notches, so the
/// token card reads like a real paper ticket. Notches take the page
/// colour, so they look cut out of the charcoal panel.
class TicketDivider extends StatelessWidget {
  const TicketDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).scaffoldBackgroundColor;
    return SizedBox(
      height: 22,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const dash = 7.0;
                final count = (constraints.maxWidth / (dash * 2)).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < count; i++)
                      Container(
                        width: dash,
                        height: 1.6,
                        decoration: BoxDecoration(
                          color: gold.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(Hc.rPill),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Positioned(
            left: -31,
            top: 0,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: page, shape: BoxShape.circle),
            ),
          ),
          Positioned(
            right: -31,
            top: 0,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: page, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated queue progress: gold fill glides to the new fraction and a
/// scissors marker rides the leading edge. Instant with reduced motion.
class QueueProgressBar extends StatelessWidget {
  const QueueProgressBar({super.key, required this.fraction, this.onDark = true});

  final double fraction;

  /// True on the charcoal ticket; false on light salon cards, where the
  /// track switches to a copper tint so it stays visible.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: fraction.clamp(0.0, 1.0)),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 9,
                  decoration: BoxDecoration(
                    color: onDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : copper.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(Hc.rPill),
                    border: Border.all(
                      color: onDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : copper.withValues(alpha: 0.28),
                    ),
                  ),
                ),
                Container(
                  height: 9,
                  width: width * value,
                  decoration: BoxDecoration(
                    gradient: Hc.goldGradient,
                    borderRadius: BorderRadius.circular(Hc.rPill),
                    boxShadow: [
                      BoxShadow(
                        color: gold.withValues(alpha: 0.45),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                if (value > 0.02 && value < 0.99)
                  Positioned(
                    left: (width * value - 11).clamp(0.0, width - 22),
                    top: -7,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: ink,
                        shape: BoxShape.circle,
                        border: Border.all(color: gold, width: 1.4),
                      ),
                      child: const Icon(
                        Icons.content_cut,
                        size: 12,
                        color: gold,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Booking-success check: gold ring + check pops in once. Shown on the
/// token screen right after a fresh booking (see MyBookingScreen).
class SuccessCheck extends StatelessWidget {
  const SuccessCheck({super.key, this.size = 54});

  final double size;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 560),
      curve: Curves.elasticOut,
      builder: (context, value, child) => Transform.scale(
        scale: 0.6 + 0.4 * value,
        child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: Hc.goldGradient,
          boxShadow: [
            BoxShadow(color: gold.withValues(alpha: 0.45), blurRadius: 16),
          ],
        ),
        child: Icon(Icons.check, size: size * 0.55, color: ink),
      ),
    );
  }
}

/// Shimmer-free skeleton rows for loading lists: soft pulsing blocks in
/// the card shape, so layout does not jump when data lands. Static
/// blocks with reduced motion.
class SkeletonCards extends StatefulWidget {
  const SkeletonCards({super.key, this.count = 3, this.hindi = false});

  final int count;
  final bool hindi;

  @override
  State<SkeletonCards> createState() => _SkeletonCardsState();
}

class _SkeletonCardsState extends State<SkeletonCards>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _block(double width, double height, double alpha) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: gold.withValues(alpha: alpha),
      borderRadius: BorderRadius.circular(8),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.hindi ? 'लोड हो रहा है' : 'Loading',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final pulse = 0.10 + 0.10 * _controller.value;
          return Column(
            children: [
              for (var i = 0; i < widget.count; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _surface(context),
                    borderRadius: BorderRadius.circular(Hc.rCard),
                    border: Border.all(color: _border(context)),
                  ),
                  child: Row(
                    children: [
                      _block(52, 52, pulse + 0.06),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _block(150, 14, pulse),
                            const SizedBox(height: 9),
                            _block(210, 11, pulse * 0.8),
                            const SizedBox(height: 9),
                            _block(96, 11, pulse * 0.65),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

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
          right: 26,
          top: -44,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: gold.withValues(alpha: 0.28),
                width: 1.4,
              ),
            ),
          ),
        ),
        // Diagonal gold hairlines: barber-pole depth without a photo.
        for (var i = 0; i < 3; i++)
          Positioned(
            right: 58.0 + i * 16,
            top: -18,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(
                width: 2,
                height: height + 44,
                color: gold.withValues(alpha: 0.13 - i * 0.03),
              ),
            ),
          ),
        Positioned(
          left: 16,
          bottom: 6,
          child: Text(
            salon.name.isNotEmpty ? salon.name[0] : 'H',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.94),
              fontSize: height * 0.52,
              fontWeight: FontWeight.w900,
              height: 1,
              shadows: const [
                Shadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 4)),
              ],
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 12,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: gold.withValues(alpha: 0.55)),
            ),
            child: const Icon(Icons.content_cut, color: gold, size: 19),
          ),
        ),
      ],
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _photoWidget(salon.photoUrl, fallback),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x14000000), Color(0x00000000), Color(0x47000000)],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
        ],
      ),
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
    // Online but unreachable means the sample list is on screen
    // again, so the chip must come back with it.
    if (store.api.isOnline && !store.serverUnreachable) {
      return const SizedBox.shrink();
    }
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
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 480),
              curve: Curves.easeOutBack,
              builder: (context, value, child) => Transform.scale(
                scale: 0.82 + 0.18 * value,
                child: Opacity(
                  opacity: value.clamp(0.0, 1.0),
                  child: child,
                ),
              ),
              child: SizedBox(
                width: compact ? 76 : 104,
                height: compact ? 76 : 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: compact ? 76 : 104,
                      height: compact ? 76 : 104,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: gold.withValues(alpha: 0.30),
                          width: 1.4,
                        ),
                      ),
                    ),
                    Container(
                      width: compact ? 58 : 80,
                      height: compact ? 58 : 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: gold.withValues(alpha: 0.13),
                      ),
                    ),
                    Container(
                      width: compact ? 46 : 62,
                      height: compact ? 46 : 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            gold.withValues(alpha: 0.30),
                            copper.withValues(alpha: 0.22),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: compact ? 24 : 31,
                        color: copper,
                      ),
                    ),
                    Positioned(
                      right: compact ? 6 : 10,
                      top: compact ? 4 : 8,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: gold,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      left: compact ? 4 : 8,
                      bottom: compact ? 8 : 14,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: copper.withValues(alpha: 0.7),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(Hc.rPill),
        border: Border.all(color: color.withValues(alpha: 0.45)),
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

/// Verified tick — rendered only when salon.verified is true.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, required this.salon, this.hindi = false});

  final Salon salon;
  final bool hindi;

  @override
  Widget build(BuildContext context) {
    if (!salon.verified) return const SizedBox.shrink();
    return Tooltip(
      message: hindi ? 'जाँचा हुआ सैलून' : 'Verified salon',
      child: const Icon(Icons.verified, size: 18, color: Color(0xFF1E7A46)),
    );
  }
}

/// Offer strip, e.g. "Weekday offer · 10% off". Nothing when no offer.
class OfferBanner extends StatelessWidget {
  const OfferBanner({super.key, required this.salon, this.hindi = false});

  final Salon salon;
  final bool hindi;

  @override
  Widget build(BuildContext context) {
    final offer = salon.offer;
    if (offer == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            gold.withValues(alpha: 0.26),
            gold.withValues(alpha: 0.10),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(Hc.rInner),
        border: Border.all(color: gold.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: gold.withValues(alpha: 0.28),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.local_offer_outlined,
              size: 16,
              color: copper,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hindi
                  ? '${offer.title} · ${offer.percent}% छूट'
                  : '${offer.title} · ${offer.percent}% off',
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
    );
  }
}

/// Heart button for favourite salons. Saving a favourite needs an
/// account: a guest tap opens the login/create page, and after login
/// the favourite saves by itself (pending work resumes).
class FavouriteButton extends StatefulWidget {
  const FavouriteButton({
    super.key,
    required this.store,
    required this.salon,
    this.onDark = false,
  });

  final HaircuttingStore store;
  final Salon salon;

  /// True on top of a cover photo (dark circle behind the heart).
  final bool onDark;

  @override
  State<FavouriteButton> createState() => _FavouriteButtonState();
}

class _FavouriteButtonState extends State<FavouriteButton> {
  bool _busy = false;

  Future<void> _tap() async {
    if (_busy) return; // Double-tap guard.
    final store = widget.store;
    final wasFav = store.isFavourite(widget.salon);
    setState(() => _busy = true);
    try {
      if (!store.isLoggedIn) {
        final loggedIn = await ensureAccount(context, store);
        if (!loggedIn || !mounted) return;
        // Login sync may already have brought this favourite in;
        // only toggle when the state is not what the tap asked for.
        if (store.isFavourite(widget.salon) == !wasFav) return;
      }
      final error = await store.toggleFavourite(widget.salon);
      if (!mounted) return;
      if (error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      } else if (!wasFav) {
        HapticFeedback.selectionClick();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final salon = widget.salon;
    final onDark = widget.onDark;
    final fav = store.isFavourite(salon);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final button = IconButton(
      tooltip: fav
          ? (store.hindi ? 'पसंदीदा से हटाओ' : 'Remove from favourites')
          : (store.hindi ? 'पसंदीदा में जोड़ो' : 'Add to favourites'),
      onPressed: _busy ? null : _tap,
      icon: AnimatedSwitcher(
        duration: reduce
            ? Duration.zero
            : const Duration(milliseconds: 320),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: Tween<double>(begin: 0.55, end: 1).animate(
            CurvedAnimation(parent: animation, curve: Curves.elasticOut),
          ),
          child: child,
        ),
        child: Icon(
          fav ? Icons.favorite : Icons.favorite_border,
          key: ValueKey(fav),
          color: fav
              ? const Color(0xFFC62828)
              : (onDark ? Colors.white : copper),
        ),
      ),
    );
    if (!onDark) return button;
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        shape: BoxShape.circle,
      ),
      child: button,
    );
  }
}

String dayLabel(String key, bool hindi) {
  return switch (key) {
    'mon' => hindi ? 'सोमवार' : 'Monday',
    'tue' => hindi ? 'मंगलवार' : 'Tuesday',
    'wed' => hindi ? 'बुधवार' : 'Wednesday',
    'thu' => hindi ? 'गुरुवार' : 'Thursday',
    'fri' => hindi ? 'शुक्रवार' : 'Friday',
    'sat' => hindi ? 'शनिवार' : 'Saturday',
    'sun' => hindi ? 'रविवार' : 'Sunday',
    _ => key,
  };
}

/// Small read-only chips row (amenities / languages).
class InfoChips extends StatelessWidget {
  const InfoChips({super.key, required this.icon, required this.values});

  final IconData icon;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          Chip(
            avatar: Icon(icon, size: 16, color: copper),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

String queueText(Salon salon, {bool hindi = false}) {
  if (salon.isHolidayToday) {
    return hindi ? 'आज छुट्टी है' : 'Holiday today';
  }
  if (!salon.isOpen) return hindi ? 'अभी बंद है' : 'Closed now';
  if (salon.queuePaused) {
    return hindi
        ? 'नए नंबर थोड़ी देर बंद हैं'
        : 'New tokens paused for a while';
  }
  if (salon.queueEmpty) {
    return hindi ? 'कोई इंतज़ार में नहीं — सीधे आओ' : 'No one waiting — walk in';
  }
  return hindi
      ? 'अभी ${salon.currentNumber} चल रहा है · ${salon.waiting} इंतज़ार में'
      : 'Now serving ${salon.currentNumber} · ${salon.waiting} waiting';
}

/// Live strip text for the top of a salon card:
/// "Khula · 4 waiting · lagbhag 20-40 min" / closed / paused / free.
/// ETA range = people in queue per barber x shortest..longest active
/// service time. It is a rough range, and says so.
String liveStripText(Salon salon, {bool hindi = false}) {
  if (salon.isHolidayToday) return hindi ? 'आज छुट्टी है' : 'Holiday today';
  if (!salon.isOpen) {
    return hindi
        ? 'बंद · ${salon.hoursTextFor(hindi: true)}'
        : 'Closed · ${salon.hoursText}';
  }
  if (salon.queuePaused) {
    return hindi
        ? 'खुला · नए नंबर थोड़ी देर बंद'
        : 'Open · new tokens paused';
  }
  final waiting = salon.waiting;
  if (waiting == 0) {
    return hindi ? 'खुला · अभी खाली, सीधे आओ' : 'Open · free now, walk in';
  }
  final barberCount = salon.barbers.isEmpty ? 1 : salon.barbers.length;
  final perBarber = (waiting + barberCount - 1) ~/ barberCount;
  final pool = salon.activeServices.isNotEmpty
      ? salon.activeServices
      : salon.services;
  var eta = '';
  if (pool.isNotEmpty) {
    final minutes = pool.map((s) => s.minutes).where((m) => m > 0).toList();
    if (minutes.isNotEmpty) {
      final low = perBarber * minutes.reduce((a, b) => a < b ? a : b);
      final high = perBarber * minutes.reduce((a, b) => a > b ? a : b);
      eta = low == high
          ? (hindi ? ' · लगभग $low मिनट' : ' · about $low min')
          : (hindi
                ? ' · लगभग $low-$high मिनट'
                : ' · about $low-$high min');
    }
  }
  return hindi
      ? 'खुला · $waiting इंतज़ार में$eta'
      : 'Open · $waiting waiting$eta';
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
            offset: Offset(0, 18 * (1 - t)),
            child: Transform.scale(
              scale: 0.985 + 0.015 * t,
              child: child,
            ),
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
        scale: (_down && !reduce) ? 0.965 : 1,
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
    this.onOpenTab,
    this.onShowFavourites,
    this.favouritesRequest = 0,
    this.initialFavouritesOnly = false,
  });

  final HaircuttingStore store;
  final VoidCallback onBooked;

  /// Shell tab switch / favourites jump, threaded to the detail and
  /// profile screens so their menu actions land on the right tab.
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;

  /// Bumped by the shell when Profile asks for favourites; each new
  /// value turns the favourites filter on (the tab stays mounted, so a
  /// plain bool would not re-apply after the user toggles it off).
  final int favouritesRequest;
  final bool initialFavouritesOnly;

  @override
  State<SalonListScreen> createState() => _SalonListScreenState();
}

/// Home list ordering. Nearby = searched place / GPS / sample distance.
enum _SalonSort { nearby, rating, priceLow, priceHigh }

class _SalonListScreenState extends State<SalonListScreen> {
  String _query = '';
  bool _openOnly = false;
  bool _rating4Plus = false;
  bool _emptyNow = false;
  bool _favouritesOnly = false;
  _SalonSort _sort = _SalonSort.nearby;
  bool _showMap = false;
  bool _locating = false;
  final _searchController = TextEditingController();

  /// City/place picked from the search suggestions. While set, salon
  /// distances and nearby sorting are measured from this place and the
  /// map centres on it.
  PlaceSuggestion? _place;
  List<PlaceSuggestion> _placeSuggestions = const [];
  bool _placeSearching = false;
  String? _placeMessage;
  Timer? _placeDebounce;

  /// Bumped per lookup so a slow earlier response cannot overwrite the
  /// suggestions for what the user typed later.
  int _placeSearchSeq = 0;

  @override
  void initState() {
    super.initState();
    _favouritesOnly = widget.initialFavouritesOnly;
  }

  @override
  void didUpdateWidget(SalonListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.favouritesRequest != oldWidget.favouritesRequest) {
      _favouritesOnly = true;
    }
  }

  @override
  void dispose() {
    _placeDebounce?.cancel();
    _placeSearchSeq++;
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _openOnly ||
      _rating4Plus ||
      _emptyNow ||
      _favouritesOnly ||
      _sort != _SalonSort.nearby ||
      _place != null;

  void _clearFilters() {
    _placeDebounce?.cancel();
    _placeSearchSeq++;
    setState(() {
      _query = '';
      _openOnly = false;
      _rating4Plus = false;
      _emptyNow = false;
      _favouritesOnly = false;
      _sort = _SalonSort.nearby;
      _place = null;
      _placeSuggestions = const [];
      _placeSearching = false;
      _placeMessage = null;
      _searchController.clear();
    });
  }

  /// Distance used for cards, sorting and the map card: from the
  /// searched place when one is picked (null = salon has no pin), else
  /// the store's GPS/sample distance.
  double? _distanceKmFor(Salon salon) {
    final place = _place;
    if (place != null) return distanceKmFromPlace(place, salon);
    return widget.store.distanceKmTo(salon);
  }

  String _distanceLabel(Salon salon) {
    final km = _distanceKmFor(salon);
    if (km == null) {
      return widget.store.hindi ? 'दूरी नहीं' : 'distance unknown';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  void _openSalon(Salon salon) {
    Navigator.of(context).push(
      fadeSlideRoute(
        SalonDetailScreen(
          store: widget.store,
          salon: salon,
          onBooked: widget.onBooked,
          onOpenTab: widget.onOpenTab,
          onShowFavourites: widget.onShowFavourites,
        ),
      ),
    );
  }

  /// Search box typing: the salon list filters locally at once (name /
  /// city / area / service), and place suggestions are looked up after
  /// a short pause so Nominatim is not hit on every keystroke.
  void _onSearchChanged(String value) {
    setState(() => _query = value);
    _placeDebounce?.cancel();
    final query = value.trim();
    if (query.length < 3) {
      _placeSearchSeq++;
      setState(() {
        _placeSuggestions = const [];
        _placeSearching = false;
        _placeMessage = null;
      });
      return;
    }
    _placeDebounce = Timer(
      const Duration(milliseconds: 600),
      () => _lookupPlaces(query),
    );
  }

  Future<void> _lookupPlaces(String query) async {
    if (!mounted) return;
    final seq = ++_placeSearchSeq;
    setState(() {
      _placeSearching = true;
      _placeMessage = null;
    });
    try {
      final places = await searchPlaces(query);
      if (!mounted || seq != _placeSearchSeq) return;
      setState(() {
        _placeSearching = false;
        _placeSuggestions = places;
        _placeMessage = places.isEmpty
            ? (widget.store.hindi
                  ? 'ये जगह नहीं मिली। शहर या इलाके का नाम बदलकर देखो।'
                  : 'Place not found. Try another city or area name.')
            : null;
      });
    } catch (_) {
      if (!mounted || seq != _placeSearchSeq) return;
      setState(() {
        _placeSearching = false;
        _placeSuggestions = const [];
        _placeMessage = widget.store.hindi
            ? 'जगह खोज नहीं पाई। इंटरनेट देखकर फिर कोशिश करो — सैलून की खोज फिर भी चल रही है।'
            : 'Could not search places. Check your internet and try again — salon search still works.';
      });
    }
  }

  /// Picking a place: distances/sorting now come from there and the map
  /// centres there. The search text clears so the place name itself
  /// does not filter every salon out; the chip below shows the place.
  void _selectPlace(PlaceSuggestion place) {
    _placeDebounce?.cancel();
    _placeSearchSeq++;
    setState(() {
      _place = place;
      _sort = _SalonSort.nearby;
      _query = '';
      _searchController.clear();
      _placeSuggestions = const [];
      _placeSearching = false;
      _placeMessage = null;
    });
  }

  void _clearPlace() {
    setState(() => _place = null);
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

  /// Refresh button in the location panel: pull the salon list again
  /// and, when GPS is already on, take a fresh fix. It never pops a
  /// permission dialog on its own — that is the Live location button.
  Future<void> _refreshHome() async {
    final store = widget.store;
    await store.refreshFromServer();
    if (store.hasRealLocation) {
      await store.refreshLocation();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          store.serverUnreachable
              ? store.strings.serverUnreachable
              : (store.hindi ? 'सैलून सूची ताज़ा हो गई।' : 'Salon list refreshed.'),
        ),
      ),
    );
  }

  String _sortLabel(_SalonSort sort) {
    final strings = widget.store.strings;
    return switch (sort) {
      _SalonSort.nearby => strings.nearbyFirst,
      _SalonSort.rating => strings.ratingFirst,
      _SalonSort.priceLow => strings.priceLowFirst,
      _SalonSort.priceHigh => strings.priceHighFirst,
    };
  }

  /// Dark charcoal location panel: place name, live-location state,
  /// refresh, and the white search box inside it.
  Widget _locationPanel(BuildContext context, String placeName) {
    final store = widget.store;
    final strings = store.strings;
    final hindi = store.hindi;
    final liveText = _place != null
        ? (hindi
              ? '${_place!.name} से दूरी दिख रही है'
              : 'Distances are from ${_place!.name}')
        : store.hasRealLocation
        ? (hindi
              ? 'Live location चालू · GPS से असली दूरी'
              : 'Live location on · real GPS distance')
        : (hindi
              ? 'Live location बंद · नमूना दूरी दिख रही है'
              : 'Live location off · sample distances shown');
    return Container(
      decoration: BoxDecoration(
        gradient: Hc.charcoalGradient,
        borderRadius: BorderRadius.circular(24),
        border: Hc.goldEdge(0.40),
        boxShadow: Hc.softShadow(context),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const HeroShine(),
            Positioned(
              right: -34,
              top: -46,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: gold.withValues(alpha: 0.13),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: gold.withValues(alpha: 0.18),
                          border: Border.all(
                            color: gold.withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Icon(
                          Icons.place_outlined,
                          color: gold,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              placeName.isNotEmpty
                                  ? placeName
                                  : (hindi ? 'तुम्हारे आस-पास' : 'Around you'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: store.hasRealLocation
                                        ? const Color(0xFF4CAF50)
                                        : gold,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    liveText,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: DemoChip(store: store)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // White search box inside the dark panel.
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(color: ink, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: strings.searchSalonHint,
                      hintStyle: const TextStyle(color: Color(0xFF7A6F5F)),
                      prefixIcon: const Icon(Icons.search, color: copper),
                      suffixIcon: _placeSearching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: strings.clearSearch,
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                              icon: const Icon(Icons.close, color: copper),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: gold, width: 1.8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE8C877),
                            side: BorderSide(
                              color: gold.withValues(alpha: 0.65),
                            ),
                            minimumSize: const Size(0, 46),
                          ),
                          onPressed: _locating ? null : _useMyLocation,
                          icon: _locating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  store.hasRealLocation
                                      ? Icons.my_location
                                      : Icons.location_searching,
                                  size: 18,
                                ),
                          label: Text(
                            strings.liveLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Tooltip(
                        message: hindi ? 'ताज़ा करो' : 'Refresh',
                        child: InkWell(
                          onTap: _refreshHome,
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.10),
                              border: Border.all(
                                color: gold.withValues(alpha: 0.55),
                              ),
                            ),
                            child: const Icon(
                              Icons.refresh,
                              color: Color(0xFFE8C877),
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One filter chip in the home row (soft pill, gold when on).
  Widget _filterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
    IconData? icon,
  }) {
    return FilterChip(
      avatar: icon == null ? null : Icon(icon, size: 16),
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
    );
  }

  /// Listing card: tall photo on the left with the open/closed chip on
  /// it, avatar initials + name, area, rating/offer badge, waiting and
  /// distance, price big at the bottom-right, favourite heart in a
  /// round button at the card's top-right corner.
  Widget _salonCard(BuildContext context, Salon salon, int index) {
    final store = widget.store;
    final strings = store.strings;
    final hindi = store.hindi;
    final offer = salon.offer;
    return StaggerIn(
      index: index,
      child: Container(
        key: ValueKey(salon.id),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Hc.rCard),
          boxShadow: Hc.softShadow(context),
        ),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Hc.rCard),
            side: BorderSide(color: _border(context)),
          ),
          child: InkWell(
            onTap: () => _openSalon(salon),
            child: Stack(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 116,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            SalonCover(salon: salon, height: 190),
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: salon.isOpen
                                      ? const Color(0xFF1E7A46)
                                      : const Color(0xFFB3261E),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  salon.isOpen
                                      ? (hindi ? 'खुला' : 'Open')
                                      : (hindi ? 'बंद' : 'Closed'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Live status strip, top of the card:
                              // open/closed, waiting, ETA range.
                              Padding(
                                padding: const EdgeInsets.only(right: 42),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (salon.isOpen &&
                                            !salon.queuePaused &&
                                            !salon.isHolidayToday)
                                        ? const Color(0xFF1E7A46)
                                              .withValues(alpha: 0.13)
                                        : const Color(0xFFB3261E)
                                              .withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: (salon.isOpen &&
                                              !salon.queuePaused &&
                                              !salon.isHolidayToday)
                                          ? const Color(0xFF1E7A46)
                                                .withValues(alpha: 0.5)
                                          : const Color(0xFFB3261E)
                                                .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: salon.isOpen &&
                                                  !salon.queuePaused &&
                                                  !salon.isHolidayToday
                                              ? const Color(0xFF1E7A46)
                                              : const Color(0xFFB3261E),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          liveStripText(salon, hindi: hindi),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              Padding(
                                padding: const EdgeInsets.only(right: 42),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: Hc.charcoalGradient,
                                        border: Border.all(
                                          color: gold.withValues(alpha: 0.6),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        initialsFor(salon.name),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          color: Color(0xFFE8C877),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              salon.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 16.5,
                                                fontWeight: FontWeight.w900,
                                                height: 1.2,
                                              ),
                                            ),
                                          ),
                                          if (salon.verified) ...[
                                            const SizedBox(width: 5),
                                            VerifiedBadge(
                                              salon: salon,
                                              hindi: hindi,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  Icon(
                                    Icons.place_outlined,
                                    size: 15,
                                    color: _muted(context),
                                  ),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      salon.placeText.isNotEmpty
                                          ? salon.placeText
                                          : (hindi ? 'इलाका नहीं' : 'Area not set'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _muted(context),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: gold.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: gold.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.star,
                                          size: 13,
                                          color: Color(0xFFE3A008),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${salon.rating.toStringAsFixed(1)} (${salon.reviewCount})',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (offer != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E7A46)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: const Color(0xFF1E7A46)
                                              .withValues(alpha: 0.45),
                                        ),
                                      ),
                                      child: Text(
                                        hindi
                                            ? '${offer.percent}% छूट'
                                            : '${offer.percent}% off',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF1E7A46),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                queueText(salon, hindi: hindi),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (salon.barberQueues.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  salon.barberQueues
                                      .map(
                                        (q) =>
                                            '${q.barber}: ${q.waiting} ${hindi ? 'इंतज़ार में' : 'waiting'}',
                                      )
                                      .join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _muted(context),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (salon.isOpen &&
                                  !salon.queuePaused &&
                                  salon.waiting > 0 &&
                                  salon.lastToken > 0) ...[
                                const SizedBox(height: 8),
                                QueueProgressBar(
                                  fraction:
                                      salon.currentNumber / salon.lastToken,
                                  onDark: false,
                                ),
                              ],
                              const Spacer(),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.near_me_outlined,
                                              size: 14,
                                              color: _muted(context),
                                            ),
                                            const SizedBox(width: 3),
                                            Flexible(
                                              child: Text(
                                                _distanceLabel(salon),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: _muted(context),
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.schedule_outlined,
                                              size: 14,
                                              color: _muted(context),
                                            ),
                                            const SizedBox(width: 3),
                                            Flexible(
                                              child: Text(
                                                salon.hoursTextFor(
                                                  hindi: hindi,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: _muted(context),
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (salon.isOpen &&
                                            !salon.queuePaused &&
                                            !salon.isHolidayToday)
                                          Text(
                                            '${strings.nextToken} ${salon.lastToken + 1}',
                                            style: const TextStyle(
                                              color: copper,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    hindi
                                        ? '₹${salon.cheapestPrice} से'
                                        : '₹${salon.cheapestPrice} onwards',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: copper,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _surface(context),
                      border: Border.all(color: _border(context)),
                    ),
                    child: FavouriteButton(store: store, salon: salon),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final salons = widget.store.salons.where((salon) {
          if (_favouritesOnly && !widget.store.isFavourite(salon)) {
            return false;
          }
          if (_openOnly && !salon.isOpen) return false;
          if (_rating4Plus && salon.rating < 4) return false;
          // "Abhi khaali hai": open and nobody waiting.
          if (_emptyNow && !(salon.isOpen && salon.waiting == 0)) {
            return false;
          }
          final q = _query.trim().toLowerCase();
          if (q.isEmpty) return true;
          return salon.name.toLowerCase().contains(q) ||
              salon.city.toLowerCase().contains(q) ||
              salon.area.toLowerCase().contains(q) ||
              salon.services.any((s) => s.name.toLowerCase().contains(q)) ||
              salon.amenities.any((a) => a.toLowerCase().contains(q)) ||
              salon.languages.any((l) => l.toLowerCase().contains(q));
        }).toList()
          ..sort((a, b) {
            int byDistance() => (_distanceKmFor(a) ?? double.infinity)
                .compareTo(_distanceKmFor(b) ?? double.infinity);
            return switch (_sort) {
              _SalonSort.nearby => byDistance(),
              _SalonSort.rating => b.rating != a.rating
                  ? b.rating.compareTo(a.rating)
                  : byDistance(),
              _SalonSort.priceLow => a.cheapestPrice != b.cheapestPrice
                  ? a.cheapestPrice.compareTo(b.cheapestPrice)
                  : byDistance(),
              _SalonSort.priceHigh => a.cheapestPrice != b.cheapestPrice
                  ? b.cheapestPrice.compareTo(a.cheapestPrice)
                  : byDistance(),
            };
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

        final placeName =
            _place?.name ??
            store.salons
                .map((salon) => salon.city.trim())
                .firstWhere((city) => city.isNotEmpty, orElse: () => '');

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            _locationPanel(context, placeName),
            // City/place suggestions (OpenStreetMap). Local salon
            // matches filter the list below at the same time.
            if (_placeSuggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: _border(context)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final place in _placeSuggestions)
                      ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.place_outlined,
                          color: copper,
                        ),
                        title: Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          place.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _selectPlace(place),
                      ),
                  ],
                ),
              ),
            ],
            if (_placeMessage != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_off_outlined,
                    size: 18,
                    color: copper,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _placeMessage!,
                      style: TextStyle(color: _muted(context), fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
            if (_place != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Flexible(
                    child: Chip(
                      avatar: const Icon(Icons.place, size: 18, color: copper),
                      label: Text(
                        store.hindi
                            ? '${_place!.name} से दूरी के हिसाब से'
                            : 'Sorted by distance from ${_place!.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      deleteIcon: const Icon(Icons.close, size: 18),
                      onDeleted: _clearPlace,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            // Filter chips in one sideways row: open now, rating,
            // free now, favourites, then the sort menu.
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _filterChip(
                    label: strings.openNow,
                    icon: Icons.storefront_outlined,
                    selected: _openOnly,
                    onSelected: (value) => setState(() => _openOnly = value),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: strings.rating4Plus,
                    icon: Icons.star,
                    selected: _rating4Plus,
                    onSelected: (value) =>
                        setState(() => _rating4Plus = value),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: strings.emptyNow,
                    icon: Icons.event_available_outlined,
                    selected: _emptyNow,
                    onSelected: (value) => setState(() => _emptyNow = value),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: strings.favourites,
                    icon: Icons.favorite_border,
                    selected: _favouritesOnly,
                    onSelected: (value) async {
                      // Favourites are account-saved: guest gets the
                      // login page, filter turns on after login.
                      if (value && !widget.store.isLoggedIn) {
                        final loggedIn = await ensureAccount(
                          context,
                          widget.store,
                        );
                        if (!loggedIn || !mounted) return;
                      }
                      setState(() => _favouritesOnly = value);
                    },
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<_SalonSort>(
                    tooltip: strings.sortLabel,
                    initialValue: _sort,
                    onSelected: (value) => setState(() => _sort = value),
                    itemBuilder: (context) => [
                      for (final sort in _SalonSort.values)
                        PopupMenuItem(
                          value: sort,
                          child: Row(
                            children: [
                              Icon(
                                sort == _sort
                                    ? Icons.check_circle
                                    : Icons.circle_outlined,
                                size: 18,
                                color: copper,
                              ),
                              const SizedBox(width: 8),
                              Text(_sortLabel(sort)),
                            ],
                          ),
                        ),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.sort, size: 16),
                      label: Text(
                        '${strings.sortLabel}: ${_sortLabel(_sort)}',
                      ),
                    ),
                  ),
                  if (_hasActiveFilters) ...[
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(
                        Icons.filter_alt_off_outlined,
                        size: 18,
                      ),
                      label: Text(strings.clearFilters),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Full-width outlined map toggle (same inline map as before).
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => setState(() => _showMap = !_showMap),
              icon: Icon(
                _showMap ? Icons.view_list_outlined : Icons.map_outlined,
                size: 19,
              ),
              label: Text(_showMap ? strings.listView : strings.viewMap),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.nearYou,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: gold.withValues(alpha: 0.55)),
                  ),
                  child: Text(
                    '${salons.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: copper,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              store.hindi
                  ? '${openSalons.length} सैलून खुले · $totalWaiting इंतज़ार में'
                        '${shortest == null ? '' : ' · सबसे छोटी लाइन: ${shortest.name}'}'
                  : '${openSalons.length} salons open · $totalWaiting waiting'
                        '${shortest == null ? '' : ' · Shortest line: ${shortest.name}'}',
              style: TextStyle(color: _muted(context), fontSize: 13),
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
            if (_showMap) ...[
              SalonMapView(
                salons: salons,
                hindi: store.hindi,
                center: _place?.point,
                centerLabel: _place?.displayName ?? '',
                userPoint: store.userPosition == null
                    ? null
                    : LatLng(
                        store.userPosition!.latitude,
                        store.userPosition!.longitude,
                      ),
                distanceKmFor: _distanceKmFor,
                onOpenSalon: _openSalon,
                onMyLocationTap: _useMyLocation,
                locating: _locating,
              ),
              if (salons.isEmpty) ...[
                const SizedBox(height: 12),
                EmptyState(
                  icon: Icons.search_off_outlined,
                  title: strings.noSalonFound,
                  subtitle: strings.noSalonHint,
                  actionLabel: strings.clearFilters,
                  onAction: _clearFilters,
                ),
              ],
            ] else if (salons.isEmpty)
              EmptyState(
                icon: Icons.search_off_outlined,
                title: strings.noSalonFound,
                subtitle: strings.noSalonHint,
                actionLabel: strings.clearFilters,
                onAction: _clearFilters,
              )
            else
              for (final (index, salon) in salons.indexed)
                _salonCard(context, salon, index),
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
    this.initialServiceNames = const [],
    this.initialName = '',
    this.initialPhone = '',
    this.initialBarber = '',
    this.onOpenTab,
    this.onShowFavourites,
  });

  final HaircuttingStore store;
  final Salon salon;
  final VoidCallback onBooked;

  /// Rebook from history: prefill services / name / phone / barber.
  final List<String> initialServiceNames;
  final String initialName;
  final String initialPhone;
  final String initialBarber;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;

  @override
  State<SalonDetailScreen> createState() => _SalonDetailScreenState();
}

class _SalonDetailScreenState extends State<SalonDetailScreen> {
  /// Multi-service choice, by name so a server refresh (new service
  /// objects) does not lose the selection.
  final Set<String> _selectedNames = {};
  bool _selectionReady = false;

  /// Default choice: any barber — the least busy one is auto-assigned.
  String _barber = anyBarber;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  final _styleLinkController = TextEditingController();
  final _reviewNameController = TextEditingController();
  final _reviewTextController = TextEditingController();
  int _reviewStars = 5;
  bool _rateBarber = false;
  int _barberStars = 5;
  String? _formError;
  bool _booking = false;
  bool _reviewPosted = false;
  bool _postingReview = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.initialName.isNotEmpty
        ? widget.initialName
        : widget.store.displayName;
    _phoneController.text = widget.initialPhone.isNotEmpty
        ? widget.initialPhone
        : widget.store.displayPhone;
    if (widget.initialBarber.isNotEmpty &&
        widget.salon.barbers.contains(widget.initialBarber)) {
      _barber = widget.initialBarber;
    }
    widget.store.loadReviews(widget.salon);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    _styleLinkController.dispose();
    _reviewNameController.dispose();
    _reviewTextController.dispose();
    super.dispose();
  }

  List<SalonService> get _chosenServices => widget.salon.activeServices
      .where((service) => _selectedNames.contains(service.name))
      .toList();

  Future<void> _book() async {
    if (_booking) return; // Double-tap must not book two tokens.
    final chosen = _chosenServices;
    if (chosen.isEmpty) {
      setState(
        () => _formError = widget.store.hindi
            ? 'कम से कम एक सर्विस चुनो।'
            : 'Please choose at least one service.',
      );
      return;
    }
    final styleLink = _styleLinkController.text.trim();
    if (styleLink.isNotEmpty &&
        !styleLink.startsWith('http://') &&
        !styleLink.startsWith('https://')) {
      setState(
        () => _formError = widget.store.hindi
            ? 'Style photo का सही link (https://...) डालो, या खाली छोड़ो।'
            : 'Paste a valid style photo link (https://...), or leave it empty.',
      );
      return;
    }
    // Booking gate (user rule): no account -> login/create page with
    // a small "token without account" option. The form underneath
    // keeps every field; after login the booking continues by itself.
    var guestBooking = false;
    if (!widget.store.isLoggedIn) {
      setState(() => _booking = true);
      final gate = await ensureAccountForBooking(context, widget.store);
      if (!mounted) return;
      setState(() => _booking = false);
      if (gate == AccountGateResult.cancelled) return;
      guestBooking = gate == AccountGateResult.guest;
      if (gate == AccountGateResult.loggedIn) {
        // Fill empty fields from the account; typed text never flies.
        if (_nameController.text.trim().isEmpty) {
          _nameController.text = widget.store.displayName;
        }
        if (_phoneController.text.trim().isEmpty) {
          _phoneController.text = widget.store.displayPhone;
        }
      }
    }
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
      chosen.first,
      services: chosen,
      customerName: _nameController.text,
      customerPhone: _phoneController.text,
      barber: _barber,
      note: _noteController.text,
      styleLink: styleLink,
    );
    if (!mounted) return;
    setState(() => _booking = false);
    if (booking == null) {
      final salon = widget.salon;
      final serverError = widget.store.lastActionError;
      setState(
        () => _formError = serverError ??
            (salon.isHolidayToday
            ? (widget.store.hindi
                  ? 'आज सैलून की छुट्टी है।'
                  : 'The salon is on holiday today.')
            : salon.queuePaused
            ? (widget.store.hindi
                  ? 'नए नंबर थोड़ी देर बंद हैं। थोड़ी देर बाद कोशिश करो।'
                  : 'New tokens are paused. Please try again in a while.')
            : (widget.store.hindi
                  ? 'ये सैलून अभी बंद है।'
                  : 'This salon is closed right now.')),
      );
      return;
    }
    if (guestBooking && mounted) {
      // Clear, once: this token is not saved in any account.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.store.strings.guestTokenNote)),
      );
    }
    Navigator.of(context).pop();
    widget.onBooked();
  }

  Future<void> _reportSalon() async {
    final store = widget.store;
    final hindi = store.hindi;
    final reasons = hindi
        ? const [
            'ग़लत जानकारी / सैलून है ही नहीं',
            'कीमत ग़लत दिखाई गई',
            'बुरा व्यवहार',
            'सफ़ाई ख़राब',
            'और वजह',
          ]
        : const [
            'Wrong info / salon does not exist',
            'Wrong price shown',
            'Bad behaviour',
            'Poor cleanliness',
            'Other reason',
          ];
    var reason = reasons.first;
    final detailsController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(hindi ? 'सैलून की रिपोर्ट करो' : 'Report this salon'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RadioGroup<String>(
                      groupValue: reason,
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => reason = value);
                        }
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final option in reasons)
                            RadioListTile<String>(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(option),
                              value: option,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: detailsController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: hindi
                            ? 'और जानकारी (वैकल्पिक)'
                            : 'More details (optional)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(hindi ? 'रहने दो' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(hindi ? 'रिपोर्ट भेजो' : 'Send report'),
                ),
              ],
            );
          },
        );
      },
    );
    final details = detailsController.text;
    detailsController.dispose();
    if (confirmed != true || !mounted) return;
    final error = await store.reportSalon(
      widget.salon,
      reason: reason,
      details: details,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (hindi
                  ? 'रिपोर्ट मिल गई। धन्यवाद, हम देखेंगे।'
                  : 'Report received. Thank you, we will check.'),
        ),
      ),
    );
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
      barberStars: _rateBarber ? _barberStars : 0,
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
        // Selection is by service name, so a server refresh (new
        // service objects) keeps it. First build: rebook names, else
        // the first switched-on service. Later, names that vanished or
        // were switched off are pruned; an empty choice stays empty
        // (the customer unticked everything on purpose).
        final activeNames = salon.activeServices.map((s) => s.name).toSet();
        if (!_selectionReady) {
          _selectionReady = true;
          _selectedNames.addAll(
            widget.initialServiceNames.where(activeNames.contains),
          );
          if (_selectedNames.isEmpty && salon.activeServices.isNotEmpty) {
            _selectedNames.add(salon.activeServices.first.name);
          }
        } else {
          _selectedNames.removeWhere((name) => !activeNames.contains(name));
        }
        final chosen = _chosenServices;
        final subtotal = chosen.fold<int>(0, (sum, s) => sum + s.price);
        final totalPrice = salon.priceAfterOffer(subtotal);
        final estMinutes = chosen.fold<int>(0, (sum, s) => sum + s.minutes);
        final canBook =
            salon.isOpen &&
            !salon.queuePaused &&
            !salon.isHolidayToday &&
            chosen.isNotEmpty;
        final reviews = store.reviewsFor(salon);
        // Barber-wise numbers when the backend sends them, else salon-level.
        // 'any' shows the salon-level queue; a named barber shows theirs.
        final barberQueue = _barber == anyBarber
            ? null
            : salon.queueForBarber(_barber);

        return Scaffold(
          appBar: AppBar(
            title: Text(salon.name),
            actions: [
              FavouriteButton(store: store, salon: salon),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: ProfileAvatarButton(
                    initials: initialsFor(store.displayName),
                    hindi: store.hindi,
                    size: 38,
                    onTap: () => openProfile(
                      context,
                      store,
                      onOpenTab: widget.onOpenTab,
                      onShowFavourites: widget.onShowFavourites,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Hc.rCard),
                  boxShadow: Hc.softShadow(context),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Hc.rCard),
                  child: SalonCover(salon: salon, height: 164),
                ),
              ),
              if (salon.gallery.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: salon.gallery.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final url = salon.gallery[index];
                      return InkWell(
                        onTap: () {
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => Dialog(
                              child: _photoWidget(
                                url,
                                const SizedBox(
                                  height: 220,
                                  child: Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 40,
                                      color: copper,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 120,
                            height: 84,
                            child: _photoWidget(
                              url,
                              Container(
                                color: ink,
                                child: const Center(
                                  child: Icon(
                                    Icons.photo_outlined,
                                    color: gold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (salon.offer != null) ...[
                const SizedBox(height: 12),
                OfferBanner(salon: salon, hindi: store.hindi),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            RatingText(salon: salon),
                            if (salon.verified) ...[
                              const SizedBox(width: 8),
                              VerifiedBadge(salon: salon, hindi: store.hindi),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  strings.verified,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF1E7A46),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (salon.placeText.isNotEmpty) salon.placeText,
                            '${store.distanceKmTo(salon).toStringAsFixed(1)} km',
                          ].join(' · '),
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
                          ? 'समय ${salon.hoursTextFor(hindi: true)}'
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
                      salon.whatsappOrPhone,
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
              if (salon.amenities.isNotEmpty) ...[
                const SizedBox(height: 10),
                InfoChips(icon: Icons.chair_outlined, values: salon.amenities),
              ],
              if (salon.languages.isNotEmpty) ...[
                const SizedBox(height: 8),
                InfoChips(icon: Icons.language_outlined, values: salon.languages),
              ],
              if (salon.weeklyHours.isNotEmpty) ...[
                const SizedBox(height: 6),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  title: Text(
                    store.hindi ? 'हफ़्ते का समय' : 'Weekly hours',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: salon.todayHours == null
                      ? null
                      : Text(
                          salon.todayHours!.closed
                              ? (store.hindi ? 'आज बंद' : 'Closed today')
                              : (store.hindi
                                    ? 'आज ${salon.todayHours!.text(hindi: true)}'
                                    : 'Today ${salon.todayHours!.text()}'),
                        ),
                  children: [
                    for (final day in weekDayKeys)
                      if (salon.weeklyHours[day] != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(child: Text(dayLabel(day, store.hindi))),
                              Flexible(
                                child: Text(
                                  salon.weeklyHours[day]!.text(
                                    hindi: store.hindi,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ],
              if (salon.holidays.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.event_busy_outlined, size: 18, color: copper),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        store.hindi
                            ? 'छुट्टी: ${salon.holidays.join(', ')}'
                            : 'Holidays: ${salon.holidays.join(', ')}',
                        style: TextStyle(color: _muted(context)),
                      ),
                    ),
                  ],
                ),
              ],
              if (salon.queuePaused || salon.isHolidayToday) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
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
                        Icons.pause_circle_outline,
                        color: Color(0xFFB3261E),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          salon.isHolidayToday
                              ? (store.hindi
                                    ? 'आज सैलून की छुट्टी है, बुकिंग बंद है।'
                                    : 'The salon is on holiday today, booking is off.')
                              : strings.queuePaused,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: _reportSalon,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(
                    store.hindi ? 'सैलून की रिपोर्ट करो' : 'Report this salon',
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  gradient: Hc.charcoalGradient,
                  borderRadius: BorderRadius.circular(Hc.rCard),
                  border: Hc.goldEdge(0.4),
                  boxShadow: Hc.softShadow(context),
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
                        // Next token to ISSUE is salon-wide; a
                        // barber queue's next_token is its first
                        // waiting token, a different number.
                        value: salon.isOpen
                            ? '${salon.lastToken + 1}'
                            : '—',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DirectionsCard(
                store: store,
                salon: salon,
                onProfileTap: () => openProfile(
                  context,
                  store,
                  onOpenTab: widget.onOpenTab,
                  onShowFavourites: widget.onShowFavourites,
                ),
              ),
              const SizedBox(height: 20),
              SectionTitle(strings.chooseService),
              const SizedBox(height: 10),
              Text(
                store.hindi
                    ? 'एक से ज़्यादा सर्विस भी चुन सकते हो।'
                    : 'You can choose more than one service.',
                style: TextStyle(color: _muted(context), fontSize: 13),
              ),
              const SizedBox(height: 10),
              for (final service in salon.services)
                AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: _selectedNames.contains(service.name)
                        ? gold.withValues(
                            alpha: Theme.of(context).brightness ==
                                    Brightness.dark
                                ? 0.14
                                : 0.16,
                          )
                        : _surface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _selectedNames.contains(service.name)
                          ? copper
                          : _border(context),
                      width: _selectedNames.contains(service.name) ? 1.8 : 1,
                    ),
                    boxShadow: _selectedNames.contains(service.name)
                        ? Hc.softShadow(context)
                        : const [],
                  ),
                  child: CheckboxListTile(
                    value: _selectedNames.contains(service.name),
                    onChanged: service.active
                        ? (checked) {
                            setState(() {
                              if (checked == true) {
                                _selectedNames.add(service.name);
                              } else {
                                _selectedNames.remove(service.name);
                              }
                            });
                          }
                        : null,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      service.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: service.active
                            ? null
                            : _muted(context),
                      ),
                    ),
                    subtitle: Text(
                      service.active
                          ? (store.hindi
                                ? 'लगभग ${service.minutes} मिनट'
                                : 'About ${service.minutes} minutes')
                          : (store.hindi
                                ? 'अभी ये सर्विस बंद है'
                                : 'This service is off right now'),
                    ),
                    secondary: Text(
                      '₹${service.price}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: copper,
                      ),
                    ),
                  ),
                ),
              if (chosen.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _border(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chosen.map((s) => s.name).join(' + '),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      if (salon.offer != null)
                        Text(
                          store.hindi
                              ? 'कुल ₹$subtotal · ${salon.offer!.percent}% छूट के बाद ₹$totalPrice'
                              : 'Total ₹$subtotal · after ${salon.offer!.percent}% off ₹$totalPrice',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: copper,
                          ),
                        )
                      else
                        Text(
                          '${strings.total} ₹$totalPrice',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: copper,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        store.hindi
                            ? 'अंदाज़ समय लगभग $estMinutes मिनट'
                            : 'Estimated time about $estMinutes minutes',
                        style: TextStyle(color: _muted(context)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              SectionTitle(strings.chooseBarber),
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
              SectionTitle(strings.yourDetails),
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
              const SizedBox(height: 10),
              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: store.hindi
                      ? 'बार्बर के लिए नोट (वैकल्पिक)'
                      : 'Note for the barber (optional)',
                  hintText: store.hindi
                      ? 'जैसे: side छोटा रखो, ऊपर लंबा'
                      : 'e.g. short on the sides, long on top',
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _styleLinkController,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: store.hindi
                      ? 'Style photo का link (वैकल्पिक)'
                      : 'Style photo link (optional)',
                  hintText: 'https://...',
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _formError!,
                  style: const TextStyle(
                    color: Color(0xFFB3261E),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                // Backend down / rejected: explicit retry, form intact.
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: canBook && !_booking ? _book : null,
                    icon: const Icon(Icons.refresh_outlined),
                    label: Text(strings.retry),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PressScale(
                child: FilledButton(
                onPressed: canBook && !_booking ? _book : null,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!_booking) ...[
                      Icon(
                        Icons.confirmation_number_outlined,
                        size: 20,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                      const SizedBox(width: 9),
                    ],
                    Flexible(
                      child: Text(
                        _booking
                            ? strings.booking
                      : salon.isHolidayToday
                      ? (store.hindi ? 'आज छुट्टी है' : 'Holiday today')
                      : salon.queuePaused
                      ? strings.queuePaused
                      : salon.isOpen
                      ? '${strings.bookMyNumber} · ₹$totalPrice'
                      : strings.salonClosed,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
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
              SectionTitle(strings.reviews),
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
                        if (review.barber.isNotEmpty ||
                            review.barberStars > 0) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.content_cut,
                                size: 16,
                                color: copper,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  [
                                    if (review.barber.isNotEmpty)
                                      store.hindi
                                          ? 'बार्बर: ${review.barber}'
                                          : 'Barber: ${review.barber}',
                                    if (review.barberStars > 0)
                                      '${review.barberStars}★',
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: _muted(context)),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (review.ownerReply.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _border(context)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  store.hindi
                                      ? 'सैलून मालिक का जवाब'
                                      : 'Owner reply',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: copper,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(review.ownerReply),
                              ],
                            ),
                          ),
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
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _rateBarber,
                onChanged: (value) =>
                    setState(() => _rateBarber = value ?? false),
                title: Text(
                  store.hindi
                      ? 'बार्बर को भी अलग rating दो'
                      : 'Rate the barber separately too',
                ),
              ),
              if (_rateBarber)
                _StarPicker(
                  stars: _barberStars,
                  hindi: store.hindi,
                  onChanged: (value) =>
                      setState(() => _barberStars = value),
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

/// Full-screen save-gate shown instead of a saved-data screen when
/// the user is a guest: login/create button opens the account page,
/// and after login this same screen rebuilds with the real content.
class AccountGateView extends StatelessWidget {
  const AccountGateView({
    super.key,
    required this.store,
    required this.title,
    required this.subtitle,
  });

  final HaircuttingStore store;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final strings = store.strings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        EmptyState(
          icon: Icons.lock_outline,
          title: title,
          subtitle: subtitle,
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
          ),
          onPressed: () => ensureAccount(context, store),
          icon: const Icon(Icons.person_outline),
          label: Text('${strings.loginTitle} / ${strings.createAccount}'),
        ),
      ],
    );
  }
}

class MyBookingScreen extends StatefulWidget {
  const MyBookingScreen({
    super.key,
    required this.store,
    this.onGoHome,
    this.onOpenTab,
    this.onShowFavourites,
  });

  final HaircuttingStore store;

  /// Empty-state "Home" button; null on standalone pages (pops instead).
  final VoidCallback? onGoHome;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;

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
  bool _rateBarber = false;
  int _barberStars = 5;
  final _reviewTextController = TextEditingController();

  /// Fresh-booking celebration: set when the store's booking changes to
  /// a new token while this screen is alive (i.e. just booked), then
  /// auto-hides. A booking restored at app start does not celebrate.
  String? _seenBookingKey;
  bool _justBooked = false;
  Timer? _successTimer;

  String? get _bookingKey {
    final booking = widget.store.booking;
    if (booking == null) return null;
    return '${booking.salonId}:${booking.token}:${booking.createdAt}';
  }

  void _onStoreChanged() {
    final key = _bookingKey;
    if (key != null && key != _seenBookingKey) {
      _successTimer?.cancel();
      if (mounted) {
        setState(() => _justBooked = true);
        HapticFeedback.mediumImpact();
      }
      _successTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _justBooked = false);
      });
    }
    _seenBookingKey = key;
  }

  @override
  void initState() {
    super.initState();
    _seenBookingKey = _bookingKey;
    widget.store.addListener(_onStoreChanged);
  }

  /// Cancel with a reason: quick choices + optional own words. The
  /// reason goes to the backend and stays on the history entry.
  Future<void> _cancelWithReason() async {
    final store = widget.store;
    final hindi = store.hindi;
    final reasons = hindi
        ? const [
            'अभी समय नहीं है',
            'देर हो जाएगी',
            'ग़लती से बुक हो गया',
            'दूसरा सैलून चुन लिया',
            'और वजह',
          ]
        : const [
            'No time right now',
            'Running late',
            'Booked by mistake',
            'Chose another salon',
            'Other reason',
          ];
    var reason = reasons.first;
    final otherController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(
                hindi ? 'बुकिंग रद्द करो' : 'Cancel booking',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hindi
                          ? 'वजह बताओ, सैलून को पता चलेगा।'
                          : 'Tell us why, the salon will know.',
                    ),
                    const SizedBox(height: 8),
                    RadioGroup<String>(
                      groupValue: reason,
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => reason = value);
                        }
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final option in reasons)
                            RadioListTile<String>(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(option),
                              value: option,
                            ),
                        ],
                      ),
                    ),
                    TextField(
                      controller: otherController,
                      decoration: InputDecoration(
                        labelText: hindi
                            ? 'अपने शब्दों में (वैकल्पिक)'
                            : 'In your words (optional)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(hindi ? 'रहने दो' : 'Keep booking'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(hindi ? 'रद्द करो' : 'Cancel it'),
                ),
              ],
            );
          },
        );
      },
    );
    final other = otherController.text.trim();
    otherController.dispose();
    if (confirmed != true || !mounted) return;
    await store.cancelBooking(reason: other.isNotEmpty ? other : reason);
  }

  @override
  void dispose() {
    _successTimer?.cancel();
    widget.store.removeListener(_onStoreChanged);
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
        // Save-gate: My Bookings needs an account. A guest WITH a
        // live token still sees that token below (with a login
        // banner) — hiding a token they just took would strand them;
        // a guest with nothing saved gets the login gate.
        if (!store.isLoggedIn && booking == null) {
          return AccountGateView(
            store: store,
            title: strings.myBookingsTab,
            subtitle: store.hindi
                ? 'तुम्हारी बुकिंग अकाउंट में सेव होती है। लॉगिन करो, बुकिंग यहाँ दिखेगी।'
                : 'Your bookings are saved in your account. Log in and they will show here.',
          );
        }
        if (booking == null || salon == null) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              EmptyState(
                icon: Icons.confirmation_number_outlined,
                title: strings.noBookingYet,
                subtitle: store.hindi
                    ? 'पास का सैलून चुनो और अपना नंबर बुक करो।'
                    : 'Pick a nearby salon and book your number.',
              ),
              Center(child: DemoChip(store: store)),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () {
                  final goHome = widget.onGoHome;
                  if (goHome != null) {
                    goHome();
                  } else if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
                icon: const Icon(Icons.storefront_outlined),
                label: Text(
                  store.hindi ? 'होम पर सैलून देखो' : 'See salons on Home',
                ),
              ),
              const SizedBox(height: 24),
              _BookingHistorySection(
                store: store,
                onOpenTab: widget.onOpenTab,
                onShowFavourites: widget.onShowFavourites,
              ),
            ],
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
                    strings.myBookingsTab,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Status pill, top-right of the booking card area.
                _BookingStatusChip(
                  status: store.isDone
                      ? 'done'
                      : store.isMyTurn
                      ? 'serving'
                      : booking.status,
                  hindi: store.hindi,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: DemoChip(store: store),
            ),
            if (!store.isLoggedIn) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: gold.withValues(alpha: 0.55)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.guestTokenNote,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => ensureAccount(context, store),
                      child: Text(
                        '${strings.loginTitle} / ${strings.createAccount}',
                      ),
                    ),
                  ],
                ),
              ),
            ],
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              child: _justBooked
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              gold.withValues(alpha: 0.30),
                              gold.withValues(alpha: 0.12),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(Hc.rCard),
                          border: Border.all(
                            color: gold.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Row(
                          children: [
                            const SuccessCheck(size: 46),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    store.hindi
                                        ? 'बुकिंग हो गई!'
                                        : 'Booking confirmed!',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    store.hindi
                                        ? 'तुम्हारा नंबर नीचे है। बारी आने पर हम बताएँगे।'
                                        : 'Your number is below. We will tell you when your turn comes.',
                                    style: TextStyle(
                                      color: _muted(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            TiltCard(
              child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              decoration: BoxDecoration(
                gradient: Hc.charcoalGradient,
                borderRadius: BorderRadius.circular(24),
                border: Hc.goldEdge(0.5),
                boxShadow: Hc.softShadow(context),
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
                    booking.serviceLabel,
                    textAlign: TextAlign.center,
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
                  ShaderMask(
                    shaderCallback: (bounds) =>
                        Hc.goldGradient.createShader(bounds),
                    blendMode: BlendMode.srcIn,
                    child: CountUpText(
                      booking.token,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 76,
                        fontWeight: FontWeight.w900,
                        height: 1.08,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  if (booking.proofCode.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 18,
                            color: gold,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              store.hindi
                                  ? 'प्रूफ़ कोड: ${booking.proofCode}'
                                  : 'Proof code: ${booking.proofCode}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: store.hindi ? 'कॉपी करो' : 'Copy',
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: booking.proofCode),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      store.hindi
                                          ? 'प्रूफ़ कोड कॉपी हो गया।'
                                          : 'Proof code copied.',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.copy_outlined,
                              size: 18,
                              color: gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      store.hindi
                          ? 'कुर्सी पर ये code बताना, ताकि नंबर तुम्हारा ही रहे।'
                          : 'Tell this code at the chair so the number stays yours.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  const TicketDivider(),
                  const SizedBox(height: 6),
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
                      return Column(
                        children: [
                          QueueProgressBar(fraction: fraction),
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
                    if (booking.totalPrice > 0)
                      _InfoRow(
                        label: strings.total,
                        value: '₹${booking.totalPrice}',
                      ),
                    if (booking.estMinutes > 0)
                      _InfoRow(
                        label: store.hindi
                            ? 'सर्विस का अंदाज़ समय'
                            : 'Estimated service time',
                        value: store.hindi
                            ? 'लगभग ${booking.estMinutes} मिनट'
                            : 'About ${booking.estMinutes} minutes',
                      ),
                    if (booking.note.isNotEmpty)
                      _InfoRow(
                        label: store.hindi ? 'तुम्हारा नोट' : 'Your note',
                        value: booking.note,
                      ),
                    if (booking.styleLink.isNotEmpty)
                      _InfoRow(
                        label: store.hindi ? 'स्टाइल लिंक' : 'Style link',
                        value: booking.styleLink,
                      ),
                    _InfoRow(
                      label: store.hindi ? 'सैलून फ़ोन' : 'Salon phone',
                      value: salon.phone,
                    ),
                    _InfoRow(
                      label: store.hindi ? 'समय' : 'Hours',
                      value: salon.hoursTextFor(hindi: store.hindi),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        fadeSlideRoute(
                          SalonDetailScreen(
                            store: store,
                            salon: salon,
                            onBooked: () => widget.onOpenTab?.call(1),
                            onOpenTab: widget.onOpenTab,
                            onShowFavourites: widget.onShowFavourites,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.groups_outlined, size: 19),
                    label: Text(
                      store.hindi ? 'Live कतार खोलो' : 'Open live queue',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                    ),
                    // Pending booking: confirm dialog first (with reason).
                    onPressed: store.isDone
                        ? () => store.cancelBooking()
                        : _cancelWithReason,
                    icon: const Icon(Icons.event_busy_outlined, size: 19),
                    label: Text(
                      store.isDone
                          ? strings.clearBooking
                          : strings.cancelBooking,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DirectionsCard(
              store: store,
              salon: salon,
              onProfileTap: () => openProfile(
                context,
                store,
                onOpenTab: widget.onOpenTab,
                onShowFavourites: widget.onShowFavourites,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => openWhatsApp(
                context,
                salon.whatsappOrPhone,
                hindi: store.hindi,
                message: store.hindi
                    ? 'नमस्ते, मेरा टोकन नंबर ${booking.token} है (${booking.serviceLabel})।'
                    : 'Hello, my token number is ${booking.token} (${booking.serviceLabel}).',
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
                          ' (${booking.serviceLabel})। आगे ${store.peopleAhead()} लोग, '
                          'अंदाज़ इंतज़ार ${store.estimatedWaitMinutes()} मिनट।'
                    : 'My Haircutting number: token ${booking.token} at ${salon.name}'
                          '${booking.barber.isEmpty ? '' : ', barber ${booking.barber}'}'
                          ' (${booking.serviceLabel}). ${store.peopleAhead()} people ahead, '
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
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _rateBarber,
                  onChanged: (value) =>
                      setState(() => _rateBarber = value ?? false),
                  title: Text(
                    booking.barber.isEmpty
                        ? (store.hindi
                              ? 'बार्बर को भी अलग rating दो'
                              : 'Rate the barber separately too')
                        : (store.hindi
                              ? '${booking.barber} को भी अलग rating दो'
                              : 'Rate ${booking.barber} separately too'),
                  ),
                ),
                if (_rateBarber)
                  _StarPicker(
                    stars: _barberStars,
                    hindi: store.hindi,
                    onChanged: (value) =>
                        setState(() => _barberStars = value),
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
                    barberStars: _rateBarber ? _barberStars : 0,
                  ),
                  style: FilledButton.styleFrom(),
                  child: Text(store.hindi ? 'रेटिंग भेजो' : 'Submit rating'),
                ),
              ],
            ],
            const SizedBox(height: 28),
            _BookingHistorySection(
              store: store,
              onOpenTab: widget.onOpenTab,
              onShowFavourites: widget.onShowFavourites,
            ),
          ],
        );
      },
    );
  }
}

/// Past bookings for the customer's phone, with one-tap rebook.
/// Online the list comes from bookings/history; in demo mode it is
/// this device's saved bookings.
class _BookingHistorySection extends StatefulWidget {
  const _BookingHistorySection({
    required this.store,
    this.onOpenTab,
    this.onShowFavourites,
  });

  final HaircuttingStore store;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;

  @override
  State<_BookingHistorySection> createState() =>
      _BookingHistorySectionState();
}

class _BookingHistorySectionState extends State<_BookingHistorySection> {
  final _phoneController = TextEditingController();
  final _proofController = TextEditingController();
  String? _message;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _phoneController.text = widget.store.booking?.customerPhone.isNotEmpty ==
            true
        ? widget.store.booking!.customerPhone
        : widget.store.customerPhone;
    if (_phoneController.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _proofController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    final error = await widget.store.loadBookingHistory(
      _phoneController.text,
      proofCode: _proofController.text,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _message = error;
    });
  }

  String _dateText(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final local = parsed.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  void _rebook(Booking entry) {
    final store = widget.store;
    final salon = store.salonByIdOrNull(entry.salonId);
    if (salon == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            store.hindi
                ? 'ये सैलून अब सूची में नहीं है।'
                : 'This salon is no longer in the list.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      fadeSlideRoute(
        SalonDetailScreen(
          store: store,
          salon: salon,
          onBooked: () => widget.onOpenTab?.call(1),
          initialServiceNames: entry.services.isNotEmpty
              ? entry.services
              : [entry.serviceName],
          initialName: entry.customerName,
          initialPhone: entry.customerPhone,
          initialBarber: entry.barber,
          onOpenTab: widget.onOpenTab,
          onShowFavourites: widget.onShowFavourites,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final strings = store.strings;
    final history = store.bookingHistory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.bookingHistory,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          store.hindi
              ? 'अपना फ़ोन नंबर डालो, पुरानी बुकिंग दिखेगी। सुरक्षा के लिए सर्वर बुकिंग वाला प्रूफ़ कोड भी माँग सकता है।'
              : 'Enter your phone number to see past bookings. For safety the server may also ask for your booking proof code.',
          style: TextStyle(color: _muted(context), fontSize: 13),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: strings.phoneNumber,
                  hintText: strings.phoneHint,
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: _loading ? null : _load,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
              ),
              child: Text(
                _loading
                    ? (store.hindi ? 'देख रहे हैं...' : 'Loading...')
                    : (store.hindi ? 'दिखाओ' : 'Show'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _proofController,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: strings.proofCode,
            hintText: strings.proofCodeHint,
            helperText: store.historyProofRequired
                ? (store.hindi
                      ? 'कोड डालकर फिर "दिखाओ" दबाओ।'
                      : 'Enter the code, then tap "Show" again.')
                : null,
            prefixIcon: const Icon(Icons.verified_user_outlined),
            filled: true,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => _load(),
        ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(
            _message!,
            style: const TextStyle(color: Color(0xFFB3261E)),
          ),
        ],
        const SizedBox(height: 14),
        if (_loading)
          SkeletonCards(count: 2, hindi: store.hindi)
        else if (history.isEmpty)
          EmptyState(
            compact: true,
            icon: Icons.history_outlined,
            title: store.hindi
                ? 'अभी कोई पुरानी बुकिंग नहीं'
                : 'No past bookings yet',
            subtitle: store.hindi
                ? 'बुकिंग के बाद वो यहाँ दिखेगी।'
                : 'Your bookings will appear here.',
          ),
        for (final entry in history)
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
                          entry.salonName.isNotEmpty
                              ? entry.salonName
                              : (store.salonByIdOrNull(entry.salonId)?.name ??
                                    (store.hindi ? 'सैलून' : 'Salon')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BookingStatusChip(
                        status: entry.status,
                        hindi: store.hindi,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      entry.serviceLabel,
                      if (entry.barber.isNotEmpty)
                        store.hindi
                            ? 'बार्बर: ${entry.barber}'
                            : 'Barber: ${entry.barber}',
                      '${store.hindi ? 'टोकन' : 'Token'} ${entry.token}',
                      if (entry.createdAt.isNotEmpty)
                        _dateText(entry.createdAt),
                    ].join(' · '),
                    style: TextStyle(color: _muted(context)),
                  ),
                  if (entry.totalPrice > 0 || entry.estMinutes > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (entry.totalPrice > 0) '₹${entry.totalPrice}',
                        if (entry.estMinutes > 0)
                          store.hindi
                              ? 'लगभग ${entry.estMinutes} मिनट'
                              : 'About ${entry.estMinutes} minutes',
                      ].join(' · '),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: copper,
                      ),
                    ),
                  ],
                  if (entry.status == 'cancelled' &&
                      entry.cancelReason.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      store.hindi
                          ? 'रद्द करने की वजह: ${entry.cancelReason}'
                          : 'Cancel reason: ${entry.cancelReason}',
                      style: TextStyle(color: _muted(context), fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => _rebook(entry),
                    icon: const Icon(Icons.replay_outlined, size: 18),
                    label: Text(strings.rebook),
                  ),
                ],
              ),
            ),
          ),
      ],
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

/// Shows a recovery code exactly once, with a copy button. The code is
/// not stored anywhere in the app after this dialog closes.
Future<void> showRecoveryCodeDialog(
  BuildContext context,
  String code, {
  bool hindi = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(hindi ? 'तुम्हारा रिकवरी कोड' : 'Your recovery code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hindi
                  ? 'पासवर्ड भूल जाओ तो इसी code से नया पासवर्ड बनेगा। ये code सिर्फ़ अभी दिखेगा — कहीं लिख लो या copy कर लो। किसी को मत बताओ।'
                  : 'If you forget your password, this code makes a new one. It is shown only now — write it down or copy it. Do not share it.',
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                code,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: gold,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text(
                      hindi ? 'कोड कॉपी हो गया।' : 'Code copied.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: Text(hindi ? 'कॉपी करो' : 'Copy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(hindi ? 'लिख लिया' : 'I saved it'),
          ),
        ],
      );
    },
  );
}

class OwnerLoginScreen extends StatefulWidget {
  const OwnerLoginScreen({
    super.key,
    required this.store,
    this.onLoggedIn,
    this.initialUsername = '',
  });

  final HaircuttingStore store;

  /// Called after a successful login when this screen was pushed (the
  /// wrapper swaps in the owner panel). Null in the old tab position,
  /// where the shell itself swapped the page.
  final VoidCallback? onLoggedIn;
  final String initialUsername;

  @override
  State<OwnerLoginScreen> createState() => _OwnerLoginScreenState();
}

class _OwnerLoginScreenState extends State<OwnerLoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _regNameController = TextEditingController();
  final _regAreaController = TextEditingController();
  final _regCityController = TextEditingController();
  final _regPhoneController = TextEditingController();
  final _regUsernameController = TextEditingController();
  final _regPasswordController = TextEditingController();
  final _regUpiController = TextEditingController();
  String? _error;
  String? _registerMessage;
  bool _busy = false;
  bool _registerBusy = false;
  final _forgotUsernameController = TextEditingController();
  final _forgotCodeController = TextEditingController();
  final _forgotPasswordController = TextEditingController();
  String? _forgotMessage;
  bool _forgotBusy = false;
  double? _regLatitude;
  double? _regLongitude;
  bool _capturingLocation = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialUsername.isNotEmpty) {
      _usernameController.text = widget.initialUsername;
    }
  }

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
    _regCityController.dispose();
    _regPhoneController.dispose();
    _regUsernameController.dispose();
    _regPasswordController.dispose();
    _regUpiController.dispose();
    _forgotUsernameController.dispose();
    _forgotCodeController.dispose();
    _forgotPasswordController.dispose();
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
      city: _regCityController.text,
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
        // The backend slugifies the username into the salon id;
        // prefill the real login id, not the raw typing.
        _usernameController.text =
            widget.store.lastRegisteredSalonId.isNotEmpty
            ? widget.store.lastRegisteredSalonId
            : _regUsernameController.text.trim();
      }
    });
    // Recovery code comes back only this once: show it, let the owner
    // copy it, then forget it on this device.
    final code = widget.store.lastRecoveryCode;
    if (error == null && code.isNotEmpty && mounted) {
      widget.store.lastRecoveryCode = '';
      await showRecoveryCodeDialog(context, code, hindi: widget.store.hindi);
    }
  }

  Future<void> _resetPassword() async {
    if (_forgotBusy) return;
    setState(() {
      _forgotBusy = true;
      _forgotMessage = null;
    });
    final error = await widget.store.resetOwnerPassword(
      username: _forgotUsernameController.text,
      recoveryCode: _forgotCodeController.text,
      newPassword: _forgotPasswordController.text,
    );
    if (!mounted) return;
    setState(() {
      _forgotBusy = false;
      _forgotMessage =
          error ??
          (widget.store.hindi
              ? 'पासवर्ड बदल गया। अब नए पासवर्ड से लॉगिन करो।'
              : 'Password changed. Now log in with the new password.');
      if (error == null) {
        _usernameController.text = _forgotUsernameController.text.trim();
        _forgotCodeController.clear();
        _forgotPasswordController.clear();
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
        () => _error =
            widget.store.lastActionError ??
            (widget.store.hindi
                ? 'यूज़रनेम या पासवर्ड ग़लत है। फिर कोशिश करो।'
                : 'Wrong username or password. Please try again.'),
      );
    } else {
      // Pushed from Profile / List Salon: the wrapper swaps in the
      // owner panel. In a tab the shell did the same on notify.
      widget.onLoggedIn?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final strings = store.strings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              gradient: Hc.charcoalGradient,
              borderRadius: BorderRadius.circular(22),
              border: Hc.goldEdge(0.55),
              boxShadow: Hc.softShadow(context),
            ),
            child: const Icon(
              Icons.admin_panel_settings_outlined,
              size: 38,
              color: gold,
            ),
          ),
        ),
        const SizedBox(height: 16),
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
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () {
              _forgotUsernameController.text = _usernameController.text;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    store.hindi
                        ? 'नीचे "पासवर्ड भूल गए" खोलो और recovery code डालो।'
                        : 'Open "Forgot password" below and enter your recovery code.',
                  ),
                ),
              );
            },
            child: Text(store.hindi ? 'पासवर्ड भूल गए?' : 'Forgot password?'),
          ),
        ),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _border(context)),
          ),
          child: ExpansionTile(
            title: Text(
              store.hindi ? 'पासवर्ड भूल गए' : 'Forgot password',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              store.hindi
                  ? 'Recovery code से नया पासवर्ड बनाओ।'
                  : 'Make a new password with your recovery code.',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              _field(
                _forgotUsernameController,
                store.hindi ? 'यूज़रनेम' : 'Username',
              ),
              _field(
                _forgotCodeController,
                store.hindi ? 'रिकवरी कोड' : 'Recovery code',
              ),
              _field(
                _forgotPasswordController,
                store.hindi ? 'नया पासवर्ड' : 'New password',
                obscure: true,
              ),
              if (_forgotMessage != null) ...[
                Text(
                  _forgotMessage!,
                  style: const TextStyle(color: copper),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: _forgotBusy ? null : _resetPassword,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  _forgotBusy
                      ? (store.hindi ? 'बदल रहा है...' : 'Resetting...')
                      : (store.hindi
                            ? 'नया पासवर्ड बनाओ'
                            : 'Reset password'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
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
              _field(
                _regCityController,
                store.hindi ? 'शहर' : 'City',
              ),
              _field(
                _regAreaController,
                store.hindi ? 'इलाका' : 'Area',
              ),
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
                      store.hindi ? 'लोकेशन हटाओ' : 'Remove location',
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
    this.isActive = true,
  });

  final HaircuttingStore store;

  /// HomeShell keeps every tab mounted in a Stack; live polling
  /// should run only while this tab is actually showing.
  final bool isActive;

  /// Only the logged-in owner's salon is ever passed here.
  final Salon salon;

  @override
  State<SalonPanelScreen> createState() => _SalonPanelScreenState();
}

class _SalonPanelScreenState extends State<SalonPanelScreen> {
  /// Owner tabs: 0 Queue, 1 Salon, 2 Report, 3 Settings. All four
  /// stay mounted (IndexedStack) so form text/scroll survive tab taps.
  int _ownerTab = 0;

  /// '' means all barbers / salon-level queue.
  String _barber = '';
  bool _capturingLocation = false;

  /// True while a NEXT/skip/no-show request is in flight. Without this a
  /// double-tap online sends two queue actions and skips a customer.
  bool _queueBusy = false;
  bool _pauseBusy = false;

  /// Walk-in form anchor: the big Walk-in button scrolls to it.
  final _walkInKey = GlobalKey();

  Future<void> _togglePause() async {
    if (_pauseBusy) return; // Double-tap guard.
    setState(() => _pauseBusy = true);
    final salon = widget.salon;
    final error = await widget.store.setQueuePaused(
      salon,
      !salon.queuePaused,
    );
    if (!mounted) return;
    setState(() => _pauseBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (salon.queuePaused
                  ? (widget.store.hindi
                        ? 'कतार रोक दी। नए नंबर बंद।'
                        : 'Queue paused. No new tokens.')
                  : (widget.store.hindi
                        ? 'कतार फिर चालू।'
                        : 'Queue running again.')),
        ),
      ),
    );
  }

  void _scrollToWalkIn() {
    final target = _walkInKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    }
  }

  Future<void> _queueAction(String action) async {
    if (_queueBusy) return;
    setState(() => _queueBusy = true);
    try {
      await widget.store.queueActionOnline(
        widget.salon,
        action,
        barber: _barber,
      );
      final error = widget.store.lastActionError;
      if (error != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      }
    } finally {
      if (mounted) setState(() => _queueBusy = false);
    }
  }
  String? _locationMessage;
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  String? _placeMessage;
  bool _placeSaving = false;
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
            ? 'Upload वाली फ़ोटो पहले से लगी है। बदलने के लिए नया लिंक डालो, हटाने के लिए "फ़ोटो हटाओ" दबाओ।'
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

  Future<void> _savePlace() async {
    if (_placeSaving) return;
    setState(() {
      _placeSaving = true;
      _placeMessage = null;
    });
    final error = await widget.store.updateSalonPlace(
      widget.salon,
      city: _cityController.text,
      area: _areaController.text,
    );
    if (!mounted) return;
    setState(() {
      _placeSaving = false;
      _placeMessage =
          error ??
          (widget.store.hindi
              ? 'शहर/इलाका सेव हो गया। ग्राहक शहर खोजकर सैलून पा सकेंगे।'
              : 'City/area saved. Customers can find the salon by city search.');
    });
  }

  @override
  void initState() {
    super.initState();
    _cityController.text = widget.salon.city;
    _areaController.text = widget.salon.area;
    // Prefill only a normal link; a data URI is far too long for a field.
    final photo = widget.salon.photoUrl;
    if (photo.startsWith('http://') || photo.startsWith('https://')) {
      _photoController.text = photo;
    }
    // Starts 5-second live polling + loads bookings and today's report.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // If the panel was closed before the first frame, dispose() has
      // already run; opening polling now would leak the 5s timer.
      if (mounted && widget.isActive) {
        widget.store.setOwnerPanelOpen(true);
      }
    });
  }

  @override
  void didUpdateWidget(SalonPanelScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      widget.store.setOwnerPanelOpen(widget.isActive);
    }
  }

  @override
  void dispose() {
    _cityController.dispose();
    _areaController.dispose();
    _photoController.dispose();
    widget.store.setOwnerPanelOpen(false);
    super.dispose();
  }

  Widget _statCard(String label, String value) {
    // Count up only plain numbers / ₹ amounts ("5 PM" stays as text).
    final numeric = RegExp(r'^₹?\d+$').hasMatch(value)
        ? int.tryParse(value.replaceAll('₹', ''))
        : null;
    final prefix = value.startsWith('₹') ? '₹' : '';
    final valueStyle = TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.w900,
      letterSpacing: -0.3,
      color: Theme.of(context).colorScheme.onSurface,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border(context)),
        boxShadow: Hc.softShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 22,
            height: 3,
            decoration: BoxDecoration(
              gradient: Hc.goldGradient,
              borderRadius: BorderRadius.circular(Hc.rPill),
            ),
          ),
          const SizedBox(height: 8),
          if (numeric != null && prefix.isEmpty)
            CountUpText(numeric, style: valueStyle)
          else if (numeric != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(prefix, style: valueStyle),
                Flexible(child: CountUpText(numeric, style: valueStyle)),
              ],
            )
          else
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: valueStyle,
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
        // Nobody serving yet but people waiting is not empty:
        // NEXT must stay tappable to call the first customer.
        final queueEmpty = barberQueue != null
            ? barberQueue.nowServing == 0 && barberQueue.waiting == 0
            : salon.queueEmpty;
        final bookings =
            widget.store.todayBookings
                .where((b) => b.salonId == salon.id)
                .toList()
              ..sort((a, b) => a.token.compareTo(b.token));
        final current = bookings.where(
          (b) =>
              b.token == currentNumber &&
              (b.status == 'waiting' || b.status == 'serving') &&
              (_barber.isEmpty || b.barber == _barber),
        );

        final tabLabels = [
          strings.ownerQueueTab,
          strings.ownerSalonTab,
          strings.ownerReportTab,
          strings.ownerSettingsTab,
        ];
        final tabIcons = [
          Icons.people_alt_outlined,
          Icons.storefront_outlined,
          Icons.bar_chart_outlined,
          Icons.settings_outlined,
        ];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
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
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < tabLabels.length; i++) ...[
                          ChoiceChip(
                            avatar: Icon(tabIcons[i], size: 18),
                            label: Text(tabLabels[i]),
                            selected: _ownerTab == i,
                            onSelected: (_) =>
                                setState(() => _ownerTab = i),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _ownerTab,
                children: [
                  // Queue tab: open/pause, live queue, walk-in,
                  // today's bookings — the daily-use screen first.
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                salon.manualOpen
                    ? (store.hindi ? 'सैलून खुला है' : 'Salon is Open')
                    : (store.hindi ? 'सैलून बंद है' : 'Salon is Closed'),
              ),
              // Owner's manual switch, not effective isOpen: on a
              // holiday / outside hours isOpen is false even with the
              // switch on, and this toggle must flip the switch.
              subtitle: salon.manualOpen && !salon.isOpen
                  ? Text(
                      store.hindi
                          ? 'स्विच चालू है, पर आज छुट्टी/समय के कारण बंद दिख रहा है।'
                          : 'Switch is on, but closed right now (holiday / outside hours).',
                    )
                  : null,
              value: salon.manualOpen,
              onChanged: (value) => store.setOpen(salon, value),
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
                      // Last issued token is salon-wide (see the
                      // next_token note in models.dart).
                      value: salon.isOpen ? '${salon.lastToken}' : '—',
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
            const SizedBox(height: 14),
            // Big clear owner actions next to NEXT: Walk-in, Skip,
            // Pause/Resume. Same actions as the detailed cards below.
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 58),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: _scrollToWalkIn,
                    icon: const Icon(Icons.directions_walk_outlined),
                    label: Text(
                      store.hindi ? 'वॉक-इन' : 'Walk-in',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 58),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: salon.isOpen && !queueEmpty && !_queueBusy
                        ? () => _queueAction('skip')
                        : null,
                    icon: const Icon(Icons.skip_next_outlined),
                    label: Text(
                      store.hindi ? 'छोड़ो' : 'Skip',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 58),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: _pauseBusy ? null : _togglePause,
                    icon: Icon(
                      salon.queuePaused
                          ? Icons.play_arrow_outlined
                          : Icons.pause_circle_outline,
                    ),
                    label: Text(
                      salon.queuePaused
                          ? (store.hindi ? 'चालू करो' : 'Resume')
                          : (store.hindi ? 'रोको' : 'Pause'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            _OwnerExtrasSection(
              key: _walkInKey,
              store: store,
              salon: salon,
              group: _OwnerGroup.queue,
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
                                    b.serviceLabel,
                                    if (b.isWalkIn)
                                      store.hindi ? 'वॉक-इन' : 'Walk-in',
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
                                if (b.totalPrice > 0 || b.estMinutes > 0)
                                  Text(
                                    [
                                      if (b.totalPrice > 0)
                                        '₹${b.totalPrice}',
                                      if (b.estMinutes > 0)
                                        store.hindi
                                            ? 'लगभग ${b.estMinutes} मिनट'
                                            : 'About ${b.estMinutes} minutes',
                                      if (b.proofCode.isNotEmpty)
                                        'Proof: ${b.proofCode}',
                                    ].join(' · '),
                                    style: const TextStyle(
                                      color: copper,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                if (b.note.isNotEmpty)
                                  Text(
                                    store.hindi
                                        ? 'नोट: ${b.note}'
                                        : 'Note: ${b.note}',
                                    style: TextStyle(
                                      color: _muted(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                if (b.styleLink.isNotEmpty)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(0, 40),
                                        padding: EdgeInsets.zero,
                                      ),
                                      onPressed: () async {
                                        final uri = Uri.tryParse(b.styleLink);
                                        var opened = false;
                                        if (uri != null) {
                                          try {
                                            opened = await launchUrl(
                                              uri,
                                              mode: LaunchMode
                                                  .externalApplication,
                                            );
                                          } catch (_) {
                                            opened = false;
                                          }
                                        }
                                        if (!opened && context.mounted) {
                                          await Clipboard.setData(
                                            ClipboardData(text: b.styleLink),
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  store.hindi
                                                      ? 'Style link copy हो गया।'
                                                      : 'Style link copied.',
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.photo_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        store.hindi
                                            ? 'Style photo देखो'
                                            : 'See style photo',
                                      ),
                                    ),
                                  ),
                                if (b.status == 'cancelled' &&
                                    b.cancelReason.isNotEmpty)
                                  Text(
                                    store.hindi
                                        ? 'रद्द वजह: ${b.cancelReason}'
                                        : 'Cancel reason: ${b.cancelReason}',
                                    style: TextStyle(
                                      color: _muted(context),
                                      fontSize: 13,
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
                  ),
                  // Salon tab: services, barbers, hours, photos,
                  // place and contact details.
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
            _OwnerExtrasSection(
              key: ValueKey('salon-${salon.id}'),
              store: store,
              salon: salon,
              group: _OwnerGroup.salon,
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
                                ? 'सैलून की मैप लोकेशन'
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
                        const Icon(Icons.location_city_outlined, color: copper),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.hindi ? 'शहर और इलाका' : 'City and area',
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
                      store.hindi
                          ? 'ग्राहक शहर या इलाका खोजकर तुम्हारा सैलून पाएँगे।'
                          : 'Customers find your salon by searching the city or area.',
                      style: TextStyle(color: _muted(context), fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _cityController,
                      decoration: InputDecoration(
                        labelText: store.hindi ? 'शहर' : 'City',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _areaController,
                      decoration: InputDecoration(
                        labelText: store.hindi ? 'इलाका' : 'Area',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _placeSaving ? null : _savePlace,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        child: Text(
                          _placeSaving
                              ? (store.hindi
                                    ? 'Save हो रहा है...'
                                    : 'Saving...')
                              : (store.hindi
                                    ? 'शहर/इलाका सेव करो'
                                    : 'Save city/area'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (_placeMessage != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _placeMessage!,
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
                                ? 'Upload वाली फ़ोटो लगी है। बदलने के लिए नया लिंक डालो।'
                                : 'An uploaded photo is set. Paste a new link to change it.')
                          : (store.hindi
                                ? 'फ़ोटो का लिंक (https://...) डालो। फ़ोन gallery से चुनना अभी app में नहीं है — website से फ़ोटो upload कर सकते हो।'
                                : 'Paste a photo link (https://...). Picking from the phone gallery is not in the app yet — upload a photo from the website instead.'),
                      style: TextStyle(color: _muted(context), fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _photoController,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: store.hindi
                            ? 'फ़ोटो का लिंक (URL)'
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
                              minimumSize: const Size(0, 48),
                            ),
                            child: Text(
                              _photoSaving
                                  ? (store.hindi
                                        ? 'Save हो रहा है...'
                                        : 'Saving...')
                                  : (store.hindi
                                        ? 'फ़ोटो सेव करो'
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
                    ],
                  ),
                  // Report tab: today's numbers, repeat reminders,
                  // review replies.
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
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
            if (report.repeatReminders.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                store.hindi
                    ? 'दोबारा बुलाने की सूची (25+ दिन से नहीं आए)'
                    : 'Repeat reminders (not visited for 25+ days)',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              for (final reminder in report.repeatReminders)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: _border(context)),
                  ),
                  child: ListTile(
                    title: Text(
                      reminder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      store.hindi
                          ? 'आखिरी बार ${reminder.lastVisit} · ${reminder.daysAgo} दिन पहले'
                          : 'Last visit ${reminder.lastVisit} · ${reminder.daysAgo} days ago',
                    ),
                    trailing: IconButton(
                      tooltip: 'WhatsApp',
                      onPressed: () => openWhatsApp(
                        context,
                        reminder.phone,
                        hindi: store.hindi,
                        message: store.hindi
                            ? 'नमस्ते ${reminder.name}, ${salon.name} से। बहुत दिन हो गए, हेयरकट के लिए आइए — नंबर घर से बुक कर सकते हैं।'
                            : 'Hello ${reminder.name}, from ${salon.name}. It has been a while — come for a haircut, you can book your number from home.',
                      ),
                      icon: const Icon(
                        Icons.chat_outlined,
                        color: Color(0xFF1E7A46),
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            _OwnerExtrasSection(
              key: ValueKey('report-${salon.id}'),
              store: store,
              salon: salon,
              group: _OwnerGroup.report,
            ),
                    ],
                  ),
                  // Settings tab: password and recovery code.
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
            _OwnerExtrasSection(
              key: ValueKey('settings-${salon.id}'),
              store: store,
              salon: salon,
              group: _OwnerGroup.settings,
            ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Owner tools added in cycle 1: queue pause, walk-in, barbers,
/// services on/off + duration, offer, weekly hours + holidays, gallery
/// URLs, amenities/languages, password/recovery, review replies.
/// Everything saves locally first, then to the backend when online
/// (store methods return an error message when the server copy fails).
/// Which owner tab an extras instance belongs to. One instance per
/// tab (own controllers), all kept mounted by the panel's
/// IndexedStack, so nothing typed is lost on a tab switch.
enum _OwnerGroup { queue, salon, report, settings }

class _OwnerExtrasSection extends StatefulWidget {
  const _OwnerExtrasSection({
    super.key,
    required this.store,
    required this.salon,
    required this.group,
  });

  final HaircuttingStore store;
  final Salon salon;
  final _OwnerGroup group;

  @override
  State<_OwnerExtrasSection> createState() => _OwnerExtrasSectionState();
}

class _OwnerExtrasSectionState extends State<_OwnerExtrasSection> {
  bool _busy = false;

  // Walk-in form.
  final _walkNameController = TextEditingController();
  final _walkPhoneController = TextEditingController();
  final _walkNoteController = TextEditingController();
  final Set<String> _walkServices = {};
  String _walkBarber = anyBarber;

  // Barbers / services.
  final _barberAddController = TextEditingController();
  final _serviceNameController = TextEditingController();
  final _servicePriceController = TextEditingController();
  final _serviceDurationController = TextEditingController();
  final Map<String, String> _durationEdits = {};
  final Map<String, String> _priceEdits = {};

  // Offer / gallery / chips / holiday.
  final _offerTitleController = TextEditingController();
  final _offerPercentController = TextEditingController();
  final _galleryController = TextEditingController();
  final _amenitiesController = TextEditingController();
  final _languagesController = TextEditingController();
  final _holidayController = TextEditingController();

  // Weekly hours.
  final Map<String, TextEditingController> _openControllers = {};
  final Map<String, TextEditingController> _closeControllers = {};
  final Set<String> _closedDays = {};

  // Contact.
  final _whatsappController = TextEditingController();

  // Security.
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final salon = widget.salon;
    if (salon.activeServices.isNotEmpty) {
      _walkServices.add(salon.activeServices.first.name);
    }
    _offerTitleController.text = salon.offer?.title ?? '';
    _offerPercentController.text = salon.offer == null
        ? ''
        : '${salon.offer!.percent}';
    _whatsappController.text = salon.whatsapp;
    _amenitiesController.text = salon.amenities.join(', ');
    _languagesController.text = salon.languages.join(', ');
    for (final day in weekDayKeys) {
      final hours = salon.weeklyHours[day];
      _openControllers[day] = TextEditingController(
        text: hours?.open ?? salon.openTime,
      );
      _closeControllers[day] = TextEditingController(
        text: hours?.close ?? salon.closeTime,
      );
      if (hours?.closed == true) _closedDays.add(day);
    }
  }

  @override
  void dispose() {
    _walkNameController.dispose();
    _walkPhoneController.dispose();
    _walkNoteController.dispose();
    _barberAddController.dispose();
    _serviceNameController.dispose();
    _servicePriceController.dispose();
    _serviceDurationController.dispose();
    _offerTitleController.dispose();
    _offerPercentController.dispose();
    _galleryController.dispose();
    _amenitiesController.dispose();
    _languagesController.dispose();
    _holidayController.dispose();
    _whatsappController.dispose();
    for (final controller in _openControllers.values) {
      controller.dispose();
    }
    for (final controller in _closeControllers.values) {
      controller.dispose();
    }
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _hindi => widget.store.hindi;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs one save action; shows its error or [success] in a snackbar.
  Future<void> _run(
    Future<String?> Function() action,
    String success,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(error ?? success);
  }

  Widget _card({
    required IconData icon,
    required String title,
    String? subtitle,
    bool expanded = false,
    required List<Widget> children,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _border(context)),
      ),
      child: ExpansionTile(
        initiallyExpanded: expanded,
        leading: Icon(icon, color: copper),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, maxLines: 3, overflow: TextOverflow.ellipsis),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: children,
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _saveButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Future<void> _addWalkIn() async {
    final store = widget.store;
    final salon = widget.salon;
    final phone = _walkPhoneController.text.trim();
    if (phone.isNotEmpty && validateCustomerPhone(phone) != null) {
      _snack(
        _hindi
            ? 'सही 10 अंकों का मोबाइल नंबर लिखो, या खाली छोड़ो।'
            : 'Enter a valid 10-digit phone, or leave it empty.',
      );
      return;
    }
    final chosen = salon.activeServices
        .where((s) => _walkServices.contains(s.name))
        .toList();
    if (_busy) return;
    setState(() => _busy = true);
    final (booking, error) = await store.addWalkIn(
      salon,
      customerName: _walkNameController.text,
      customerPhone: phone,
      services: chosen,
      barber: _walkBarber,
      note: _walkNoteController.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null || booking == null) {
      _snack(error ?? (_hindi ? 'वॉक-इन नहीं जुड़ा।' : 'Walk-in not added.'));
      return;
    }
    _walkNameController.clear();
    _walkPhoneController.clear();
    _walkNoteController.clear();
    _snack(
      _hindi
          ? 'वॉक-इन जुड़ गया। टोकन ${booking.token}'
                '${booking.proofCode.isEmpty ? '' : ' · प्रूफ़ कोड ${booking.proofCode}'}'
          : 'Walk-in added. Token ${booking.token}'
                '${booking.proofCode.isEmpty ? '' : ' · Proof code ${booking.proofCode}'}',
    );
  }

  Future<void> _editBarber(String oldName) async {
    final controller = TextEditingController(text: oldName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_hindi ? 'बार्बर का नाम बदलो' : 'Edit barber name'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: _hindi ? 'नाम' : 'Name',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(_hindi ? 'रहने दो' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: Text(_hindi ? 'सेव करो' : 'Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (!mounted || newName == null || newName.isEmpty || newName == oldName) {
      return;
    }
    final salon = widget.salon;
    if (salon.barbers.contains(newName)) {
      _snack(
        _hindi
            ? 'इस नाम का बार्बर पहले से है।'
            : 'A barber with this name already exists.',
      );
      return;
    }
    final updated = [
      for (final barber in salon.barbers)
        barber == oldName ? newName : barber,
    ];
    await _run(
      () => widget.store.saveBarbers(
        salon,
        updated,
        renamedFrom: oldName,
        renamedTo: newName,
      ),
      _hindi ? 'बार्बर का नाम बदल गया।' : 'Barber renamed.',
    );
  }

  Future<void> _replyToReview(Review review) async {
    final controller = TextEditingController(text: review.ownerReply);
    final reply = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_hindi ? 'रिव्यू का जवाब' : 'Reply to review'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${review.name} · ${review.stars}★',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (review.text.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(review.text),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _hindi ? 'तुम्हारा जवाब' : 'Your reply',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(_hindi ? 'रहने दो' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: Text(_hindi ? 'जवाब भेजो' : 'Send reply'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (!mounted || reply == null || reply.isEmpty) return;
    await _run(
      () => widget.store.replyToReview(widget.salon, review, reply),
      _hindi ? 'जवाब लग गया।' : 'Reply posted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final salon = widget.salon;
    final hindi = store.hindi;
    // Keep walk-in choices valid after a refresh / service switch-off.
    final activeNames = salon.activeServices.map((s) => s.name).toSet();
    _walkServices.removeWhere((name) => !activeNames.contains(name));
    if (_walkBarber != anyBarber && !salon.barbers.contains(_walkBarber)) {
      _walkBarber = anyBarber;
    }
    final reviews = store.reviewsFor(salon);

    final group = widget.group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (group == _OwnerGroup.queue)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.pause_circle_outline, color: copper),
          title: Text(
            salon.queuePaused
                ? (hindi ? 'कतार रुकी हुई है' : 'Queue is paused')
                : (hindi ? 'कतार चालू है' : 'Queue is running'),
          ),
          subtitle: Text(
            hindi
                ? 'रोकने पर नए नंबर नहीं मिलेंगे, सैलून खुला रहेगा।'
                : 'Pause stops new tokens; the salon stays open.',
          ),
          value: salon.queuePaused,
          onChanged: _busy
              ? null
              : (value) => _run(
                  () => store.setQueuePaused(salon, value),
                  value
                      ? (hindi ? 'कतार रोक दी।' : 'Queue paused.')
                      : (hindi ? 'कतार फिर चालू।' : 'Queue running again.'),
                ),
        ),
        const SizedBox(height: 4),
        if (group == _OwnerGroup.queue)
        _card(
          icon: Icons.directions_walk_outlined,
          title: hindi ? 'वॉक-इन ग्राहक जोड़ो' : 'Add walk-in customer',
          subtitle: hindi
              ? 'दुकान पर आया ग्राहक, उसी कतार में टोकन पाएगा।'
              : 'Customer at the shop gets a token in the same queue.',
          expanded: true,
          children: [
            _field(
              _walkNameController,
              hindi ? 'ग्राहक का नाम' : 'Customer name',
            ),
            _field(
              _walkPhoneController,
              hindi ? 'फ़ोन नंबर (वैकल्पिक)' : 'Phone number (optional)',
              keyboardType: TextInputType.phone,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                hindi ? 'सर्विस चुनो' : 'Choose services',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final service in salon.activeServices)
                  FilterChip(
                    label: Text('${service.name} · ₹${service.price}'),
                    selected: _walkServices.contains(service.name),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _walkServices.add(service.name);
                        } else {
                          _walkServices.remove(service.name);
                        }
                      });
                    },
                  ),
                if (salon.activeServices.isEmpty)
                  Text(
                    hindi
                        ? 'कोई सर्विस चालू नहीं है। नीचे सर्विस चालू करो।'
                        : 'No service is on. Switch one on below.',
                    style: TextStyle(color: _muted(context)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                hindi ? 'बार्बर' : 'Barber',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(store.strings.anyBarberLabel),
                  selected: _walkBarber == anyBarber,
                  onSelected: (_) => setState(() => _walkBarber = anyBarber),
                ),
                for (final barber in salon.barbers)
                  ChoiceChip(
                    label: Text(barber),
                    selected: _walkBarber == barber,
                    onSelected: (_) => setState(() => _walkBarber = barber),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _field(
              _walkNoteController,
              hindi ? 'नोट (वैकल्पिक)' : 'Note (optional)',
            ),
            _saveButton(
              hindi ? 'वॉक-इन टोकन दो' : 'Give walk-in token',
              _addWalkIn,
            ),
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.content_cut,
          title: hindi ? 'बार्बर' : 'Barbers',
          subtitle: hindi
              ? 'बार्बर जोड़ो, हटाओ या नाम बदलो।'
              : 'Add, remove or rename barbers.',
          children: [
            for (final barber in salon.barbers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: copper.withValues(alpha: 0.15),
                  child: Text(
                    barber.isNotEmpty ? barber[0] : '?',
                    style: const TextStyle(
                      color: copper,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(barber),
                subtitle: salon.queueForBarber(barber) == null
                    ? null
                    : Text(
                        '${salon.queueForBarber(barber)!.waiting} '
                        '${hindi ? 'इंतज़ार में' : 'waiting'}',
                      ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: hindi ? 'नाम बदलो' : 'Edit name',
                      onPressed: _busy ? null : () => _editBarber(barber),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: hindi ? 'हटाओ' : 'Remove',
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => store.saveBarbers(salon, [
                                for (final b in salon.barbers)
                                  if (b != barber) b,
                              ]),
                              hindi ? 'बार्बर हट गया।' : 'Barber removed.',
                            ),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Color(0xFFB3261E),
                      ),
                    ),
                  ],
                ),
              ),
            if (salon.barbers.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  hindi ? 'अभी कोई बार्बर नहीं है।' : 'No barbers yet.',
                  style: TextStyle(color: _muted(context)),
                ),
              ),
            _field(
              _barberAddController,
              hindi ? 'नए बार्बर का नाम' : 'New barber name',
            ),
            _saveButton(hindi ? 'बार्बर जोड़ो' : 'Add barber', () {
              final name = _barberAddController.text.trim();
              if (name.length < 2) {
                _snack(hindi ? 'बार्बर का नाम लिखो।' : 'Enter the barber name.');
                return;
              }
              if (salon.barbers.contains(name)) {
                _snack(
                  hindi
                      ? 'इस नाम का बार्बर पहले से है।'
                      : 'A barber with this name already exists.',
                );
                return;
              }
              _barberAddController.clear();
              _run(
                () => store.saveBarbers(salon, [...salon.barbers, name]),
                hindi ? 'बार्बर जुड़ गया।' : 'Barber added.',
              );
            }),
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.design_services_outlined,
          title: hindi ? 'सर्विस' : 'Services',
          subtitle: hindi
              ? 'सर्विस चालू/बंद करो, कीमत और समय बदलो।'
              : 'Switch services on/off, edit price and duration.',
          children: [
            for (final service in salon.services) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  service.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  service.active
                      ? (hindi ? 'चालू है' : 'On')
                      : (hindi
                            ? 'बंद है — ग्राहक बुक नहीं कर पाएगा'
                            : 'Off — customers cannot book it'),
                ),
                value: service.active,
                onChanged: _busy
                    ? null
                    : (value) => _run(
                        () => store.saveServices(salon, [
                          for (final s in salon.services)
                            s.name == service.name
                                ? s.copyWith(active: value)
                                : s,
                        ]),
                        value
                            ? (hindi ? 'सर्विस चालू।' : 'Service on.')
                            : (hindi ? 'सर्विस बंद।' : 'Service off.'),
                      ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('price-${service.name}-${service.price}'),
                      initialValue: '${service.price}',
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: hindi ? 'कीमत ₹' : 'Price ₹',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) => _priceEdits[service.name] = value,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: ValueKey(
                        'duration-${service.name}-${service.minutes}',
                      ),
                      initialValue: '${service.minutes}',
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: hindi ? 'समय (मिनट)' : 'Duration (minutes)',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) =>
                          _durationEdits[service.name] = value,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            _saveButton(
              hindi ? 'कीमत और समय सेव करो' : 'Save prices and durations',
              () {
                final updated = <SalonService>[];
                for (final service in salon.services) {
                  final price =
                      int.tryParse(_priceEdits[service.name] ?? '') ??
                      service.price;
                  final minutes =
                      int.tryParse(_durationEdits[service.name] ?? '') ??
                      service.minutes;
                  if (price < 0 || minutes < 5 || minutes > 480) {
                    _snack(
                      hindi
                          ? 'कीमत 0 या ज़्यादा और समय 5 से 480 मिनट लिखो।'
                          : 'Price 0 or more, duration 5 to 480 minutes.',
                    );
                    return;
                  }
                  updated.add(
                    service.copyWith(price: price, minutes: minutes),
                  );
                }
                _priceEdits.clear();
                _durationEdits.clear();
                _run(
                  () => store.saveServices(salon, updated),
                  hindi ? 'सर्विस सेव हो गई।' : 'Services saved.',
                );
              },
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                hindi ? 'नई सर्विस जोड़ो' : 'Add a new service',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            _field(
              _serviceNameController,
              hindi ? 'सर्विस का नाम' : 'Service name',
            ),
            Row(
              children: [
                Expanded(
                  child: _field(
                    _servicePriceController,
                    hindi ? 'कीमत ₹' : 'Price ₹',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    _serviceDurationController,
                    hindi ? 'समय (मिनट)' : 'Duration (minutes)',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            _saveButton(hindi ? 'सर्विस जोड़ो' : 'Add service', () {
              final name = _serviceNameController.text.trim();
              final price = int.tryParse(_servicePriceController.text.trim());
              final minutes = int.tryParse(
                _serviceDurationController.text.trim(),
              );
              if (name.length < 2 || price == null || minutes == null) {
                _snack(
                  hindi
                      ? 'नाम, कीमत और समय तीनों लिखो।'
                      : 'Enter name, price and duration.',
                );
                return;
              }
              if (price < 0 || minutes < 5 || minutes > 480) {
                _snack(
                  hindi
                      ? 'कीमत 0 या ज़्यादा और समय 5 से 480 मिनट लिखो।'
                      : 'Price 0 or more, duration 5 to 480 minutes.',
                );
                return;
              }
              if (salon.services.any((s) => s.name == name)) {
                _snack(
                  hindi
                      ? 'इस नाम की सर्विस पहले से है।'
                      : 'A service with this name already exists.',
                );
                return;
              }
              _serviceNameController.clear();
              _servicePriceController.clear();
              _serviceDurationController.clear();
              _run(
                () => store.saveServices(salon, [
                  ...salon.services,
                  SalonService(name: name, price: price, minutes: minutes),
                ]),
                hindi ? 'सर्विस जुड़ गई।' : 'Service added.',
              );
            }),
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.local_offer_outlined,
          title: hindi ? 'ऑफ़र' : 'Offer',
          subtitle: salon.offer == null
              ? (hindi ? 'अभी कोई ऑफ़र नहीं है।' : 'No offer running.')
              : '${salon.offer!.title} · ${salon.offer!.percent}% '
                    '${hindi ? 'छूट' : 'off'}',
          children: [
            _field(
              _offerTitleController,
              hindi ? 'ऑफ़र का नाम' : 'Offer title',
              hint: hindi ? 'जैसे: Weekday offer' : 'e.g. Weekday offer',
            ),
            _field(
              _offerPercentController,
              hindi ? 'छूट % (1-90)' : 'Discount % (1-90)',
              keyboardType: TextInputType.number,
            ),
            _saveButton(hindi ? 'ऑफ़र लगाओ' : 'Set offer', () {
              final percent = int.tryParse(
                _offerPercentController.text.trim(),
              );
              if (percent == null || percent < 1 || percent > 90) {
                _snack(
                  hindi
                      ? 'छूट 1 से 90% के बीच लिखो।'
                      : 'Enter a discount between 1 and 90%.',
                );
                return;
              }
              final title = _offerTitleController.text.trim().isEmpty
                  ? (hindi ? 'ऑफ़र' : 'Offer')
                  : _offerTitleController.text.trim();
              _run(
                () => store.saveOffer(
                  salon,
                  SalonOffer(title: title, percent: percent),
                ),
                hindi ? 'ऑफ़र लग गया।' : 'Offer set.',
              );
            }),
            if (salon.offer != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                ),
                onPressed: _busy
                    ? null
                    : () {
                        _offerTitleController.clear();
                        _offerPercentController.clear();
                        _run(
                          () => store.saveOffer(salon, null),
                          hindi ? 'ऑफ़र हट गया।' : 'Offer removed.',
                        );
                      },
                child: Text(hindi ? 'ऑफ़र हटाओ' : 'Remove offer'),
              ),
            ],
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.schedule_outlined,
          title: hindi ? 'हफ़्ते का समय और छुट्टी' : 'Weekly hours and holidays',
          subtitle: hindi
              ? 'हर दिन का समय और छुट्टी। रात वाला सैलून: 6:00 PM से 2:00 AM लिखो — अगले दिन बंद माना जाएगा।'
              : 'Hours for each day, plus holidays. Night salon: write 6:00 PM to 2:00 AM — it closes next day.',
          children: [
            for (final day in weekDayKeys) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      dayLabel(day, hindi),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(hindi ? 'बंद' : 'Closed'),
                  Switch(
                    value: _closedDays.contains(day),
                    onChanged: (value) {
                      setState(() {
                        if (value) {
                          _closedDays.add(day);
                        } else {
                          _closedDays.remove(day);
                        }
                      });
                    },
                  ),
                ],
              ),
              if (!_closedDays.contains(day))
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        _openControllers[day]!,
                        hindi ? 'खुलता है' : 'Opens',
                        hint: '9:00 AM',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        _closeControllers[day]!,
                        hindi ? 'बंद होता है' : 'Closes',
                        hint: '9:00 PM',
                      ),
                    ),
                  ],
                ),
            ],
            _saveButton(
              hindi ? 'हफ़्ते का समय सेव करो' : 'Save weekly hours',
              () {
                final hours = <String, DayHours>{
                  for (final day in weekDayKeys)
                    day: DayHours(
                      open: _openControllers[day]!.text.trim().isEmpty
                          ? salon.openTime
                          : _openControllers[day]!.text.trim(),
                      close: _closeControllers[day]!.text.trim().isEmpty
                          ? salon.closeTime
                          : _closeControllers[day]!.text.trim(),
                      closed: _closedDays.contains(day),
                    ),
                };
                _run(
                  () => store.saveWeeklyHours(salon, hours),
                  hindi ? 'समय सेव हो गया।' : 'Weekly hours saved.',
                );
              },
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                hindi ? 'छुट्टी की तारीख़' : 'Holiday dates',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            if (salon.holidays.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  hindi ? 'कोई छुट्टी नहीं जोड़ी है।' : 'No holidays added.',
                  style: TextStyle(color: _muted(context)),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final holiday in salon.holidays)
                    Chip(
                      label: Text(holiday),
                      deleteIcon: const Icon(Icons.close, size: 18),
                      onDeleted: _busy
                          ? null
                          : () => _run(
                              () => store.saveHolidays(salon, [
                                for (final h in salon.holidays)
                                  if (h != holiday) h,
                              ]),
                              hindi ? 'छुट्टी हट गई।' : 'Holiday removed.',
                            ),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            _field(
              _holidayController,
              hindi ? 'तारीख़ (YYYY-MM-DD)' : 'Date (YYYY-MM-DD)',
              hint: '2026-12-25',
              keyboardType: TextInputType.datetime,
            ),
            _saveButton(hindi ? 'छुट्टी जोड़ो' : 'Add holiday', () {
              final value = _holidayController.text.trim();
              final parsed = DateTime.tryParse(value);
              // tryParse alone can roll 2026-02-31 into March;
              // the components must round-trip exactly.
              final valid =
                  parsed != null &&
                  RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
                  parsed.year.toString().padLeft(4, '0') ==
                      value.substring(0, 4) &&
                  parsed.month.toString().padLeft(2, '0') ==
                      value.substring(5, 7) &&
                  parsed.day.toString().padLeft(2, '0') ==
                      value.substring(8, 10);
              if (!valid) {
                _snack(
                  hindi
                      ? 'तारीख़ YYYY-MM-DD में लिखो, जैसे 2026-12-25।'
                      : 'Write the date as YYYY-MM-DD, e.g. 2026-12-25.',
                );
                return;
              }
              if (salon.holidays.contains(value)) {
                _snack(
                  hindi ? 'ये छुट्टी पहले से है।' : 'This holiday is already added.',
                );
                return;
              }
              _holidayController.clear();
              _run(
                () => store.saveHolidays(salon, [...salon.holidays, value]),
                hindi ? 'छुट्टी जुड़ गई।' : 'Holiday added.',
              );
            }),
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.photo_library_outlined,
          title: hindi ? 'सैलून की फ़ोटो गैलरी' : 'Salon photo gallery',
          subtitle: hindi
              ? 'फ़ोटो के link जोड़ो, ग्राहक सैलून पेज पर देखेगा।'
              : 'Add photo links; customers see them on the salon page.',
          children: [
            if (salon.gallery.isNotEmpty) ...[
              SizedBox(
                height: 84,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: salon.gallery.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final url = salon.gallery[index];
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 120,
                            height: 84,
                            child: _photoWidget(
                              url,
                              Container(
                                color: ink,
                                child: const Center(
                                  child: Icon(
                                    Icons.photo_outlined,
                                    color: gold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              tooltip: hindi ? 'फ़ोटो हटाओ' : 'Remove photo',
                              visualDensity: VisualDensity.compact,
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                      () => store.saveGallery(salon, [
                                        for (final g in salon.gallery)
                                          if (g != url) g,
                                      ]),
                                      hindi
                                          ? 'फ़ोटो हट गई।'
                                          : 'Photo removed.',
                                    ),
                              icon: const Icon(
                                Icons.close,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
            _field(
              _galleryController,
              hindi ? 'फ़ोटो का लिंक (URL)' : 'Photo link (URL)',
              hint: 'https://...',
              keyboardType: TextInputType.url,
            ),
            _saveButton(hindi ? 'गैलरी में जोड़ो' : 'Add to gallery', () {
              final url = _galleryController.text.trim();
              if (!url.startsWith('http://') && !url.startsWith('https://')) {
                _snack(
                  hindi
                      ? 'फ़ोटो का सही link (https://...) डालो।'
                      : 'Paste a valid photo link (https://...).',
                );
                return;
              }
              if (salon.gallery.contains(url)) {
                _snack(
                  hindi ? 'ये फ़ोटो पहले से है।' : 'This photo is already added.',
                );
                return;
              }
              if (salon.gallery.length >= 5) {
                _snack(
                  hindi
                      ? 'गैलरी में ज़्यादा से ज़्यादा 5 फ़ोटो। पहले एक हटाओ।'
                      : 'At most 5 gallery photos. Remove one first.',
                );
                return;
              }
              _galleryController.clear();
              _run(
                () => store.saveGallery(salon, [...salon.gallery, url]),
                hindi ? 'फ़ोटो जुड़ गई।' : 'Photo added.',
              );
            }),
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.chair_outlined,
          title: hindi ? 'सुविधाएँ और भाषाएँ' : 'Amenities and languages',
          subtitle: hindi
              ? 'कॉमा लगाकर लिखो, ग्राहक को chips दिखेंगे।'
              : 'Write with commas; customers see them as chips.',
          children: [
            _field(
              _amenitiesController,
              hindi ? 'सुविधाएँ' : 'Amenities',
              hint: hindi ? 'AC, Parking, UPI' : 'AC, Parking, UPI',
            ),
            _field(
              _languagesController,
              hindi ? 'भाषाएँ' : 'Languages',
              hint: hindi ? 'Hindi, English' : 'Hindi, English',
            ),
            _saveButton(hindi ? 'सेव करो' : 'Save', () {
              List<String> split(String raw) => raw
                  .split(',')
                  .map((part) => part.trim())
                  .where((part) => part.isNotEmpty)
                  .toList();
              _run(
                () => store.saveAmenitiesLanguages(
                  salon,
                  amenities: split(_amenitiesController.text),
                  languages: split(_languagesController.text),
                ),
                hindi ? 'सेव हो गया।' : 'Saved.',
              );
            }),
          ],
        ),
        if (group == _OwnerGroup.salon)
        _card(
          icon: Icons.chat_outlined,
          title: hindi ? 'WhatsApp नंबर' : 'WhatsApp number',
          subtitle: hindi
              ? 'ग्राहक का WhatsApp बटन इसी नंबर पर खुलेगा। खाली छोड़ो तो फ़ोन नंबर चलेगा।'
              : 'The customer WhatsApp button opens this number. Leave empty to use the phone number.',
          children: [
            _field(
              _whatsappController,
              store.strings.whatsappNumberLabel,
              hint: hindi ? '10 अंकों का मोबाइल नंबर' : '10-digit mobile number',
              keyboardType: TextInputType.phone,
            ),
            _saveButton(
              hindi ? 'WhatsApp नंबर सेव करो' : 'Save WhatsApp number',
              () => _run(
                () => store.updateSalonWhatsapp(
                  salon,
                  _whatsappController.text,
                ),
                hindi ? 'WhatsApp नंबर सेव हो गया।' : 'WhatsApp number saved.',
              ),
            ),
          ],
        ),
        if (group == _OwnerGroup.report)
        _card(
          icon: Icons.rate_review_outlined,
          title: hindi ? 'रिव्यू के जवाब' : 'Review replies',
          subtitle: hindi
              ? 'ग्राहक के रिव्यू के नीचे तुम्हारा जवाब दिखेगा।'
              : 'Your reply shows under the customer review.',
          children: [
            if (reviews.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  hindi ? 'अभी कोई रिव्यू नहीं है।' : 'No reviews yet.',
                  style: TextStyle(color: _muted(context)),
                ),
              ),
            for (final review in reviews)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${review.name} · ${review.stars}★'
                  '${review.barber.isNotEmpty ? ' · ${hindi ? 'बार्बर' : 'Barber'}: ${review.barber}' : ''}'
                  '${review.barberStars > 0 ? ' ${review.barberStars}★' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    if (review.text.isNotEmpty) review.text,
                    if (review.ownerReply.isNotEmpty)
                      '${hindi ? 'तुम्हारा जवाब' : 'Your reply'}: ${review.ownerReply}',
                  ].join('\n'),
                ),
                trailing: IconButton(
                  tooltip: hindi ? 'जवाब दो' : 'Reply',
                  onPressed: _busy ? null : () => _replyToReview(review),
                  icon: const Icon(Icons.reply_outlined, color: copper),
                ),
              ),
          ],
        ),
        if (group == _OwnerGroup.settings)
        _card(
          icon: Icons.lock_outline,
          title: hindi ? 'पासवर्ड और रिकवरी कोड' : 'Password and recovery code',
          subtitle: hindi
              ? 'पासवर्ड बदलो, या नया recovery code बनाओ।'
              : 'Change your password, or make a new recovery code.',
          children: [
            _field(
              _currentPasswordController,
              hindi ? 'मौजूदा पासवर्ड' : 'Current password',
              obscure: true,
            ),
            _field(
              _newPasswordController,
              hindi ? 'नया पासवर्ड' : 'New password',
              obscure: true,
            ),
            _field(
              _confirmPasswordController,
              hindi ? 'नया पासवर्ड फिर से' : 'New password again',
              obscure: true,
            ),
            _saveButton(hindi ? 'पासवर्ड बदलो' : 'Change password', () {
              if (_newPasswordController.text !=
                  _confirmPasswordController.text) {
                _snack(
                  hindi
                      ? 'दोनों बार नया पासवर्ड एक जैसा लिखो।'
                      : 'Write the new password the same way twice.',
                );
                return;
              }
              final current = _currentPasswordController.text;
              final next = _newPasswordController.text;
              _run(() async {
                final error = await store.changeOwnerPassword(current, next);
                if (error == null) {
                  _currentPasswordController.clear();
                  _newPasswordController.clear();
                  _confirmPasswordController.clear();
                }
                return error;
              }, hindi ? 'पासवर्ड बदल गया।' : 'Password changed.');
            }),
            const SizedBox(height: 14),
            Text(
              hindi
                  ? 'नया recovery code बनाने पर पुराना code काम नहीं करेगा। नया code सिर्फ़ एक बार दिखेगा।'
                  : 'Making a new recovery code stops the old one. The new code is shown only once.',
              style: TextStyle(color: _muted(context), fontSize: 13),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final (code, error) =
                          await store.generateRecoveryCode();
                      if (!mounted) return;
                      setState(() => _busy = false);
                      if (error != null || code.isEmpty) {
                        _snack(
                          error ??
                              (hindi
                                  ? 'Recovery code नहीं बना।'
                                  : 'Recovery code was not created.'),
                        );
                        return;
                      }
                      await showRecoveryCodeDialog(
                        context,
                        code,
                        hindi: hindi,
                      );
                    },
              icon: const Icon(Icons.key_outlined, size: 18),
              label: Text(
                hindi ? 'नया रिकवरी कोड बनाओ' : 'Make new recovery code',
              ),
            ),
          ],
        ),
      ],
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
      'serving' => hindi ? 'चल रहा है' : 'Serving',
      'done' => hindi ? 'हो गया' : 'Done',
      'skipped' => hindi ? 'छोड़ा' : 'Skipped',
      'no-show' => hindi ? 'आया नहीं' : 'No-show',
      'cancelled' => hindi ? 'रद्द' : 'Cancelled',
      _ => hindi ? 'इंतज़ार में' : 'Waiting',
    };
    final color = switch (status) {
      'serving' => const Color(0xFF1E7A46),
      'done' => const Color(0xFF1E7A46),
      'skipped' => const Color(0xFF8A6D00),
      'no-show' => const Color(0xFFB3261E),
      'cancelled' => const Color(0xFFB3261E),
      _ => copper,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(Hc.rPill),
        border: Border.all(color: color.withValues(alpha: 0.45)),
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

/// Profile screen, opened from the round avatar in the header's right
/// corner. Name/phone are remembered on this device only (learned from
/// the last booking, editable here) — there is no customer account.
/// Menu is grouped white cards: title, subtitle, chevron.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.store,
    this.onOpenTab,
    this.onShowFavourites,
  });

  final HaircuttingStore store;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;

  void _goTab(BuildContext context, int tab) {
    final openTab = onOpenTab;
    if (openTab != null) {
      Navigator.of(context).pop();
      openTab(tab);
      return;
    }
    // Standalone (no shell tabs behind us): push the page itself.
    final Widget page = switch (tab) {
      1 => Scaffold(
        appBar: AppHeader(
          initials: initialsFor(store.displayName),
          hindi: store.hindi,
          showBack: true,
          onProfileTap: () => Navigator.of(context).pop(),
        ),
        body: MyBookingScreen(
          store: store,
          onOpenTab: onOpenTab,
          onShowFavourites: onShowFavourites,
        ),
      ),
      2 => Scaffold(
        appBar: AppHeader(
          initials: initialsFor(store.displayName),
          hindi: store.hindi,
          showBack: true,
          onProfileTap: () => Navigator.of(context).pop(),
        ),
        body: ListSalonScreen(
          store: store,
          onOpenTab: onOpenTab,
          onShowFavourites: onShowFavourites,
        ),
      ),
      _ => Scaffold(
        appBar: AppHeader(
          initials: initialsFor(store.displayName),
          hindi: store.hindi,
          showBack: true,
          onProfileTap: () => Navigator.of(context).pop(),
        ),
        body: SalonListScreen(
          store: store,
          onBooked: () => _goTab(context, 1),
          onOpenTab: onOpenTab,
          onShowFavourites: onShowFavourites,
        ),
      ),
    };
    Navigator.of(context).push(fadeSlideRoute(page));
  }

  void _showFavourites(BuildContext context) {
    final show = onShowFavourites;
    if (show != null) {
      Navigator.of(context).pop();
      show();
      return;
    }
    Navigator.of(context).push(
      fadeSlideRoute(
        Scaffold(
          appBar: AppHeader(
            initials: initialsFor(store.displayName),
            hindi: store.hindi,
            showBack: true,
            onProfileTap: () => Navigator.of(context).pop(),
          ),
          body: SalonListScreen(
            store: store,
            onBooked: () => _goTab(context, 1),
            initialFavouritesOnly: true,
          ),
        ),
      ),
    );
  }

  Future<void> _editProfile(BuildContext context) async {
    final hindi = store.hindi;
    final nameController = TextEditingController(text: store.displayName);
    final phoneController = TextEditingController(text: store.displayPhone);
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(hindi ? 'नाम और फ़ोन बदलो' : 'Edit name and phone'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hindi
                          ? 'नाम-फ़ोन बुकिंग में अपने आप भर जाएगा। अकाउंट का फ़ोन बदलना हो तो नए नंबर से नया अकाउंट बनाना होगा।'
                          : 'Name and phone fill into bookings automatically. To change the account phone, create an account with the new number.',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    LabelledField(
                      label: store.strings.yourName,
                      controller: nameController,
                      hint: hindi ? 'तुम्हारा नाम' : 'Your name',
                      textCapitalization: TextCapitalization.words,
                    ),
                    LabelledField(
                      label: store.strings.phoneNumber,
                      controller: phoneController,
                      hint: store.strings.phoneHint,
                      keyboardType: TextInputType.phone,
                    ),
                    if (error != null)
                      Text(
                        error!,
                        style: const TextStyle(color: Color(0xFFB3261E)),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(hindi ? 'रहने दो' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final phone = phoneController.text.trim();
                    if (name.isNotEmpty &&
                        validateCustomerName(name, hindi: hindi) != null) {
                      setDialogState(
                        () => error = validateCustomerName(
                          name,
                          hindi: hindi,
                        ),
                      );
                      return;
                    }
                    if (phone.isNotEmpty &&
                        validateCustomerPhone(phone, hindi: hindi) != null) {
                      setDialogState(
                        () => error = validateCustomerPhone(
                          phone,
                          hindi: hindi,
                        ),
                      );
                      return;
                    }
                    Navigator.of(dialogContext).pop(true);
                  },
                  child: Text(hindi ? 'सेव करो' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
    final name = nameController.text;
    final phone = phoneController.text;
    nameController.dispose();
    phoneController.dispose();
    if (saved != true) return;
    await store.setProfile(name: name, phone: phone);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hindi ? 'प्रोफ़ाइल सेव हो गई।' : 'Profile saved on this phone.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final strings = store.strings;
        final hindi = store.hindi;
        final name = store.displayName;
        final phone = store.displayPhone;
        final booking = store.booking;
        final bookedSalon = store.bookedSalon;
        final ownerSalon = store.ownerSalon;
        return Scaffold(
          appBar: AppHeader(
            initials: initialsFor(name),
            hindi: hindi,
            showBack: true,
            onProfileTap: () {},
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              // Identity card: avatar, name, phone, edit.
              Container(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                decoration: BoxDecoration(
                  gradient: Hc.charcoalGradient,
                  borderRadius: BorderRadius.circular(24),
                  border: Hc.goldEdge(0.45),
                  boxShadow: Hc.softShadow(context),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [gold, Color(0xFFE8C877)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.65),
                          width: 1.6,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: name.isEmpty
                          ? const Icon(
                              Icons.person_outline,
                              size: 34,
                              color: ink,
                            )
                          : Text(
                              initialsFor(name),
                              style: const TextStyle(
                                color: ink,
                                fontSize: 23,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isNotEmpty
                                ? name
                                : (hindi ? 'नाम जोड़ो' : 'Add your name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            phone.isNotEmpty
                                ? phone
                                : (hindi
                                      ? 'फ़ोन नंबर अभी याद नहीं है'
                                      : 'Phone not saved yet'),
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            store.isLoggedIn
                                ? (hindi
                                      ? 'अकाउंट से लॉगिन है · बुकिंग सेव होती है'
                                      : 'Logged in · bookings are saved')
                                : (hindi
                                      ? 'बिना अकाउंट · सेव नहीं होगा'
                                      : 'Guest · nothing is saved'),
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: hindi ? 'बदलो' : 'Edit',
                      onPressed: () => _editProfile(context),
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: Color(0xFFE8C877),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Center(child: DemoChip(store: store)),
              const SizedBox(height: 18),
              MenuGroup(
                children: [
                  MenuRow(
                    icon: Icons.confirmation_number_outlined,
                    title: strings.myBookingsTab,
                    subtitle: booking != null && bookedSalon != null
                        ? (hindi
                              ? 'टोकन ${booking.token} · ${bookedSalon.name}'
                              : 'Token ${booking.token} · ${bookedSalon.name}')
                        : (hindi
                              ? 'आज की बुकिंग और पुरानी बुकिंग'
                              : "Today's booking and past bookings"),
                    onTap: () => _goTab(context, 1),
                  ),
                  MenuRow(
                    icon: Icons.favorite_border,
                    title: strings.favourites,
                    subtitle: hindi
                        ? '${store.favouriteIds.length} सैलून पसंद में हैं'
                        : '${store.favouriteIds.length} salons saved',
                    onTap: () => _showFavourites(context),
                  ),
                  MenuRow(
                    icon: Icons.add_business_outlined,
                    title: strings.listSalonTab,
                    subtitle: store.accountSalon != null
                        ? (hindi
                              ? 'तुम्हारा सैलून: ${store.accountSalon!.name} · बदलो'
                              : 'Your salon: ${store.accountSalon!.name} · edit')
                        : (hindi
                              ? 'अपना सैलून जोड़ो, ग्राहक बुक करेंगे'
                              : 'List your salon, customers will book'),
                    onTap: () => _goTab(context, 2),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              MenuGroup(
                children: [
                  MenuRow(
                    icon: Icons.admin_panel_settings_outlined,
                    title: ownerSalon != null
                        ? (hindi ? 'सैलून पैनल' : 'Salon panel')
                        : strings.ownerLogin,
                    subtitle: ownerSalon != null
                        ? ownerSalon.name
                        : (hindi
                              ? 'अपने सैलून की कतार संभालो'
                              : 'Manage your salon queue'),
                    onTap: () {
                      Navigator.of(context).push(
                        fadeSlideRoute(
                          OwnerAccessPage(
                            store: store,
                            onOpenTab: onOpenTab,
                            onShowFavourites: onShowFavourites,
                          ),
                        ),
                      );
                    },
                  ),
                  MenuRow(
                    icon: Icons.language_outlined,
                    title: hindi ? 'भाषा' : 'Language',
                    subtitle: hindi ? 'हिंदी / English' : 'English / Hindi',
                    trailing: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: const [
                        ButtonSegment(value: false, label: Text('EN')),
                        ButtonSegment(value: true, label: Text('हिंदी')),
                      ],
                      selected: {store.hindi},
                      onSelectionChanged: (selection) =>
                          store.setHindi(selection.first),
                    ),
                  ),
                  MenuRow(
                    icon: Icons.dark_mode_outlined,
                    title: strings.themeLabel,
                    subtitle: switch (store.themeMode) {
                      AppThemeMode.system => strings.themeSystem,
                      AppThemeMode.light => strings.themeLight,
                      AppThemeMode.dark => strings.themeDark,
                    },
                    trailing: PopupMenuButton<AppThemeMode>(
                      tooltip: strings.themeLabel,
                      initialValue: store.themeMode,
                      onSelected: store.setThemeMode,
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: AppThemeMode.system,
                          child: Text(strings.themeSystem),
                        ),
                        PopupMenuItem(
                          value: AppThemeMode.light,
                          child: Text(strings.themeLight),
                        ),
                        PopupMenuItem(
                          value: AppThemeMode.dark,
                          child: Text(strings.themeDark),
                        ),
                      ],
                      child: Chip(
                        label: Text(switch (store.themeMode) {
                          AppThemeMode.system => strings.themeSystem,
                          AppThemeMode.light => strings.themeLight,
                          AppThemeMode.dark => strings.themeDark,
                        }),
                      ),
                    ),
                  ),
                  if (store.isLoggedIn)
                    MenuRow(
                      icon: Icons.logout_outlined,
                      title: strings.logoutAccount,
                      subtitle: store.displayPhone,
                      onTap: () async {
                        await store.logoutAccount();
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  MenuRow(
                    icon: Icons.help_outline,
                    title: hindi ? 'मदद / गाइड' : 'Help / guide',
                    subtitle: hindi
                        ? 'बुकिंग, टोकन और कतार कैसे चलती है'
                        : 'How booking, token and queue work',
                    onTap: () {
                      Navigator.of(context).push(
                        fadeSlideRoute(HelpGuideScreen(store: store)),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Short how-it-works guide, opened from Profile.
class HelpGuideScreen extends StatelessWidget {
  const HelpGuideScreen({super.key, required this.store});

  final HaircuttingStore store;

  @override
  Widget build(BuildContext context) {
    final hindi = store.hindi;
    final steps = hindi
        ? const [
            (
              Icons.storefront_outlined,
              'सैलून चुनो',
              'होम पर पास के सैलून देखो। खुला/बंद, इंतज़ार में कितने लोग और दाम कार्ड पर दिखता है। मैप से भी देख सकते हो।',
            ),
            (
              Icons.confirmation_number_outlined,
              'नंबर बुक करो',
              'सर्विस और बार्बर चुनो, नाम-फ़ोन डालो। टोकन नंबर मिलेगा — लाइन में खड़े रहने की ज़रूरत नहीं।',
            ),
            (
              Icons.groups_outlined,
              'Live कतार देखो',
              'मेरी बुकिंग में दिखेगा आगे कितने लोग हैं। बारी पास आने पर फ़ोन पर सूचना आएगी। प्रूफ़ कोड कुर्सी पर बताना।',
            ),
            (
              Icons.event_busy_outlined,
              'रद्द करना हो तो',
              'मेरी बुकिंग से बुकिंग रद्द करो और वजह बताओ, ताकि सैलून को पता चले।',
            ),
            (
              Icons.add_business_outlined,
              'अपना सैलून जोड़ो',
              'सैलून जोड़ें टैब से कोई भी सैलून मालिक अपना सैलून, सर्विस, बार्बर और समय जोड़ सकता है। फिर Owner login से कतार संभालो।',
            ),
          ]
        : const [
            (
              Icons.storefront_outlined,
              'Pick a salon',
              'Home shows nearby salons with open/closed, how many are waiting and prices on the card. You can also view them on the map.',
            ),
            (
              Icons.confirmation_number_outlined,
              'Book your number',
              'Choose a service and barber, enter name and phone. You get a token number — no standing in line.',
            ),
            (
              Icons.groups_outlined,
              'Watch the live queue',
              'My Bookings shows how many people are ahead. You get a phone notification when your turn is near. Tell the proof code at the chair.',
            ),
            (
              Icons.event_busy_outlined,
              'Need to cancel?',
              'Cancel from My Bookings and tell the reason, so the salon knows.',
            ),
            (
              Icons.add_business_outlined,
              'List your salon',
              'From the List Salon tab any salon owner can add their salon, services, barbers and timings, then manage the queue with Owner login.',
            ),
          ];
    return Scaffold(
      appBar: AppHeader(
        initials: initialsFor(store.displayName),
        hindi: hindi,
        showBack: true,
        onProfileTap: () => Navigator.of(context).pop(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Text(
            hindi ? 'मदद / गाइड' : 'Help / guide',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          for (final (icon, title, body) in steps) ...[
            SectionCard(
              icon: icon,
              title: title,
              child: Text(
                body,
                style: TextStyle(color: _muted(context), height: 1.45),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Owner login / panel as a pushed page (from Profile or List Salon).
/// The store notifies on login/logout, so this swaps between the login
/// form and the panel by itself — the same swap the old owner tab did.
class OwnerAccessPage extends StatelessWidget {
  const OwnerAccessPage({
    super.key,
    required this.store,
    this.onOpenTab,
    this.onShowFavourites,
    this.initialUsername = '',
  });

  final HaircuttingStore store;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;
  final String initialUsername;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final ownerSalon = store.ownerSalon;
        return Scaffold(
          appBar: AppHeader(
            initials: initialsFor(store.displayName),
            hindi: store.hindi,
            showBack: true,
            onProfileTap: () => openProfile(
              context,
              store,
              onOpenTab: onOpenTab,
              onShowFavourites: onShowFavourites,
            ),
          ),
          body: store.isOwnerLoggedIn && ownerSalon != null
              ? SalonPanelScreen(
                  store: store,
                  salon: ownerSalon,
                  isActive: true,
                )
              : OwnerLoginScreen(
                  store: store,
                  initialUsername: initialUsername,
                ),
        );
      },
    );
  }
}

/// One editable service row in the list-your-salon form.
class _ServiceRow {
  _ServiceRow(String name, String price, String minutes)
    : nameController = TextEditingController(text: name),
      priceController = TextEditingController(text: price),
      minutesController = TextEditingController(text: minutes);

  final TextEditingController nameController;
  final TextEditingController priceController;
  final TextEditingController minutesController;

  void dispose() {
    nameController.dispose();
    priceController.dispose();
    minutesController.dispose();
  }
}

/// List Salon tab: anyone can add their own salon. Section cards with
/// the label above each input and a sticky save bar at the bottom.
/// Uses the existing register flow (POST /api/salons/register online,
/// local demo salon offline) — services, barbers, timings, photo link
/// and WhatsApp are the optional fields that endpoint already accepts.
class ListSalonScreen extends StatefulWidget {
  const ListSalonScreen({
    super.key,
    required this.store,
    this.onOpenTab,
    this.onShowFavourites,
  });

  final HaircuttingStore store;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onShowFavourites;

  @override
  State<ListSalonScreen> createState() => _ListSalonScreenState();
}

class _ListSalonScreenState extends State<ListSalonScreen> {
  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _upiController = TextEditingController();
  final _photoController = TextEditingController();
  final _openingController = TextEditingController(text: '9:00 AM');
  final _closingController = TextEditingController(text: '9:00 PM');
  final _barbersController = TextEditingController();
  final List<_ServiceRow> _services = [_ServiceRow('Haircut', '150', '20')];

  double? _latitude;
  double? _longitude;
  bool _capturingLocation = false;
  bool _busy = false;
  String? _message;
  bool _done = false;

  /// Uploaded photo (compressed JPEG data URI), '' when none picked.
  /// Publishing without a photo is fine.
  String _photoDataUri = '';
  bool _photoPicking = false;
  bool _photoRemoved = false;

  /// Salon id the form was prefilled for (edit mode). One account,
  /// one salon: when the account already has a salon this form edits
  /// it instead of listing a second one.
  String _prefilledFor = '';

  bool get _editMode => widget.store.accountSalon != null;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_maybePrefill);
    _maybePrefill();
  }

  /// Prefills the form from the account's salon once it is known
  /// (login sync can land after this tab first builds). Never
  /// clobbers a form the user already started typing in for a
  /// different salon.
  void _maybePrefill() {
    final salon = widget.store.accountSalon;
    if (salon == null || _prefilledFor == salon.id) return;
    _prefilledFor = salon.id;
    // Form already typed in (guest filled it, then logged in):
    // never throw their typing away. Save becomes an edit of the
    // account's salon with exactly what they typed.
    if (_nameController.text.trim().isNotEmpty) return;
    _nameController.text = salon.name;
    _cityController.text = salon.city;
    _areaController.text = salon.area;
    _phoneController.text = salon.phone;
    _whatsappController.text = salon.whatsapp;
    _upiController.text = salon.upiId;
    _openingController.text = salon.openTime;
    _closingController.text = salon.closeTime;
    _barbersController.text = salon.barbers.join(', ');
    _latitude = salon.latitude;
    _longitude = salon.longitude;
    _photoDataUri = salon.photoUrl.startsWith('data:')
        ? salon.photoUrl
        : '';
    _photoController.text = salon.photoUrl.startsWith('data:')
        ? ''
        : salon.photoUrl;
    _photoRemoved = false;
    for (final row in _services) {
      row.dispose();
    }
    _services
      ..clear()
      ..addAll(
        salon.services.isEmpty
            ? [_ServiceRow('Haircut', '150', '20')]
            : [
                for (final service in salon.services)
                  _ServiceRow(
                    service.name,
                    '${service.price}',
                    '${service.minutes}',
                  ),
              ],
      );
    if (mounted) setState(() {});
  }

  Future<void> _pickPhoto() async {
    if (_photoPicking) return;
    setState(() => _photoPicking = true);
    final (dataUri, error) = await pickAndCompressSalonPhoto(
      hindi: widget.store.hindi,
    );
    if (!mounted) return;
    setState(() {
      _photoPicking = false;
      if (dataUri != null) {
        _photoDataUri = dataUri;
        _photoRemoved = false;
        _message = widget.store.hindi
            ? 'फ़ोटो जुड़ गई। सेव करने पर कार्ड पर दिखेगी।'
            : 'Photo added. It will show on the card after saving.';
        _done = true;
      } else if (error != null) {
        _message = error;
        _done = false;
      }
    });
  }

  @override
  void dispose() {
    widget.store.removeListener(_maybePrefill);
    _nameController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _upiController.dispose();
    _photoController.dispose();
    _openingController.dispose();
    _closingController.dispose();
    _barbersController.dispose();
    for (final row in _services) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _captureLocation() async {
    if (_capturingLocation) return;
    setState(() => _capturingLocation = true);
    final (access, lat, lng) = await captureOwnerLocation();
    if (!mounted) return;
    setState(() {
      _capturingLocation = false;
      if (lat != null && lng != null) {
        _latitude = lat;
        _longitude = lng;
        _message = widget.store.hindi
            ? 'सैलून की location जुड़ गई। ग्राहकों को यही pin दिखेगा।'
            : 'Salon location added. Customers will see this pin.';
      } else {
        _message = ownerLocationError(access, widget.store.hindi);
      }
    });
  }

  /// Parses the service rows; returns (services, error). A fully empty
  /// row is skipped, a half-filled one is an error the owner can fix.
  (List<SalonService>, String?) _parseServices() {
    final hindi = widget.store.hindi;
    final services = <SalonService>[];
    final seen = <String>{};
    for (final row in _services) {
      final name = row.nameController.text.trim();
      final priceText = row.priceController.text.trim();
      final minutesText = row.minutesController.text.trim();
      if (name.isEmpty && priceText.isEmpty && minutesText.isEmpty) {
        continue;
      }
      if (name.isEmpty) {
        return (
          const [],
          hindi ? 'हर सर्विस का नाम लिखो।' : 'Write a name for every service.',
        );
      }
      if (!seen.add(name.toLowerCase())) {
        return (
          const [],
          hindi
              ? 'एक ही नाम की दो सर्विस मत रखो: $name'
              : 'Two services cannot share a name: $name',
        );
      }
      final price = int.tryParse(priceText);
      if (price == null || price < 0) {
        return (
          const [],
          hindi
              ? '$name का सही दाम लिखो (₹ में)।'
              : 'Write a valid price for $name (in ₹).',
        );
      }
      final minutes = int.tryParse(minutesText);
      if (minutes == null || minutes < 5 || minutes > 480) {
        return (
          const [],
          hindi
              ? '$name का समय 5 से 480 मिनट के बीच रखो।'
              : 'Keep $name time between 5 and 480 minutes.',
        );
      }
      services.add(SalonService(name: name, price: price, minutes: minutes));
    }
    if (services.isEmpty) {
      return (
        const [],
        hindi
            ? 'कम से कम एक सर्विस और उसका दाम लिखो।'
            : 'Add at least one service with its price.',
      );
    }
    return (services, null);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final store = widget.store;
    final hindi = store.hindi;
    final (services, serviceError) = _parseServices();
    if (serviceError != null) {
      setState(() => _message = serviceError);
      return;
    }
    final whatsapp = _whatsappController.text.trim();
    if (whatsapp.isNotEmpty && validateCustomerPhone(whatsapp) != null) {
      setState(
        () => _message = hindi
            ? 'WhatsApp नंबर सही 10 अंकों का लिखो, या खाली छोड़ो।'
            : 'Write a valid 10-digit WhatsApp number, or leave it empty.',
      );
      return;
    }
    // Uploaded photo wins over a pasted link; no photo at all still
    // publishes (initial cover is used).
    final photoLink = _photoController.text.trim();
    final photo = _photoRemoved
        ? ''
        : (_photoDataUri.isNotEmpty ? _photoDataUri : photoLink);
    if (_photoDataUri.isEmpty &&
        photoLink.isNotEmpty &&
        !photoLink.startsWith('https://') &&
        !photoLink.startsWith('http://')) {
      setState(
        () => _message = hindi
            ? 'फ़ोटो का सही link (https://...) डालो, या खाली छोड़ो।'
            : 'Paste a valid photo link (https://...), or leave it empty.',
      );
      return;
    }
    if (timeToMinutes(_openingController.text) == null ||
        timeToMinutes(_closingController.text) == null) {
      setState(
        () => _message = hindi
            ? 'समय ऐसे लिखो: 9:00 AM और 9:00 PM।'
            : 'Write timings like 9:00 AM and 9:00 PM.',
      );
      return;
    }
    final barbers = _barbersController.text
        .split(',')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();
    // Save-gate: guest Save opens login/create; the form underneath
    // keeps every field, and after login this save finishes itself.
    if (!store.isLoggedIn) {
      setState(() => _busy = true);
      final loggedIn = await ensureAccount(context, store);
      if (!mounted) return;
      setState(() => _busy = false);
      if (!loggedIn) {
        setState(
          () => _message = hindi
              ? 'सैलून सेव नहीं हुआ। लॉगिन करने पर यही जानकारी सेव हो जाएगी।'
              : 'Salon not saved. Log in and this same form will save.',
        );
        return;
      }
      // Login may reveal this account already has a salon: the form
      // switches to edit mode (prefill) instead of a second listing.
      _maybePrefill();
    }
    final editing = _editMode;
    setState(() {
      _busy = true;
      _message = null;
      _done = false;
    });
    final error = editing
        ? await store.updateMySalon(
            name: _nameController.text,
            area: _areaController.text,
            city: _cityController.text,
            phone: _phoneController.text,
            upiId: _upiController.text,
            latitude: _latitude,
            longitude: _longitude,
            services: services,
            barbers: barbers,
            openingTime: _openingController.text.trim(),
            closingTime: _closingController.text.trim(),
            photoUrl: photo,
            photoChanged:
                _photoRemoved ||
                _photoDataUri.isNotEmpty ||
                photoLink.isNotEmpty,
            whatsapp: whatsapp,
          )
        : await store.registerSalon(
      name: _nameController.text,
      area: _areaController.text,
      city: _cityController.text,
      phone: _phoneController.text,
      username: _usernameController.text,
      password: _passwordController.text,
      upiId: _upiController.text,
      latitude: _latitude,
      longitude: _longitude,
      services: services,
      barbers: barbers,
      openingTime: _openingController.text.trim(),
      closingTime: _closingController.text.trim(),
            photoUrl: photo,
            whatsapp: whatsapp,
          );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = error == null;
      _message =
          error ??
          (editing
              ? (hindi
                    ? 'बदलाव सेव हो गया! ग्राहकों को नया दिखेगा।'
                    : 'Changes saved! Customers will see the update.')
              : (hindi
                    ? 'सैलून जुड़ गया! अब Owner login करके कतार संभालो।'
                    : 'Salon listed! Now log in as owner to manage the queue.'));
    });
    // Recovery code comes back only this once: show it, let the owner
    // copy it, then forget it on this device.
    final code = store.lastRecoveryCode;
    if (error == null && code.isNotEmpty && mounted) {
      store.lastRecoveryCode = '';
      await showRecoveryCodeDialog(context, code, hindi: hindi);
    }
  }

  void _openOwner({String username = ''}) {
    Navigator.of(context).push(
      fadeSlideRoute(
        OwnerAccessPage(
          store: widget.store,
          onOpenTab: widget.onOpenTab,
          onShowFavourites: widget.onShowFavourites,
          initialUsername: username,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final strings = store.strings;
        final hindi = store.hindi;
        final ownerSalon = store.ownerSalon;
        final editing = _editMode;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                children: [
                  Text(
                    editing
                        ? (hindi ? 'मेरा सैलून बदलो' : 'Edit my salon')
                        : strings.listSalonTab,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    editing
                        ? (hindi
                              ? 'एक अकाउंट का एक ही सैलून होता है। जानकारी बदलकर नीचे सेव करो — ग्राहकों को नया दिखेगा।'
                              : 'One account has one salon. Change the details and save below — customers will see the update.')
                        : (hindi
                              ? 'जानकारी भरो, नीचे "सैलून जोड़ें" दबाओ — ग्राहक होम पर सैलून देखकर नंबर बुक करेंगे। सेव के लिए अकाउंट चाहिए, फ़ॉर्म नहीं उड़ेगा।'
                              : 'Fill the details and tap "List Salon" below — customers will see it on Home and book. Saving needs an account; your form stays filled.'),
                    style: TextStyle(color: _muted(context), height: 1.45),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DemoChip(store: store),
                  ),
                  if (ownerSalon != null) ...[
                    const SizedBox(height: 14),
                    SectionCard(
                      icon: Icons.admin_panel_settings_outlined,
                      title: hindi
                          ? 'तुम्हारा सैलून: ${ownerSalon.name}'
                          : 'Your salon: ${ownerSalon.name}',
                      subtitle: hindi
                          ? 'तुम Owner login हो। कतार पैनल से संभालो।'
                          : 'You are logged in as owner. Manage the queue from the panel.',
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        onPressed: () => _openOwner(),
                        icon: const Icon(Icons.groups_outlined, size: 19),
                        label: Text(hindi ? 'सैलून पैनल खोलो' : 'Open salon panel'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SectionCard(
                    icon: Icons.storefront_outlined,
                    title: hindi ? 'सैलून की जानकारी' : 'Salon details',
                    child: Column(
                      children: [
                        LabelledField(
                          label: hindi ? 'सैलून का नाम' : 'Salon name',
                          controller: _nameController,
                          hint: hindi ? 'जैसे: Royal Look Salon' : 'e.g. Royal Look Salon',
                          textCapitalization: TextCapitalization.words,
                        ),
                        LabelledField(
                          label: hindi ? 'शहर' : 'City',
                          controller: _cityController,
                          hint: hindi ? 'जैसे: Aurangabad' : 'e.g. Aurangabad',
                          textCapitalization: TextCapitalization.words,
                        ),
                        LabelledField(
                          label: hindi ? 'इलाका / पता' : 'Area / address',
                          controller: _areaController,
                          hint: hindi
                              ? 'जैसे: Station Road'
                              : 'e.g. Station Road',
                          textCapitalization: TextCapitalization.words,
                        ),
                        LabelledField(
                          label: strings.phoneNumber,
                          controller: _phoneController,
                          hint: strings.phoneHint,
                          keyboardType: TextInputType.phone,
                        ),
                        LabelledField(
                          label: strings.whatsappNumberLabel,
                          controller: _whatsappController,
                          hint: hindi
                              ? 'वैकल्पिक · खाली हो तो फ़ोन नंबर चलेगा'
                              : 'Optional · phone number is used if empty',
                          keyboardType: TextInputType.phone,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    icon: Icons.place_outlined,
                    title: hindi ? 'सैलून की location' : 'Salon location',
                    subtitle: hindi
                        ? 'सिर्फ़ बटन दबाने पर location ली जाएगी और सैलून की public location बनेगी — ग्राहक इसी pin तक रास्ता देखेंगे। घर की location मत जोड़ो, सैलून पर खड़े होकर ही दबाओ।'
                        : 'Location is taken only when you tap, and becomes the salon public location — customers navigate to this pin. Stand at the salon, not at home.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: _capturingLocation
                              ? null
                              : _captureLocation,
                          icon: _capturingLocation
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location, size: 18),
                          label: Text(
                            _latitude == null
                                ? (hindi
                                      ? 'सैलून पर खड़े होकर मेरी current location use करो'
                                      : 'Use my current location (stand at the salon)')
                                : (hindi
                                      ? 'Location जुड़ी है · फिर से लो'
                                      : 'Location added · capture again'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_latitude != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}',
                                  style: TextStyle(
                                    color: _muted(context),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(() {
                                  _latitude = null;
                                  _longitude = null;
                                }),
                                child: Text(
                                  hindi ? 'लोकेशन हटाओ' : 'Remove location',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    icon: Icons.content_cut,
                    title: hindi ? 'सर्विस और दाम' : 'Services and prices',
                    subtitle: hindi
                        ? 'हर सर्विस का नाम, दाम (₹) और अंदाज़ समय (मिनट)।'
                        : 'Name, price (₹) and rough time (minutes) for each service.',
                    child: Column(
                      children: [
                        for (var i = 0; i < _services.length; i++) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: LabelledField(
                                  label: hindi ? 'सर्विस' : 'Service',
                                  controller: _services[i].nameController,
                                  hint: hindi ? 'जैसे: Haircut' : 'e.g. Haircut',
                                  textCapitalization:
                                      TextCapitalization.words,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: LabelledField(
                                  label: hindi ? 'दाम ₹' : 'Price ₹',
                                  controller: _services[i].priceController,
                                  hint: '150',
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: LabelledField(
                                  label: hindi ? 'मिनट' : 'Minutes',
                                  controller: _services[i].minutesController,
                                  hint: '20',
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              if (_services.length > 1)
                                IconButton(
                                  tooltip: hindi
                                      ? 'ये सर्विस हटाओ'
                                      : 'Remove this service',
                                  onPressed: () {
                                    setState(() {
                                      _services.removeAt(i).dispose();
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.remove_circle_outline,
                                    color: Color(0xFFB3261E),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () {
                              setState(
                                () => _services.add(_ServiceRow('', '', '')),
                              );
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(
                              hindi ? 'और सर्विस जोड़ो' : 'Add another service',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    icon: Icons.people_alt_outlined,
                    title: hindi ? 'बार्बर' : 'Barbers',
                    subtitle: hindi
                        ? 'बार्बरों के नाम कॉमा लगाकर लिखो। ग्राहक बुकिंग में बार्बर चुन सकेगा।'
                        : 'Write barber names separated by commas. Customers can pick a barber while booking.',
                    child: LabelledField(
                      label: hindi ? 'बार्बरों के नाम' : 'Barber names',
                      controller: _barbersController,
                      hint: hindi
                          ? 'जैसे: Ramesh, Suresh'
                          : 'e.g. Ramesh, Suresh',
                      textCapitalization: TextCapitalization.words,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    icon: Icons.schedule_outlined,
                    title: hindi ? 'समय' : 'Timings',
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: LabelledField(
                            label: hindi ? 'खुलने का समय' : 'Opening time',
                            controller: _openingController,
                            hint: '9:00 AM',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: LabelledField(
                            label: hindi ? 'बंद होने का समय' : 'Closing time',
                            controller: _closingController,
                            hint: '9:00 PM',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    icon: Icons.photo_outlined,
                    title: hindi ? 'फ़ोटो और UPI' : 'Photo and UPI',
                    subtitle: hindi
                        ? 'दोनों वैकल्पिक हैं। फ़ोटो न हो तो भी सैलून जुड़ जाएगा — नाम के अक्षर वाला कवर बनेगा।'
                        : 'Both are optional. The salon publishes without a photo too — an initial cover is used.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_photoDataUri.isNotEmpty && !_photoRemoved) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              height: 150,
                              width: double.infinity,
                              child: _photoWidget(
                                _photoDataUri,
                                Container(
                                  color: ink,
                                  child: const Center(
                                    child: Icon(
                                      Icons.photo_outlined,
                                      color: gold,
                                      size: 36,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 52),
                                ),
                                onPressed: _photoPicking ? null : _pickPhoto,
                                icon: _photoPicking
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.photo_library_outlined),
                                label: Text(
                                  _photoDataUri.isNotEmpty
                                      ? (hindi
                                            ? 'फ़ोटो बदलो'
                                            : 'Change photo')
                                      : (hindi
                                            ? 'गैलरी से फ़ोटो जोड़ो'
                                            : 'Add photo from gallery'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            if (_photoDataUri.isNotEmpty &&
                                !_photoRemoved) ...[
                              const SizedBox(width: 10),
                              TextButton(
                                onPressed: () => setState(() {
                                  _photoRemoved = true;
                                  _photoDataUri = '';
                                }),
                                child: Text(
                                  hindi ? 'फ़ोटो हटाओ' : 'Remove photo',
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        LabelledField(
                          label: hindi
                              ? 'या फ़ोटो link (URL)'
                              : 'Or photo link (URL)',
                          controller: _photoController,
                          hint: 'https://...',
                          keyboardType: TextInputType.url,
                        ),
                        LabelledField(
                          label: hindi
                              ? 'UPI ID (₹20 एडवांस के लिए)'
                              : 'UPI ID (for ₹20 advance)',
                          controller: _upiController,
                          hint: hindi ? 'वैकल्पिक' : 'Optional',
                        ),
                      ],
                    ),
                  ),
                  if (!editing) ...[
                    const SizedBox(height: 14),
                    SectionCard(
                    icon: Icons.lock_outline,
                    title: hindi ? 'Owner login बनाओ' : 'Create owner login',
                    subtitle: hindi
                        ? 'इसी यूज़रनेम-पासवर्ड से बाद में कतार संभालोगे। पासवर्ड कम से कम 6 अक्षर का रखो।'
                        : 'You will manage the queue with this username and password. Keep the password at least 6 characters.',
                    child: Column(
                      children: [
                        LabelledField(
                          label: hindi ? 'यूज़रनेम चुनो' : 'Choose a username',
                          controller: _usernameController,
                          hint: hindi
                              ? 'जैसे: royal-look'
                              : 'e.g. royal-look',
                        ),
                        LabelledField(
                          label: hindi ? 'पासवर्ड चुनो' : 'Choose a password',
                          controller: _passwordController,
                          obscureText: true,
                        ),
                      ],
                    ),
                    ),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: (_done
                                ? const Color(0xFF1E7A46)
                                : const Color(0xFFB3261E))
                            .withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (_done
                                  ? const Color(0xFF1E7A46)
                                  : const Color(0xFFB3261E))
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _message!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (!_done) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: _busy ? null : _submit,
                              icon: const Icon(Icons.refresh_outlined),
                              label: Text(strings.retry),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (_done) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: () => _openOwner(
                        username: store.lastRegisteredSalonId.isNotEmpty
                            ? store.lastRegisteredSalonId
                            : _usernameController.text.trim(),
                      ),
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: Text(
                        hindi ? 'Owner login करो' : 'Log in as owner',
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton(
                      onPressed: () => _openOwner(),
                      child: Text(
                        hindi
                            ? 'पहले से सैलून जुड़ा है? Owner login करो'
                            : 'Salon already listed? Owner login',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Sticky save bar, always visible above the bottom nav.
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(top: BorderSide(color: _border(context))),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          editing
                              ? (hindi
                                    ? 'बदलाव सेव करो'
                                    : 'Save changes')
                              : (hindi
                                    ? 'सैलून जोड़ना मुफ़्त है'
                                    : 'Listing is free'),
                          style: TextStyle(
                            color: _muted(context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                          ),
                        ),
                        onPressed: _busy ? null : _submit,
                        icon: _busy
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.add_business_outlined),
                        label: Text(
                          _busy
                              ? strings.registering
                              : (editing
                                    ? (hindi ? 'सेव करो' : 'Save')
                                    : strings.listSalonTab),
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
