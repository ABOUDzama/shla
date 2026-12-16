import 'package:flutter/material.dart';
import 'theme/flat_theme.dart';
import 'mascot/floating_mascot.dart';
import 'mascot/drifting_mascot.dart';
import 'mascot/farfoush_rig.dart';
import 'mascot/mascot_skin.dart';
import 'mascot/mascot_controller.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/welcome_screen.dart';
import 'widgets/mascot_fx.dart';
import 'widgets/error_card.dart';
import 'data/user_packs.dart';
import 'services/settings_service.dart';
import 'services/unlock_service.dart';
import 'theme/funky_theme.dart';
import 'theme/app_themes.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';

import 'services/audio_service.dart';
import 'services/outfit_service.dart';
import 'services/online_data_service.dart';import 'services/supabase_service.dart';
import 'services/ugc_service.dart';
import 'services/pool_deck.dart';
import 'services/game_registry.dart';
import 'services/home_widgets.dart';
import 'services/widget_launch.dart';
import 'services/pet_notify_service.dart';
import 'services/reminder_service.dart';
import 'services/pet_house_service.dart';
import 'services/pet_messages_service.dart';
import 'screens/pet_house_screen.dart';
import 'package:home_widget/home_widget.dart';
import 'dart:math';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Navigation target for home-screen widget taps (shla://random, shla://play).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();


/// Startup must not hang. A network call that never returns used to keep the
/// app sitting on its launch screen with nothing to show, which is exactly what
/// a grey screen with only the mascot looks like from the outside. Every step
/// now gets five seconds; a failure or a timeout leaves the app running on the
/// local data it already has.
Future<void> _startupStep(String name, Future<void> Function() run) async {
  try {
    await run().timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('startup step "$name" failed: $e');
  }
}

Future<T> _startupValue<T>(String name, Future<T> Function() run, T fallback) async {
  try {
    return await run().timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('startup step "$name" failed: $e');
    return fallback;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A thrown widget must say what broke, not turn into a grey box: the phone
  // screenshot is the only log the owner has.
  ErrorWidget.builder = (FlutterErrorDetails details) => ErrorCard(
        message: details.exceptionAsString(),
        context: details.context?.toString(),
      );
  GoogleFonts.config.allowRuntimeFetching =
      false; // Cairo bundled in assets/fonts
  // بنستنى أوزان Cairo تتحمّل قبل أول رسم. من غير كده أول نص بيترسم بأي وزن
  // جديد بيطلع مربعات فاضية لحظة واحدة (الخط بيتحل بشكل غير متزامن).
  await _startupStep('fonts', () async {
    await GoogleFonts.pendingFonts(<TextStyle>[
      for (final w in <FontWeight>[
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700,
        FontWeight.w800,
        FontWeight.w900,
      ])
        GoogleFonts.cairo(fontWeight: w),
    ]);
  });
  await _startupStep('settings', SettingsService.init);
  await _startupStep('ugc', UgcService.init);
  await _startupStep('unlock', UnlockService.init);
  await _startupStep('theme', ThemeService.init);
  // Mascot skin: the stored theme id is the only thing that picks a
  // folder. No id, or an id whose art is missing, keeps the default
  // blue bird.
  FarfoushRig.skin = await _startupValue('skin', MascotSkin.load, '');
  await _startupStep('outfits', OutfitService.ensureLoaded);
  await _startupStep('outfit-fit', () => OutfitService.dropUnsupported(FarfoushRig.skin));
  await _startupStep('packs', UserPacks.load);
  await _startupStep('pool', PoolDeck.init);
  await _startupStep('supabase', SupabaseService.initialize);
  FxSprites.load(); // particles are sprites; draw the fallback only until they land

  // فرفوش بيتفاعل مع كل إجابة صح أو غلط في الألعاب من هنا، بدل ما كل لعبة
  // تنادي عليه لوحدها.
  AudioService.onAnswer = (correct) =>
      MascotController.instance.onAnswer(correct: correct);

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

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late StreamSubscription<List<ConnectivityResult>> _subscription;
  StreamSubscription<Uri?>? _widgetSub;
  final WidgetLaunchQueue _widgetLaunches = WidgetLaunchQueue();
  bool? _isOffline;

  @override
  void initState() {
    super.initState();
    _subscription = Connectivity().onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
    // Home-screen widget taps arrive as shla:// URIs (see HomeWidgets). A cold
    // start delivers the URI before the navigator exists, so it is queued and
    // flushed after the first frame instead of being dropped.
    _widgetLaunches.bind(_openFromWidget);
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_widgetLaunches.push);
    _widgetSub = HomeWidget.widgetClicked.listen(_widgetLaunches.push);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widgetLaunches.markReady();
    });
    // إشعارات فرفوش: الدوسة على الإشعار بتفتح الأوضة اللي هو عايزها.
    unawaited(
      PetNotifyService.init().then((_) => ReminderService.sync()),
    );
    PetNotifyService.onTap = _openFromNotification;
    // Widgets only ever refreshed on a cold start and after a finished round,
    // which left them stale for a whole session. Refresh whenever the app comes
    // back to the foreground, which also covers a widget placed while the app
    // was in the background.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription.cancel();
    _widgetSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(HomeWidgets.sync());
    }
  }

  /// Runs a widget tap. resolveWidgetLaunch decides what it means; this only
  /// performs the navigation, so the decision itself stays testable in Dart.
  void _openFromWidget(Uri uri) {
    final target = resolveWidgetLaunch(
      uri,
      gameCount: GameRegistry.games.length,
    );
    switch (target.kind) {
      case WidgetLaunchKind.random:
        final g =
            GameRegistry.games[Random().nextInt(GameRegistry.games.length)];
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => g.screen),
        );
      case WidgetLaunchKind.game:
        final g = GameRegistry.games[target.gameIndex!];
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => g.screen),
        );
      case WidgetLaunchKind.appOnly:
      case WidgetLaunchKind.none:
        break;
    }
  }

  /// إشعار فرفوش: الـpayload شكله room:kitchen|bathroom|bedroom|living.
  void _openFromNotification(String payload) {
    final String name = payload.startsWith('room:')
        ? payload.substring('room:'.length)
        : payload;
    final PetRoom room = switch (name) {
      'kitchen' => PetRoom.kitchen,
      'bathroom' => PetRoom.bathroom,
      'bedroom' => PetRoom.bedroom,
      _ => PetRoom.living,
    };
    PetMessagesService.ensureLoaded();
    navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => PetHouseScreen(initialRoom: room),
      ),
    );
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
    return ValueListenableBuilder<ShlaTheme>(
      valueListenable: ThemeService.current,
      builder: (context, shlaTheme, _) => _app(shlaTheme),
    );
  }

  Widget _app(ShlaTheme shlaTheme) {
    return MaterialApp(
      scaffoldMessengerKey: scaffoldMessengerKey,
      navigatorKey: navigatorKey,
      // فرفوش العايم بيختفي أول ما تتفتح أي شاشة فوق الهوم.
      navigatorObservers: <NavigatorObserver>[FloatingMascotRouteObserver()],
      debugShowCheckedModeBanner: false,
      title: 'شِلَّة',
      // Global emoji fallback: explicit TextStyles (e.g. raw GoogleFonts.cairo
      // calls) inherit this fontFamilyFallback, so emoji render even where a
      // style does not set its own fallback chain.
      builder: (context, child) => DefaultTextStyle(
        style: DefaultTextStyle.of(
          context,
        ).style.copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
        child: DriftingMascotLayer(
          // 66 = ارتفاع البار، +18 فراغ، + الأمان السفلي، عشان فرفوش
          // ميقفش تحت البار ولا ينزل في السيف إيريا.
          bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
          // قرار عبود (١٦ ديسمبر): مفيش شريط محجوز — فرفوش بيطير حر ويعدّي
          // على الكروت عادي، وبيظهر في الرئيسية وألعاب ١٢٣٤ بس.
          bandHeight: 0,
          child: child!,
        ),
      ),

      theme: ThemeData(
        useMaterial3: true,
        // Funky party theme base: deep space purple + vivid accents
        scaffoldBackgroundColor: shlaTheme.p.bg,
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
        filledButtonTheme: FilledButtonThemeData(style: flatFilledButtonTheme()),
        elevatedButtonTheme: ElevatedButtonThemeData(
          // الشكل جاي من الثيم (flatButtonBorder)، مش ثابت لكل الثيمات.
          style: flatElevatedButtonTheme(
            bg: FunkyColors.magenta,
            fg: Colors.white,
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
      home: SplashGate(
        child: SettingsService.userName.isEmpty
            ? Builder(
                builder: (ctx) => WelcomeScreen(
                  onDone: () => Navigator.pushReplacement(
                    ctx,
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                  ),
                ),
              )
            : const HomeScreen(),
      ),
    );
  }
}
