import 'package:flutter/material.dart';

import 'api_client.dart';
import 'notifications.dart';
import 'screens.dart';
import 'store.dart';

/// Backend base URL, passed at build/run time:
///   flutter run --dart-define API_BASE_URL=http://localhost:8000
/// Empty means offline demo mode — the local demo store is used.
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notifications = NotificationService();
  await notifications.init();
  final store = HaircuttingStore(
    api: ApiClient(baseUrl: apiBaseUrl),
    notifications: notifications,
  );
  await store.init();
  runApp(HaircuttingApp(store: store));
}

class HaircuttingApp extends StatelessWidget {
  const HaircuttingApp({super.key, this.store});

  /// When null, [HomeShell] creates its own store (used by widget tests).
  final HaircuttingStore? store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Haircutting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(seedColor: copper, surface: cream),
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: ink,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: ink,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: gold.withValues(alpha: 0.25),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: ink,
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      home: HomeShell(store: store),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.store});

  final HaircuttingStore? store;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final HaircuttingStore _store;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? HaircuttingStore();
    // Restores a booking saved on the device. Already done in main() when
    // the store came from there; calling it again is harmless.
    _store.init();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final ownerSalon = _store.ownerSalon;
        final pages = [
          SalonListScreen(store: _store, onBooked: () => setState(() => _tab = 1)),
          MyBookingScreen(store: _store),
          // The salon panel is only reachable after owner login, and it
          // shows only that owner's salon.
          if (_store.isOwnerLoggedIn && ownerSalon != null)
            SalonPanelScreen(store: _store, salon: ownerSalon)
          else
            OwnerLoginScreen(store: _store),
        ];

        final strings = _store.strings;
        return Scaffold(
          appBar: AppBar(
            title: const Row(
              children: [
                Icon(Icons.content_cut, color: copper),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Haircutting',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              // Small Hindi / English switch, remembered on the device.
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Semantics(
                  label: _store.hindi
                      ? 'भाषा चुनो: English या हिंदी'
                      : 'Choose language: English or Hindi',
                  child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    selectedBackgroundColor: ink,
                    selectedForegroundColor: Colors.white,
                  ),
                  segments: const [
                    ButtonSegment(value: false, label: Text('EN')),
                    ButtonSegment(value: true, label: Text('हिंदी')),
                  ],
                    selected: {_store.hindi},
                    onSelectionChanged: (selection) =>
                        _store.setHindi(selection.first),
                  ),
                ),
              ),
            ],
          ),
          // Tab change: fade + gentle slide. Pages stay mounted (Stack,
          // not AnimatedSwitcher) so scroll position and form text in
          // the other tabs are not lost.
          body: Stack(
            children: [
              for (var i = 0; i < pages.length; i++)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: i != _tab,
                    child: AnimatedOpacity(
                      opacity: i == _tab ? 1 : 0,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      curve: Curves.easeOut,
                      child: AnimatedSlide(
                        offset: i == _tab
                            ? Offset.zero
                            : const Offset(0.03, 0),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        child: pages[i],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.storefront_outlined),
                selectedIcon: const Icon(Icons.storefront),
                label: strings.salons,
              ),
              NavigationDestination(
                icon: const Icon(Icons.confirmation_number_outlined),
                selectedIcon: const Icon(Icons.confirmation_number),
                label: strings.myBooking,
              ),
              NavigationDestination(
                icon: const Icon(Icons.admin_panel_settings_outlined),
                selectedIcon: const Icon(Icons.admin_panel_settings),
                label: strings.salonOwner,
              ),
            ],
          ),
        );
      },
    );
  }
}
