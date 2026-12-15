import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/raw_data_manager.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../widgets/game_intro_widget.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/pool_deck.dart';

/// لو خيروك (Would You Rather): a party conversation game for gatherings.
/// The group sees a question with two options; every player votes secretly
/// (pass-and-play), then the split is revealed and the debate starts.
/// Grounded in the classic "Would you rather?" gathering game (listed as
/// «ماذا تفضّل؟» among no-equipment family gathering games).
class WouldRatherGame extends StatefulWidget {
  const WouldRatherGame({super.key, this.seed = 9});

  /// Deterministic seed for tests.
  final int seed;

  static const List<({String a, String b})> questions = [
    (a: 'تعيش من غير نت سنة', b: 'تعيش من غير موسيقى سنة'),
    (a: 'تعرف تطير', b: 'تعرف تختفي'),
    (a: 'تفضل شابهك بس أطول', b: 'تفضل شابهك بس أقصر'),
    (a: 'تعيش في بلد تانية لوحدك', b: 'تفضل في مصر مع صحابك'),
    (a: 'تاكل كشري كل يوم', b: 'متعرفش طعم الكشري خالص'),
    (a: 'ترجع ٥ سنين لورا', b: 'تروح ٥ سنين قدام'),
    (a: 'تبقى مشهور وتخسر خصوصيتك', b: 'تعيش عادي ومحدش يعرفك'),
    (a: 'تلاقي فلوس في الشارع', b: 'تلاقي صاحب جديد'),
    (a: 'تقعد سنة من غير موبايل', b: 'تقعد سنة من غير خروجات'),
    (a: 'تكسب مليون وتتبرع بنصهم', b: 'تكسب ربع مليون ليك لوحدك'),
    (a: 'تعيش جنب البحر', b: 'تعيش في وسط البلد'),
    (a: 'تتكلم كل اللغات', b: 'تعزف كل الآلات'),
    (a: 'متنامش أبد وماتتعبش', b: 'تنام يوم كامل كل أسبوع'),
    (a: 'تعرف تاريخ وفاتك', b: 'تعرف تاريخ نجاحك'),
    (a: 'تعيد أسعد يوم في حياتك كل سنة', b: 'تنسى أحزن يوم في حياتك'),
    (a: 'تفضل في ثانوي سنة كمان', b: 'تكبر ٥ سنين مرة واحدة'),
    (a: 'صحاب كتير سطحيين', b: 'صاحب واحد بس حقيقي'),
    (a: 'تشتغل حاجة بتحبها بفلوس قليلة', b: 'تشتغل حاجة مملة بفلوس كتير'),
    (a: 'تعيش في التسعينات', b: 'تعيش في المستقبل'),
    (a: 'محدش ينساك أبد', b: 'متتعصبش أبد'),
    (a: 'تسافر الفضاء', b: 'تغوص أعماق المحيط'),
    (a: 'تلعب أحسن لعبة قديمة', b: 'تجرب لعبة مستقبلية'),
    (a: 'تضحك كل اللي حواليك', b: 'تفهم كل اللي حواليك'),
    (a: 'قهوة مضبوطة كل يوم', b: 'أكل بيتي كل يوم'),
    (a: 'تشتري حاجة غالية مرة واحدة', b: 'تشتري حاجات رخيصة كل شهر'),
    (a: 'تسكن في الدور الأرضي', b: 'تسكن في آخر دور من غير أسانسير'),
    (a: 'تشتغل من البيت للأبد', b: 'تروح المكتب كل يوم'),
    (a: 'تتكلم بصراحة زيادة', b: 'تسكت عن حاجات كتير'),
    (a: 'تكون الأذكى في الغرفة', b: 'تكون الأطيب في الغرفة'),
    (a: 'تفطر كشري', b: 'تتعشى بيتزا'),
    (a: 'تسافر مرة واحدة ٦ شهور', b: 'تسافر ٦ مرات أسبوع كل مرة'),
    (a: 'تكون عندك ذاكرة خرافية', b: 'تكون عندك سرعة بديهة خرافية'),
    (a: 'مفيش نت في الموبايل', b: 'مفيش شحن في الموبايل'),
    (a: 'تسمع نفس الأغنية طول اليوم', b: 'تسمع ٢٠ أغنية بس مش كاملة'),
    (
      a: 'تعيش في مكان جوّه مكيف دايمًا',
      b: 'تعيش في مكان بيفتح شبابيك على بحر',
    ),
    (a: 'تكون مشهور على السوشيال', b: 'تكون مشهور في شغلك بس'),
    (a: 'تصحى بدري كل يوم', b: 'تسهر كل يوم لآخر الليل'),
    (a: 'تتعلم لغة جديدة في شهر', b: 'تتعلم آلة موسيقية في شهر'),
    (
      a: 'تكون عندك عربية فارهة وسط الزحمة',
      b: 'تكون عندك موتوسيكل على طريق فاضي',
    ),
    (a: 'مفيش مرايا في البيت', b: 'مفيش ساعة في البيت'),
    (a: 'تتكلم مع أي حد بثقة', b: 'تسمع أكتر من إنك تتكلم'),
    (a: 'تخسر فلوس وتكسب وقت', b: 'تكسب فلوس وتخسر وقت'),
    (a: 'تكون أول واحد يعرف الخبر', b: 'تكون آخر واحد بس متأكد إنه صح'),
    (a: 'تكون عندك كلب', b: 'تكون عندك قطة'),
    (a: 'تعيد سنة من حياتك', b: 'تاخد ١٠ سنين زيادة في العمر'),
    (a: 'متاكلش حلويات أبدًا', b: 'متاكلش لحمة أبدًا'),
    (a: 'تكون رئيس شركة', b: 'تكون فريلانسر حر'),
    (a: 'تفضل في نفس المكان طول عمرك', b: 'تتنقل كل ٥ سنين'),
    (a: 'تفتح التلاجة تلاقي أكل جاهز دايمًا', b: 'تطبخ بنفسك كل يوم'),
    (a: 'تكون عندك جزيرة صغيرة', b: 'تكون عندك شقة في وسط البلد'),
    (a: 'تتكلم عربي مع أي حد أجنبي', b: 'تتكلم إنجليزي مكسر مع أي حد'),
    (a: 'تعرف كل أسرار صحابك', b: 'محدش يعرف عنك حاجة'),
    (a: 'تشتري كتاب ورقي', b: 'تسمع الكتاب صوت'),
    (a: 'تصيف على البحر', b: 'تصيف في الجبل'),
    (a: 'تكون عندك عيلة كبيرة', b: 'تكون عندك دايرة صحاب كبيرة'),
    (a: 'تفضل في البيت يوم العيد', b: 'تفضل في الشغل يوم العيد'),
    (a: 'تكون شاطر في الطبخ', b: 'تكون شاطر في التنضيف'),
    (a: 'تتفرج على فيلم في السينما', b: 'تتفرج على فيلم في البيت'),
    (a: 'تكون المدير', b: 'تكون العضو اللي الكل بيحبه'),
    (a: 'تعيش في مصر زمان', b: 'تعيش في مصر بعد ٥٠ سنة'),
    (a: 'تكون عندك وظيفة ثابتة', b: 'تكون عندك شركة صغيرة'),
    (a: 'تصرف كل فلوسك على السفر', b: 'تصرف كل فلوسك على بيتك'),
    (a: 'تسمع نصيحة من اللي أكبر منك', b: 'تسمع نصيحة من اللي أصغر منك'),
    (a: 'تبقى أقوى واحد في الجيم', b: 'تبقى أسرع واحد في الملعب'),
    (a: 'متشربش قهوة أبدًا', b: 'متشربش شاي أبدًا'),
    (a: 'تتنقل في القاهرة بالمترو', b: 'تتنقل في القاهرة بالتوك توك'),
    (a: 'تكون صاحب محل', b: 'تكون صاحب مطعم'),
    (a: 'تشتغل من ٦ الصبح', b: 'تشتغل لحد ١٢ بالليل'),
    (a: 'تعرف كل حاجة عن المستقبل', b: 'تعرف كل حاجة عن الماضي'),
    (a: 'تكون عندك عربية كهربائية', b: 'تكون عندك عربية كلاسيك'),
    (a: 'تشتغل طول الأسبوع', b: 'تشتغل ٤ أيام ومرتاح ٣'),
    (a: 'تاخد جايزة أحسن لاعب', b: 'تاخد جايزة أحسن صديق'),
    (a: 'تعيش من غير تليفون أسبوع', b: 'تعيش من غير أكل برّه أسبوع'),
    (a: 'تكون عندك حديقة كبيرة', b: 'تكون عندك بلكونة كبيرة'),
  ];

  /// أسئلة الباك المختار (كل عنصر "أ | ب")، وإلا أسئلة التطبيق.
  static List<({String a, String b})> get questionsForGame {
    final chosen = RawDataManager.chosenPackItems('would_rather');
    if (chosen == null) return questions;
    final out = <({String a, String b})>[];
    for (final it in chosen) {
      final a = (it['a'] ?? it['left'] ?? it['text'])?.toString().trim();
      final b = (it['b'] ?? it['right'] ?? it['other'])?.toString().trim();
      if (a != null && a.isNotEmpty && b != null && b.isNotEmpty) {
        out.add((a: a, b: b));
      }
    }
    return out.isEmpty ? questions : out;
  }

  /// Vote tally: who picked option A vs option B.
  static (List<String>, List<String>) tally(Map<String, int> votes) {
    final a = <String>[];
    final b = <String>[];
    votes.forEach((name, pick) => (pick == 0 ? a : b).add(name));
    return (a, b);
  }

  @override
  State<WouldRatherGame> createState() => _WouldRatherGameState();
}

class _WouldRatherGameState extends State<WouldRatherGame> {
  late final Random _rng = Random(widget.seed);
  bool _showIntro = true;
  bool _started = false;

  List<String> _names = [];
  late List<int> _order;
  int _round = 0;

  // Voting phase.
  bool _voteStarted = false;
  int _voterIndex = 0;
  bool _gateOpen = false;
  final Map<String, int> _votes = {};
  bool _revealed = false;

  /// Minority-point tally: on each reveal, players on the smaller side
  /// get +1; an even split scores nothing.
  final Map<String, int> _points = {};
  List<String> _lastMinority = [];
  String _roundId = '';

  /// When set, the vote screen edits this player's earlier vote instead of
  /// casting the current voter's vote (change your vote before the reveal).
  int? _changeIndex;

  ({String a, String b}) get _current =>
      WouldRatherGame.questionsForGame[_order[_round]];

  void _start(List<String> names) {
    setState(() {
      _names = names;
      // Persistent deck: a reopened app continues where the last session
      // stopped instead of showing the same questions again.
      _order = PoolDeck(
        key: 'would_rather.questions',
        size: WouldRatherGame.questionsForGame.length,
        random: _rng,
      ).takeOrder(WouldRatherGame.questionsForGame.length);
      _round = 0;
      _points.clear();
      for (final n in names) {
        _points[n] = 0;
      }
      _lastMinority = [];
      _roundId = ResultsService.newRoundId();
      _resetRound();
      _started = true;
    });
  }

  void _resetRound() {
    _voteStarted = false;
    _voterIndex = 0;
    _gateOpen = false;
    _votes.clear();
    _revealed = false;
    _changeIndex = null;
  }

  void _castVote(int pick) {
    AudioService.playClick();
    if (_changeIndex != null) {
      // Changing an earlier vote: update it and go back to the current
      // voter's concealment gate. The reveal (and scoring) hasn't happened.
      _votes[_names[_changeIndex!]] = pick;
      setState(() {
        _changeIndex = null;
        _gateOpen = false;
      });
      return;
    }
    _votes[_names[_voterIndex]] = pick;
    setState(() {
      _gateOpen = false;
      if (_voterIndex + 1 < _names.length) {
        _voterIndex++;
      } else {
        _revealed = true;
        _awardMinorityPoints();
      }
    });
    if (_revealed) AudioService.playSuccess();
  }

  /// Minority-point rule: on reveal, every voter on the smaller side gets
  /// +1; an even split scores nothing.
  void _awardMinorityPoints() {
    final (teamA, teamB) = WouldRatherGame.tally(_votes);
    if (teamA.length == teamB.length) {
      _lastMinority = [];
      return;
    }
    _lastMinority = teamA.length < teamB.length ? teamA : teamB;
    for (final n in _lastMinority) {
      _points[n] = (_points[n] ?? 0) + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'لو خيروك',
        backgroundColor: FunkyColors.amber,
        showAi: false,
        body: GameIntroWidget(
          title: 'لو خيروك',
          icon: '🤔',
          description:
              'سؤال واحد واختيارين.. كل واحد يصوّت في السر بالتناوب، وبعدها نشوف مين مع مين ويبقى الخناق مفتوح! لعبة جلسات قديمة معروفة، بصياغة مصرية على ذوقنا.',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: 'لو خيروك',
        minPlayers: 2,
        onStartGame: (ctx, selected) => _start(selected),
      );
    }

    if (_round >= _order.length ||
        (_round > 0 && _round >= _names.length * 3)) {
      return _buildEnd();
    }

    return OfflineGameScaffold(
      title: 'لو خيروك',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: !_voteStarted
            ? _buildQuestion()
            : _revealed
            ? _buildReveal()
            : _buildVote(),
      ),
    );
  }

  Widget _buildQuestion() {
    final q = _current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _roundLabel(),
        const SizedBox(height: 20),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'لو خيروك..',
                style: flatCairo(
                  fontSize: 18,
                  color: FlatColors.ink.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 16),
              _optionCard(q.a, FunkyColors.coral),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'ولا',
                  style: flatCairo(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
              ),
              _optionCard(q.b, FunkyColors.sky),
            ],
          ),
        ),
        FunkyButton(
          label: 'ابدأ التصويت',
          accent: FlatColors.tilePastels[4],
          icon: Icons.how_to_vote_rounded,
          onPressed: () => setState(() {
            _voteStarted = true;
            _gateOpen = false;
          }),
        ),
      ],
    );
  }

  Widget _buildVote() {
    final voter = _names[_voterIndex];
    if (!_gateOpen) {
      // Concealment gate between voters.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _roundLabel(),
          const SizedBox(height: 20),
          Expanded(
            child: Container(
              decoration: FlatDecor.card(radius: 26),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🤫', style: TextStyle(fontSize: 56)),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: FunkyButton(
                        label: 'صوّت يا $voter',
                        accent: FlatColors.tilePastels[4],
                        icon: Icons.visibility_rounded,
                        onPressed: () => setState(() => _gateOpen = true),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'بس $voter اللي يشوف اختياره!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: flatCairo(
                        fontSize: 13,
                        color: FlatColors.ink.withValues(alpha: 0.7),
                      ),
                    ),
                    if (_voterIndex > 0) ...[
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _changeIndex = _voterIndex - 1;
                          _gateOpen = true;
                        }),
                        icon: const Icon(Icons.edit_rounded, size: 18),
                        label: Text(
                          'غيّر صوت اللي قبلك 🔄',
                          style: flatCairo(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: FlatColors.ink.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    final changing = _changeIndex != null;
    final voteFor = changing ? _names[_changeIndex!] : voter;
    final currentPick = _votes[voteFor];
    final q = _current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          changing ? 'غيّر صوتك يا $voteFor:' : 'يا $voter، تختار إيه؟',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _voteButton(q.a, FunkyColors.coral, 0, currentPick == 0),
              const SizedBox(height: 16),
              _voteButton(q.b, FunkyColors.sky, 1, currentPick == 1),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReveal() {
    final q = _current;
    final (teamA, teamB) = WouldRatherGame.tally(_votes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _roundLabel(),
        const SizedBox(height: 16),
        Expanded(
          child: ListView(
            children: [
              _teamCard(q.a, FunkyColors.coral, teamA),
              const SizedBox(height: 14),
              _teamCard(q.b, FunkyColors.sky, teamB),
              const SizedBox(height: 16),
              Text(
                teamA.length == teamB.length
                    ? 'تعادل! حلوها بينكم'
                    : teamA.length > teamB.length
                    ? 'الأغلبية مع الاختيار الأول 🔥'
                    : 'الأغلبية مع الاختيار التاني 🔥',
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
              ),
              const SizedBox(height: 12),
              Text(
                _lastMinority.isEmpty
                    ? 'تعادل — محدش أخد نقطة'
                    : 'الأقلية (+١ نقطة): ${_lastMinority.join('، ')}',
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: FlatDecor.card(radius: 22),
                child: Column(
                  children: [
                    Text(
                      'النقاط 🏆',
                      style:
                          flatCairo(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                    ),
                    const SizedBox(height: 8),
                    for (final n in _names)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '$n: ${_points[n] ?? 0} نقطة',
                          textAlign: TextAlign.center,
                          style: flatCairo(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: FlatColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        FunkyButton(
          label: 'السؤال اللي بعده ⏭',
          accent: FlatColors.tilePastels[4],
          icon: Icons.arrow_forward_rounded,
          onPressed: () => setState(() {
            _round++;
            _resetRound();
          }),
        ),
      ],
    );
  }

  Widget _buildEnd() {
    final best = _points.values.fold<int>(0, (a, b) => a > b ? a : b);
    final topNames = _names.where((n) => (_points[n] ?? 0) == best).toList();
    final topSeats = topNames.map((n) => _names.indexOf(n)).toList();
    return OfflineGameScaffold(
      title: 'لو خيروك',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'خلصت الأسئلة!',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
            ),
            const SizedBox(height: 12),
            Text(
              'عرفتوا بعض أكتر شوية؟ 😄',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 15,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
            ),
            const SizedBox(height: 16),
            if (best > 0) ...[
              VictoryFriends(
                gameTitle: 'لو خيروك',
                winnerName: topNames.join(' و '),
                winnerSeats: topSeats,
                playerCount: _names.length,
                roundId: _roundId,
              ),
            ] else ...[
              Text(
                'كل الجولات كانت تعادل — محدش كسب!',
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: FlatDecor.card(radius: 22),
              child: Column(
                children: [
                  for (final n in _names)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '$n: ${_points[n] ?? 0} نقطة',
                        textAlign: TextAlign.center,
                        style: flatCairo(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: FlatColors.ink,
                        ),
                      ),
                    ),
                ],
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

  /// Neon identity colors -> flat pastels (coral/sky keep their A/B identity).
  static Color _flatOptionColor(Color accent) => accent == FunkyColors.coral
      ? FlatColors.tilePastels[3]
      : FlatColors.tilePastels[1];

  /// Darkened option color for text on white cards (pastels alone fail 3:1).
  static Color _flatOptionTextColor(Color accent) {
    final hsl = HSLColor.fromColor(_flatOptionColor(accent));
    return hsl.withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0)).toColor();
  }

  Widget _roundLabel() {
    return Text(
      'السؤال ${_round + 1}',
      textAlign: TextAlign.center,
      style: flatCairo(
        fontSize: 14,
        color: FlatColors.ink.withValues(alpha: 0.7),
      ),
    );
  }

  Widget _optionCard(String text, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: FlatDecor.tile(_flatOptionColor(accent), radius: 22),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: flatCairo(
          fontSize: 22,
          fontWeight: FontWeight.w900,
          color: FlatDecor.textOn(_flatOptionColor(accent)),
        ),
      ),
    ).animate().scale(duration: 300.ms);
  }

  Widget _voteButton(
    String text,
    Color accent,
    int pick, [
    bool selected = false,
  ]) {
    return GestureDetector(
      onTap: () => _castVote(pick),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? FlatColors.ink : Colors.transparent,
            width: 3,
          ),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: FlatDecor.tile(_flatOptionColor(accent), radius: 22),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: FlatDecor.textOn(_flatOptionColor(accent)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _teamCard(String option, Color accent, List<String> team) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: FlatDecor.card(radius: 22),
      child: Column(
        children: [
          Text(
            option,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _flatOptionTextColor(accent),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            team.isEmpty ? 'محدش اختارها 😶' : team.join('، '),
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 15,
              color: FlatColors.ink.withValues(alpha: 0.75),
            ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
          ),
          const SizedBox(height: 4),
          Text(
            '${team.length} صوت',
            style: flatCairo(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
