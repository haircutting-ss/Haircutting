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

class HaircuttingApp extends StatefulWidget {
  const HaircuttingApp({super.key, this.store});

  /// When null, the app creates its own store (used by widget tests).
  final HaircuttingStore? store;

  @override
  State<HaircuttingApp> createState() => _HaircuttingAppState();
}

class _HaircuttingAppState extends State<HaircuttingApp> {
  late final HaircuttingStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? HaircuttingStore();
    // Loads saved booking, language and theme. Already done in main()
    // when the store came from there; init() itself ignores repeats.
    _store.init();
  }

  @override
  void dispose() {
    // Only dispose a store this widget created. A store passed in from
    // main() is owned by the caller; disposing it here (and again in
    // HomeShell) would leave a disposed ChangeNotifier in use.
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds MaterialApp when the theme choice changes in the store.
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return MaterialApp(
          title: 'Haircutting',
          debugShowCheckedModeBanner: false,
          theme: _appTheme(dark: false),
          darkTheme: _appTheme(dark: true),
          themeMode: switch (_store.themeMode) {
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.dark => ThemeMode.dark,
            AppThemeMode.system => ThemeMode.system,
          },
          home: HomeShell(store: _store),
        );
      },
    );
  }
}

/// Charcoal/gold premium theme, light (cream) and dark (charcoal).
ThemeData _appTheme({required bool dark}) {
  final scaffold = dark ? const Color(0xFF161210) : cream;
  final surface = dark ? const Color(0xFF241D17) : Colors.white;
  final onSurface = dark ? const Color(0xFFF3EAD9) : ink;
  final scheme = ColorScheme.fromSeed(
    seedColor: dark ? gold : copper,
    brightness: dark ? Brightness.dark : Brightness.light,
    surface: surface,
  ).copyWith(
    primary: dark ? gold : copper,
    onPrimary: dark ? const Color(0xFF241A05) : Colors.white,
    secondary: dark ? const Color(0xFFD8A86A) : copper,
    onSurface: onSurface,
    onSurfaceVariant: dark
        ? const Color(0xFFC9BBA3)
        : const Color(0xFF6B645A),
    outlineVariant: dark
        ? const Color(0xFF4A3B2A)
        : const Color(0xFFE7DFD3),
    surfaceContainerHighest: dark ? const Color(0xFF2E251D) : cream,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: scaffold,
    colorScheme: scheme,
    // *ThemeData classes (Flutter 3.32+/3.35+): AppBarTheme and
    // InputDecorationTheme are now InheritedWidgets, not ThemeData
    // values, same change that made cardTheme take CardThemeData.
    appBarTheme: AppBarThemeData(
      backgroundColor: scaffold,
      foregroundColor: onSurface,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.2,
      ),
    ),
    cardTheme: CardThemeData(color: surface),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: surface,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: gold.withValues(alpha: dark ? 0.55 : 0.0)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF1E1813) : Colors.white,
      indicatorColor: gold.withValues(alpha: 0.25),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: onSurface,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
      ),
    ),
  );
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
    // Same ownership rule as HaircuttingApp: never dispose a store that
    // was passed in (it outlives this shell and double-dispose asserts).
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final ownerSalon = _store.ownerSalon;
        final pages = [
          SalonListScreen(
            store: _store,
            onBooked: () {
              if (mounted) setState(() => _tab = 1);
            },
          ),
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
              // Theme: System / Light / Dark, remembered on the device.
              PopupMenuButton<AppThemeMode>(
                tooltip: strings.themeLabel,
                icon: Icon(switch (_store.themeMode) {
                  AppThemeMode.dark => Icons.dark_mode_outlined,
                  AppThemeMode.light => Icons.light_mode_outlined,
                  AppThemeMode.system => Icons.brightness_auto_outlined,
                }),
                initialValue: _store.themeMode,
                onSelected: _store.setThemeMode,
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
              ),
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
                    selectedBackgroundColor:
                        Theme.of(context).brightness == Brightness.dark
                        ? gold
                        : ink,
                    selectedForegroundColor:
                        Theme.of(context).brightness == Brightness.dark
                        ? ink
                        : Colors.white,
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
