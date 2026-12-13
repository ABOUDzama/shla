// Screenshot harness: renders one real screen at a time so the paid layer can
// be captured as it actually looks. Not part of the shipped app (its own
// entrypoint, never imported by main.dart).
//
//   flutter build web -t lib/shot_harness.dart
//   open /shot.html?s=store
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data/user_packs.dart';
import 'mascot/dressed_mascot.dart';
import 'mascot/farfoush_rig.dart';
import 'mascot/mascot_skin.dart';
import 'mascot/outfit_registry.dart';
import 'services/outfit_service.dart';
import 'mascot/drifting_mascot.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/packs_screen.dart';
import 'widgets/base_game_scaffold.dart';
import 'games/offline/xo_game.dart';
import 'games/offline/touch_ball_game.dart';
import 'games/offline/seega_game.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/store_screen.dart';
import 'widgets/victory_friends.dart';
import 'widgets/offline_game_scaffold.dart';
import 'widgets/game_intro_widget.dart';
import 'widgets/mascot_fx.dart';
import 'screens/arcade_section_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/shellty_screen.dart';
import 'services/pool_deck.dart';
import 'services/game_registry.dart';
import 'data/intro_shots.dart';
import 'services/settings_service.dart';
import 'screens/global_player_selection_screen.dart';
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

  final which = Uri.base.queryParameters['s'] ?? 'store';
  final game = Uri.base.queryParameters['game'];
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: FlatColors.bg,
        textTheme: GoogleFonts.cairoTextTheme(ThemeData.light().textTheme),
      ),
      home: switch (which) {
        'home' => const HomeScreen(),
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
        'packs' => PacksScreen(initialGameTitle: game),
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
        'game' => _gameAt(int.tryParse(Uri.base.queryParameters['g'] ?? '') ?? 0),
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

/// آخر عنصر في الملف: ملعب اللعبة رقم i من الريجستري، للتصوير.
Widget _gameAt(int i) {
  final games = GameRegistry.games;
  if (i < 0 || i >= games.length) return const HomeScreen();
  kIntroAutoStart = true;
  kAutoPickPlayers = true;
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
