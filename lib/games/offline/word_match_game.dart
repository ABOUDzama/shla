import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../data/word_match_topics.dart';
import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/pool_deck.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../screens/global_player_selection_screen.dart';

/// تنظيف الكلمة قبل المقارنة: نشيل التشكيل، نوحّد الألف والياء والتاء
/// المربوطة، ونشيل «ال» من الأول — عشان «الكشري» و«كشري» يتحسبوا نفس
/// الكلمة، ومحدش يزعل إن كلمته «قريبة» ومحدش طابقها.
String normalizeWordMatch(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return '';
  const diacritics = 'ًٌٍَُِّْـ';
  s = s.split('').where((c) => !diacritics.contains(c)).join();
  s = s
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  if (s.length > 2 && s.startsWith('ال')) s = s.substring(2);
  return s;
}

/// نقاط الجولة: كل مجموعة كتبت نفس الكلمة بتاخد نقط بعدد أفرادها، واللي
/// كتب كلمة لوحده بياخد صفر في الجولة دي بس — مفيش خسارة ومفيش إقصاء.
List<int> wordMatchPoints(List<String> words, {int multiplier = 1}) {
  final norm = words.map(normalizeWordMatch).toList();
  final counts = <String, int>{};
  for (final w in norm) {
    if (w.isEmpty) continue;
    counts[w] = (counts[w] ?? 0) + 1;
  }
  return [
    for (final w in norm) (w.isEmpty ? 0 : (counts[w] ?? 1)) * multiplier,
  ];
}

/// كلمتك وكلمتي — موضوع مصري، كل واحد يكتب كلمة في سرية، والنقط للتوافق.
class WordMatchGame extends StatefulWidget {
  const WordMatchGame({super.key});

  @override
  State<WordMatchGame> createState() => _WordMatchGameState();
}

class _WordMatchGameState extends State<WordMatchGame> {
  static const int totalRounds = 8;

  bool _showIntro = true;
  bool _started = false;
  bool _reveal = false;
  List<String> _names = [];
  List<int> _scores = [];
  List<String> _words = [];
  int _round = 0;
  int _typing = 0; // whose turn to type
  final TextEditingController _input = TextEditingController();
  late List<int> _deck;

  @override
  void initState() {
    super.initState();
    _deck = PoolDeck(
      key: 'word_match.topics',
      size: kWordMatchTopics.length,
    ).takeOrder(totalRounds);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  WordMatchTopic get _topic => kWordMatchTopics[_deck[_round % _deck.length]];

  void _start(List<String> names) {
    setState(() {
      _names = names;
      _scores = List<int>.filled(names.length, 0);
      _words = List<String>.filled(names.length, '');
      _round = 0;
      _typing = 0;
      _reveal = false;
      _started = true;
    });
  }

  void _submitWord() {
    final w = _input.text.trim();
    if (w.isEmpty) return;
    AudioService.playClick();
    setState(() {
      _words[_typing] = w;
      _input.clear();
      if (_typing + 1 < _names.length) {
        _typing++;
      } else {
        // الكل كتب: احسب النقط واكشف.
        final pts = wordMatchPoints(
          _words,
          multiplier: _round == totalRounds - 1 ? 2 : 1,
        );
        for (var i = 0; i < _scores.length; i++) {
          _scores[i] += pts[i];
        }
        _reveal = true;
      }
    });
  }

  void _nextRound() {
    AudioService.playClick();
    HapticService.lightImpact();
    setState(() {
      _round++;
      _typing = 0;
      _reveal = false;
      _words = List<String>.filled(_names.length, '');
    });
  }

  void _restart() {
    setState(() {
      _round = 0;
      _typing = 0;
      _reveal = false;
      _scores = List<int>.filled(_names.length, 0);
      _words = List<String>.filled(_names.length, '');
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'كلمتك وكلمتي',
        backgroundColor: FunkyColors.sky,
        body: GameIntroWidget(
          title: 'كلمتك وكلمتي',
          icon: '🗣️',
          playersLabel: '٢-٦ لاعبين',
          variant: 'shot',
          description:
              'كل جولة بيطلع موضوع مصري، وكل واحد بيكتب كلمة واحدة في سرّه على الموبايل.\n'
              'الموبايل بيلف على اللاعبين، وكل واحد بيكتب من غير ما حد يشوف.\n'
              'لما الكل يخلص، التطبيق بيكشف الكلمات ويوزّع النقط على التوافق.\n'
              'اللي كتبوا نفس الكلمة بياخدوا نقط، واللي كتب كلمة لوحده بياخد صفر في الجولة دي بس.\n'
              'مفيش حد بيخرج ومفيش خصم نقط: اللي جامع أكتر نقط في الآخر يكسب.',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: 'كلمتك وكلمتي',
        minPlayers: 2,
        onStartGame: (ctx, selected) => _start(selected),
      );
    }

    if (_round >= totalRounds) return _finalScreen();

    return OfflineGameScaffold(
      title: 'كلمتك وكلمتي',
      backgroundColor: FunkyColors.sky,
      body: _reveal ? _revealBody() : _typingBody(),
    );
  }

  Widget _typingBody() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _roundChip(),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: FlatDecor.card(radius: 18),
            child: Column(
              children: [
                Text(
                  _topic.label,
                  textAlign: TextAlign.center,
                  style: FlatDecor.title(size: 26),
                ),
                const SizedBox(height: 6),
                Text(
                  _topic.hint,
                  textAlign: TextAlign.center,
                  style: FlatDecor.body(size: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'الموبايل عند ${_names[_typing]}',
            textAlign: TextAlign.center,
            style: FlatDecor.title(size: 20),
          ),
          const SizedBox(height: 4),
          Text(
            'اكتب كلمة واحدة بس، والباقي مش شايفها',
            textAlign: TextAlign.center,
            style: FlatDecor.body(size: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('wm_input'),
            controller: _input,
            textAlign: TextAlign.center,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitWord(),
            style: FlatDecor.title(size: 20),
            decoration: InputDecoration(
              hintText: 'كلمتك…',
              filled: true,
              fillColor: FlatColors.tileWhite,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: FlatColors.border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('wm_send'),
            onPressed: _submitWord,
            style: FilledButton.styleFrom(
              backgroundColor: FunkyColors.sky,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(
              _typing + 1 < _names.length ? 'تمام، اللي بعده' : 'اكشف الكلمات',
              style: FlatDecor.title(size: 17, color: Colors.white),
            ),
          ),
          const Spacer(),
          _standings(compact: true),
        ],
      ),
    );
  }

  Widget _revealBody() {
    final pts = wordMatchPoints(
      _words,
      multiplier: _round == totalRounds - 1 ? 2 : 1,
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _roundChip(),
          const SizedBox(height: 8),
          Text(
            _topic.label,
            textAlign: TextAlign.center,
            style: FlatDecor.title(size: 22),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              key: const Key('wm_reveal'),
              itemCount: _names.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final p = pts[i];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: FlatDecor.card(radius: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _names[i],
                          style: FlatDecor.title(size: 16),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          _words[i],
                          textAlign: TextAlign.center,
                          style: FlatDecor.title(size: 18),
                        ),
                      ),
                      Text(
                        p > 0 ? '+${_arabic(p)}' : '—',
                        style: FlatDecor.title(
                          size: 18,
                          color: p > 0 ? FlatColors.mintDark : FlatColors.ink,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            key: const Key('wm_next'),
            onPressed: _nextRound,
            style: FilledButton.styleFrom(
              backgroundColor: FunkyColors.sky,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(
              _round + 1 >= totalRounds ? 'شوف البطل' : 'الجولة اللي بعدها',
              style: FlatDecor.title(size: 17, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _finalScreen() {
    final best = _scores.isEmpty ? 0 : _scores.reduce((a, b) => a > b ? a : b);
    final winners = [
      for (var i = 0; i < _names.length; i++)
        if (_scores[i] == best) _names[i],
    ].join(' و ');
    return OfflineGameScaffold(
      title: 'كلمتك وكلمتي',
      backgroundColor: FunkyColors.sky,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('🏆', style: TextStyle(fontSize: 72))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    duration: 800.ms,
                    begin: const Offset(1, 1),
                    end: const Offset(1.15, 1.15),
                  ),
              const SizedBox(height: 14),
              Text(
                'بطل الشلة: $winners',
                textAlign: TextAlign.center,
                style: FlatDecor.title(size: 24),
              ),
              const SizedBox(height: 6),
              Text('${_arabic(best)} نقطة', style: FlatDecor.body(size: 16)),
              const SizedBox(height: 18),
              _standings(compact: false),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('wm_again'),
                onPressed: _restart,
                style: FilledButton.styleFrom(
                  backgroundColor: FunkyColors.sky,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 14,
                  ),
                ),
                child: Text(
                  'العب تاني',
                  style: FlatDecor.title(size: 17, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundChip() {
    return Row(
      children: [
        Text(
          'جولة ${_arabic(_round + 1)} من ${_arabic(totalRounds)}',
          style: FlatDecor.body(size: 13),
        ),
        const Spacer(),
        if (_round == totalRounds - 1)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: FunkyColors.amber,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'نقط مضاعفة',
              style: FlatDecor.title(size: 12, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _standings({required bool compact}) {
    final rows = [
      for (var i = 0; i < _names.length; i++)
        (name: _names[i], score: _scores[i]),
    ]..sort((a, b) => b.score.compareTo(a.score));
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final r in rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: FlatDecor.card(radius: 12),
            child: Text(
              '${r.name} · ${_arabic(r.score)}',
              style: FlatDecor.title(size: compact ? 13 : 16),
            ),
          ),
      ],
    );
  }

  static String _arabic(int n) =>
      '$n'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
}
