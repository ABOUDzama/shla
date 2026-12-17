import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/game_intro_widget.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/audio_service.dart';

/// أندر كافر (Undercover): word social-deduction, pass-and-play.
/// Rules grounded in the official Undercover rules (yanstarstudio.com):
/// - Civilians (majority) share one secret word; Undercovers get a slightly
///   different word; Mr. White gets no word at all.
/// - Everyone describes their word aloud in turn, players discuss, then vote
///   to oust one player per round.
/// - An ousted Mr. White gets one chance to guess the Civilians' word; a
///   correct guess wins immediately.
/// - Civilians win by ousting all Undercovers and Mr. Whites; the
///   Infiltrators win when only 1 Civilian remains.
/// - Official scoring: winning Civilians +2, Mr. White +6, Undercover +10.
class UndercoverGame extends StatefulWidget {
  const UndercoverGame({super.key, this.seed = 11});

  /// Deterministic seed for tests.
  final int seed;

  static const String civilian = 'civilian';
  static const String undercover = 'undercover';
  static const String mrWhite = 'mrwhite';

  /// Similar-but-different word pairs (Civilian word, Undercover word).
  /// Original Egyptian-Arabic content.
  static const List<List<String>> wordPairs = [
    ['قهوة', 'شاي'],
    ['كشري', 'فول وطعمية'],
    ['شاطئ', 'حمام سباحة'],
    ['سينما', 'مسرح'],
    ['جيم', 'نادي'],
    ['دراجة', 'سكوتر'],
    ['موبايل', 'تابلت'],
    ['بيتزا', 'برجر'],
    ['قطة', 'كلب'],
    ['شتاء', 'صيف'],
    ['دكتور', 'مهندس'],
    ['فرح', 'خطوبة'],
    ['حضانة', 'ابتدائي'],
    ['طيارة', 'قطار'],
    ['كورة قدم', 'كورة سلة'],
    ['شقة', 'فيلا'],
    // Word pack 2: 16 more confusable pairs
    ['توك توك', 'عجلة'],
    ['كبدة', 'سجق'],
    ['ملوخية', 'سبانخ'],
    ['حواوشي', 'فطير'],
    ['عصير برتقال', 'عصير مانجو'],
    ['كابتشينو', 'نسكافيه'],
    ['شيبسي', 'بطاطس محمرة'],
    ['كيك', 'جاتوه'],
    ['كحك', 'بسكوت'],
    ['جبنة رومي', 'جبنة شيدر'],
    ['لابتوب', 'كمبيوتر مكتبي'],
    ['سناب شات', 'تيك توك'],
    ['واتساب', 'تليجرام'],
    ['محاضرة', 'سكشن'],
    ['نجم', 'كوكب'],
    ['مطر', 'سحاب'],
    ['آيس كريم', 'كنافة'],
    ['فيسبوك', 'انستجرام'], ['مترو', 'أتوبيس'],
    ['مكرونة بالبشاميل', 'فطيرة'],
    ['مدرسة', 'جامعة'],
    ['طبيب أسنان', 'صيدلي'],
    ['تليفون', 'كمبيوتر'],
    ['مطعم', 'كافيه'],
    ['عيد', 'عزومة'],
    ['ملعب', 'صالة جيم'],
    ['بحر', 'نهر'],
    ['شمس', 'قمر'],
    ['قلم', 'قلم رصاص'],
    ['كتاب', 'مجلة'],
    ['عربية', 'موتوسيكل'],
    ['مطار', 'محطة قطار'],
    ['مغسلة', 'مطبخ'],
    ['شغل', 'مذاكرة'],
    ['نوم', 'قيلولة'],
    ['قهوة تركي', 'شاي أخضر'],
    ['مكيف', 'مروحة'],
    ['شبشب', 'جزمة'],
    ['نظارة', 'عدسة'],
    ['مفتاح', 'قفل'],
    ['شنطة', 'كرتونة'],
    ['ساعة', 'منبه'],
    ['شامبو', 'صابون'],
    ['مكرونة', 'رز'],
    ['بطيخ', 'شمام'],
    ['مانجا', 'خوخ'],
    ['عسل', 'مربى'],
    ['مقرمشات', 'بونبون'],
    ['فيلم', 'مسلسل'],
    ['أغنية', 'قصيدة'],
    ['فول', 'طعمية'],
    ['معلم', 'مدير'],
    ['جيران', 'أهل'],
  ];

  /// Conservative Arabic normalization for Mr. White's free-text guess:
  /// trim + collapse whitespace, alef/hamza variants -> bare alef,
  /// alef maqsura -> yaa, taa marbuta -> haa, strip tatweel and harakat.
  static String normalizeGuess(String input) {
    var t = input.trim();
    t = t.replaceAll(RegExp(r'\s+'), ' ');
    t = t
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا');
    t = t.replaceAll('ى', 'ي');
    t = t.replaceAll('ة', 'ه');
    t = t.replaceAll('ـ', ''); // tatweel
    t = t.replaceAll(RegExp(r'[\u064B-\u0652]'), ''); // harakat
    return t;
  }

  /// Role list for [playerCount] players, shuffled with [rng].
  /// Official setup guidance: at least 1 Undercover or 1 Mr. White; we scale
  /// infiltrators with group size.
  static List<String> rolesFor(int playerCount, Random rng) {
    int uc;
    int mw;
    if (playerCount <= 5) {
      uc = 1;
      mw = 0;
    } else if (playerCount <= 8) {
      uc = 1;
      mw = 1;
    } else {
      uc = 2;
      mw = 1;
    }
    final roles = <String>[
      for (var i = 0; i < uc; i++) undercover,
      for (var i = 0; i < mw; i++) mrWhite,
      for (var i = 0; i < playerCount - uc - mw; i++) civilian,
    ];
    roles.shuffle(rng);
    return roles;
  }

  /// Official win check. Returns 'civilians', 'infiltrators', or null.
  static String? winner(Map<String, String> roles, Set<String> ousted) {
    var civAlive = 0;
    var infilAlive = 0;
    roles.forEach((name, role) {
      if (ousted.contains(name)) return;
      if (role == civilian) {
        civAlive++;
      } else {
        infilAlive++;
      }
    });
    if (infilAlive == 0) return 'civilians';
    if (civAlive <= 1) return 'infiltrators';
    return null;
  }

  /// Official scoring applied on a win. Mr. White word-crack win scores +6
  /// to Mr. White alone.
  static Map<String, int> scoreWin(
    Map<String, int> scores,
    Map<String, String> roles, {
    required String winnerSide,
    String? mrWhiteCracker,
  }) {
    final next = Map<String, int>.from(scores);
    if (mrWhiteCracker != null) {
      next[mrWhiteCracker] = (next[mrWhiteCracker] ?? 0) + 6;
      return next;
    }
    roles.forEach((name, role) {
      if (winnerSide == 'civilians' && role == civilian) {
        next[name] = (next[name] ?? 0) + 2;
      } else if (winnerSide == 'infiltrators') {
        if (role == undercover) next[name] = (next[name] ?? 0) + 10;
        if (role == mrWhite) next[name] = (next[name] ?? 0) + 6;
      }
    });
    return next;
  }

  @override
  State<UndercoverGame> createState() => _UndercoverGameState();
}

class _UndercoverGameState extends State<UndercoverGame> {
  late final Random _rng = Random(widget.seed);
  bool _showIntro = true;
  bool _started = false;

  List<String> _names = [];
  Map<String, int> _scores = {};
  Map<String, String> _roles = {};
  final Set<String> _ousted = {};
  String? _civWord;
  String? _ucWord;
  final Set<int> _usedPairs = {};

  // إعدادات الأدوار (بتتظبط قبل التوزيع).
  int _ucCount = 1;
  int _mwCount = 0;
  bool _showOrder = false;
  late List<String> _speakOrder;

  // Deal phase (pass-and-play private reveal).
  int _dealIndex = 0;
  bool _cardRevealed = false;

  // Voting phase (pass-and-play secret ballot).
  int _voteIndex = 0;
  final Map<String, String> _votes = {};

  String? _oustedName;
  bool _mrWhiteGuessing = false;
  final TextEditingController _guessController = TextEditingController();
  String? _winnerSide;
  String? _mrWhiteCracker;

  List<String> get _alive =>
      _names.where((n) => !_ousted.contains(n)).toList(growable: false);

  /// أدوار اللعبة على حسب اختيار الشلة: عدد الأندر كافر ومستر وايت.
  List<String> _rolesForConfig(int playerCount) {
    final mw = _mwCount.clamp(0, playerCount - 2);
    final uc = _ucCount.clamp(1, playerCount - mw - 1);
    final roles = <String>[
      for (var i = 0; i < uc; i++) UndercoverGame.undercover,
      for (var i = 0; i < mw; i++) UndercoverGame.mrWhite,
      for (var i = 0; i < playerCount - uc - mw; i++) UndercoverGame.civilian,
    ];
    roles.shuffle(_rng);
    return roles;
  }

  void _start(List<String> names) {
    final roles = _rolesForConfig(names.length);
    final available = <int>[
      for (var i = 0; i < UndercoverGame.wordPairs.length; i++)
        if (!_usedPairs.contains(i)) i,
    ];
    final pairIndex = available[_rng.nextInt(available.length)];
    _usedPairs.add(pairIndex);
    final pair = UndercoverGame.wordPairs[pairIndex];
    setState(() {
      _names = names;
      _scores = {for (final n in names) n: 0};
      _roles = {for (var i = 0; i < names.length; i++) names[i]: roles[i]};
      _civWord = pair[0];
      _ucWord = pair[1];
      _ousted.clear();
      _dealIndex = 0;
      _cardRevealed = false;
      _voteIndex = 0;
      _votes.clear();
      _oustedName = null;
      _mrWhiteGuessing = false;
      _winnerSide = null;
      _mrWhiteCracker = null;
      _started = true;
    });
  }

  void _beginOrder() {
    setState(() {
      _dealIndex = _alive.length; // closes the deal phase
      _speakOrder = List<String>.from(_alive)..shuffle(_rng);
      _showOrder = true;
    });
  }

  void _beginVoting() {
    setState(() {
      _showOrder = false;
      _voteIndex = 0;
      _votes.clear();
    });
  }

  void _castVote(String votee) {
    AudioService.playClick();
    _votes[_alive[_voteIndex]] = votee;
    if (_voteIndex + 1 < _alive.length) {
      setState(() => _voteIndex++);
    } else {
      _tally();
    }
  }

  void _tally() {
    final counts = <String, int>{};
    for (final v in _votes.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    final top = counts.values.fold(0, max);
    final tied = counts.keys.where((n) => counts[n] == top).toList();
    final ousted = tied[_rng.nextInt(tied.length)];
    setState(() {
      _ousted.add(ousted);
      _oustedName = ousted;
      _mrWhiteGuessing = _roles[ousted] == UndercoverGame.mrWhite;
      if (!_mrWhiteGuessing) {
        _winnerSide = UndercoverGame.winner(_roles, _ousted);
        if (_winnerSide != null) _applyWin();
      }
    });
  }

  void _mrWhiteGuess(String word) {
    setState(() {
      if (UndercoverGame.normalizeGuess(word) ==
          UndercoverGame.normalizeGuess(_civWord!)) {
        _winnerSide = 'mrwhite';
        _mrWhiteCracker = _oustedName;
        _applyWin();
      } else {
        _mrWhiteGuessing = false;
        _winnerSide = UndercoverGame.winner(_roles, _ousted);
        if (_winnerSide != null) _applyWin();
      }
    });
  }

  void _applyWin() {
    AudioService.playWinVoice();
    final next = UndercoverGame.scoreWin(
      _scores,
      _roles,
      winnerSide: _winnerSide!,
      mrWhiteCracker: _mrWhiteCracker,
    );
    _scores = next;
  }

  void _nextRound() {
    // Words and roles stay the same all game (official rules); only the
    // ousted player leaves, so we go straight to the next vote.
    AudioService.playClick();
    setState(() {
      _oustedName = null;
      _votes.clear();
      _voteIndex = 0;
    });
  }

  String _roleText(String role) {
    switch (role) {
      case UndercoverGame.undercover:
        return 'أندر كافر 🥷';
      case UndercoverGame.mrWhite:
        return 'مستر وايت 👤';
      default:
        return 'من المدنيين 🧑';
    }
  }

  @override
  void dispose() {
    _guessController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'أندر كافر',
        backgroundColor: FunkyColors.violet,
        showAi: false,
        body: GameIntroWidget(
          title: 'أندر كافر',
          icon: '🥷',
          description:
              'المدنيين معاهم كلمة سر واحدة، الأندر كافر معاه كلمة شبهها، ومستر وايت ممعاهوش حاجة! اوصفوا كلمتكم من غير ما تحرقوها، وصوّتوا تطردوا المتسللين. المدنيين يكسبوا لو طردوهم كلهم. على قواعد اللعبة الأصلية، بس التصويت عندنا سري بالتناوب على الموبايل والتعادل بيتحسم عشوائيًا.',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: 'أندر كافر',
        minPlayers: 4,
        onStartGame: (ctx, selected) => _startWithConfig(ctx, selected),
      );
    }

    if (_showOrder) return _buildOrder();

    if (_winnerSide != null) return _buildWin();

    if (_mrWhiteGuessing) return _buildMrWhiteGuess();

    if (_oustedName != null) return _buildOusted();

    return OfflineGameScaffold(
      title: 'أندر كافر',
      backgroundColor: FunkyColors.violet,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: _dealIndex < _alive.length
            ? _buildDeal()
            : _voteIndex < _alive.length
            ? _buildVote()
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildDeal() {
    final name = _alive[_dealIndex];
    final role = _roles[name]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'توزيع الأدوار 🤫',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: Container(
            decoration: FlatDecor.card(radius: 26),
            child: Center(
              child: _cardRevealed
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: flatCairo(
                              fontSize: 18,
                              color: FlatColors.ink.withValues(alpha: 0.75),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (role == UndercoverGame.mrWhite)
                            Text(
                              'مفيش كلمة ليك 😶\nإنت مستر وايت.. اتفرج وخمّن!',
                              textAlign: TextAlign.center,
                              style:
                                  flatCairo(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: FlatColors.ink,
                                  ).copyWith(
                                    fontFamilyFallback: const [
                                      'Noto Color Emoji',
                                    ],
                                  ),
                            )
                          else
                            Text(
                              role == UndercoverGame.civilian
                                  ? _civWord!
                                  : _ucWord!,
                              textAlign: TextAlign.center,
                              style: flatCairo(
                                fontSize: 40,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.ink,
                              ),
                            ).animate().scale(duration: 300.ms),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('🤫', style: TextStyle(fontSize: 56)),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: FunkyButton(
                            label: 'شوف كلمتك يا $name',
                            accent: FlatColors.tilePastels[0],
                            icon: Icons.visibility_rounded,
                            onPressed: () =>
                                setState(() => _cardRevealed = true),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'بس $name اللي يشوف!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: flatCairo(
                            fontSize: 13,
                            color: FlatColors.ink.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        FunkyButton(
          label: _cardRevealed
              ? (_dealIndex + 1 < _alive.length
                    ? 'اللاعب اللي بعده'
                    : 'ابدأ الوصف')
              : 'استنى.. متبصش 👀',
          accent: _cardRevealed
              ? FlatColors.tilePastels[2]
              : FlatColors.tilePastels[3],
          icon: _cardRevealed ? Icons.arrow_forward_rounded : Icons.block,
          onPressed: _cardRevealed
              ? () {
                  if (_dealIndex + 1 < _alive.length) {
                    setState(() {
                      _dealIndex++;
                      _cardRevealed = false;
                    });
                  } else {
                    _beginOrder();
                  }
                }
              : null,
        ),
      ],
    );
  }

  Widget _buildVote() {
    final voter = _alive[_voteIndex];
    final others = _alive.where((n) => n != voter).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'التصويت ⚖️',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.7),
          ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
        ),
        const SizedBox(height: 4),
        Text(
          'يا $voter، مين أكتر واحد مشكوك فيه؟',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ListView.separated(
            itemCount: others.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final candidate = others[i];
              return GestureDetector(
                onTap: () => _castVote(candidate),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: FlatDecor.card(radius: 20),
                  child: Text(
                    candidate,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildOusted() {
    final role = _roles[_oustedName]!;
    return OfflineGameScaffold(
      title: 'أندر كافر',
      backgroundColor: FunkyColors.coral,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'اتصوّت عليه! ⚖️',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 16,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
            ),
            const SizedBox(height: 12),
            Text(
              _oustedName!,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: flatCairo(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ).animate().scale(duration: 300.ms),
            const SizedBox(height: 8),
            Text(
              'كان ${_roleTextWithRole(role)}',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 32),
            FunkyButton(
              label: 'كمّلوا',
              accent: FlatColors.tilePastels[4],
              icon: Icons.arrow_forward_rounded,
              onPressed: () {
                if (_winnerSide == null) _nextRound();
              },
            ),
          ],
        ),
      ),
    );
  }

  String _roleTextWithRole(String role) => _roleText(role);

  /// شاشة إعداد الأدوار: الشلة تختار عايزة أندر كافر ولا لأ، وماستر وايت
  /// ولا لأ، وعددهم — قبل ما الكروت تتوزع.
  Future<void> _startWithConfig(BuildContext ctx, List<String> names) async {
    var uc = 1;
    var mw = names.length >= 6 ? 1 : 0;
    final maxUc = names.length - 2;
    final go = await showModalBottomSheet<bool>(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: FlatColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          Widget stepper(
            String label,
            int value,
            int min,
            int max,
            ValueChanged<int> onChanged,
          ) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: flatCairo(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('uc_minus_$label'),
                    onPressed: value > min ? () => onChanged(value - 1) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    '$value',
                    style: flatCairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  IconButton(
                    key: Key('uc_plus_$label'),
                    onPressed: value < max ? () => onChanged(value + 1) : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'مين المتسللين؟',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${names.length} لاعبين. اختاروا عدد الأندر كافر ومستر وايت '
                    'قبل التوزيع.',
                    textAlign: TextAlign.center,
                    style: flatCairo(fontSize: 13, color: FlatColors.ink),
                  ),
                  const SizedBox(height: 8),
                  stepper(
                    'أندر كافر 🥷',
                    uc,
                    1,
                    maxUc,
                    (v) => setSheet(() => uc = v),
                  ),
                  stepper(
                    'مستر وايت 🤍',
                    mw,
                    0,
                    2,
                    (v) => setSheet(() => mw = v),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'المدنيين: ${names.length - uc - mw}',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: FlatColors.ink.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const Key('uc_config_start'),
                    onPressed: () {
                      if (names.length - uc - mw < 2) return;
                      setState(() {
                        _ucCount = uc;
                        _mwCount = mw;
                      });
                      Navigator.of(sheetCtx).pop(true);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: FunkyColors.violet,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'وزّع الكروت',
                      style: flatCairo(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (go == true && mounted) _start(names);
  }

  /// ترتيب الكلام: مين أول واحد يقول كلمة عن كلمته، ومين بعده، لحد آخر واحد.
  Widget _buildOrder() {
    return OfflineGameScaffold(
      title: 'أندر كافر',
      backgroundColor: FunkyColors.violet,
      showAi: false,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'دور الكلام',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'كل واحد يقول كلمة واحدة تصف كلمته، بالترتيب ده. '
              'ممنوع تقول الكلمة نفسها أو حاجة تحرقها.',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 14, color: FlatColors.ink),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < _speakOrder.length; i++)
              Container(
                key: Key('uc_order_$i'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: FlatColors.border),
                ),
                child: Row(
                  children: [
                    Text(
                      '${i + 1}',
                      style: flatCairo(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: FunkyColors.violet,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _speakOrder[i],
                      style: flatCairo(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                    const Spacer(),
                    if (i == 0)
                      Text(
                        'يبدأ',
                        style: flatCairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: FlatColors.mintDark,
                        ),
                      )
                    else if (i == _speakOrder.length - 1)
                      Text(
                        'يقفل',
                        style: flatCairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: FlatColors.ink.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('uc_order_vote'),
              onPressed: _beginVoting,
              style: FilledButton.styleFrom(
                backgroundColor: FunkyColors.violet,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                'خلصنا الكلام — نبدأ التصويت',
                style: flatCairo(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMrWhiteGuess() {
    return OfflineGameScaffold(
      title: 'أندر كافر',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Text(
              'مستر وايت انكشف! 👤',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
            ),
            const SizedBox(height: 8),
            Text(
              'لو خمّن كلمة المدنيين يكسب فورًا.. اكتب تخمينك:',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 15,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _guessController,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: FlatColors.ink,
              ),
              decoration: InputDecoration(
                hintText: 'كلمة المدنيين...',
                hintStyle: flatCairo(
                  color: FlatColors.ink.withValues(alpha: 0.7),
                ),
                filled: true,
                fillColor: FlatColors.bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: _mrWhiteGuess,
            ),
            const SizedBox(height: 16),
            FunkyButton(
              label: 'خمّن!',
              accent: FlatColors.tilePastels[4],
              icon: Icons.check_rounded,
              onPressed: () => _mrWhiteGuess(_guessController.text),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWin() {
    final title = _mrWhiteCracker != null
        ? 'مستر وايت خمّن الكلمة! 👤'
        : _winnerSide == 'civilians'
        ? 'المدنيون كسبوا! 🎉'
        : 'المتسللون كسبوا! 🥷';
    final sorted = _scores.keys.toList()
      ..sort((a, b) => _scores[b]!.compareTo(_scores[a]!));
    return OfflineGameScaffold(
      title: 'أندر كافر',
      backgroundColor: FunkyColors.mint,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
            ),
            const SizedBox(height: 8),
            Text(
              'كلمة المدنيين كانت: $_civWord',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 15,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 20),
            for (final n in sorted)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '$n (${_roleText(_roles[n]!)}): ${_scores[n]}',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 16,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FunkyButton(
              label: 'العب تاني',
              accent: FlatColors.tilePastels[2],
              icon: Icons.refresh_rounded,
              onPressed: () => setState(() {
                _started = false;
                _showIntro = true;
              }),
            ),
          ],
        ),
      ),
    );
  }
}
