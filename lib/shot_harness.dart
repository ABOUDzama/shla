// Screenshot harness: renders one real screen at a time so the paid layer can
// be captured as it actually looks. Not part of the shipped app (its own
// entrypoint, never imported by main.dart).
//
//   flutter build web -t lib/shot_harness.dart
//   open /shot.html?s=store
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data/user_packs.dart';
import 'mascot/dressed_mascot.dart';
import 'mascot/farfoush_rig.dart';
import 'mascot/frame_align.dart';
import 'mascot/mascot_skin.dart';
import 'mascot/outfit_registry.dart';
import 'services/outfit_service.dart';
import 'mascot/drifting_mascot.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/packs_screen.dart';
import 'screens/pack_howto_screen.dart';
import 'screens/pet_house_screen.dart';
import 'screens/pet_messages_screen.dart';
import 'screens/pet_games_screen.dart';
import 'screens/pet_mini_game_screen.dart';
import 'screens/pet_shop_screen.dart';
import 'services/pet_shop_service.dart';
import 'services/pet_wallet_service.dart';
import 'services/pet_messages_service.dart';
import 'services/pet_house_service.dart';
import 'widgets/base_game_scaffold.dart';
import 'games/offline/bus_complete_game.dart';
import 'games/offline/ranking_challenge_game.dart';
import 'games/offline/tick_tock_boom.dart';
import 'games/offline/xo_game.dart';
import 'games/offline/touch_ball_game.dart';
import 'games/offline/telestrations_game.dart';
import 'games/offline/gobblet_game.dart';
import 'games/offline/seega_game.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/store_screen.dart';
import 'widgets/victory_friends.dart';
import 'widgets/offline_game_scaffold.dart';
import 'widgets/game_intro_widget.dart';
import 'widgets/online_intro_gate.dart';
import 'widgets/mascot_fx.dart';
import 'screens/arcade_section_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/shellty_screen.dart';
import 'services/pool_deck.dart';
import 'services/game_registry.dart';
import 'data/intro_shots.dart';
import 'services/settings_service.dart';
import 'screens/global_player_selection_screen.dart';
import 'data/pack_registry.dart';
import 'services/pack_progress_service.dart';
import 'services/unlock_service.dart';
import 'theme/app_themes.dart';
import 'theme/flat_theme.dart';
import 'theme/funky_theme.dart';


Widget _playDemo({required bool result}) => BaseGameScaffold(
  title: 'لعبة الأسئلة',
  backgroundColor: FlatColors.accent,
  light: true,
  showResultOverlay: result,
  isWin: true,
  resultTitle: 'مبروك!',
  resultSubtitle: '٣ صح من ٥',
  onDismissResult: () {},
  body: Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: FlatDecor.card(radius: 14),
              child: Row(children: [
                Icon(Icons.timer_outlined, size: 16, color: FlatColors.ink.withValues(alpha: 0.7)),
                const SizedBox(width: 6),
                Text('٠:١٤', style: flatCairo(fontSize: 14, fontWeight: FontWeight.w900)),
              ]),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: FlatDecor.card(radius: 14),
              child: Row(children: [
                Icon(Icons.stars_rounded, size: 16, color: FlatColors.accent),
                const SizedBox(width: 6),
                Text('٣ صح', style: flatCairo(fontSize: 14, fontWeight: FontWeight.w900)),
              ]),
            ),
          ],
        ),
      ),
      Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              decoration: FlatDecor.card(radius: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('السؤال ٣ من ٥',
                      style: flatCairo(fontSize: 12, fontWeight: FontWeight.w900, color: FlatColors.ink.withValues(alpha: 0.55))),
                  const SizedBox(height: 10),
                  Text('إيه أطول نهر في العالم؟', textAlign: TextAlign.center, style: FlatDecor.title(size: 22)),
                  const SizedBox(height: 16),
                  for (var i = 0; i < 4; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                      decoration: BoxDecoration(
                        color: FlatColors.tilePastels[i % FlatColors.tilePastels.length],
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Text(['النيل', 'الأمازون', 'المسيسيبي', 'اليانغتسي'][i],
                              style: flatCairo(fontSize: 16, fontWeight: FontWeight.w900, color: FlatColors.onTile)),
                          const Spacer(),
                          Icon(Icons.circle_outlined, size: 18, color: FlatColors.onTile.withValues(alpha: 0.7)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: FlatDecor.card(radius: 18),
          child: Row(
            children: [
              Text('الأسئلة', style: flatCairo(fontSize: 12, fontWeight: FontWeight.w900, color: FlatColors.ink.withValues(alpha: 0.6))),
              const SizedBox(width: 10),
              for (var i = 0; i < 5; i++)
                Container(
                  width: 26,
                  height: 8,
                  margin: const EdgeInsets.only(left: 5),
                  decoration: BoxDecoration(
                    color: i < 2
                        ? FlatColors.mintDark
                        : i == 2
                        ? FlatColors.accent
                        : FlatColors.ink.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const Spacer(),
              Text('٢ لاعبين', style: flatCairo(fontSize: 12, color: FlatColors.ink.withValues(alpha: 0.6))),
            ],
          ),
        ),
      ),
    ],
  ),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await SettingsService.init();
  // particles (confetti) are sprites; without this the win overlay draws nothing
  FxSprites.load();
  await UnlockService.init();
  // Harness only: ?unlocked=1 forces the paid layer on so a capture can show
  // the unlocked store header (the party expression), without touching prefs.
  if (Uri.base.queryParameters['unlocked'] == '1') {
    await UnlockService.setUnlocked(true);
  }
  await ThemeService.init();
  // Harness only: ?skin=<id> beats the stored pref, so a capture never
  // depends on localStorage surviving between runs.
  final skinParam = Uri.base.queryParameters['skin'] ?? '';
  FarfoushRig.skin = MascotSkin.available.contains(skinParam)
      ? skinParam
      : await MascotSkin.load();
  await UserPacks.load();
  await PoolDeck.init();
  // Harness only: ?outfit=<id> wears it, so the capture can show the section
  // with something on rather than an empty wardrobe.
  final outfitParam = Uri.base.queryParameters['outfit'] ?? '';
  if (outfitParam.isNotEmpty) {
    // أكتر من واحدة مفصولة بفاصلة، عشان الشوت يوريّ القبعة والنضارة مع بعض.
    final next = <OutfitSlot, String>{};
    for (final id in outfitParam.split(',')) {
      final o = outfitById(id.trim());
      if (o != null) next[o.slot] = o.id;
    }
    OutfitService.worn.value = next;
    // نفس اللي بيحصل لما اللاعب يختار الجسم: اللي مالوش لبسة عليه بيتشال.
    // ?force=1 keeps the forced outfit even on a character the wardrobe has
    // not been declared for, so a capture can show the flying mascot dressed.
    if (Uri.base.queryParameters['force'] != '1') {
      await OutfitService.dropUnsupported(FarfoushRig.skin);
    }
  }

  // Harness only: ?rot=<deg> يدوّر الكاب على فريمات الردود الواقعة، عشان
  // الزاوية تتظبط بالعين على الفريمات الحقيقية قبل ما تتكتب في الملف.
  final rotParam = double.tryParse(Uri.base.queryParameters['rot'] ?? '');
  final dyParam = double.tryParse(Uri.base.queryParameters['dy'] ?? '');
  final scParam = double.tryParse(Uri.base.queryParameters['sc'] ?? '');
  if (rotParam != null || dyParam != null || scParam != null) {
    Landmarks.debugFit = <String, (double, double, double)>{
      for (final f in <String>['rx_sleep', 'rx_eat', 'rx_sad'])
        f: (scParam ?? 1.0, dyParam ?? 0.0, rotParam ?? 0.0),
    };
  }

  // Harness only: ?off=cap:0,-9;earmuffs:0,-14 و?sco=cap:1.02 — تظبيط إزاحة
  // ومقاس خانة واحدة بالعين من غير rebuild لكل رقم.
  final offParam = Uri.base.queryParameters['off'] ?? '';
  if (offParam.isNotEmpty) {
    final m = <String, Offset>{};
    for (final part in offParam.split(';')) {
      final bits = part.split(':');
      if (bits.length != 2) continue;
      final xy = bits[1].split(',');
      if (xy.length != 2) continue;
      final dx = double.tryParse(xy[0]);
      final dy = double.tryParse(xy[1]);
      if (dx == null || dy == null) continue;
      m[bits[0].trim()] = Offset(dx, dy);
    }
    Landmarks.debugOff = m;
  }
  final scoParam = Uri.base.queryParameters['sco'] ?? '';
  if (scoParam.isNotEmpty) {
    final m = <String, double>{};
    for (final part in scoParam.split(';')) {
      final bits = part.split(':');
      if (bits.length != 2) continue;
      final v = double.tryParse(bits[1]);
      if (v == null) continue;
      m[bits[0].trim()] = v;
    }
    Landmarks.debugScale = m;
  }

  // Harness only: ?theme=<id> forces a theme so a capture can show a section in
  // both, and ?scroll=<px> opens the store already scrolled to a section.
  final themeParam = Uri.base.queryParameters['theme'] ?? '';
  if (themeParam.isNotEmpty) {
    await ThemeService.setTheme(themeParam, unlocked: true);
  }
  final scrollParam =
      double.tryParse(Uri.base.queryParameters['scroll'] ?? '') ?? 0.0;

  // للتصوير: نزرع لاعب واحد باسم حقيقي عشان أزرار «ابدأ» تفتح من غير
  // إدخال اسم يدوي (شاشات الإعداد بتبقى مقفولة من غير لاعب).
  if (Uri.base.queryParameters['seed'] == '1') {
    await SettingsService.setUserName('أبود');
    await SettingsService.savePlayers(<String>['أبود']);
  }

  // للتصوير: ?worn=cap,sunglasses — بيلبّس فرفوش حاجات متباعة قبل ما الشاشة تفتح.
  final wornParam = Uri.base.queryParameters['worn'] ?? '';
  if (wornParam.isNotEmpty) {
    await PetShopService.init();
    PetWalletService.seed(268);
    for (final id in wornParam.split(',')) {
      final clean = id.trim();
      if (clean.isEmpty) continue;
      await PetShopService.grantOutfit(clean);
      await PetShopService.toggleOutfit(clean);
    }
  }
  // للتصوير: ?opened=6 — بيعلّم أول ٦ باكات إنها اتفتحت، عشان شريط التقدم
  // في صفحة الباكات يبان بأرقام حقيقية مش صفر.
  final openedParam = int.tryParse(Uri.base.queryParameters['opened'] ?? '');
  if (openedParam != null && openedParam > 0) {
    await PackProgressService.init();
    for (final p in allContentPacks().take(openedParam)) {
      await PackProgressService.markOpened(p.id);
    }
  }
  final which = Uri.base.queryParameters['s'] ?? 'store';
  final game = Uri.base.queryParameters['game'];

  // فيد الرسايل للتصوير: بنحط رسايل من كل نوع، واحدة منهم مقروءة.
  if (which == 'messages') {
    await PetMessagesService.ensureLoaded();
    if (PetMessagesService.messages.value.isEmpty) {
      await PetMessagesService.add('أنا جعان خالص… افتح التلاجة 😢',
          room: 'kitchen', notify: false);
      await PetMessagesService.add('ريشي بقاله كتير مدهون… محتاج دش 🚿',
          room: 'bathroom', notify: false);
      await PetMessagesService.add('تعالى نلعب شوية؟',
          room: 'living', notify: false);
      await PetMessagesService.markRead(
          PetMessagesService.messages.value.last.id);
    }
  }
  // ?scroll=1200 — بينزّل الشاشة لتحت قبل التصوير، عشان شبكة طويلة
  // (زي الثيمات في المحل) تتصوّر كاملة على دفعات.
  final scrollTo = double.tryParse(Uri.base.queryParameters['scroll'] ?? '');
  if (scrollTo != null) {
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      void visit(Element e) {
        if (e is StatefulElement && e.state is ScrollableState) {
          final s = e.state as ScrollableState;
          if (s.position.axis == Axis.vertical &&
              s.position.hasContentDimensions &&
              s.position.maxScrollExtent > 0) {
            s.position.jumpTo(scrollTo.clamp(0.0, s.position.maxScrollExtent));
          }
        }
        e.visitChildren(visit);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(visit);
    });
  }
  // ?align=0 — الهارنس بس: يقفل تصحيح الفريمات عشان "قبل/بعد" من نفس البيلد.
  if (Uri.base.queryParameters['align'] == '0') FrameAlign.enabled = false;
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: FlatColors.bg,
        filledButtonTheme: FilledButtonThemeData(style: flatFilledButtonTheme()),
        elevatedButtonTheme: ElevatedButtonThemeData(style: flatElevatedButtonTheme()),
        textTheme: GoogleFonts.cairoTextTheme(ThemeData.light().textTheme),
      ),
      home: switch (which) {
        'home' => const HomeScreen(),
        // كل فريمات الردود الستة مع الهدوم، في شوت واحد: عشان يبان إن
        // القبعة والنضارة واللبس بيقعدوا صح على كل وضعية.
        'reactions' => Scaffold(
            backgroundColor: const Color(0xFFFAF6EE),
            body: Padding(
              padding: const EdgeInsets.all(10),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: <Widget>[
                  for (final r in const <String>[
                    'tickle', 'laugh', 'angry', 'sleep', 'eat', 'sad',
                    'mouthopen', 'chew', 'hurt', 'wet'
                  ])
                    SizedBox(
                      width: 178,
                      child: Column(
                        children: <Widget>[
                          FarfoushRig(
                              size: 178,
                              reaction: r,
                              idleMotion: false,
                              blink: false,
                              landmarkFrame: Uri.base.queryParameters['before'] == '1'
                                  ? 'fr_idle1'
                                  : null),
                          Text(r,
                              style: flatCairo(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: FlatColors.ink)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        // للاختبار: ?s=house_route — شاشة بسيطة بتفتح بيت فرفوش، عشان
        // نتأكد إن الخروج والرجوع شغالين من شجرة الـaccessibility.
        'house_route' => Scaffold(
            appBar: AppBar(title: const Text('اختبار الرجوع')),
            body: Center(
              child: Builder(
                builder: (BuildContext ctx) => FilledButton(
                  onPressed: () => Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PetHouseScreen(),
                    ),
                  ),
                  child: const Text('افتح بيت فرفوش'),
                ),
              ),
            ),
          ),
        // فيد رسايل فرفوش: ?s=messages — بيحط كام رسالة للتصوير.
        'messages' => const PetMessagesScreen(),
        // ألعاب فرفوش: ?s=games
        'games' => const PetGamesScreen(),
        // محل من غير رصيد مزروع: ?s=shop_real — لاختبار الاقتصاد الحقيقي.
        'shop_real' => const PetShopScreen(),
        // لعبة الشلة: ?s=minigame&go=1 بتبدأ الجولة على طول للتصوير.
        'minigame' => _MiniShot(autostart: Uri.base.queryParameters['go'] == '1'),
        // محل الشلة: ?s=shop&tab=1 — رصيد جاهز وحاجات متباعة للتصوير.
        'shop' => _ShopShot(
            tab: int.tryParse(Uri.base.queryParameters['tab'] ?? '0') ?? 0,
          ),
        // بيت الحيوان: ?room=kitchen|bathroom|bedroom|living و?rx=tickle|
        // laugh|angry|sleep|eat|sad و?dark=1، عشان الصورة تورّي كل حالة
        // من غير لمس.
        'house' => PetHouseScreen(
            autoEatFood: Uri.base.queryParameters['eat'],
            initialRoom: switch (Uri.base.queryParameters['room']) {
              'kitchen' => PetRoom.kitchen,
              'bathroom' => PetRoom.bathroom,
              'bedroom' => PetRoom.bedroom,
              _ => PetRoom.living,
            },
            initialReaction: (Uri.base.queryParameters['rx'] ?? '').isEmpty
                ? null
                : Uri.base.queryParameters['rx'],
            initialLightsOff: Uri.base.queryParameters['dark'] == '1',
            initialFood: Uri.base.queryParameters['food'],
            initialTalking: Uri.base.queryParameters['talk'] == '1',
            initialNeeds: Uri.base.queryParameters['needs'],
            initialWet: Uri.base.queryParameters['wet'] == '1',
          ),
        'splash' => const SplashView(),
        // The real home page with the drifting mascot layer over it, which is
        // what the phone shows: the plain 'home' case has no mascot at all, so
        // a scroll recording of it could never show the flying bird.
        // One character's motion frames, big: for a bird that is the wing beat,
        // for anything else it is the ground action (dig / graze) that replaced
        // it. Recording this is how a motion claim gets evidence in motion.
        'fly-cycle' => Scaffold(
          backgroundColor: const Color(0xFFFAF6EE),
          body: Center(
            child: FarfoushRig(size: 300, flying: true),
          ),
        ),
        // الطير على إحداثيات ثابتة، عشان تسجيل اللمس يدوس على مكانه بالظبط.
        'mascot-touch' => Builder(
          builder: (context) => DriftingMascotLayer(
            fixedPos: const Offset(150, 300),
            bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
            child: const HomeScreen(),
          ),
        ),
        'home-mascot' => Builder(
          builder: (context) => DriftingMascotLayer(
            bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
            child: const HomeScreen(),
          ),
        ),
        // لوحة الزراير: نفس الزراير في كل ثيم، عشان يبان إن الشكل نفسه
        // بيتبع الثيم (حدود/حواف/ظل) مش اللون بس.
        'buttons' => Scaffold(
          backgroundColor: FlatColors.bg,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('زرار الثيم', style: FlatDecor.title(size: 20)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {},
                    child: Text('زرار أساسي', style: FlatDecor.body(size: 16)),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: null,
                    child: Text('زرار مقفول', style: FlatDecor.body(size: 16)),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () {},
                    style: flatPrimaryButtonStyle(FlatColors.mintDark),
                    child: Text('يلا نلعب', style: FlatDecor.body(size: 16)),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {},
                    child: Text('زرار تاني', style: FlatDecor.body(size: 16)),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 56,
                    alignment: Alignment.center,
                    decoration: FlatDecor.button(FlatColors.accent, radius: 18),
                    child: Text('زرار كارتون',
                        style: FlatDecor.body(size: 16, color: FlatDecor.onFill(FlatColors.accent))),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: FlatDecor.card(),
                    child: Text('كارت الثيم', style: FlatDecor.body(size: 15)),
                  ),
                ],
              ),
            ),
          ),
        ),
        'packs' => PacksScreen(initialGameTitle: game),
        // شرح خطوات إضافة باك: ?s=pack-howto
        'pack-howto' => const PackHowToScreen(),
        'xo' => const TicTacToeGame(
          debugSkipIntro: true,
          debugOpening: [4, 0, 8, 2],
        ),
        'seega' => const SeegaGame(),
        'play' => _playDemo(result: false),
        'result' => _playDemo(result: true),
        'profile' => const ProfileScreen(),
        'settings' => const SettingsScreen(),
        // A real game intro page in whatever theme ?theme= forced, for the
        // "same screen in two themes" capture.
        // صفحة الإنترو الحقيقية لإكس أو (نفس اللي الموبايل بيفتحها)، مش ديمو.
        'intro' => const TicTacToeGame(),
        // لعبة نصها خطوتين حقيقيتين، عشان النقاط المرقّمة تبان على محتوى حقيقي.
        'intro-steps' => const TouchBallGame(),
        // ملعب حقيقي بالترتيب في GameRegistry.games: للقطة «جوه اللعبة».
        'game' => _autoTapWrap(
            _gameAt(int.tryParse(Uri.base.queryParameters['g'] ?? '') ?? 0)),
        // إنترو أي لعبة بشكل «لقطة + بلور»: ?s=intro-shot&g=N
        'intro-shot' => _shotIntroAt(int.tryParse(Uri.base.queryParameters['g'] ?? '') ?? 0),
        // تلات بدائل لبلوك الشرح في نفس شاشة إنترو إكس أو، للاختيار بينهم.
        'intro-shot-goblet' => OfflineGameScaffold(
          title: 'جوبلت',
          backgroundColor: const Color(0xFF22201F),
          titleColor: Colors.white,
          body: GameIntroWidget(
            title: 'جوبلت',
            icon: '🎯',
            variant: 'shot',
            playersLabel: '٢ لاعبين',
            description: 'تيك تاك تو بس الأحجام بتفرق! الكبير ياكل الصغير. حاول تصطف ٣ من قطعك قبل خصمك.',
            onStart: () {},
          ),
        ),
        'intro-shot-checkers' => OfflineGameScaffold(
          title: 'الضامة',
          backgroundColor: const Color(0xFF3A2A22),
          titleColor: Colors.white,
          body: GameIntroWidget(
            title: 'الضامة',
            icon: '🎯',
            variant: 'shot',
            playersLabel: '٢ لاعبين',
            description: '٨×٨ و١٢ قطعة لكل واحد؛ القطعة بتمشي قطرية لقدام والأكل بالقفز، والأكل إجباري. اللي يوصل آخر صف بيترقّى لبنت.',
            onStart: () {},
          ),
        ),
        'intro-shot-quiz' => OfflineGameScaffold(
          title: 'تحدي المعرفة',
          backgroundColor: const Color(0xFF7A5A10),
          titleColor: Colors.white,
          body: GameIntroWidget(
            title: 'تحدي المعرفة',
            icon: '🎯',
            variant: 'shot',
            playersLabel: '٢-٤ لاعبين',
            description: 'اختاروا باقة أسئلة، وكل إجابة صح = نقطة. أعلى نقاط يكسب.',
            onStart: () {},
          ),
        ),
        'intro-stage' => OfflineGameScaffold(
          title: 'إكس أو',
          backgroundColor: FunkyColors.mint,
          body: GameIntroWidget(
            title: 'إكس أو',
            icon: '✏️',
            variant: 'stage',
            playersLabel: '٢ لاعبين',
            description:
                'اللعبة الكلاسيكية اللي ما بتخلصش! إكس ولا أو؟ فكر في حركتك صح وحاول تعمل خط قبل خصمك!',
            onStart: () {},
          ),
        ),
        'intro-plain' => OfflineGameScaffold(
          title: 'إكس أو',
          backgroundColor: FunkyColors.mint,
          body: GameIntroWidget(
            title: 'إكس أو',
            icon: '✏️',
            variant: 'plain',
            description:
                'اللعبة الكلاسيكية اللي ما بتخلصش! إكس ولا أو؟ فكر في حركتك صح وحاول تعمل خط قبل خصمك!',
            onStart: () {},
          ),
        ),
        'intro-tinted' => OfflineGameScaffold(
          title: 'إكس أو',
          backgroundColor: FunkyColors.mint,
          body: GameIntroWidget(
            title: 'إكس أو',
            icon: '✏️',
            variant: 'tinted',
            description:
                'اللعبة الكلاسيكية اللي ما بتخلصش! إكس ولا أو؟ فكر في حركتك صح وحاول تعمل خط قبل خصمك!',
            onStart: () {},
          ),
        ),
        'intro-steps-card' => OfflineGameScaffold(
          title: 'إكس أو',
          backgroundColor: FunkyColors.mint,
          body: GameIntroWidget(
            title: 'إكس أو',
            icon: '✏️',
            variant: 'steps',
            description:
                'اللعبة الكلاسيكية اللي ما بتخلصش! إكس ولا أو؟ فكر في حركتك صح وحاول تعمل خط قبل خصمك!',
            onStart: () {},
          ),
        ),

        'store_before' =>
          StoreScreen(initialAfter: false, debugScroll: scrollParam),
        'arcade' => const ArcadeSectionScreen(),
        // حالات فاضية حقيقية: الشاشتين دول مفيش فيهم بيانات في الهارنس.
        'empty-leaderboard' => const LeaderboardScreen(),
        'empty-shellty' => const ShelltyScreen(),
        'sibling-preview' => _SiblingPreview(
            bird: Uri.base.queryParameters['bird'] == 'hen' ? 'hen' : 'plume',
            pose: switch (Uri.base.queryParameters['pose']) {
              'drop' => 'drop',
              'loop' => 'loop',
              _ => 'lift',
            },
          ),
        'worn-single' => Scaffold(
          backgroundColor: const Color(0xFFFAFAFA),
          body: Align(
            alignment: Alignment.topCenter,
            child: DressedMascot(
              size: 170,
              frame: Uri.base.queryParameters['frame'] ?? 'fl_bank',
              skin: skinParam,
              outfits: outfitParam.split(',').where((e) => e.isNotEmpty).toList(),
              calibrate: Uri.base.queryParameters['bare'] != '1',
            ),
          ),
        ),
        // Nine (character, garment) pairs at once: one screenshot that shows the
        // generated worn art across three characters and three garments.
        'worn-set' => Scaffold(
          backgroundColor: const Color(0xFFFAF6EE),
          body: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  for (final skin in (Uri.base.queryParameters['skins'] ??
                          'penguin,goat,duck')
                      .split(',')
                      .where((e) => e.isNotEmpty))
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: <Widget>[
                        for (final outfit in (Uri.base.queryParameters['garments'] ??
                                'apron,cap,scarf')
                            .split(',')
                            .where((e) => e.isNotEmpty))
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              DressedMascot(
                                size: 112,
                                frame: 'fr_idle1',
                                skin: skin,
                                outfits: <String>[outfit],
                              ),
                              Text('$skin · $outfit',
                                  style: const TextStyle(fontSize: 9)),
                            ],
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        'cycle' => _CycleGrid(
            skin: skinParam,
            frames: (Uri.base.queryParameters['frames'] ??
                    'base,fl_up,fl_mid,fl_down,fr_idle1')
                .split(',')
                .where((e) => e.isNotEmpty)
                .toList(),
            outfits: outfitParam.split(',').where((e) => e.isNotEmpty).toList(),
            per: int.tryParse(Uri.base.queryParameters['per'] ?? '') ?? 6,
          ),
        'capgrid' => _FitGrid(frames: (Uri.base.queryParameters['frames'] ??
                'rx_sleep,rx_eat,rx_sad')
            .split(','),),
        'intro-bus' => const BusCompleteGame(),
        'intro-rank' => const RankingChallengeGame(),
        'intro-boom' => const TickTockBoom(),
        'online-intro' => OnlineIntroGate(
            gameId: Uri.base.queryParameters['game'] ?? 'five_seconds',
            child: const SizedBox.shrink(),
          ),
        'wardrobe' => _Wardrobe(
            skin: skinParam,
            frame: Uri.base.queryParameters['frame'] ?? 'fr_idle1',
            per: int.tryParse(Uri.base.queryParameters['per'] ?? '') ?? 5,
            ref: Uri.base.queryParameters['ref'] == '1',
            ids: (Uri.base.queryParameters['items'] ?? '').isEmpty
                ? kOutfits
                    .where((o) => o.supportedOn(skinParam))
                    .map((o) => o.id)
                    .toList()
                : Uri.base.queryParameters['items']!.split(','),
          ),
        'worn' => _WornGrid(
            skin: skinParam,
            frame: Uri.base.queryParameters['frame'] ?? 'fr_idle1',
            outfits: outfitParam.split(',').where((e) => e.isNotEmpty).toList(),
          ),
        // The victory line as it appears on a match-over screen, so the party
        // expression can be captured on the screen that actually draws it.
        'victory' => Scaffold(
          body: Center(
            child: VictoryFriends(winnerName: 'لاعب ٢', playerCount: 2),
          ),
        ),
        _ => StoreScreen(debugScroll: scrollParam),
      },
    ),
  );
}


/// شبكة اللبس: نفس الجسم على فريمات مختلفة، كل خلية بلبس. الهارنس بس.
class _WornGrid extends StatelessWidget {
  const _WornGrid({required this.skin, required this.frame, required this.outfits});

  final String skin;
  final String frame;
  final List<String> outfits;

  @override
  Widget build(BuildContext context) {
    final frames = <String>['fr_idle1', 'fl_up45', 'fl_rec45', 'fl_glide'];
    final list = outfits.isEmpty ? <String>['cap', 'scarf', 'apron'] : outfits;
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              for (final o in list)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    for (final f in frames)
                      Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                        DressedMascot(
                          size: 170,
                          frame: f,
                          skin: skin,
                          outfits: <String>[o],
                          calibrate:
                              Uri.base.queryParameters['bare'] != '1',
                        ),
                        Text('$f  $o', style: const TextStyle(fontSize: 8)),
                      ]),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Preview only: not selectable until expression and fit checks pass.
class _SiblingPreview extends StatefulWidget {
  const _SiblingPreview({required this.bird, required this.pose});
  final String bird;
  final String pose;

  @override
  State<_SiblingPreview> createState() => _SiblingPreviewState();
}

class _SiblingPreviewState extends State<_SiblingPreview> {
  static const _length = 12;
  Timer? _timer;
  int _frame = 0;

  String _beat(int i) => 'beat${i.toString().padLeft(2, '0')}';
  AssetImage _asset(String pose) =>
      AssetImage('assets/sibling_previews/${widget.bird}_$pose.webp');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.pose != 'loop' || _timer != null) return;
    // Start only after all frames have decoded so a slow first load cannot
    // make the wingbeat skip its extremes.
    _timer = Timer(Duration.zero, () async {
      await Future.wait([
        for (var i = 0; i < _length; i++) precacheImage(_asset(_beat(i)), context),
      ]);
      if (!mounted) return;
      _timer = Timer.periodic(const Duration(milliseconds: 72), (_) {
        setState(() => _frame = (_frame + 1) % _length);
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFAFAFA),
        body: Align(
          alignment: Alignment.topCenter,
          child: Image(
            image: _asset(widget.pose == 'loop' ? _beat(_frame) : widget.pose),
            width: 170,
            height: 170,
            gaplessPlayback: true,
            filterQuality: FilterQuality.high,
          ),
        ),
      );
}


/// دوس تلقائي عام للتصوير: بيلف على شجرة الـsemantics بتاعة Flutter ويدوس على
/// أول زر من قايمة الأهداف («العب واحد»، «ابدأ»…) بدل ما نعدّل كل لعبة.
/// ده بيغطي البيكرز اللي جوه كل لعبة على حدة، اللي مش شاشة الاختيار المشتركة.
/// متطفي في الإنتاج: بيشتغل بس لما `_gameAt` تشغّله في الـharness.
bool kAutoTapStart = false;
bool kAutoTapDebug = false;
bool kAutoDraw = false;

const List<String> _kTapTargets = <String>[
  // الأخص الأول: الكلمات العامة زي «ابدأ» بتلاقي زر مقفول قبل ما توصل للشرط
  // اللي بيفتحه، فبتفضل تدوس على زر مش شغال.
  'فواكه', // سلسلة الكلمات: الزر مقفول لحد ما تختار فئة
  'رياضة', // تمثيل صامت: نفس الحكاية
  'تحدي الـ ٦٠ ثانية', // تحدي التوازن: طريقة اللعب
  'دور لكل لاعب',
  '3 لاعبين', // تليفون الرسم بيرقم باللاتيني
  '4 لاعبين',
  '٢ لاعبين', // دومينو
  '٣ لاعبين',
  '٤ لاعبين',
  'لاعبان',
  'العب واحد',
  'لاعب واحد',
  'اه', // «نضيف بوتات؟ اه 🤖» — بتبدأ الماتش فوراً
  'أه',
  'ابدأ اللعبة',
  'ابدأ دور',
  'يلا',
  'اختار شلتك وابدأ',
  'ابدأ',
];

class _AutoTapHost extends StatefulWidget {
  const _AutoTapHost({required this.child});
  final Widget child;
  @override
  State<_AutoTapHost> createState() => _AutoTapHostState();
}

class _AutoTapHostState extends State<_AutoTapHost> {
  SemanticsHandle? _handle;
  Timer? _timer;
  int _ticks = 0;
  int _emptyStreak = 0;
  final Map<String, int> _hits = <String, int>{};
  String _log = '';
  List<String> _labels = <String>[];

  @override
  void initState() {
    super.initState();
    _handle = SemanticsBinding.instance.ensureSemantics();
    if (kAutoDraw) {
      // بعد ما اللعبة تفتح وتعدّي شاشات الإعداد (٨ ثواني).
      Future<void>.delayed(const Duration(seconds: 8), () {
        if (!mounted) return;
        Timer.periodic(const Duration(milliseconds: 900), (t) {
          if (_stroke >= 6) {
            t.cancel();
            return;
          }
          _injectStroke();
        });
      });
    }
    _timer = Timer.periodic(const Duration(milliseconds: 800), (_) {
      _ticks++;
      final tapped = _elementTap() ? 'elem' : _tapFirstTarget();
      if (mounted) setState(() {});
      // الدوس بيقف بعد ٣ تكات متتالية من غير أي زر مستهدف (يعني الشاشة وصلت
      // للعب)، مش بعد أول تكة فاضية: بين الدوس وبناء الشاشة الجديدة فريم أو
      // اتنين بيبقوا فاضيين، والوقوف عليهم بيسيب اللعبة على شاشة الإعداد.
      if (tapped == null) {
        _emptyStreak++;
      } else {
        _emptyStreak = 0;
      }
      if (_emptyStreak >= 3 || _ticks >= 24) _stop();
    });
  }

  String? _tapFirstTarget() {
    final owner = WidgetsBinding.instance.pipelineOwner.semanticsOwner;
    if (owner == null) return null;
    SemanticsNode? found;
    String? label;
    Offset? hit;
    void visit(SemanticsNode n, Matrix4 acc) {
      if (found != null) return;
      final d = n.getSemanticsData();
      final l = d.label.trim();
      if (l.isNotEmpty && d.hasAction(SemanticsAction.tap)) {
        for (final t in _kTapTargets) {
          if (l.contains(t)) {
            found = n;
            label = t;
            hit = MatrixUtils.transformRect(acc, n.rect).center;
            return;
          }
        }
      }
      final childAcc = n.transform == null ? acc : (acc * n.transform!);
      n.visitChildren((c) {
        visit(c, childAcc);
        return true;
      });
    }

    _labels = <String>[];
    void collect(SemanticsNode n) {
      final d = n.getSemanticsData();
      if (d.hasAction(SemanticsAction.tap) && d.label.trim().isNotEmpty) {
        if (_labels.length < 8) _labels.add(d.label.trim());
      }
      n.visitChildren((c) {
        collect(c);
        return true;
      });
    }

    final root = owner.rootSemanticsNode;
    if (root != null) {
      visit(root, Matrix4.identity());
      collect(root);
    }
    final target = found;
    if (target == null || label == null) return null;
    final n = (_hits[label!] ?? 0) + 1;
    _hits[label!] = n;
    if (n > 2) return null; // نفس الزر أكتر من مرتين = مش بيتحرك
    _log = '$_log${label!}|';
    // دوس بحدث مؤشر حقيقي عند مركز الزرار: بعض الأزرار عندها semantics tap
    // بس معالجها الحقيقي على GestureDetector تاني، فالإجراء بيضيع.
    // الإجراء الدلالي هو اللي بيشتغل على أزرار اللعبة (حدث المؤشر المتصنّع
    // بإحداثيات الشجرة طلع مش بيوصل، فمش بنستخدمه).
    owner.performAction(target.id, SemanticsAction.tap);
    if (hit == null) return label;
    return label;
  }

  int _pointer = 9000;
  int _tapTry = 0;
  final Set<String> _tapped = <String>{};

  /// دوس حقيقي على أول Text فيه الكلمة المستهدفة، عن طريق شجرة العناصر نفسها
  /// (مش شجرة الـsemantics). ده اللي بيغطي الشاشات اللي أزرارها مالهاش
  /// semantics tap: شرايط الفئات في «سلسلة الكلمات» و«تمثيل صامت»، وأزرار
  /// عدد اللاعبين في «تليفون الرسم».
  Offset? _findTextCenter(String target) {
    Offset? hit;
    void walk(Element e) {
      if (hit != null) return;
      final w = e.widget;
      if (w is Text) {
        final t = (w.data ?? w.textSpan?.toPlainText() ?? '');
        if (t.contains(target)) {
          final ro = e.renderObject;
          if (ro is RenderBox && ro.attached && ro.hasSize) {
            hit = ro.localToGlobal(ro.size.center(Offset.zero));
            return;
          }
        }
      }
      e.visitChildren(walk);
    }

    final ctx = context;
    if (ctx is Element) walk(ctx);
    return hit;
  }

  bool _elementTap() {
    for (final t in _kTapTargets) {
      // كل هدف بيتداس مرة واحدة بس: الشرايط بتقلب اختيار، فالدوس المتكرر
      // بيرجّع الشاشة لحالتها الأولى في اللقطة.
      if (_tapped.contains(t)) continue;
      final c = _findTextCenter(t);
      if (c == null) continue;
      final views = WidgetsBinding.instance.platformDispatcher.views;
      final dpr = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
      // مرة بنبعت بإحداثيات فيزيائية ومرة منطقية، لحد ما واحدة تنفع.
      final p = (_tapTry++ % 2 == 0) ? c * dpr : c;
      final b = GestureBinding.instance;
      final id = _pointer++;
      b.handlePointerEvent(
          PointerDownEvent(pointer: id, position: p, kind: PointerDeviceKind.touch));
      Timer(const Duration(milliseconds: 60), () {
        b.handlePointerEvent(
            PointerUpEvent(pointer: id, position: p, kind: PointerDeviceKind.touch));
      });
      _tapped.add(t);
      _log = '$_log[$t]';
      return true;
    }
    return false;
  }

  void _tapAt(Offset logical) {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final dpr = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
    final p = logical * dpr;
    final b = GestureBinding.instance;
    b.handlePointerEvent(PointerDownEvent(
        pointer: _pointer, position: p, kind: PointerDeviceKind.touch));
    b.handlePointerEvent(PointerUpEvent(
        pointer: _pointer, position: p, kind: PointerDeviceKind.touch));
    _pointer++;
  }

  int _stroke = 0;

  /// خطوط على الكانفس (للعاب الرسم): حركة مؤشر متصلة، مش دوسة.
  void _injectStroke() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final size = views.isEmpty ? const Size(390, 900) : views.first.physicalSize / views.first.devicePixelRatio;
    final dpr = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
    final cx = size.width / 2 * dpr;
    final cy = size.height * 0.42 * dpr;
    final r = size.width * 0.22 * dpr;
    final b = GestureBinding.instance;
    final id = _pointer++;
    Offset at(double a) => Offset(cx + r * _cos(a), cy + r * _sin(a));
    b.handlePointerEvent(PointerDownEvent(pointer: id, position: at(0), kind: PointerDeviceKind.touch));
    for (var i = 1; i <= 40; i++) {
      final a = (i / 40) * 6.28318 * (1 + _stroke * 0.5);
      b.handlePointerEvent(PointerMoveEvent(pointer: id, position: at(a), kind: PointerDeviceKind.touch));
    }
    b.handlePointerEvent(PointerUpEvent(pointer: id, position: at(6.28318), kind: PointerDeviceKind.touch));
    _stroke++;
  }

  double _cos(double a) => math.cos(a);
  double _sin(double a) => math.sin(a);

  void _stop() {
    _timer?.cancel();
    _timer = null;
    // نطبع سجل الدوس في عنوان الصفحة عشان السكربت يعرف إيه اللي حصل.
    debugPrint('AUTOTAP: $_log');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _handle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kAutoTapDebug) return widget.child;
    return Stack(children: [
      widget.child,
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Container(
            color: const Color(0xCC000000),
            padding: const EdgeInsets.all(4),
            child: Text(
              'TAPS: $_log\nLABELS: ${_labels.join(" | ")}',
              style: const TextStyle(color: Color(0xFF00FF66), fontSize: 9, height: 1.2),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// للهارنسات التانية (فريمات البرومو): نفس الدوس التلقائي على أزرار البدء
/// لحد ما اللعبة تبدأ فعلاً، بدل ما كل هارنس يكرر منطقه.
Widget autoTapForShots(Widget child) => _AutoTapHost(child: child);

Widget _autoTapWrap(Widget child) =>
    kAutoTapStart ? _AutoTapHost(child: child) : child;

/// آخر عنصر في الملف: ملعب اللعبة رقم i من الريجستري، للتصوير.
Widget _gameAt(int i) {
  final games = GameRegistry.games;
  if (i < 0 || i >= games.length) return const HomeScreen();
  kIntroAutoStart = true;
  kAutoPickPlayers = true;
  kAutoTapStart = true;
  kAutoTapDebug = Uri.base.queryParameters['dbg'] == '1';
  kAutoDraw = Uri.base.queryParameters['draw'] == '1';
  kSeedDrawStrokes = kAutoDraw;
  kAutoSelectGobletPiece = Uri.base.queryParameters['sel'] == '1';
  return games[i].screen;
}

/// إنترو اللعبة رقم i من الريجستري بشكل «لقطة معموّل لها بلور»، بلون الشريط
/// العلوي مأخوذ من متوسط لون اللقطة نفسها.
Widget _shotIntroAt(int i) {
  final games = GameRegistry.games;
  if (i < 0 || i >= games.length) return const HomeScreen();
  final g = games[i];
  // الشريط العلوي بيغمّق لون اللقطة، عشان العنوان الأبيض يبان على أي لعبة.
  final tint = Color.lerp(
    Color(kIntroShotTint[g.title] ?? 0xFF22201F),
    Colors.black,
    0.62,
  )!;
  return OfflineGameScaffold(
    title: g.title,
    backgroundColor: tint,
    titleColor: Colors.white,
    body: GameIntroWidget(
      title: g.title,
      icon: '🎯',
      variant: 'shot',
      playersLabel: '٢ لاعبين',
      description: g.description,
      onStart: () {},
    ),
  );
}

/// شبكة تظبيط الكاب: كل فريم في صف، وفي الصف مقاسات وإزاحات مختلفة. الهارنس بس.
class _FitGrid extends StatefulWidget {
  const _FitGrid({required this.frames});
  final List<String> frames;

  @override
  State<_FitGrid> createState() => _FitGridState();
}

class _FitGridState extends State<_FitGrid> {
  static const rots = <double>[-45, -30, -15, 0, 15, 30];

  @override
  void initState() {
    super.initState();
    final cap = outfitById('cap');
    if (cap != null) OutfitService.worn.value = <OutfitSlot, String>{cap.slot: cap.id};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              for (final f in widget.frames)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    for (final r in rots)
                      Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                        FarfoushRig(
                          size: 150,
                          reaction: f,
                          idleMotion: false,
                          blink: false,
                          fitRot: r,
                        ),
                        Text('$f / $r', style: const TextStyle(fontSize: 9)),
                      ]),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShopShot extends StatefulWidget {
  const _ShopShot({this.tab = 0});
  final int tab;

  @override
  State<_ShopShot> createState() => _ShopShotState();
}

class _ShopShotState extends State<_ShopShot> {
  @override
  void initState() {
    super.initState();
    PetWalletService.seed(268);
    PetShopService.init().then((_) async {
      await PetShopService.grantOutfit('cap');
      await PetShopService.grantOutfit('sunglasses');
      await PetShopService.toggleOutfit('cap');
      await PetShopService.toggleOutfit('sunglasses');
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => PetShopScreen(initialTab: widget.tab);
}

class _MiniShot extends StatefulWidget {
  const _MiniShot({this.autostart = false});
  final bool autostart;

  @override
  State<_MiniShot> createState() => _MiniShotState();
}

class _MiniShotState extends State<_MiniShot> {
  final GlobalKey<State<StatefulWidget>> _key = GlobalKey<State<StatefulWidget>>();

  @override
  Widget build(BuildContext context) => PetMiniGameScreen(key: _key);
}


/// كل دولاب اللبس على جسم واحد في شوت واحد. الهارنس بس.
class _Wardrobe extends StatelessWidget {
  const _Wardrobe({
    required this.skin,
    required this.frame,
    required this.per,
    required this.ids,
    this.ref = false,
  });

  final String skin;
  final String frame;
  final int per;
  final List<String> ids;

  /// أول خانة جسم من غير لبس، عشان نقارن بيها ونطلع صورة القطعة لوحدها.
  final bool ref;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final all = <String>[if (ref) '', ...ids];
    final cell = (w - 16 - (per - 1) * 4) / per;
    final rows = <Widget>[];
    for (var i = 0; i < all.length; i += per) {
      final slice = all.sublist(i, (i + per).clamp(0, all.length));
      rows.add(Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final id in slice)
            SizedBox(
              width: cell,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DressedMascot(
                    size: cell,
                    frame: frame,
                    skin: skin,
                    outfits: <String>[id],
                  ),
                  Text(
                    id,
                    style: const TextStyle(fontSize: 8),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          for (var k = slice.length; k < per; k++) SizedBox(width: cell),
        ],
      ));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFAF6EE),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
        ),
      ),
    );
  }
}

/// دورة كاملة من فريمات جسم واحد في شوت واحد: الهارنس بس.
/// بيستخدم DressedMascot عشان اللبس يتحرك مع الفريم في نفس التحويل.
class _CycleGrid extends StatelessWidget {
  const _CycleGrid({
    required this.skin,
    required this.frames,
    required this.outfits,
    required this.per,
  });

  final String skin;
  final List<String> frames;
  final List<String> outfits;
  final int per;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: <Widget>[
                for (final f in frames)
                  SizedBox(
                    width: 128,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        DressedMascot(
                          size: 124,
                          frame: f,
                          skin: skin,
                          outfits: outfits,
                        ),
                        Text(f, style: const TextStyle(fontSize: 8)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
