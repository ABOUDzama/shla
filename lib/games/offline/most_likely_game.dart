import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../data/most_likely_data.dart';
import '../../services/pool_deck.dart';
import '../../services/raw_data_manager.dart';

/// مين فينا؟ — سؤال مضحك، الشلة تشاور على شخص، والمختار ياخد نقطة.
class MostLikelyGame extends StatefulWidget {
  const MostLikelyGame({super.key});

  @override
  State<MostLikelyGame> createState() => _MostLikelyGameState();
}

class _MostLikelyGameState extends State<MostLikelyGame> {
  bool _showIntro = true;
  bool _started = false;
  List<Map<String, dynamic>> _players = [];
  List<int> _order = [];
  int _round = 0;
  bool _counted = false;

  static const int totalRounds = 12;

  /// الباك اللي المستخدم اختاره للعبة دي لو موجود، وإلا الأسئلة الأصلية.
  late final List<String> _prompts = () {
    final pack = RawDataManager.chosenPackItems('most_likely');
    if (pack == null || pack.isEmpty) return mostLikelyPrompts;
    final out = pack
        .map(
          (e) => (e['question'] ?? e['text'] ?? e['prompt'] ?? '').toString(),
        )
        .where((e) => e.isNotEmpty)
        .toList();
    return out.isEmpty ? mostLikelyPrompts : out;
  }();

  void _start(List<String> names) {
    setState(() {
      _players = names.map((n) => {'name': n, 'score': 0}).toList();
      _order = PoolDeck(
        key: 'most_likely.prompts',
        size: _prompts.length,
      ).takeOrder(_prompts.length);
      _round = 0;
      _counted = false;
      _started = true;
    });
  }

  void _pick(int index) {
    setState(() {
      _players[index]['score'] = (_players[index]['score'] as int) + 1;
      _round++;
      _counted = false;
    });
    AudioService.playSuccess();
    HapticService.success();
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'مين فينا؟',
        backgroundColor: FunkyColors.lime,
        body: GameIntroWidget(
          title: 'مين فينا؟',
          icon: '👉',
          description:
              'سؤال يطلع، الكل يعد 3-2-1 ويشاور على شخص في الشلة! اللي عليه أصوات أكتر ياخد النقطة... واللي نقطه أكتر في الآخر هو "المتهم الأول" في الشلة 😂',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: 'مين فينا؟',
        minPlayers: 2,
        onStartGame: (ctx, selected) {
          _start(selected);
        },
      );
    }

    if (_round >= totalRounds) {
      final sorted = [..._players]
        ..sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));
      final bestScore = sorted.isEmpty ? 0 : sorted.first['score'] as int;
      final topNames = [
        for (final p in sorted)
          if ((p['score'] as int) == bestScore) p['name'] as String,
      ].join(' و ');
      return OfflineGameScaffold(
        title: 'مين فينا؟',
        backgroundColor: FunkyColors.lime,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const Text(
                          '🏆',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 80,
                            fontFamilyFallback: ['Noto Color Emoji'],
                          ),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scale(
                          duration: 800.ms,
                          begin: const Offset(1, 1),
                          end: const Offset(1.15, 1.15),
                        ),
                    const SizedBox(height: 16),
                    Text(
                      'المتهم الأول في الشلة:',
                      style: FunkyText.title(size: 24, color: FlatColors.ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      sorted.isEmpty
                          ? '—'
                          : bestScore == 0
                          ? 'تعادل! محدش جاب ولا نقطة'
                          : topNames,
                      textAlign: TextAlign.center,
                      style: FunkyText.headline(
                        size: 40,
                        color: FlatColors.tilePastels[3],
                      ),
                    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.3),
                    const SizedBox(height: 24),
                    ...sorted.map(
                      (p) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '${p['name']} — ${p['score']} نقطة',
                          style: FunkyText.body(
                            size: 18,
                            color: FlatColors.ink,
                          ),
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

    final prompt = _prompts[_order[_round % _order.length]];

    return OfflineGameScaffold(
      title: 'مين فينا؟',
      backgroundColor: FunkyColors.lime,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                'الجولة ${_round + 1} من $totalRounds',
                style: FunkyText.body(
                  size: 16,
                  color: FlatColors.ink.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: FlatDecor.card(radius: 26),
                    child: Column(
                      children: [
                        const Text('👉', style: TextStyle(fontSize: 56)),
                        const SizedBox(height: 12),
                        Text(
                          prompt,
                          textAlign: TextAlign.center,
                          style: flatCairo(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  )
                  .animate(key: ValueKey(_round))
                  .fadeIn(duration: 400.ms)
                  .scale(
                    begin: const Offset(0.9, 0.9),
                    duration: 400.ms,
                    curve: Curves.easeOutBack,
                  ),
              const SizedBox(height: 16),
              if (!_counted)
                FunkyButton(
                  label: 'عدّوا 3-2-1 وأشيروا! 👉',
                  accent: FlatColors.tilePastels[5],
                  onPressed: () {
                    setState(() => _counted = true);
                    AudioService.playClick();
                    HapticService.heavyImpact();
                  },
                )
              else
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'مين اختاروه؟ 👀',
                        style: FunkyText.title(size: 20, color: FlatColors.ink),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: GridView.count(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 2.6,
                          children: List.generate(_players.length, (i) {
                            return GestureDetector(
                              onTap: () => _pick(i),
                              child: Container(
                                decoration: FlatDecor.tile(
                                  FlatColors.tilePastels[i %
                                      FlatColors.tilePastels.length],
                                ),
                                child: Center(
                                  child: Text(
                                    '${_players[i]['name']} (${_players[i]['score']})',
                                    style: FunkyText.title(
                                      size: 16,
                                      color: FlatDecor.textOn(
                                        FlatColors.tilePastels[i %
                                            FlatColors.tilePastels.length],
                                      ),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ).animate().fadeIn(duration: 300.ms),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
