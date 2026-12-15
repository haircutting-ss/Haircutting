import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'directions.dart';
import 'models.dart';

// Same premium palette as screens.dart / directions.dart (kept local to
// avoid a circular import: screens.dart imports this file).
const _ink = Color(0xFF1B1F1E);
const _copper = Color(0xFF8F5E33);
const _gold = Color(0xFFC9A227);
const _openGreen = Color(0xFF1E7A34);
const _closedGrey = Color(0xFF757575);
const _userBlue = Color(0xFF1A73E8);

Color _muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;
Color _border(BuildContext context) =>
    Theme.of(context).colorScheme.outlineVariant;

/// One place suggestion from OpenStreetMap Nominatim (city / area / place
/// search on the home screen).
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  /// Short name, e.g. "Patna" — shown on the selected-place chip.
  final String name;

  /// Full Nominatim display name, e.g. "Patna, Bihar, India".
  final String displayName;
  final double latitude;
  final double longitude;

  LatLng get point => LatLng(latitude, longitude);
}

/// Searches Indian places by name through the public Nominatim service.
/// The home screen debounces typing before calling this, so one search
/// runs per pause in typing — well inside Nominatim's usage policy.
/// Throws on network failure / bad response; an empty list means the
/// place was not found. The caller shows the Hindi/English message.
Future<List<PlaceSuggestion>> searchPlaces(String query) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
    'format': 'jsonv2',
    'limit': '5',
    'countrycodes': 'in',
    'q': query.trim(),
  });
  final response = await http
      .get(
        uri,
        headers: const {
          // Nominatim policy: identify the app with a real User-Agent.
          'User-Agent':
              'HaircuttingApp/1.1 (com.haircuttingss.haircutting_app)',
          'Accept': 'application/json',
        },
      )
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw StateError('Nominatim HTTP ${response.statusCode}');
  }
  final decoded = jsonDecode(response.body);
  if (decoded is! List) {
    throw const FormatException('Nominatim response is not a list');
  }
  final places = <PlaceSuggestion>[];
  for (final item in decoded) {
    if (item is! Map) continue;
    // Nominatim sends lat/lon as strings; parse tolerantly and skip
    // anything unusable instead of failing the whole search.
    final lat = double.tryParse(item['lat']?.toString() ?? '');
    final lng = double.tryParse(item['lon']?.toString() ?? '');
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      continue;
    }
    final displayName = item['display_name']?.toString() ?? '';
    var name = item['name']?.toString() ?? '';
    if (name.isEmpty && displayName.isNotEmpty) {
      name = displayName.split(',').first.trim();
    }
    if (name.isEmpty) continue;
    places.add(
      PlaceSuggestion(
        name: name,
        displayName: displayName.isEmpty ? name : displayName,
        latitude: lat,
        longitude: lng,
      ),
    );
  }
  return places;
}

/// Straight-line distance in km between two coordinates (haversine).
double distanceKmBetween(
  double fromLat,
  double fromLng,
  double toLat,
  double toLng,
) {
  const earthRadiusKm = 6371.0;
  final dLat = _radians(toLat - fromLat);
  final dLng = _radians(toLng - fromLng);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(fromLat)) *
          math.cos(_radians(toLat)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  // Clamp: floating point can push 'a' a hair past 1 for opposite
  // points, and sqrt(1 - a) would be NaN.
  final clamped = a.clamp(0.0, 1.0);
  return earthRadiusKm *
      2 *
      math.atan2(math.sqrt(clamped), math.sqrt(1 - clamped));
}

double _radians(double degrees) => degrees * math.pi / 180;

/// Distance in km from a searched place to [salon], or null when the
/// salon has no coordinates (then it sorts last and shows no distance).
double? distanceKmFromPlace(PlaceSuggestion place, Salon salon) {
  final lat = salon.latitude;
  final lng = salon.longitude;
  if (lat == null || lng == null) return null;
  return distanceKmBetween(place.latitude, place.longitude, lat, lng);
}

LatLng? _salonPoint(Salon salon) {
  final lat = salon.latitude;
  final lng = salon.longitude;
  if (lat == null || lng == null) return null;
  return LatLng(lat, lng);
}

bool _samePoint(LatLng? a, LatLng? b) {
  if (a == null || b == null) return a == b;
  return a.latitude == b.latitude && a.longitude == b.longitude;
}

/// Map of the (already filtered) salons: one pin per salon that has
/// coordinates — green when open, grey when closed — plus the searched
/// place and, when the user has allowed it, their blue dot. Tapping a
/// pin opens a bottom card with Book + Directions. Location permission
/// is never asked here; the my-location button only calls back to the
/// home screen, which asks on that tap.
class SalonMapView extends StatefulWidget {
  const SalonMapView({
    super.key,
    required this.salons,
    required this.hindi,
    required this.onOpenSalon,
    this.center,
    this.centerLabel = '',
    this.userPoint,
    this.distanceKmFor,
    this.onMyLocationTap,
    this.locating = false,
    this.height = 460,
  });

  /// Salons after search + filters; pins follow this list.
  final List<Salon> salons;
  final bool hindi;

  /// Opens the salon detail (booking) screen.
  final ValueChanged<Salon> onOpenSalon;

  /// Searched place to centre on, when one is selected.
  final LatLng? center;
  final String centerLabel;

  /// User's GPS point, only when permission was already given.
  final LatLng? userPoint;

  /// Distance label source (from the searched place, or GPS/sample).
  final double? Function(Salon salon)? distanceKmFor;

  /// "My location" tap — the home screen asks permission there.
  final VoidCallback? onMyLocationTap;
  final bool locating;
  final double height;

  @override
  State<SalonMapView> createState() => _SalonMapViewState();
}

class _SalonMapViewState extends State<SalonMapView> {
  final MapController _mapController = MapController();
  Salon? _selected;

  List<Salon> get _pinned =>
      widget.salons.where((s) => _salonPoint(s) != null).toList();

  @override
  void initState() {
    super.initState();
    // No searched place: frame all pins once the map is attached.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.center == null) _fitAll();
    });
  }

  @override
  void didUpdateWidget(SalonMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A newly picked place recentres the map; the same place rebuilt by
    // a store poll (new LatLng, same coordinates) must not yank it back
    // while the user is panning.
    if (!_samePoint(oldWidget.center, widget.center) &&
        widget.center != null) {
      _moveTo(widget.center!, 12);
    } else if (!_samePoint(oldWidget.userPoint, widget.userPoint) &&
        widget.userPoint != null &&
        oldWidget.userPoint == null) {
      // First GPS fix after tapping "My location": go to the blue dot.
      _moveTo(widget.userPoint!, 14);
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _moveTo(LatLng point, double zoom) {
    try {
      _mapController.move(point, zoom);
    } catch (_) {
      // Map not attached yet; initialCenter already covers first build.
    }
  }

  void _fitAll() {
    final points = <LatLng>[
      for (final salon in _pinned) _salonPoint(salon)!,
      if (widget.userPoint != null) widget.userPoint!,
      if (widget.center != null) widget.center!,
    ];
    if (points.isEmpty) return;
    try {
      if (points.length == 1) {
        _mapController.move(points.first, 14);
      } else {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
            padding: const EdgeInsets.all(48),
          ),
        );
      }
    } catch (_) {
      // Map not attached yet; the initial centre is still sensible.
    }
  }

  LatLng _initialCenter() {
    if (widget.center != null) return widget.center!;
    final pinned = _pinned;
    if (pinned.isNotEmpty) return _salonPoint(pinned.first)!;
    // Only reached when a user point exists (otherwise no map is shown).
    return widget.userPoint!;
  }

  Future<void> _openDirections(Salon salon) async {
    final ok = await openGoogleDirections(salon);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.hindi
                ? 'Google Maps नहीं खुल पाया।'
                : 'Could not open Google Maps.',
          ),
        ),
      );
    }
  }

  String _waitingText(Salon salon) {
    if (!salon.isOpen) return widget.hindi ? 'अभी बंद है' : 'Closed now';
    if (salon.waiting == 0) {
      return widget.hindi ? 'कोई इंतज़ार में नहीं' : 'No one waiting';
    }
    return widget.hindi
        ? '${salon.waiting} इंतज़ार में'
        : '${salon.waiting} waiting';
  }

  @override
  Widget build(BuildContext context) {
    final hindi = widget.hindi;
    final pinned = _pinned;
    final missingPins = widget.salons.length - pinned.length;
    // A pin tapped earlier may have been filtered out since.
    final selected = (_selected != null && widget.salons.contains(_selected))
        ? _selected
        : null;

    if (pinned.isEmpty && widget.center == null && widget.userPoint == null) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 40, color: _muted(context)),
            const SizedBox(height: 10),
            Text(
              hindi
                  ? 'Map पर दिखाने के लिए किसी सैलून की location नहीं है। शहर खोजो या "मेरी location" दबाओ।'
                  : 'No salon location to show on the map yet. Search a city or tap "My location".',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted(context)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border(context)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2A1E05).withValues(alpha: 0.12),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: widget.height,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _initialCenter(),
                    initialZoom: widget.center != null ? 12 : 14,
                    maxZoom: 19,
                  ),
                  children: [
                    // Same OSM tile layer as directions.dart.
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                          'com.haircuttingss.haircutting_app',
                      maxZoom: 19,
                      maxNativeZoom: 19,
                    ),
                    MarkerLayer(
                      markers: [
                        if (widget.center != null)
                          Marker(
                            point: widget.center!,
                            width: 40,
                            height: 40,
                            child: Semantics(
                              label: widget.centerLabel,
                              child: const Icon(
                                Icons.my_location,
                                color: _copper,
                                size: 34,
                                shadows: [
                                  Shadow(color: Colors.white, blurRadius: 6),
                                ],
                              ),
                            ),
                          ),
                        for (final salon in pinned)
                          Marker(
                            point: _salonPoint(salon)!,
                            width: 52,
                            height: 52,
                            alignment: Alignment.bottomCenter,
                            child: Semantics(
                              button: true,
                              label: salon.name,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _selected = salon),
                                child: AnimatedScale(
                                  scale: salon == selected ? 1.22 : 1,
                                  duration: MediaQuery.disableAnimationsOf(
                                            context,
                                          )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 260),
                                  curve: Curves.easeOutBack,
                                  alignment: Alignment.bottomCenter,
                                  child: Icon(
                                    Icons.location_pin,
                                    size: 42,
                                  color: salon.isOpen
                                      ? _openGreen
                                      : _closedGrey,
                                    shadows: const [
                                      Shadow(
                                        color: Colors.white,
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (widget.userPoint != null)
                          Marker(
                            point: widget.userPoint!,
                            width: 26,
                            height: 26,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _userBlue,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                // OSM attribution, same as directions.dart.
                Positioned(
                  left: 6,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: Colors.black87),
                    ),
                  ),
                ),
                if (pinned.isEmpty)
                  Positioned(
                    left: 12,
                    top: 12,
                    right: 76,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _ink.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        hindi
                            ? 'यहाँ map pin वाला कोई सैलून नहीं मिला। फ़िल्टर बदलकर देखो।'
                            : 'No salon with a map pin here. Try changing the filters.',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Column(
                    children: [
                      if (widget.onMyLocationTap != null) ...[
                        _MapButton(
                          icon: Icons.my_location,
                          tooltip: hindi ? 'मेरी location' : 'My location',
                          busy: widget.locating,
                          onTap: widget.locating
                              ? null
                              : widget.onMyLocationTap,
                        ),
                        const SizedBox(height: 8),
                      ],
                      _MapButton(
                        icon: Icons.center_focus_strong_outlined,
                        tooltip: hindi
                            ? 'सभी सैलून दिखाओ'
                            : 'Show all salons',
                        onTap: _fitAll,
                      ),
                    ],
                  ),
                ),
                if (selected != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 30,
                    child: _selectedCard(context, selected),
                  ),
              ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          [
            hindi
                ? '${pinned.length} सैलून map पर · हरा pin = खुला, स्लेटी = बंद'
                : '${pinned.length} salons on the map · green pin = open, grey = closed',
            if (missingPins > 0)
              hindi
                  ? '$missingPins सैलून की map location नहीं जुड़ी है'
                  : '$missingPins salons have no map location yet',
          ].join(' · '),
          style: TextStyle(color: _muted(context), fontSize: 13),
        ),
      ],
    );
  }

  Widget _selectedCard(BuildContext context, Salon salon) {
    final hindi = widget.hindi;
    final distanceKm = widget.distanceKmFor?.call(salon);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - value.clamp(0.0, 1.0))),
          child: child,
        ),
      ),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 8,
        shadowColor: const Color(0xFF2A1E05).withValues(alpha: 0.25),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _gold.withValues(alpha: 0.55)),
        ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (salon.isOpen ? _openGreen : _closedGrey)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    salon.isOpen
                        ? (hindi ? 'खुला' : 'Open')
                        : (hindi ? 'बंद' : 'Closed'),
                    style: TextStyle(
                      color: salon.isOpen ? _openGreen : _closedGrey,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: hindi ? 'बंद करो' : 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _selected = null),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Wrap(
                spacing: 12,
                runSpacing: 2,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star, size: 16, color: _gold),
                      const SizedBox(width: 3),
                      Text(
                        '${salon.rating.toStringAsFixed(1)} (${salon.reviewCount})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  Text(
                    hindi
                        ? '₹${salon.cheapestPrice} से'
                        : 'From ₹${salon.cheapestPrice}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _copper,
                    ),
                  ),
                  Text(
                    _waitingText(salon),
                    style: TextStyle(color: _muted(context)),
                  ),
                  if (distanceKm != null && distanceKm.isFinite)
                    Text(
                      hindi
                          ? '${distanceKm.toStringAsFixed(1)} किमी'
                          : '${distanceKm.toStringAsFixed(1)} km',
                      style: TextStyle(color: _muted(context)),
                    ),
                  if (salon.placeText.isNotEmpty)
                    Text(
                      salon.placeText,
                      style: TextStyle(color: _muted(context)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => widget.onOpenSalon(salon),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: Text(
                        hindi ? 'नंबर बुक करो' : 'Book',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openDirections(salon),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.navigation_outlined),
                      label: Text(
                        hindi ? 'रास्ता' : 'Directions',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 5,
      shadowColor: const Color(0xFF2A1E05).withValues(alpha: 0.28),
      shape: CircleBorder(
        side: BorderSide(color: _gold.withValues(alpha: 0.55)),
      ),
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        tooltip: tooltip,
        onPressed: onTap,
        icon: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 20),
      ),
    );
  }
}
