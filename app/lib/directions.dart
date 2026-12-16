import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'shell_ui.dart';
import 'store.dart';

// Same premium palette as screens.dart (kept local to avoid a circular
// import: screens.dart imports this file for the card + screen).
const _copper = Color(0xFF8F5E33);
const _gold = Color(0xFFC9A227);
const _userBlue = Color(0xFF1A73E8);

/// Theme-aware colours (light cream / dark charcoal), same as screens.dart.
Color _muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;
Color _border(BuildContext context) =>
    Theme.of(context).colorScheme.outlineVariant;

/// Opens Google Maps with driving directions to the salon. Works even
/// when this app has no location permission — Maps uses its own.
/// Returns false when the salon has no coordinates or Maps won't open.
Future<bool> openGoogleDirections(Salon salon) async {
  final lat = salon.latitude;
  final lng = salon.longitude;
  if (lat == null || lng == null) return false;
  final uri = Uri.parse(
    'https://www.google.com/maps/dir/?api=1'
    '&destination=$lat,$lng&travelmode=driving',
  );
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

String _kmText(double metres, bool hindi) {
  if (metres < 1000) {
    return hindi
        ? '${metres.round()} मीटर'
        : '${metres.round()} m';
  }
  final km = (metres / 1000).toStringAsFixed(1);
  return hindi ? '$km किमी' : '$km km';
}

int _etaMinutes(double metres, double kmPerHour) {
  final minutes = metres / 1000 / kmPerHour * 60;
  return minutes < 1 ? 1 : minutes.round();
}

String _accessMessage(LocationAccess access, bool hindi) {
  switch (access) {
    case LocationAccess.serviceOff:
      return hindi
          ? 'फ़ोन की Location (GPS) बंद है। चालू करो तो तुम्हारा नीला बिंदु और असली दूरी दिखेगी।'
          : 'Phone Location (GPS) is off. Turn it on to see your blue dot and real distance.';
    case LocationAccess.deniedForever:
      return hindi
          ? 'Location की इजाज़त बंद है। Settings में जाकर Haircutting को Location की इजाज़त दो।'
          : 'Location permission is blocked. Allow Location for Haircutting in Settings.';
    case LocationAccess.denied:
      return hindi
          ? 'Location की इजाज़त नहीं मिली, इसलिए तुम्हारा बिंदु नहीं दिख रहा।'
          : 'Location permission was not given, so your dot is not shown.';
    case LocationAccess.unavailable:
      return hindi
          ? 'अभी location नहीं मिल पाई। थोड़ी देर में फिर कोशिश करो।'
          : 'Location is not available right now. Try again in a bit.';
    case LocationAccess.granted:
      return hindi
          ? 'तुम्हारी location खोज रहे हैं...'
          : 'Finding your location...';
  }
}

/// Location problem message with an icon, so denied / GPS-off states
/// are clear at a glance (the retry buttons sit right below it).
Widget _locationMessageRow(BuildContext context, LocationAccess access, bool hindi) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        access == LocationAccess.serviceOff
            ? Icons.location_disabled_outlined
            : Icons.location_off_outlined,
        size: 20,
        color: _copper,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          _accessMessage(access, hindi),
          style: TextStyle(color: _muted(context)),
        ),
      ),
    ],
  );
}

/// Copper salon pin marker.
Marker _salonMarker(LatLng point) {
  return Marker(
    point: point,
    width: 44,
    height: 44,
    alignment: Alignment.bottomCenter,
    child: const Icon(Icons.location_pin, color: _copper, size: 42),
  );
}

/// Blue user dot with a soft pulsing halo.
Marker _userMarker(LatLng point) {
  return Marker(
    point: point,
    width: 56,
    height: 56,
    child: const _PulseDot(),
  );
}

class _PulseDot extends StatefulWidget {
  const _PulseDot();

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect reduced-motion: no pulsing halo, just the dot.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 30 + 22 * t,
              height: 30 + 22 * t,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _userBlue.withValues(alpha: 0.22 - 0.13 * t),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _userBlue,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// OpenStreetMap tile layer. The user-agent identifies the app, as OSM
/// tile policy requires; attribution text is drawn over the map.
TileLayer _osmTiles() {
  return TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.haircuttingss.haircutting_app',
    maxZoom: 19,
    // OSM tiles stop at z19; without maxNativeZoom flutter_map asks the
    // server for z20+ tiles that do not exist when the user zooms in.
    maxNativeZoom: 19,
  );
}

Widget _attribution() {
  return Positioned(
    left: 6,
    bottom: 4,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        '© OpenStreetMap contributors',
        style: TextStyle(fontSize: 10, color: Colors.black87),
      ),
    ),
  );
}

/// Shared live-location plumbing for the card and the full screen:
/// check permission (optionally ask), seed from the store / one GPS fix,
/// then follow the position stream (10 m filter). Subclasses dispose the
/// subscription via [stopLocation].
mixin _LiveLocation<T extends StatefulWidget> on State<T> {
  StreamSubscription<Position>? _positionSub;

  /// Bumped on every start/stop. A startLocation call that was overtaken
  /// by a newer call (or by dispose) must not subscribe a second GPS
  /// stream that nobody can cancel any more.
  int _locationGeneration = 0;
  LatLng? userPoint;
  LocationAccess access = LocationAccess.unavailable;
  bool locationChecked = false;

  HaircuttingStore get locationStore;
  void onUserMoved(LatLng point);

  Future<void> startLocation({required bool request}) async {
    final generation = ++_locationGeneration;
    final result = await ensureLocationAccess(request: request);
    if (!mounted || generation != _locationGeneration) return;
    setState(() {
      access = result;
      locationChecked = true;
    });
    if (result != LocationAccess.granted) return;
    final known = locationStore.userPosition;
    if (known != null) _apply(known);
    try {
      final first = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (mounted && generation == _locationGeneration) _apply(first);
    } catch (_) {
      // Stream below may still deliver; keep whatever we have.
    }
    // The screen may have been closed (or startLocation called again)
    // while the first fix was in flight. Subscribing now would leak a
    // GPS stream that dispose() already ran past.
    if (!mounted || generation != _locationGeneration) return;
    await _positionSub?.cancel();
    if (!mounted || generation != _locationGeneration) return;
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen(
      (position) {
        if (mounted) _apply(position);
      },
      onError: (_) {
        // GPS hiccup: keep the last known dot, do not crash.
      },
    );
  }

  void _apply(Position position) {
    if (!mounted) return; // setState below must never run after dispose.
    locationStore.updateUserPosition(position);
    final point = LatLng(position.latitude, position.longitude);
    setState(() {
      userPoint = point;
      access = LocationAccess.granted;
      locationChecked = true;
    });
    onUserMoved(point);
  }

  void stopLocation() {
    _locationGeneration++; // Invalidate any startLocation in flight.
    _positionSub?.cancel();
    _positionSub = null;
  }
}

LatLng? _salonPoint(Salon salon) {
  final lat = salon.latitude;
  final lng = salon.longitude;
  if (lat == null || lng == null) return null;
  return LatLng(lat, lng);
}

double _straightMetres(LatLng a, LatLng b) {
  return Geolocator.distanceBetween(
    a.latitude,
    a.longitude,
    b.latitude,
    b.longitude,
  );
}

/// Directions card for salon detail + my booking: small embedded map
/// preview (salon pin, blue dot with halo, straight dashed line), live
/// distance text, "View route map" for the full screen and a
/// "Get Directions" button that opens Google Maps. Permission problems
/// show a clear message; Get Directions still works.
class DirectionsCard extends StatefulWidget {
  const DirectionsCard({
    super.key,
    required this.store,
    required this.salon,
    this.onProfileTap,
  });

  final HaircuttingStore store;
  final Salon salon;

  /// Header profile button on the full-screen directions page. The
  /// profile screen lives in screens.dart (which imports this file),
  /// so the tap is handed in as a callback instead of imported.
  final VoidCallback? onProfileTap;

  @override
  State<DirectionsCard> createState() => _DirectionsCardState();
}

class _DirectionsCardState extends State<DirectionsCard>
    with _LiveLocation<DirectionsCard> {
  final MapController _mapController = MapController();
  bool _fitted = false;

  @override
  HaircuttingStore get locationStore => widget.store;

  @override
  void onUserMoved(LatLng point) {
    final salonPoint = _salonPoint(widget.salon);
    if (salonPoint == null || _fitted) return;
    try {
      // fitCamera returns false when the map is not attached yet; only
      // then keep _fitted false so the next GPS fix retries the fit
      // (the old code marked it fitted before trying, so an early fix
      // left the preview salon-centred forever).
      _fitted = _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints([point, salonPoint]),
          padding: const EdgeInsets.all(42),
        ),
      );
    } catch (_) {
      // Map not ready yet; the salon-centred preview is fine.
    }
  }

  @override
  void initState() {
    super.initState();
    // Check only — no surprise permission dialog. If permission was
    // already given earlier, the blue dot appears on its own; otherwise
    // the card shows a "show my location" button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Guard: a card removed before the first frame must not start GPS
      // (or show a permission dialog) for a dead screen.
      if (mounted) startLocation(request: false);
    });
  }

  @override
  void dispose() {
    stopLocation();
    _mapController.dispose();
    super.dispose();
  }

  void _openFullScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            DirectionScreen(
              store: widget.store,
              salon: widget.salon,
              onProfileTap: widget.onProfileTap,
            ),
      ),
    );
  }

  Future<void> _openGoogle() async {
    final ok = await openGoogleDirections(widget.salon);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.store.hindi
                ? 'Google Maps नहीं खुल पाया।'
                : 'Could not open Google Maps.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final salon = widget.salon;
    final hindi = widget.store.hindi;
    final salonPoint = _salonPoint(salon);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _border(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.directions_outlined, color: _copper),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hindi ? 'रास्ता' : 'Directions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                if (salonPoint != null)
                  Flexible(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: _openFullScreen,
                      child: Text(
                        hindi ? 'रूट मैप देखो' : 'View route map',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (salonPoint == null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_off_outlined,
                    size: 22,
                    color: _copper,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hindi
                          ? 'इस सैलून की map location अभी नहीं जुड़ी है। सैलून से पता पूछकर आओ।'
                          : 'Map location is not added for this salon yet. Ask the salon for the address.',
                      style: TextStyle(color: _muted(context)),
                    ),
                  ),
                ],
              )
            else ...[
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _gold.withValues(alpha: 0.45)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 170,
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: salonPoint,
                          initialZoom: 15,
                          // Preview only: taps/scrolls belong to the page.
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          _osmTiles(),
                          if (userPoint != null)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: [userPoint!, salonPoint],
                                  strokeWidth: 3.5,
                                  color: _copper,
                                  pattern: StrokePattern.dashed(
                                    segments: const [8.0, 7.0],
                                  ),
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: [
                              _salonMarker(salonPoint),
                              if (userPoint != null) _userMarker(userPoint!),
                            ],
                          ),
                        ],
                      ),
                      _attribution(),
                      // Whole preview taps through to the full map.
                      Positioned.fill(
                        child: Semantics(
                          button: true,
                          label: hindi
                              ? 'रूट मैप खोलो'
                              : 'Open route map',
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(onTap: _openFullScreen),
                          ),
                        ),
                      ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (userPoint != null)
                Row(
                  children: [
                    const Icon(Icons.my_location, size: 18, color: _userBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        hindi
                            ? '${_kmText(_straightMetres(userPoint!, salonPoint), true)} दूर है · चलते रहोगे तो दूरी बदलती रहेगी'
                            : '${_kmText(_straightMetres(userPoint!, salonPoint), false)} away · updates as you move',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                )
              else if (locationChecked) ...[
                _locationMessageRow(context, access, hindi),
                const SizedBox(height: 8),
                if (access != LocationAccess.granted)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => startLocation(request: true),
                      icon: const Icon(Icons.my_location, size: 18),
                      label: Text(
                        hindi ? 'मेरी location दिखाओ' : 'Show my location',
                      ),
                    ),
                    if (access == LocationAccess.deniedForever)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => Geolocator.openAppSettings(),
                        child: Text(hindi ? 'सेटिंग खोलो' : 'Open Settings'),
                      ),
                    if (access == LocationAccess.serviceOff)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => Geolocator.openLocationSettings(),
                        child: Text(
                          hindi ? 'Location चालू करो' : 'Turn on Location',
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _openGoogle,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.navigation_outlined),
                  label: Text(
                    hindi
                        ? 'Google Maps में रास्ता खोलो'
                        : 'Get Directions (Google Maps)',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hindi
                    ? 'तुम्हारी location हमारे server पर नहीं जाती, सिर्फ़ इसी फ़ोन में रहती है।'
                    : 'Your location never goes to our server; it stays on this phone.',
                style: TextStyle(color: _muted(context), fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RouteStep {
  const _RouteStep(this.text, this.metres);

  final String text;
  final double metres;
}

/// Full direction screen: big OSM map, salon pin, live blue dot, road
/// route line from the OSRM public router (straight dashed line + note
/// when the route cannot be fetched), distance + walking/bike ETA,
/// step list when available, and the Google Maps button.
class DirectionScreen extends StatefulWidget {
  const DirectionScreen({
    super.key,
    required this.store,
    required this.salon,
    this.onProfileTap,
  });

  final HaircuttingStore store;
  final Salon salon;
  final VoidCallback? onProfileTap;

  @override
  State<DirectionScreen> createState() => _DirectionScreenState();
}

class _DirectionScreenState extends State<DirectionScreen>
    with _LiveLocation<DirectionScreen> {
  final MapController _mapController = MapController();

  List<LatLng> _routePoints = const [];
  List<_RouteStep> _steps = const [];
  double? _roadMetres;
  double? _roadSeconds;
  bool _roadRoute = false;
  bool _routeLoading = false;
  bool _fitted = false;
  bool _routeFitted = false;
  LatLng? _lastRouteFrom;
  DateTime? _lastRouteAt;
  int _fetchSeq = 0;

  @override
  HaircuttingStore get locationStore => widget.store;

  @override
  void initState() {
    super.initState();
    // The user explicitly opened directions: asking permission here is
    // expected. Denied states still show the salon + Google button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) startLocation(request: true);
    });
  }

  @override
  void dispose() {
    stopLocation();
    _mapController.dispose();
    super.dispose();
  }

  @override
  void onUserMoved(LatLng point) {
    if (!_fitted) {
      _fitted = true;
      _fitToRoute();
    }
    // Throttle route refetches: 80 m of movement, or 30 s with at
    // least a little movement, whichever comes first.
    final lastFrom = _lastRouteFrom;
    final lastAt = _lastRouteAt;
    if (lastFrom == null || lastAt == null) {
      _fetchRoute(point);
      return;
    }
    final moved = _straightMetres(lastFrom, point);
    final elapsed = DateTime.now().difference(lastAt);
    if (moved >= 80 ||
        (elapsed >= const Duration(seconds: 30) && moved >= 15)) {
      _fetchRoute(point);
    }
  }

  /// [force] is for the recenter button. Automatic fits happen once for
  /// the first user fix and once when the road route first loads; the
  /// old code re-fit on every route refetch, snapping the map back
  /// while the user was panning it.
  void _fitToRoute({bool force = false}) {
    if (!force && _routeFitted) return;
    final salonPoint = _salonPoint(widget.salon);
    if (salonPoint == null) return;
    final points = <LatLng>[
      if (userPoint != null) userPoint!,
      salonPoint,
      ..._routePoints,
    ];
    if (points.length < 2) return;
    try {
      final fitted = _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.fromLTRB(48, 48, 48, 48),
        ),
      );
      if (fitted && _routePoints.length >= 2) _routeFitted = true;
    } catch (_) {
      // Map not ready; initial centre still shows the salon.
    }
  }

  Future<void> _fetchRoute(LatLng from) async {
    final salonPoint = _salonPoint(widget.salon);
    if (salonPoint == null) return;
    final seq = ++_fetchSeq;
    _lastRouteFrom = from;
    _lastRouteAt = DateTime.now();
    if (mounted) setState(() => _routeLoading = true);
    try {
      // OSRM expects longitude,latitude pairs.
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${from.longitude},${from.latitude};'
        '${salonPoint.longitude},${salonPoint.latitude}'
        '?overview=full&geometries=geojson&steps=true',
      );
      final response = await http
          .get(uri, headers: const {'User-Agent': 'HaircuttingApp/1.1'})
          .timeout(const Duration(seconds: 12));
      if (!mounted || seq != _fetchSeq) return;
      if (response.statusCode != 200) {
        throw Exception('route ${response.statusCode}');
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = decoded['routes'] as List<dynamic>? ?? const [];
      if (routes.isEmpty) throw Exception('no route');
      final firstRoute = routes.first;
      if (firstRoute is! Map) throw Exception('bad route');
      final route = firstRoute.map((k, v) => MapEntry(k.toString(), v));
      final geometryRaw = route['geometry'];
      final geometry = geometryRaw is Map
          ? geometryRaw.map((k, v) => MapEntry(k.toString(), v))
          : null;
      final coords = geometry?['coordinates'] as List<dynamic>? ?? const [];
      final points = <LatLng>[];
      for (final pair in coords) {
        if (pair is List && pair.length >= 2) {
          final lng = pair[0] is num ? (pair[0] as num).toDouble() : null;
          final lat = pair[1] is num ? (pair[1] as num).toDouble() : null;
          if (lat != null && lng != null) points.add(LatLng(lat, lng));
        }
      }
      if (points.length < 2) throw Exception('empty geometry');

      final steps = <_RouteStep>[];
      final legs = route['legs'] as List<dynamic>? ?? const [];
      if (legs.isNotEmpty && legs.first is Map) {
        final leg = (legs.first as Map).map(
          (k, v) => MapEntry(k.toString(), v),
        );
        final rawSteps = leg['steps'] as List<dynamic>? ?? const [];
        for (final rawStep in rawSteps) {
          if (rawStep is! Map) continue;
          final raw = rawStep.map((k, v) => MapEntry(k.toString(), v));
          final maneuverRaw = raw['maneuver'];
          final maneuver = maneuverRaw is Map
              ? maneuverRaw.map((k, v) => MapEntry(k.toString(), v))
              : const <String, dynamic>{};
          final type = maneuver['type'] as String? ?? '';
          final modifier = maneuver['modifier'] as String? ?? '';
          final road = raw['name'] as String? ?? '';
          final metres = (raw['distance'] as num?)?.toDouble() ?? 0;
          steps.add(
            _RouteStep(_stepText(type, modifier, road), metres),
          );
          if (steps.length >= 14) break;
        }
      }

      setState(() {
        _routePoints = points;
        _steps = steps;
        _roadMetres = (route['distance'] as num?)?.toDouble();
        _roadSeconds = (route['duration'] as num?)?.toDouble();
        _roadRoute = true;
        _routeLoading = false;
      });
      _fitToRoute();
    } catch (_) {
      if (!mounted || seq != _fetchSeq) return;
      // No road route (offline / router down): straight dashed line.
      setState(() {
        _routePoints = [from, salonPoint];
        _steps = const [];
        _roadMetres = null;
        _roadSeconds = null;
        _roadRoute = false;
        _routeLoading = false;
      });
    }
  }

  String _stepText(String type, String modifier, String road) {
    final hindi = widget.store.hindi;
    final onto = road.isEmpty ? '' : (hindi ? ' · $road' : ' onto $road');
    switch (type) {
      case 'depart':
        return hindi ? 'यहाँ से चलना शुरू करो$onto' : 'Start here$onto';
      case 'arrive':
        return hindi ? 'सैलून पहुँच गए' : 'Arrive at the salon';
      case 'turn':
      case 'end of road':
        if (modifier.contains('left')) {
          return hindi ? 'बाएँ मुड़ो$onto' : 'Turn left$onto';
        }
        if (modifier.contains('right')) {
          return hindi ? 'दाएँ मुड़ो$onto' : 'Turn right$onto';
        }
        return hindi ? 'सीधे जाओ$onto' : 'Go straight$onto';
      case 'roundabout':
      case 'rotary':
        return hindi ? 'गोल चक्कर से निकलो$onto' : 'Take the roundabout$onto';
      case 'merge':
        return hindi ? 'मुख्य सड़क पर आओ$onto' : 'Merge$onto';
      case 'fork':
        return hindi ? 'रास्ता चुनो$onto' : 'Keep to the fork$onto';
      default:
        return hindi ? 'सीधे चलते रहो$onto' : 'Continue straight$onto';
    }
  }

  Future<void> _openGoogle() async {
    final ok = await openGoogleDirections(widget.salon);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.store.hindi
                ? 'Google Maps नहीं खुल पाया।'
                : 'Could not open Google Maps.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final salon = widget.salon;
    final hindi = widget.store.hindi;
    final salonPoint = _salonPoint(salon);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          hindi ? '${salon.name} का रास्ता' : 'Directions to ${salon.name}',
        ),
        actions: [
          if (widget.onProfileTap != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: ProfileAvatarButton(
                  initials: initialsFor(widget.store.displayName),
                  hindi: hindi,
                  size: 38,
                  onTap: widget.onProfileTap!,
                ),
              ),
            ),
        ],
      ),
      body: salonPoint == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _copper.withValues(alpha: 0.14),
                        border: Border.all(
                          color: _copper.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Icon(
                        Icons.location_off_outlined,
                        size: 34,
                        color: _copper,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      hindi
                          ? 'Map location अभी नहीं जुड़ी है'
                          : 'Map location not added yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hindi
                          ? 'इस सैलून की map location अभी नहीं जुड़ी है। सैलून से पता पूछकर आओ।'
                          : 'Map location is not added for this salon yet. Ask the salon for the address.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted(context)),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: salonPoint,
                          initialZoom: 15,
                          minZoom: 3,
                          maxZoom: 19,
                        ),
                        children: [
                          _osmTiles(),
                          if (_routePoints.length >= 2)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _routePoints,
                                  strokeWidth: 5,
                                  color: _copper,
                                  pattern: _roadRoute
                                      ? const StrokePattern.solid()
                                      : StrokePattern.dashed(
                                          segments: const [10.0, 8.0],
                                        ),
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: [
                              _salonMarker(salonPoint),
                              if (userPoint != null) _userMarker(userPoint!),
                            ],
                          ),
                        ],
                      ),
                      _attribution(),
                      Positioned(
                        right: 14,
                        bottom: 14,
                        child: FloatingActionButton(
                          heroTag: 'recenter',
                          tooltip: hindi
                              ? 'मेरी location पर आओ'
                              : 'Recenter on my location',
                          backgroundColor:
                              Theme.of(context).colorScheme.surface,
                          foregroundColor: _userBlue,
                          elevation: 6,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: _gold.withValues(alpha: 0.55),
                            ),
                          ),
                          onPressed: () {
                            if (userPoint != null) {
                              _fitToRoute(force: true);
                            } else {
                              startLocation(request: true);
                            }
                          },
                          child: const Icon(Icons.my_location),
                        ),
                      ),
                    ],
                  ),
                ),
                _bottomPanel(salonPoint, hindi),
              ],
            ),
    );
  }

  Widget _bottomPanel(LatLng salonPoint, bool hindi) {
    final user = userPoint;
    final straight = user == null ? null : _straightMetres(user, salonPoint);
    final distance = _roadMetres ?? straight;
    final walkMin = distance == null ? null : _etaMinutes(distance, 5);
    // Bike ETA: road-route driving time when we have it, else a
    // small-town average speed estimate on the straight distance.
    final bikeMin = _roadSeconds != null
        ? (_roadSeconds! / 60).ceil().clamp(1, 1 << 30)
        : (distance == null ? null : _etaMinutes(distance, 25));

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.46,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: _gold.withValues(alpha: 0.55)),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2A1E05).withValues(alpha: 0.20),
            blurRadius: 22,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.salon.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                if (_routeLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            Text(
              '${widget.salon.area} · ${widget.salon.hoursTextFor(hindi: hindi)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _muted(context)),
            ),
            const SizedBox(height: 10),
            if (distance != null)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(
                    Icons.route_outlined,
                    hindi
                        ? '${_kmText(distance, true)}${_roadRoute ? ' सड़क से' : ' सीधी दूरी'}'
                        : '${_kmText(distance, false)}${_roadRoute ? ' by road' : ' straight-line'}',
                  ),
                  if (walkMin != null)
                    _chip(
                      Icons.directions_walk,
                      hindi ? 'पैदल ~$walkMin मिनट' : 'Walk ~$walkMin min',
                    ),
                  if (bikeMin != null)
                    _chip(
                      Icons.two_wheeler_outlined,
                      hindi ? 'बाइक ~$bikeMin मिनट' : 'Bike ~$bikeMin min',
                    ),
                ],
              )
            else if (locationChecked) ...[
              _locationMessageRow(context, access, hindi),
              const SizedBox(height: 8),
              if (access != LocationAccess.granted)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => startLocation(request: true),
                    icon: const Icon(Icons.my_location, size: 18),
                    label: Text(
                      hindi ? 'मेरी location दिखाओ' : 'Show my location',
                    ),
                  ),
                  if (access == LocationAccess.deniedForever)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Geolocator.openAppSettings(),
                      child: Text(hindi ? 'सेटिंग खोलो' : 'Open Settings'),
                    ),
                  if (access == LocationAccess.serviceOff)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Geolocator.openLocationSettings(),
                      child: Text(
                        hindi ? 'Location चालू करो' : 'Turn on Location',
                      ),
                    ),
                ],
              ),
            ],
            if (user != null && !_roadRoute && !_routeLoading) ...[
              const SizedBox(height: 8),
              Text(
                hindi
                    ? 'सड़क वाला रूट अभी नहीं मिला, इसलिए सीधी रेखा दिख रही है। असली रास्ता Google Maps में देखो।'
                    : 'Road route could not be loaded, so a straight line is shown. Use Google Maps for the real road route.',
                style: const TextStyle(color: _copper, fontSize: 13),
              ),
            ],
            if (_steps.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                hindi ? 'रास्ता कदम-दर-कदम' : 'Step by step',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < _steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: _gold.withValues(alpha: 0.22),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _copper,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_steps[i].text)),
                      if (_steps[i].metres >= 20)
                        Text(
                          _kmText(_steps[i].metres, hindi),
                          style: TextStyle(color: _muted(context)),
                        ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openGoogle,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.navigation_outlined),
                label: Text(
                  hindi
                      ? 'Google Maps में रास्ता खोलो'
                      : 'Get Directions (Google Maps)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hindi
                  ? 'तुम्हारी location हमारे server पर save नहीं होती। सड़क रूट के लिए सिर्फ़ coordinates route service को जाते हैं।'
                  : 'Your location is never saved on our server. Only coordinates go to the route service to draw the road line.',
              style: TextStyle(color: _muted(context), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _copper),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
