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

/// Charcoal / gold / cream design system (Cycle 2).
///
/// One token set for both modes so the app reads as a single premium
/// product: cream paper + charcoal ink + copper in light mode, deep
/// charcoal + warm ivory + gold in dark mode. Radii follow [Hc]:
/// cards 20, inner panels/inputs/buttons 14, pills 999. Every control
/// keeps a 48dp minimum touch target.
ThemeData _appTheme({required bool dark}) {
  final scaffold = dark ? const Color(0xFF141110) : cream;
  final surface = dark ? const Color(0xFF211A15) : const Color(0xFFFFFDF8);
  final container = dark ? const Color(0xFF2A211A) : const Color(0xFFF3EAD9);
  final onSurface = dark ? const Color(0xFFF4EBDB) : ink;
  final muted = dark ? const Color(0xFFC8B79E) : const Color(0xFF655D52);
  final outline = dark ? const Color(0xFF4A3A28) : const Color(0xFFE0D2BA);
  final primary = dark ? const Color(0xFFD9B44A) : copper;
  final onPrimary = dark ? const Color(0xFF2A1E05) : Colors.white;
  final scheme = ColorScheme.fromSeed(
    seedColor: dark ? gold : copper,
    brightness: dark ? Brightness.dark : Brightness.light,
    surface: surface,
  ).copyWith(
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: dark ? const Color(0xFF3A2C12) : const Color(0xFFF0DFC0),
    onPrimaryContainer: dark ? const Color(0xFFF0D488) : const Color(0xFF4A3410),
    secondary: dark ? const Color(0xFFD8A86A) : copper,
    onSecondary: dark ? const Color(0xFF2A1E05) : Colors.white,
    secondaryContainer: container,
    onSecondaryContainer: onSurface,
    tertiary: gold,
    onTertiary: const Color(0xFF2A1E05),
    onSurface: onSurface,
    onSurfaceVariant: muted,
    outline: dark ? const Color(0xFF6B5638) : const Color(0xFFB9A888),
    outlineVariant: outline,
    surfaceContainerLowest: dark ? const Color(0xFF1A1512) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF1E1813) : const Color(0xFFFBF6EC),
    surfaceContainer: container,
    surfaceContainerHigh: dark ? const Color(0xFF30261C) : const Color(0xFFEFE3CE),
    surfaceContainerHighest: container,
    error: dark ? const Color(0xFFFFB4A8) : const Color(0xFFB3261E),
    onError: dark ? const Color(0xFF5F1410) : Colors.white,
    shadow: const Color(0xFF2A1E05),
    scrim: const Color(0xFF141110),
  );

  TextStyle style(double size, FontWeight weight,
          {double height = 1.25, double spacing = 0, Color? color}) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
        color: color ?? onSurface,
      );
  final textTheme = TextTheme(
    displaySmall: style(36, FontWeight.w900, height: 1.1, spacing: -0.5),
    headlineMedium: style(28, FontWeight.w900, height: 1.15, spacing: -0.4),
    headlineSmall: style(24, FontWeight.w800, height: 1.2, spacing: -0.3),
    titleLarge: style(20, FontWeight.w800, height: 1.25, spacing: -0.2),
    titleMedium: style(16, FontWeight.w800, height: 1.3),
    titleSmall: style(14, FontWeight.w800, height: 1.3),
    bodyLarge: style(16, FontWeight.w500, height: 1.45),
    bodyMedium: style(14, FontWeight.w500, height: 1.45),
    bodySmall: style(12.5, FontWeight.w500, height: 1.4, color: muted),
    labelLarge: style(14, FontWeight.w800, height: 1.2),
    labelMedium: style(12, FontWeight.w700, height: 1.2),
    labelSmall: style(11, FontWeight.w700, height: 1.2, spacing: 0.4),
  );

  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Hc.rCard),
    side: BorderSide(color: outline),
  );
  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Hc.rInner),
        borderSide: BorderSide(color: color, width: width),
      );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Hc.rInner),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: scaffold,
    colorScheme: scheme,
    textTheme: textTheme,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkSparkle.splashFactory,
    // *ThemeData classes (Flutter 3.32+/3.35+): AppBarTheme and
    // InputDecorationTheme are now InheritedWidgets, not ThemeData
    // values, same change that made cardTheme take CardThemeData.
    appBarTheme: AppBarThemeData(
      backgroundColor: scaffold,
      foregroundColor: onSurface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: onSurface, size: 24),
      actionsIconTheme: IconThemeData(color: onSurface, size: 24),
      titleTextStyle: style(21, FontWeight.w900, spacing: -0.2),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: cardShape,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: style(14, FontWeight.w600, color: muted),
      floatingLabelStyle: style(13, FontWeight.w800, color: primary),
      hintStyle: style(14, FontWeight.w500, color: muted),
      helperStyle: style(12, FontWeight.w500, color: muted),
      errorStyle: style(12.5, FontWeight.w600, color: scheme.error),
      prefixIconColor: muted,
      suffixIconColor: muted,
      border: inputBorder(outline),
      enabledBorder: inputBorder(outline),
      focusedBorder: inputBorder(primary, 1.6),
      errorBorder: inputBorder(scheme.error),
      focusedErrorBorder: inputBorder(scheme.error, 1.6),
      disabledBorder: inputBorder(outline.withValues(alpha: 0.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        disabledBackgroundColor: container,
        disabledForegroundColor: muted,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: style(15, FontWeight.w800),
        shape: buttonShape,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? const Color(0xFFE8C877) : copper,
        disabledForegroundColor: muted,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: style(14.5, FontWeight.w800),
        side: BorderSide(color: dark ? const Color(0xFF8A6D3B) : copper),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? const Color(0xFFE8C877) : copper,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        textStyle: style(14.5, FontWeight.w800),
        shape: buttonShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: onSurface,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Hc.rInner),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: surface,
        foregroundColor: onSurface,
        selectedBackgroundColor: dark ? gold : ink,
        selectedForegroundColor: dark ? ink : const Color(0xFFF7F1E7),
        disabledForegroundColor: muted,
        side: BorderSide(color: outline),
        minimumSize: const Size(0, 48),
        textStyle: style(14, FontWeight.w800),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Hc.rInner),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: gold.withValues(alpha: dark ? 0.30 : 0.28),
      disabledColor: container,
      checkmarkColor: dark ? const Color(0xFFF0D488) : copper,
      labelStyle: style(13.5, FontWeight.w700),
      secondaryLabelStyle: style(13.5, FontWeight.w800),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      side: BorderSide(color: outline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Hc.rPill),
      ),
      showCheckmark: true,
      iconTheme: IconThemeData(color: primary, size: 18),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (dark ? ink : Colors.white)
            : muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (dark ? gold : copper)
            : container,
      ),
      trackOutlineColor: WidgetStatePropertyAll(outline),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? primary : null,
      ),
      checkColor: WidgetStatePropertyAll(onPrimary),
      side: BorderSide(color: muted, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? primary : muted,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: container,
      circularTrackColor: container,
      linearMinHeight: 6,
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      iconColor: primary,
      textColor: onSurface,
      titleTextStyle: style(15, FontWeight.w700),
      subtitleTextStyle: style(13, FontWeight.w500, color: muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Hc.rInner),
      ),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: primary,
      collapsedIconColor: muted,
      textColor: onSurface,
      collapsedTextColor: onSurface,
      backgroundColor: Colors.transparent,
      collapsedBackgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(side: BorderSide.none),
      collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: outline),
      ),
      titleTextStyle: style(20, FontWeight.w800, spacing: -0.2),
      contentTextStyle: style(14.5, FontWeight.w500, height: 1.45),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: muted,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? const Color(0xFF2E251D) : ink,
      contentTextStyle: const TextStyle(
        color: Color(0xFFF7F1E7),
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      actionTextColor: const Color(0xFFE8C877),
      closeIconColor: const Color(0xFFF7F1E7),
      behavior: SnackBarBehavior.floating,
      elevation: 8,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Hc.rInner),
        side: BorderSide(color: gold.withValues(alpha: 0.45)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: outline),
      ),
      textStyle: style(14.5, FontWeight.w600),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF2E251D) : ink,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: gold.withValues(alpha: 0.4)),
      ),
      textStyle: const TextStyle(
        color: Color(0xFFF7F1E7),
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      waitDuration: const Duration(milliseconds: 450),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(
        (dark ? gold : copper).withValues(alpha: 0.55),
      ),
      thickness: const WidgetStatePropertyAll(4),
      radius: const Radius.circular(999),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF1B1511) : const Color(0xFFFFFDF8),
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
      elevation: 10,
      height: 70,
      indicatorColor: gold.withValues(alpha: dark ? 0.30 : 0.32),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Hc.rPill),
        side: BorderSide(color: gold.withValues(alpha: 0.55)),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? (dark ? const Color(0xFFF0D488) : copper)
              : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12.5,
          height: 1.15,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: states.contains(WidgetState.selected) ? onSurface : muted,
        ),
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
            SalonPanelScreen(
              store: _store,
              salon: ownerSalon,
              isActive: _tab == 2,
            )
          else
            OwnerLoginScreen(store: _store),
        ];

        final strings = _store.strings;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: Hc.charcoalGradient,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: gold.withValues(alpha: 0.55),
                    ),
                    boxShadow: Hc.softShadow(context),
                  ),
                  child: const Icon(
                    Icons.content_cut,
                    color: gold,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Flexible(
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
                            : const Offset(0.03, 0.008),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        child: AnimatedScale(
                          scale: i == _tab ? 1 : 0.992,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          child: pages[i],
                        ),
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
