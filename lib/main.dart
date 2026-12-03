import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/settings_service.dart';
import 'theme/funky_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';

import 'services/online_data_service.dart';
import 'services/supabase_service.dart';
import 'services/pool_deck.dart';
import 'services/game_registry.dart';
import 'services/home_widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'dart:math';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Navigation target for home-screen widget taps (shla://random, shla://play).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching =
      false; // Cairo bundled in assets/fonts
  await SettingsService.init();
  await PoolDeck.init();
  await SupabaseService.initialize();

  // Sync user profile on startup (registers device even if name is empty)
  SupabaseService.syncProfile(
    deviceId: SettingsService.deviceId,
    name: SettingsService.userName.isEmpty
        ? "مستخدم جديد"
        : SettingsService.userName,
    avatar: SettingsService.userAvatar,
  ).catchError((e) {
    debugPrint('Startup Sync Error: $e');
  });

  // Start syncing game data in the background (no await to not block startup)
  OnlineDataService.syncData();

  // Push streak/board/cup data to the home-screen widgets.
  unawaited(HomeWidgets.sync());

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late StreamSubscription<List<ConnectivityResult>> _subscription;
  StreamSubscription<Uri?>? _widgetSub;
  bool? _isOffline;

  @override
  void initState() {
    super.initState();
    _subscription = Connectivity().onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
    // Home-screen widget taps arrive as shla:// URIs (see HomeWidgets).
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
    _widgetSub = HomeWidget.widgetClicked.listen(_handleWidgetUri);
  }

  @override
  void dispose() {
    _subscription.cancel();
    _widgetSub?.cancel();
    super.dispose();
  }

  void _handleWidgetUri(Uri? uri) {
    if (uri == null) return;
    if (uri.host == 'random') {
      // نرد الشلة: open a random game.
      final g = GameRegistry.games[Random().nextInt(GameRegistry.games.length)];
      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => g.screen),
      );
    } else if (uri.host == 'play') {
      // العب دلوقتي: the featured game of the day.
      final i = int.tryParse(uri.queryParameters['game'] ?? '');
      if (i != null && i >= 0 && i < GameRegistry.games.length) {
        final g = GameRegistry.games[i];
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => g.screen),
        );
      }
    }
    // Other hosts (streak/board/cup) just open the app.
  }

  void _updateConnectionStatus(List<ConnectivityResult> result) {
    final bool currentlyOffline =
        result.contains(ConnectivityResult.none) || result.isEmpty;

    if (_isOffline == null) {
      // First check on startup
      _isOffline = currentlyOffline;
      if (currentlyOffline) {
        _showConnectivitySnackBar(
          'أنت الآن في وضع الأوفلاين 📴',
          isError: true,
        );
      }
      return;
    }

    if (currentlyOffline != _isOffline) {
      setState(() {
        _isOffline = currentlyOffline;
      });
      if (currentlyOffline) {
        _showConnectivitySnackBar(
          'انقطع الاتصال.. أنت في وضع الأوفلاين 📴',
          isError: true,
        );
      } else {
        _showConnectivitySnackBar(
          'تم استعادة الاتصال.. أنت أونلاين الآن! ✨',
          isError: false,
        );
      }
    }
  }

  void _showConnectivitySnackBar(String message, {required bool isError}) {
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.wifi_off_rounded : Icons.wifi_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError
            ? const Color(0xFFB71C4A)
            : const Color(0xFF1B7A4B),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: scaffoldMessengerKey,
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'شِلَّة',
      // Global emoji fallback: explicit TextStyles (e.g. raw GoogleFonts.cairo
      // calls) inherit this fontFamilyFallback, so emoji render even where a
      // style does not set its own fallback chain.
      builder: (context, child) => DefaultTextStyle(
        style: DefaultTextStyle.of(
          context,
        ).style.copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
        child: child!,
      ),

      theme: ThemeData(
        useMaterial3: true,
        // Funky party theme base: deep space purple + vivid accents
        scaffoldBackgroundColor: FunkyColors.bgDeep,
        colorScheme: ColorScheme.fromSeed(
          seedColor: FunkyColors.violet,
          brightness: Brightness.dark,
          primary: FunkyColors.magenta,
          secondary: FunkyColors.cyan,
          tertiary: FunkyColors.lime,
          surface: FunkyColors.card,
        ),
        // Material wraps every page body in its own DefaultTextStyle taken from
        // this theme, which replaces the builder's one above. The emoji
        // fallback has to live here so plain Text widgets inherit it.
        textTheme: GoogleFonts.cairoTextTheme(
          ThemeData.dark().textTheme,
        ).apply(fontFamilyFallback: const ['Noto Color Emoji']),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: GoogleFonts.cairo(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: FunkyColors.magenta,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            elevation: 0,
            shadowColor: Colors.transparent,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: FunkyColors.cardLight,
          contentTextStyle: GoogleFonts.cairo(
            color: Colors.white,
            fontSize: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
      ),
      home: SettingsService.userName.isEmpty
          ? Builder(
              builder: (ctx) => WelcomeScreen(
                onDone: () => Navigator.pushReplacement(
                  ctx,
                  MaterialPageRoute(builder: (_) => const HomeScreen()),
                ),
              ),
            )
          : const HomeScreen(),
    );
  }
}
