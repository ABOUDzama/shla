import 'cup/cup_screen.dart';
import 'leaderboard_screen.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../theme/funky_theme.dart';
import 'packs_screen.dart';
import '../data/pack_registry.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/avatar_service.dart';
import '../data/pack_model.dart';
import '../services/pack_opener.dart';
import '../services/settings_service.dart';
import '../services/game_registry.dart';
import '../models/game_model.dart';
import '../theme/app_themes.dart';
import '../data/game_art.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import '../theme/theme_world.dart';
import '../services/unlock_service.dart';
import 'store_screen.dart';
import '../widgets/theme_fx.dart';
import '../widgets/theme_live_preview.dart';
import '../widgets/bottom_nav.dart';
import '../mascot/mascot_controller.dart';
import '../mascot/farfoush_rig.dart';
import 'pet_house_screen.dart';
import '../mascot/drifting_mascot.dart';
import '../mascot/floating_mascot.dart';
import '../mascot/mascot_perches.dart';
import '../mascot/mascot_hero.dart';
import '../services/pet_sfx.dart';
import '../services/resume_service.dart';
import '../services/audio_service.dart';
import '../services/pet_wallet_service.dart';
import '../services/daily_box_service.dart';
import '../services/streak_service.dart';
import '../widgets/daily_box_card.dart';
import '../widgets/pet_coin_pill.dart';
import '../widgets/streak_chip.dart';
import 'streak_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'shellty_screen.dart';
import 'arcade_section_screen.dart';
import 'lobby_screen.dart';
import 'bluetooth_screen.dart';

/// Home — flat/cartoon direction (user-approved WePlay reference):
/// light cream background, flat pastel game tiles with a big emoji
/// "character" each, tiny tags, plain chrome. No gradients, no glow.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  /// حواف أول كروت الشبكة، عشان فرفوش يقف عليها.
  /// الصور بتتحمّل بعد أول فريم، فقياسات الكروت بتتغيّر. بنعيد القياس
  /// كل شوية بدل ما نقيس مرة واحدة على تخطيط ناقص.
  Timer? _perchTimer;
  final GlobalKey _crewKey = GlobalKey();

  /// بارالاكس الهيرو: صورة الشلة بتتحرك أبطأ من الصفحة، فالعين بتحس بعمق.
  final ScrollController _scroll = ScrollController();
  /// كارت «مش عارفين تلعبوا إيه؟»: فرفوش كان بيقف عليه ويغطي الكلام.
  final GlobalKey _ctaKey = GlobalKey();
  /// الهيدر وعنوان «كل الألعاب»: نص، والطير ممنوع يقف عليه.
  final GlobalKey _headerKey = GlobalKey();
  final GlobalKey _sectionKey = GlobalKey();
  final GlobalKey _packsKey = GlobalKey();
  final GlobalKey _dailyKey = GlobalKey();
  final GlobalKey _feedKey = GlobalKey();
  final GlobalKey _resumeKey = GlobalKey();
  final List<GlobalKey> _perchKeys = List<GlobalKey>.generate(
    6,
    (_) => GlobalKey(),
  );

  bool _isNavigating = false;
  int _tab =
      0; // 0 = الألعاب, 1 = شلتي, 2 = ألعاب ١٢٣٤, 3 = الترتيب, 4 = الكأس, 5 = أونلاين
  final Random _rand = Random();

  /// Big emoji "character" per game tile (all verified against the bundled
  /// emoji font).
  static const Map<String, String> _gameEmoji = {
    'رسالة حب': '💌',
    'كوب': '🃏',
    'إكس أو': '❌',
    'السيجة': '⭕',
    'جوبلت': '🥤',
    'لعبة الأسئلة': '❓',
    'قنبلة الحروف': '💣',
    'اضرب الخلد': '🔨',
    'تحدي اللمس': '👆',
    'تحدي التوازن': '⚖',
    'تحدي خمس ثواني': '⏱',
    'الأسئلة المعكوسة': '🙃',
    'طلع الغريب': '🤔',
    'أول حرف': '🔤',
    'عكس العكاس': '🔄',
    'مين أنا؟': '🎭',
    'خمّنها': '🤔',
    'أقنعهم': '🤥',
    'كلمة واحدة': '1️⃣',
    'المؤشر': '📶',
    'شنطة السفر': '🧳',
    'كلمة عالحبل': '👻',
    'كود نيمز': '🕵️',
    'حقيقي ولا خدعة': '🔍',
    'حقيقي ولا AI': '📷',
    'مين يعرف مين؟': '🤝',
    'الرسام المزيف': '🎨',
    'ثلاث جولات': '⏱️',
    'الغمّاز': '😉',
    'سلسلة الكلمات': '⛓',
    'صراحة ولا جرأة': '😈',
    'ارسم وخمّن': '✏',
    'تمثيل صامت': '🎬',
    'حقيقة أو هبد': '🤥',
    'تحدي الترتيب': '🔢',
    'أتوبيس كومبليت': '🚌',
    'مين فينا؟': '👀',
    'كلمات ممنوعة': '🚫',
    'ذاكرة الشلة': '🧠',
    'مين قالها؟': '💬',
    'أكمل المثل': '📜',
    'أندر كافر': '🥷',
    'مافيا': '🔫',
    'الجاسوس': '🕵',
    'كلمة السر': '🔑',
    'إيموجي إيه؟': '🧩',
    'لو خيروك': '🤔',
    'أنا عمري ما': '✋',
    'كلمة بكلمة': '📖',
    'الشيفرة': '🕵',
    'أسرع رد فعل': '⚡',
    'حية الشلة': '🐍',
  };

  /// Original illustrated artwork per game: generated in-house for Shla
  /// (WePlay-inspired richness, original characters and scenes). A tile with
  /// art renders the illustration; the rest keep the emoji tile until their
  /// artwork is generated.
  static final Map<String, String> _gameArt = kGameArtAll;

  /// فرفوش's idle nudge: fires when the home screen sits untouched.
  Timer? _idleTimer;
  static const Duration _idleAfter = Duration(seconds: 25);
  static const Duration _absenceAfter = Duration(minutes: 30);

  void _touch() {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleAfter, () {
      if (mounted) MascotController.instance.onIdleNudge();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SharedPreferences.getInstance().then((p) {
        final last = p.getInt('farfoush_last_seen') ?? 0;
        final gap = DateTime.now().millisecondsSinceEpoch - last;
        if (last > 0 && gap > _absenceAfter.inMilliseconds && mounted) {
          MascotController.instance.onBackAfterAbsence();
        }
        p.setInt('farfoush_last_seen', DateTime.now().millisecondsSinceEpoch);
      });
    } else if (state == AppLifecycleState.paused) {
      SharedPreferences.getInstance().then(
        (p) => p.setInt('farfoush_last_seen', DateTime.now().millisecondsSinceEpoch),
      );
    }
  }

  @override
  void dispose() {
    floatingMascotTabAllowed.value = false;
    if (MascotPerches.remeasure == _publishPerches) {
      MascotPerches.remeasure = null;
    }
    _perchTimer?.cancel();
    _idleTimer?.cancel();
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncMascotScope();
    _touch();
    // فهرس صور الثيمات بيتقري مرة واحدة؛ لازمة عشان صورة الهيرو تعرف
    // هل الثيم الحالي عنده صورة خاصة ولا ترجع للصورة الأصلية.
    ThemeArt.preload().then((_) {
      if (mounted) setState(() {});
    });
    // السلسلة والعملات بيتقروا مع فتح الهوم عشان الكبسولتين يبقوا صح من
    // أول فريم. ولو السلسلة كانت اتقطعت، فرفوش بيزعل بعد ما يسلّم.
    PetWalletService.init();
    DailyBoxService.instance.load();
    ResumeService.instance.load();
    StreakService.instance.load().then((_) {
      if (!mounted) return;
      final s = StreakService.instance;
      Future<void>.delayed(const Duration(milliseconds: 1600), () {
        if (!mounted) return;
        if (s.justBroke) {
          MascotController.instance.onStreakBroken();
          PetSfx.sad();
        } else if (s.alive) {
          MascotController.instance.onStreakAlive();
          PetSfx.laugh();
        }
      });
    });
    // the mascot greets on open, once the first frame is on screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      MascotPerches.remeasure = _publishPerches;
      _publishPerches(force: true);
      _perchTimer?.cancel();
      _perchTimer = Timer.periodic(
        const Duration(milliseconds: 1200),
        (_) => _publishPerches(force: true),
      );
      final prefs = SharedPreferences.getInstance();
      prefs.then((p) {
        final first = !(p.getBool('farfoush_seen') ?? false);
        p.setBool('farfoush_seen', true);
        if (mounted) MascotController.instance.onAppOpen(first: first);
      });
    });
  }

  void _handleNavigation(Widget screen) async {
    if (_isNavigating) return;
    MascotController.instance.onRoundStart();
    setState(() => _isNavigating = true);
    try {
      await Navigator.push(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 260),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (context, a, b) => screen,
          transitionsBuilder: (context, a, b, child) {
            final curved =
                CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.06),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _isNavigating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // User instruction (2026-11-25): 1234 arcade games live exclusively in
    // the ١٢٣٤ section, never duplicated in the main الألعاب grid.
    final games = GameRegistry.games
        .where((g) => g.arcade1234 != true)
        .toList();

    // باكات كل لعبة، عشان تبان تحت كارت اللعبة نفسها من غير رحلة لصفحة
    // الباكات.
    final packsByGameTitle = <String, List<ContentPack>>{};
    for (final list in contentPacksByGame().values) {
      for (final pack in list) {
        packsByGameTitle.putIfAbsent(pack.gameTitle, () => []).add(pack);
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: WorldBackground(
        theme: ThemeService.current.value,
        child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(opacity: animation, child: child);
              },
              child: _tab == 6
                  ? const BluetoothScreen(
                      key: ValueKey('bt_tab'),
                      embedded: true,
                    )
                  : _tab == 5
                  ? Padding(
                      padding: EdgeInsets.only(
                        bottom: ShlaBottomNav.reserve(context),
                      ),
                      child: const LobbyScreen(
                        key: ValueKey('online_tab'),
                        showBackButton: false,
                      ),
                    )
                  : _tab == 1
                  ? const ShelltyScreen(embedded: true)
                  : _tab == 3
                  ? const LeaderboardScreen(key: ValueKey('leaderboard'))
                  : _tab == 4
                  ? const CupScreen(key: ValueKey('cup_tab'), embedded: true)
                  : _tab == 2
                  ? ArcadeSectionScreen(
                      embedded: true,
                      onOpenCup: () => setState(() => _tab = 4),
                    )
                  : (SafeArea(
                      key: const ValueKey('games_feed'),
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (_) {
                          _touch();
                          _publishPerches();
                          return false;
                        },
                        child: Listener(
                          onPointerDown: (_) => _touch(),
                          child: Padding(
                        // +2 عشان الشريط يبدأ بالظبط عند آخر بكسل ظاهر من
                        // القايمة (main بيحسب 84 والبار بيحجز 82).
                        padding: EdgeInsets.only(
                          bottom: ShlaBottomNav.reserve(context) + 2,
                        ),
                        child: ListView(
                        key: _feedKey,
                        controller: _scroll,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                        children: [
                          KeyedSubtree(key: _headerKey, child: _buildHeader())
                              .animate()
                              .fadeIn(duration: 260.ms)
                              .slideY(begin: -0.08, curve: Curves.easeOutCubic),
                          const SizedBox(height: Ds.s3),
                          KeyedSubtree(
                            key: _crewKey,
                            child: _buildWelcomeFriends(),
                          )
                              .animate()
                              .fadeIn(delay: 60.ms, duration: 300.ms)
                              .scale(
                                begin: const Offset(0.97, 0.97),
                                curve: Curves.easeOutCubic,
                              ),
                          const SizedBox(height: Ds.s3),
                          KeyedSubtree(key: _resumeKey, child: const _ResumeCard()),
                          KeyedSubtree(key: _dailyKey, child: const DailyBoxCard())
                              .animate()
                              .fadeIn(delay: 110.ms, duration: 280.ms)
                              .slideY(
                                begin: 0.1,
                                curve: Curves.easeOutCubic,
                              ),
                          const SizedBox(height: Ds.s4),
                          KeyedSubtree(
                            key: _ctaKey,
                            child: _buildRandomCta(games),
                          )
                              .animate()
                              .fadeIn(delay: 130.ms, duration: 300.ms)
                              .slideY(begin: 0.12, curve: Curves.easeOutCubic),
                          const SizedBox(height: Ds.s3),
                          KeyedSubtree(
                            key: _packsKey,
                            child: _buildPacksEntry(),
                          )
                              .animate()
                              .fadeIn(delay: 190.ms, duration: 300.ms)
                              .slideY(begin: 0.12, curve: Curves.easeOutCubic),
                          const SizedBox(height: Ds.section),
                          Align(
                            alignment: Alignment.centerRight,
                            child: KeyedSubtree(
                              key: _sectionKey,
                              child: Ds.sectionHeader(
                                'كل الألعاب',
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: FlatColors.tileWhite,
                                    borderRadius:
                                        BorderRadius.circular(Ds.rPill),
                                    border: Border.all(
                                      color: FlatColors.border,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Text(
                                    '${games.length}',
                                    style: Ds.label(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.78,
                            children: [
                              for (var i = 0; i < games.length; i++)
                                Column(
                                  children: [
                                    Expanded(
                                      child: PressScale(
                                        onTap: () => _handleNavigation(
                                            games[i].screen),
                                        child: _FlatGameTile(
                                        key: i < _perchKeys.length
                                            ? _perchKeys[i]
                                            : null,
                                        game: games[i],
                                        emoji: _gameEmoji[games[i].title] ?? '🎮',
                                        art: _gameArt[games[i].title],
                                        color: FlatColors
                                            .tilePastels[i %
                                                FlatColors.tilePastels.length],
                                          // الضغط بيتعالج في PressScale فوق.
                                          onTap: () {},
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    SizedBox(
                                      height: 26,
                                      child: _GamePackLine(
                                        gameTitle: games[i].title,
                                        count: (packsByGameTitle[games[i].title] ??
                                                const [])
                                            .length,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                      ),
                        ),
                      ),
                    )),
            ),
          ),
          // تاب بيت الحيوان: زرار عائم فوق شريط التنقل، أيقونته الحيوان
          // المختار نفسه. من غير كلام — أيقونة بس، زي ما طلب.
          Positioned(
            right: 14,
            bottom: ShlaBottomNav.reserve(context) + 6,
            child: _buildPetHouseTab(),
          ),
          Positioned(left: 0, right: 0, bottom: 0, child: _buildBottomNav()),
        ],
        ),
      ),
    );
  }

  /// مدخل صفحة الباكات: كل محتوى التطبيق في مكان واحد.
  Widget _buildPacksEntry() {
    final packs = contentPacksByGame();
    var packCount = 0;
    for (final list in packs.values) {
      packCount += list.length;
    }
    return GestureDetector(
      onTap: () => _handleNavigation(const PacksScreen()),
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: Ds.s4),
        decoration: Ds.card(radius: Ds.rMd),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: FlatColors.tilePastels[0].withValues(alpha: 0.30),
                borderRadius: BorderRadius.circular(Ds.rSm),
              ),
              child: Center(
                child: Icon(
                  Icons.inventory_2_rounded,
                  size: 19,
                  color: FlatColors.ink,
                ),
              ),
            ),
            const SizedBox(width: Ds.s3),
            Flexible(
              child: Text(
                'الباكات',
                style: Ds.cardTitle(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: Ds.s2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: FlatColors.bg,
                borderRadius: BorderRadius.circular(Ds.rPill),
              ),
              child: Text(
                '${_GamePackLine._ar(packCount)} باك',
                style: Ds.label(color: FlatColors.ink.withValues(alpha: 0.65)),
              ),
            ),
            const Spacer(),
            Icon(
              Icons.chevron_left_rounded,
              size: 18,
              color: FlatColors.ink.withValues(alpha: 0.45),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoreEntry() {
    return ValueListenableBuilder<bool>(
      valueListenable: UnlockService.unlocked,
      builder: (context, unlocked, _) {
        return GestureDetector(
          onTap: () => _handleNavigation(const StoreScreen()),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: ShlaSurfaces.card(radius: 22),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: FlatColors.tilePastels[4].withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    unlocked
                        ? Icons.check_circle_rounded
                        : Icons.lock_open_rounded,
                    size: 20,
                    color: FlatColors.ink,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('المتجر', style: FlatDecor.title(size: 17)),
                      const SizedBox(height: 2),
                      Text(
                        unlocked
                            ? 'النسخة الكاملة مفتوحة على الجهاز ده'
                            : 'النسخة الكاملة: باكات إضافية وشكليات، فتحة واحدة',
                        style: flatCairo(
                          fontSize: 12,
                          color: FlatColors.ink.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 15, color: FlatColors.ink),
              ],
            ),
          ),
        );
      },
    );
  }

  /// بيقول للطبقة العايمة فين حواف الكروت، بعد ما الشاشة تتقيس.
  ///
  /// The scroll listener calls this for every scroll notification, which is up
  /// to once a frame. Publishing a brand new list each time made the mascot
  /// re-target its next perch mid-flight and stutter while the page moved. So:
  /// at most ten times a second, and only when a perch actually moved. The
  /// mascot is flying, not being re-planned sixty times a second.
  int _perchStamp = 0;
  List<Offset> _perchLast = const <Offset>[];
  List<Rect> _avoidLast = const <Rect>[];

  /// فرفوش العايم مسموح في تاب الألعاب بس (ده تاب الهوم نفسه). أي تاب تاني
  /// (شلتي، ١٢٣٤، الترتيب، الكأس، أونلاين، بلوتوث) بيقفله.
  void _syncMascotScope() {
    // قرار عبود (١٦ ديسمبر): فرفوش في الرئيسية (الألعاب) وألعاب ١٢٣٤ بس.
    floatingMascotTabAllowed.value = _tab == 0 || _tab == 2;
  }

  void _publishPerches({bool force = false}) {
    _syncMascotScope();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - _perchStamp < 100) return;
    _perchStamp = now;
    if (_tab != 0) {
      if (MascotPerches.points.value.isNotEmpty) {
        MascotPerches.points.value = const <Offset>[];
        _perchLast = const <Offset>[];
      }
      return;
    }
    final pts = <Offset>[];
    for (final k in _perchKeys) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final top = box.localToGlobal(Offset(box.size.width / 2, 0));
      pts.add(top);
    }
    if (pts.isNotEmpty && !_samePerches(pts, _perchLast)) {
      _perchLast = pts;
      MascotPerches.points.value = pts;
    }
    final avoid = <Rect>[];
    // اسم كل لعبة تحت الكارت: الطير كان بيقف عليه ويغطيه. بنمنع الشريط
    // السفلي بتاع كل تايل، مش الكارت كله، عشان يفضل يقدر يقف على الحواف.
    for (final k in _perchKeys) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final tl = box.localToGlobal(Offset.zero);
      avoid.add(
        Rect.fromLTWH(tl.dx, tl.dy + box.size.height - 48, box.size.width, 48),
      );
    }
    for (final k in [
      _crewKey,
      _packsKey,
      _ctaKey,
      _headerKey,
      _sectionKey,
    ]) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final tl = box.localToGlobal(Offset.zero);
      avoid.add(tl & box.size);
    }
    // المناطق اللي بره الشاشة (كروت تحت السكرول) مش بتتحسب: الطير كان
    // بيعتبرها حاجب فيختفي وهو مش محتاج.
    final feedBox = _feedKey.currentContext?.findRenderObject() as RenderBox?;
    if (feedBox != null && feedBox.hasSize) {
      final viewport = feedBox.localToGlobal(Offset.zero) & feedBox.size;
      final visible = <Rect>[];
      for (final r in avoid) {
        final cut = r.intersect(viewport);
        if (cut.width > 1 && cut.height > 1) visible.add(cut);
      }
      avoid
        ..clear()
        ..addAll(visible);
    }
    if (avoid.isNotEmpty && !_sameRects(avoid, _avoidLast)) {
      _avoidLast = avoid;
      MascotPerches.avoid.value = avoid;
    }
  }

  static bool _samePerches(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).distance > 1.5) return false;
    }
    return true;
  }

  static bool _sameRects(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if ((a[i].topLeft - b[i].topLeft).distance > 1.5 ||
          (a[i].width - b[i].width).abs() > 1.5 ||
          (a[i].height - b[i].height).abs() > 1.5) {
        return false;
      }
    }
    return true;
  }

  Widget _buildHeader() {
    // الهيدر بقى نضيف: صورتك على اليمين، إعدادات على الشمال، والنص والكبسولتين
    // في النص. المتجر بيفتح من كبسولة العملات، والإحصائيات من البروفايل —
    // فمفيش أربع دواير بتاكل مساحة العنوان.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FlatRoundButton(
          onTap: () => _handleNavigation(const ProfileScreen()),
          child: CircleAvatar(
            radius: 18,
            backgroundColor: Colors.transparent,
            backgroundImage: AvatarService.providerFor(
              SettingsService.userAvatar,
            ),
            child: SettingsService.userAvatar == null
                ? Icon(Icons.person, size: 20, color: FlatColors.ink)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            children: [
              Text(
                'شِلَّة',
                style: FlatDecor.title(size: 30).copyWith(letterSpacing: -0.5),
              ),
              const SizedBox(height: 1),
              Text(
                SettingsService.userName.isEmpty
                    ? 'اختاروا لعبتكم وشغّلوا الدنيا'
                    : 'أهلاً يا ${SettingsService.userName}',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ds.caption(),
              ),
              const SizedBox(height: 8),
              // العملات (بتفتح المتجر) والسلسلة (بتفتح شاشتها) جنب بعض.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      PetCoinPill(
                        compact: true,
                        onTap: () => _handleNavigation(const StoreScreen()),
                      ),
                      if (!UnlockService.unlocked.value)
                        Positioned(
                          right: 2,
                          top: -2,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: FlatColors.playerRed,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: FlatColors.bg,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  StreakChip(
                    compact: true,
                    onTap: () => _handleNavigation(const StreakScreen()),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _FlatRoundButton(
          onTap: () => _handleNavigation(const SettingsScreen()),
          child: Icon(
            Icons.settings_rounded,
            color: FlatColors.ink,
            size: 20,
          ),
        ),
      ],
    );
  }

  /// Approved 2D character use: light welcome strip on the home feed.
  Widget _buildWelcomeFriends() {
    // Group scene of the 8 Shla characters, contained so no face is cropped.
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: AnimatedBuilder(
          animation: _scroll,
          builder: (context, child) {
            final dy = _scroll.hasClients
                ? (_scroll.offset * 0.16).clamp(0.0, 26.0)
                : 0.0;
            return Transform.translate(
              offset: Offset(0, dy),
              child: Transform.scale(scale: 1.08, child: child),
            );
          },
          child: Image.asset(
            // ثيم عنده صورة هيرو خاصة بياخدها؛ غير كده صورة الشلة الأصلية.
            ThemeArt.has(ThemeService.current.value.id)
                ? ThemeArt.path(ThemeService.current.value.id)
                : 'assets/avatars_2d/group.jpg',
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Widget _buildRandomCta(List<GameModel> games) {
    return GestureDetector(
      onTap: () => _handleNavigation(games[_rand.nextInt(games.length)].screen),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              FlatColors.day,
              Color.lerp(FlatColors.day, Colors.black, 0.22)!,
            ],
          ),
          borderRadius: BorderRadius.circular(Ds.rLg),
          boxShadow: Ds.raised,
        ),
        padding: const EdgeInsets.fromLTRB(Ds.s5, Ds.s4, Ds.s4, Ds.s4),
        child: Row(
          children: [
            // أيقونة مرسومة بدل الإيموجي: الشاشة الرئيسية مش مكان إيموجي.
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(Ds.rSm),
              ),
              child: const Icon(
                Icons.casino_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: Ds.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مش عارفين تلعبوا إيه؟',
                    style: flatCairo(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'دوس وهنختارلكوا لعبة عشوائية',
                    style: flatCairo(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Ds.s2),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }


  /// زرار بيت الحيوان العائم: دايرة صغيرة فيها الحيوان المختار.
  Widget _buildPetHouseTab() {
    return Semantics(
      button: true,
      label: 'بيت الحيوان',
      child: GestureDetector(
        key: const ValueKey<String>('pet_house_button'),
        onTap: () => _handleNavigation(const PetHouseScreen()),
        behavior: HitTestBehavior.opaque,
        // لازم يتقرا زرار مش شخصية واقفة: دايرة أصغر، الحيوان جواها بمسافة
        // حواليه، وحد وظل واضحين. الشخصية الحرة هي الطير العايم لوحده.
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            shape: BoxShape.circle,
            border: Border.all(color: FlatColors.border, width: 2.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipOval(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: FarfoushRig(size: 34, blink: false),
            ),
          ),
        ),
      ),
    );
  }

  /// The bottom navigation: one colour card per destination, built from a list
  /// so the bar holds however many sections the app has (six today, seven when
  /// the Bluetooth section lands) without cramming.
  Widget _buildBottomNav() {
    return ShlaBottomNav(
      current: _tab,
      onSelect: (index) {
        if (_tab == index) return;
        setState(() => _tab = index);
        _syncMascotScope();
      },
      destinations: const <ShlaNavDestination>[
        ShlaNavDestination(
          index: 0,
          label: 'الألعاب',
          icon: Icons.sports_esports_rounded,
        ),
        ShlaNavDestination(
          index: 5,
          label: 'أونلاين',
          icon: Icons.public_rounded,
        ),
        ShlaNavDestination(
          index: 6,
          label: 'بلوتوث',
          icon: Icons.bluetooth_rounded,
        ),
        ShlaNavDestination(index: 1, label: 'شلتي', icon: Icons.groups_rounded),
        ShlaNavDestination(
          index: 2,
          label: '1234',
          icon: Icons.smartphone_rounded,
        ),
        ShlaNavDestination(
          index: 4,
          label: 'الكأس',
          icon: Icons.emoji_events_rounded,
        ),
        ShlaNavDestination(
          index: 3,
          label: 'الترتيب',
          icon: Icons.leaderboard_rounded,
        ),
      ],
    );
  }
}

/// سطر الباكات تحت كارت اللعبة: ارتفاعه ثابت لكل الألعاب، سطر واحد
/// مبيقفش سطرين، وبيودّي لباكات اللعبة دي في صفحة الباكات.
class _GamePackLine extends StatelessWidget {
  final String gameTitle;
  final int count;

  const _GamePackLine({required this.gameTitle, required this.count});

  static String _ar(int n) => n.toString().split('').map((c) {
        final d = int.tryParse(c);
        return d == null ? c : '٠١٢٣٤٥٦٧٨٩'[d];
      }).join();

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PacksScreen(initialGameTitle: gameTitle),
        ),
      ),
      child: Container(
        width: double.infinity,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: FlatColors.ink.withValues(alpha: 0.18),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.grid_view_rounded,
              size: 10,
              color: FlatColors.ink.withValues(alpha: 0.55),
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                count == 1 ? 'باك واحد' : '${_ar(count)} باكات',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: flatCairo(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink.withValues(alpha: 0.85),
                ),
              ),
            ),
            const SizedBox(width: 1),
            Icon(
              Icons.chevron_left_rounded,
              size: 13,
              color: FlatColors.ink.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Flat white circular chrome button (plain border, no glow).
class _FlatRoundButton extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  const _FlatRoundButton({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: FlatColors.tileWhite,
          border: Border.all(color: FlatColors.border, width: 2),
        ),
        child: Center(child: child),
      ),
    );
  }
}

/// Flat pastel tile: solid color, big emoji "character", plain white title,
/// tiny flat tag when the game is new (WePlay home pattern).
class _FlatGameTile extends StatelessWidget {
  final GameModel game;
  final String emoji;
  final String? art;
  final Color color;
  final VoidCallback onTap;

  const _FlatGameTile({
    super.key,
    required this.game,
    required this.emoji,
    required this.art,
    required this.color,
    required this.onTap,
  });

  /// لون أغمق للشفة السفلية: الكارت يبان قطعة بترمي ظل، مش مستطيل ملون.
  Color get _lip {
    final h = HSLColor.fromColor(color);
    return h.withLightness((h.lightness - 0.16).clamp(0.0, 1.0)).toColor();
  }

  Widget _illustratedTile() {
    // شكل التايل بيتبع الثيم زي أي كارت تاني (FlatDecor.card)، والظل الراكد
    // بتاع الديزاين سيستم فوق ظل الثيم.
    final card = FlatDecor.card(radius: Ds.rLg);
    return Container(
      decoration: card.copyWith(
        color: color,
        boxShadow: [...?card.boxShadow, ...Ds.rest],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Hero(
              tag: 'cover_${game.title}',
              child: Image.asset(art!, fit: BoxFit.cover),
            ),
          ),
          // جزيئات الثيم فوق الغلاف نفسه: الكارت في الهوم بيبقى حي زي الإنترو.
          const Positioned.fill(child: ThemeFxLayer(count: 16, scale: 1.7)),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      game.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: FlatDecor.title(size: 13),
                    ),
                  ),
                  // Badge lives inside the title pill: the artwork's safe
                  // zone (faces, focal crop) is never covered.
                  if (game.badge != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: FlatDecor.tag(),
                      child: Text(game.badge!, style: FlatDecor.body(size: 10)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // اللمس بيتعالج في PressScale اللي حوالين التايل. لو حطينا GestureDetector
    // هنا كمان، اللي جوه بيكسب الـarena وبياكل الدوسة، والتايل ما بيفتحش.
    if (art != null) {
      return _illustratedTile()
          .animate()
          .fadeIn(duration: 300.ms)
          .scale(begin: const Offset(0.96, 0.96), duration: 300.ms);
    }
    return Container(
            decoration: FlatDecor.tile(color),
            padding: const EdgeInsets.all(12),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(emoji, style: const TextStyle(fontSize: 48)),
                      const SizedBox(height: 8),
                      Text(
                        game.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FlatDecor.title(size: 16, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                if (game.badge != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: FlatDecor.tag(),
                      child: Text(game.badge!, style: FlatDecor.body(size: 11)),
                    ),
                  ),
              ],
          ),
        ).animate()
        .fadeIn(duration: 300.ms)
        .scale(begin: const Offset(0.96, 0.96), duration: 300.ms);
  }
}

/// كارت «تابع من حيث وقفت»: بيظهر بس لما يكون فيه ماتش محفوظ فعلاً.
/// الضغط بيفتح نفس اللعبة، واللعبة بترجع حالتها من ResumeService.
class _ResumeCard extends StatelessWidget {
  const _ResumeCard();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ResumeService.instance,
      builder: (context, _) {
        final resume = ResumeService.instance;
        final title = resume.latestGame;
        if (title == null) return const SizedBox.shrink();
        final p = ThemeService.palette;
        final at = resume.latestAt;
        final when = at == null
            ? ''
            : (DateTime.now().difference(at).inMinutes < 60
                  ? 'من شوية'
                  : 'من ${DateTime.now().difference(at).inHours} ساعة');
        return Padding(
          padding: const EdgeInsets.only(bottom: Ds.s3),
          child: GestureDetector(
            onTap: () {
              AudioService.playClick();
              for (final g in GameRegistry.games) {
                if (g.title == title) {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => g.screen),
                  );
                  return;
                }
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.accent, width: 1.8),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: p.isDark ? 0.3 : 0.16),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: p.accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'تابع من حيث وقفت',
                          style: flatCairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: p.ink.withValues(alpha: 0.55),
                          ),
                        ),
                        Text(
                          title,
                          textDirection: TextDirection.rtl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: flatCairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (when.isNotEmpty)
                    Text(
                      when,
                      style: flatCairo(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: p.ink.withValues(alpha: 0.45),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
