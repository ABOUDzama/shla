import 'dart:math';
import 'package:flutter/material.dart';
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
import '../../services/raw_data_manager.dart';

/// أنا عمري ما (Never Have I Ever): the classic party confession game.
/// Each turn one player reads the statement out loud; everyone who DID it
/// takes a point (the Shla way: نقطة خبث لكل اعتراف). The app rotates the
/// prompts so nobody repeats, pass-and-play.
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
  int _turn = 0;
  String _roundId = '';

  /// Names that confessed to the current statement. Tapping a name toggles
  /// it (tap again takes the confession back); cleared on next statement.
  final Set<String> _confessedThisStatement = {};

  int get _maxTurns => _names.isEmpty ? 0 : _names.length * 3;

  String get _reader => _names[_turn % _names.length];

  void _start(List<String> names) {
    setState(() {
      _names = names;
      _order = PoolDeck(
        key: 'never_have_i.statements',
        size: _statements.length,
        random: _rng,
      ).takeOrder(_statements.length);
      _confessions = {for (final n in names) n: 0};
      _confessedThisStatement.clear();
      _turn = 0;
      _started = true;
      _roundId = ResultsService.newRoundId();
    });
  }

  void _toggleConfession(String name) {
    setState(() {
      if (_confessedThisStatement.contains(name)) {
        _confessedThisStatement.remove(name);
        _confessions[name] = (_confessions[name] ?? 1) - 1;
      } else {
        _confessedThisStatement.add(name);
        _confessions[name] = (_confessions[name] ?? 0) + 1;
      }
    });
    if (_confessedThisStatement.contains(name)) {
      AudioService.playSuccess();
    } else {
      AudioService.playClick();
    }
  }

  void _nextStatement() {
    AudioService.playClick();
    setState(() {
      _turn++;
      _confessedThisStatement.clear();
    });
  }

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
              'لعبة الاعترافات الأشهر في الجلسات: واحد يقرا الجملة بصوت عالي، وكل اللي عملها يعترف وياخد نقطة خبث. اللي اعترف أكتر.. ده اللي عايش حياته صح! التصويت والاعتراف بيحصل بصوتكم، والتطبيق بيدير الجمل والنقاط.',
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

    if (_turn >= _maxTurns || _turn >= _order.length) return _buildEnd();

    final statement = _order[_turn];
    return OfflineGameScaffold(
      title: 'أنا عمري ما',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الجملة ${_turn + 1} - القارئ: $_reader',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: flatCairo(
                fontSize: 14,
                color: FlatColors.ink.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: FlatDecor.card(radius: 26),
              child: Text(
                _statements[statement],
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ).animate(key: ValueKey(_turn)).scale(duration: 300.ms),
            ),
            const SizedBox(height: 14),
            Text(
              'مين عملها؟ دوس على اسمه — ودوس تاني لو غيّرت رأيك:',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 14,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: _names.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final n = _names[i];
                  final confessed = _confessedThisStatement.contains(n);
                  return GestureDetector(
                    onTap: () => _toggleConfession(n),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      decoration: FlatDecor.card(radius: 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              n,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: flatCairo(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${_confessions[n]} اعتراف',
                            style: flatCairo(
                              fontSize: 13,
                              color: FlatColors.ink.withValues(alpha: 0.75),
                            ),
                          ),
                          if (confessed)
                            Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: FlatColors.mintDark,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _nextStatement,
              icon: const Icon(Icons.skip_next_rounded),
              label: Text(
                'تخطَّ الجملة دي',
                style: flatCairo(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: FlatColors.ink.withValues(alpha: 0.75),
                ),
              ),
            ),
            const SizedBox(height: 4),
            FunkyButton(
              label: 'الجملة اللي بعدها ⏭',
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
          mainAxisAlignment: MainAxisAlignment.center,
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
                style: flatCairo(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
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
