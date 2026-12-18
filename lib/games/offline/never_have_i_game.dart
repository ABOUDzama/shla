import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../widgets/game_intro_widget.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/pool_deck.dart';
import '../../services/raw_data_manager.dart';

/// أنا عمري ما (Never Have I Ever): اعترافات سرّية.
///
/// كل جملة الموبايل بيلف على اللاعبين، وكل واحد بيجاوب في سرّه «عملتها» أو
/// «معملتهاش» من غير ما حد يشوف. بعد آخر واحد التطبيق بيكشف الكونت والأسماء
/// اللي عملتها، وكل اعتراف بنقطة. السرية هي اللي بتخلي اللعبة ليها طعم —
/// مفيش حد بيتكسف قدام الشلة.
class NeverHaveIGame extends StatefulWidget {
  const NeverHaveIGame({super.key, this.seed});

  /// Optional deterministic seed (tests pass one); null shuffles randomly.
  final int? seed;

  static const List<String> statements = [
    'أنا عمري ما كدبت على ماما في حاجة كبيرة',
    'أنا عمري ما نمت في المحاضرة',
    'أنا عمري ما عملت سناب وأنا بسوق',
    'أنا عمري ما وقعت من الفرح',
    'أنا عمري ما بعت رسالة للشخص الغلط',
    'أنا عمري ما فضلت صاحي لحد الفجر ألعب',
    'أنا عمري ما كلت حاجة وقعت على الأرض',
    'أنا عمري ما اتخطفت من فيلم رعب',
    'أنا عمري ما غنيت في الحمام بصوت عالي',
    'أنا عمري ما نسيت عيد ميلاد صاحبي',
    'أنا عمري ما عملت نفسي نايم عشان مكالمة',
    'أنا عمري ما ضحكت في موقف ممنوع الضحك',
    'أنا عمري ما خدت صورة لأكلي قبل ما آكله',
    'أنا عمري ما رجعت من نص الطريق عشان نسيت حاجة',
    'أنا عمري ما اتكلمت مع نفسي بصوت عالي',
    'أنا عمري ما بحثت عن اسمي على جوجل',
    'أنا عمري ما حفظت أغنية مش من جيلي',
    'أنا عمري ما لعبت لعبة ورق على القهوة',
    'أنا عمري ما عيطت على فيلم',
    'أنا عمري ما قلت "وصلت" وأنا لسه في البيت',
    'أنا عمري ما رقصت وأنا لوحدي',
    'أنا عمري ما اتصورت أكتر من ٢٠ مرة في يوم واحد',
    'أنا عمري ما نسيت شاحن الموبايل في سفر',
    'أنا عمري ما حلمت إني بقع',
    'أنا عمري ما قلت رأيي وبعدين غيرته عشان خاطر حد',
    'أنا عمري ما عملت نفسي مشغول عشان أهرب من طلب',
    'أنا عمري ما قفلت التليفون في وش حد',
    'أنا عمري ما سافرت من غير ما أقول لحد',
    'أنا عمري ما صرفت كل فلوس الشهر في أول أسبوع',
    'أنا عمري ما كدبت في انترفيو',
    'أنا عمري ما خبيت حاجة عن أصحابي',
    'أنا عمري ما ندمت على رسالة بعتها',
    'أنا عمري ما اتأخرت على معاد مهم',
    'أنا عمري ما عملت لايك على صورة قديمة لحد',
    'أنا عمري ما قلت بحبك وأنا مش قاصدها',
    'أنا عمري ما قعدت أصيح على فيلم',
    'أنا عمري ما كسرت حاجة وسكتت',
    'أنا عمري ما اتخانقت مع حد في الشارع',
    'أنا عمري ما اتبعتلي فلوس بالغلط ورجّعتها',
    'أنا عمري ما نمت في السينما',
    'أنا عمري ما سبت شغلة في النص',
    'أنا عمري ما زوّرت إجابة في امتحان',
    'أنا عمري ما خدت حاجة من غير ما أسأل',
    'أنا عمري ما وعدت حد بحاجة وعملت غيرها',
    'أنا عمري ما اتكلمت في ضهر حد',
    'أنا عمري ما سافرت لوحدي',
    'أنا عمري ما جربت أطبخ حاجة جديدة',
    'أنا عمري ما نزلت مشوار ٣ ساعات على الفاضي',
    'أنا عمري ما نسيت عيد ميلاد حد قريب',
    'أنا عمري ما خسرت صاحب على حاجة تافهة',
    'أنا عمري ما حلفت وأنا عارف إني غلط',
    'أنا عمري ما اتظاهرت إني فاهم وأنا مش فاهم',
    'أنا عمري ما رجعت من نص الطريق',
    'أنا عمري ما قلت لحد إنه غلط قدام الناس',
    'أنا عمري ما اتعلمت حاجة من فيديو على النت',
    'أنا عمري ما شلت هم حد قبل ما يشيل همه',
    'أنا عمري ما قعدت لوحدي يوم كامل من غير تليفون',
    'أنا عمري ما عملت خير وقلت لحد',
    'أنا عمري ما خفت أقول الحقيقة',
  ];

  /// لو المستخدم اختار باك من صفحة الباكات، الجمل بتيجي منه؛ غير كده
  /// بترجع للقايمة الأصلية اللي جوه التطبيق.
  static List<String> get statementsForGame {
    final chosen = RawDataManager.chosenPackItems('never_have_i');
    if (chosen == null) return statements;
    final out = <String>[];
    for (final it in chosen) {
      final t = (it['text'] ?? it['statement'] ?? it['question'] ?? it['word'])
          ?.toString()
          .trim();
      if (t != null && t.isNotEmpty) out.add(t);
    }
    return out.isEmpty ? statements : out;
  }

  /// Order of statement indices for a session: shuffled, no repeats.
  static List<int> shuffledOrder(Random rng) {
    final list = statementsForGame;
    final order = List.generate(list.length, (i) => i)..shuffle(rng);
    return order;
  }

  @override
  State<NeverHaveIGame> createState() => _NeverHaveIGameState();
}

enum _Phase { handover, answer, reveal }

class _NeverHaveIGameState extends State<NeverHaveIGame> {
  late final Random _rng = widget.seed != null
      ? Random(widget.seed!)
      : Random();
  bool _showIntro = true;
  bool _started = false;

  List<String> _names = [];

  /// الجمل المستخدمة في الجولة: الباك المختار أو القايمة الأصلية.
  List<String> _statements = NeverHaveIGame.statements;
  late List<int> _order;
  Map<String, int> _confessions = {};
  int _statement = 0;
  String _roundId = '';

  _Phase _phase = _Phase.handover;

  /// إجابة كل لاعب على الجملة الحالية — سرّية لحد الكشف.
  final Map<String, bool> _answers = {};
  int _passIndex = 0;

  /// جملة واحدة لكل لاعب في الماتش — خطوات أقل من ٣ لفّات كاملة.
  int get _maxStatements => _names.length;

  String get _currentPassPlayer => _names[_passIndex];

  void _start(List<String> names) {
    setState(() {
      _names = names;
      _order = PoolDeck(
        key: 'never_have_i.statements',
        size: _statements.length,
        random: _rng,
      ).takeOrder(_statements.length);
      _confessions = {for (final n in names) n: 0};
      _answers.clear();
      _passIndex = 0;
      _statement = 0;
      _phase = _Phase.handover;
      _started = true;
      _roundId = ResultsService.newRoundId();
    });
  }

  void _answer(bool did) {
    setState(() {
      _answers[_currentPassPlayer] = did;
      if (_passIndex + 1 < _names.length) {
        _passIndex++;
        _phase = _Phase.handover;
        AudioService.playClick();
      } else {
        for (final e in _answers.entries) {
          if (e.value) {
            _confessions[e.key] = (_confessions[e.key] ?? 0) + 1;
          }
        }
        _phase = _Phase.reveal;
        AudioService.playWinVoice();
      }
    });
  }

  void _nextStatement() {
    AudioService.playClick();
    setState(() {
      _statement++;
      _answers.clear();
      _passIndex = 0;
      _phase = _Phase.handover;
    });
  }

  List<String> get _didIt =>
      _names.where((n) => _answers[n] == true).toList(growable: false);

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'أنا عمري ما',
        backgroundColor: FunkyColors.pink,
        showAi: false,
        body: GameIntroWidget(
          title: 'أنا عمري ما',
          icon: '✋',
          description:
              'الاعترافات بقت سرّية: الجملة بتتقرا بصوت عالي، والموبايل بيلف وكل واحد يجاوب في سرّه «عملتها» ولا «معملتهاش» ومحدش شايف. لما الكل يخلص، التطبيق يكشف كام واحد عملها ومين هو — وكل اعتراف بنقطة خبث. مفيش حد بيخسر، اللي عايش حياته صح هو اللي بيكسب. ✋',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: 'أنا عمري ما',
        minPlayers: 2,
        onStartGame: (ctx, selected) => _start(selected),
      );
    }

    if (_statement >= _maxStatements || _statement >= _order.length) {
      return _buildEnd();
    }

    return switch (_phase) {
      _Phase.handover => _buildHandover(),
      _Phase.answer => _buildAnswer(),
      _Phase.reveal => _buildReveal(),
    };
  }

  Widget _buildHandover() {
    final name = _currentPassPlayer;
    return OfflineGameScaffold(
      title: 'أنا عمري ما',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.phone_iphone_rounded, size: 46),
                const SizedBox(height: 10),
                Text(
                  'سلّم الموبايل لـ $name',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'الجملة ${_statement + 1} من $_maxStatements — جاوب في سرّك، محدش هيشوف إجابتك',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 13,
                    color: FlatColors.ink.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: 230,
                  child: FunkyButton(
                    key: const Key('nhi_ready'),
                    label: 'أنا $name، يلا',
                    accent: FlatColors.tilePastels[5],
                    icon: Icons.visibility_off_rounded,
                    onPressed: () => setState(() => _phase = _Phase.answer),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnswer() {
    final statement = _statements[_order[_statement]];
    return OfflineGameScaffold(
      title: 'أنا عمري ما',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  Text(
                    '$_currentPassPlayer، إجابتك لوحدك 👇',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: FlatColors.ink.withValues(alpha: 0.7),
                    ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: FlatDecor.card(radius: 26),
                    child:
                        Text(
                              statement,
                              textAlign: TextAlign.center,
                              style: flatCairo(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.ink,
                              ),
                            )
                            .animate(key: ValueKey(_statement))
                            .scale(duration: 300.ms),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FunkyButton(
              key: const Key('nhi_did'),
              label: 'عملتها ✓',
              accent: FlatColors.mintDark,
              icon: Icons.check_rounded,
              onPressed: () => _answer(true),
            ),
            const SizedBox(height: 12),
            FunkyButton(
              key: const Key('nhi_didnt'),
              label: 'معملتهاش ✗',
              accent: FlatColors.tilePastels[5],
              icon: Icons.close_rounded,
              onPressed: () => _answer(false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReveal() {
    final did = _didIt;
    final total = _names.length;
    final statement = _statements[_order[_statement]];
    return OfflineGameScaffold(
      title: 'أنا عمري ما',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  Text(
                    statement,
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: FlatColors.ink.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: FlatDecor.card(radius: 26),
                    child: Column(
                      children: [
                        Text(
                          did.isEmpty
                              ? 'محدش عملها 😇'
                              : '${did.length} من $total عملوها 😈',
                          textAlign: TextAlign.center,
                          style:
                              flatCairo(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.ink,
                              ).copyWith(
                                fontFamilyFallback: const ['Noto Color Emoji'],
                              ),
                        ),
                        if (did.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final n in did)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: FlatDecor.tag(),
                                  child: Text(
                                    '$n +١',
                                    style: flatCairo(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: FlatColors.mintDark,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FunkyButton(
              key: const Key('nhi_next'),
              label: _statement + 1 >= _maxStatements
                  ? 'شوفوا النتيجة 🏆'
                  : 'الجملة اللي بعدها ⏭',
              accent: FlatColors.tilePastels[5],
              icon: Icons.arrow_forward_rounded,
              onPressed: _nextStatement,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnd() {
    final sorted = _confessions.keys.toList()
      ..sort((a, b) => _confessions[b]!.compareTo(_confessions[a]!));
    final best = sorted.isEmpty ? 0 : _confessions[sorted.first]!;
    final topNames = sorted.where((n) => _confessions[n] == best).toList();
    final topSeats = topNames.map((n) => _names.indexOf(n)).toList();
    return OfflineGameScaffold(
      title: 'أنا عمري ما',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                children: [
                  Text(
                    'نتيجة الاعترافات! 🎉',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
                  ),
                  const SizedBox(height: 20),
                  if (best > 0) ...[
                    VictoryFriends(
                      gameTitle: 'أنا عمري ما',
                      winnerName: topNames.join(' و '),
                      winnerSeats: topSeats,
                      playerCount: _names.length,
                      roundId: _roundId,
                    ),
                    const SizedBox(height: 20),
                  ] else ...[
                    Text(
                      'محدش اعترف بحاجة! 😊',
                      textAlign: TextAlign.center,
                      style:
                          flatCairo(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  for (final n in sorted)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '$n: ${_confessions[n]} اعتراف',
                        textAlign: TextAlign.center,
                        style: flatCairo(
                          fontSize: 17,
                          color: FlatColors.ink.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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
