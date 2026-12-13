import 'dart:async';
import 'package:flutter/material.dart';
import '../bluetooth/bus_complete_engine.dart';
import '../bluetooth/checkers_link_engine.dart';
import '../bluetooth/connect4_link_engine.dart';
import '../bluetooth/link_game_controller.dart';
import '../bluetooth/most_likely_engine.dart';
import '../bluetooth/auction_engine.dart';
import '../bluetooth/bluff_engine.dart';
import '../bluetooth/first_letter_engine.dart';
import '../bluetooth/ranking_engine.dart';
import '../bluetooth/secret_number_engine.dart';
import '../bluetooth/spy_engine.dart';
import '../bluetooth/travel_bag_engine.dart';
import '../bluetooth/truth_or_lie_engine.dart';
import '../bluetooth/word_chain_engine.dart';
import '../bluetooth/word_story_engine.dart';
import '../bluetooth/would_rather_engine.dart';
import '../games/offline/checkers_game.dart';
import '../games/offline/checkers_logic.dart';
import '../games/offline/connect4_logic.dart';
import '../theme/flat_theme.dart';

TextStyle _title(double s, {Color? color}) =>
    FlatDecor.title(size: s, color: color ?? FlatColors.ink);
TextStyle _body(double s) => FlatDecor.body(size: s);

Widget _btn(Key k, String label, VoidCallback? onTap, {Color? color}) =>
    FilledButton(
      key: k,
      style: color == null
          ? null
          : FilledButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),backgroundColor: color),
      onPressed: onTap,
      child: Text(label, style: _title(16, color: Colors.white)),
    );

Widget _card(Widget child, {Color? border}) => Container(
  margin: const EdgeInsets.symmetric(vertical: 4),
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: FlatColors.tileWhite,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: border ?? FlatColors.border, width: 2),
  ),
  child: child,
);

Widget _scoreList(List<String> names, List<int> totals, List<int> pts) =>
    Column(
      children: [
        for (var i = 0; i < names.length && i < totals.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              '${names[i]}: ${totals[i]}'
              '${i < pts.length && pts[i] > 0 ? '  (+${pts[i]})' : ''}',
              key: Key('grp_score_$i'),
              style: _title(16),
            ),
          ),
      ],
    );

Widget _winnerBlock(List<String> names, List<int> totals, List<int> winners) =>
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.emoji_events_rounded, size: 56, color: Color(0xFFFFB800)),
        Text(
          winners.length == 1
              ? 'الفايز: ${names[winners.first]}'
              : 'تعادل بين ${winners.map((w) => names[w]).join(' و ')}',
          key: const Key('grp_result'),
          style: _title(22),
        ),
        const SizedBox(height: 8),
        _scoreList(names, totals, const []),
      ],
    );

// ---------------------------------------------------------- bus complete --

class BusCompleteLinkView extends StatefulWidget {
  final SeatedLinkGame<BusCompleteEngine> c;
  const BusCompleteLinkView(this.c, {super.key});

  @override
  State<BusCompleteLinkView> createState() => _BusCompleteLinkViewState();
}

class _BusCompleteLinkViewState extends State<BusCompleteLinkView> {
  static const int turnSeconds = 45;
  static const int hostGraceSeconds = 20;

  final Map<String, TextEditingController> _fields = {};
  Timer? _timer;
  int _elapsed = 0;
  int _forRound = -1;

  SeatedLinkGame<BusCompleteEngine> get c => widget.c;
  BusCompleteEngine get e => c.engine;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _syncRound() {
    if (_forRound != e.round) {
      _forRound = e.round;
      _elapsed = 0;
      for (final f in _fields.values) {
        f.clear();
      }
    }
  }

  void _tick() {
    if (!mounted || e.phase != 'play') return;
    _syncRound();
    _elapsed++;
    final me = c.mySeat;
    final mine = e.done.length > me && e.done[me];
    if (!mine && _elapsed >= turnSeconds) _submit();
    if (me == 0 && _elapsed >= turnSeconds + hostGraceSeconds) {
      c.act({'a': 'close', 'round': e.round});
    }
    setState(() {});
  }

  void _submit() {
    c.act({
      'a': 'submit',
      'round': e.round,
      'answers': {
        for (final cat in e.cats) cat: _fields[cat]?.text ?? '',
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: c, builder: (_, _) => _build());
  }

  Widget _build() {
    if (e.names.isEmpty) return const SizedBox.shrink();
    _syncRound();
    final me = c.mySeat;
    if (e.phase == 'over') {
      return _winnerBlock(e.names, e.totals, e.winners);
    }
    final head = Column(
      children: [
        Text('أتوبيس كومبليت', style: _title(22)),
        Text('الجولة ${e.round + 1} من ${BusCompleteEngine.rounds}',
            style: _body(14)),
      ],
    );
    if (e.phase == 'results') {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            head,
            Text('حرف ${e.letter}', key: const Key('grp_letter'), style: _title(28)),
            for (final cat in e.cats)
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cat, style: _title(15)),
                    for (var i = 0; i < e.names.length; i++)
                      Text(
                        '${e.names[i]}: '
                        '${(e.answers.length > i ? e.answers[i][cat] : null)?.isNotEmpty == true ? e.answers[i][cat] : '-'}',
                        style: _body(14),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            _scoreList(e.names, e.totals, e.roundPts),
            const SizedBox(height: 8),
            if (me == 0)
              _btn(
                const Key('grp_next'),
                e.round + 1 >= BusCompleteEngine.rounds
                    ? 'النتيجة النهائية'
                    : 'الجولة الجاية',
                () => c.act({'a': 'next', 'round': e.round}),
              )
            else
              Text('استنى الهوست', style: _body(14)),
          ],
        ),
      );
    }
    final mine = e.done.length > me && e.done[me];
    final left = (turnSeconds - _elapsed).clamp(0, turnSeconds);
    final doneCount = e.done.where((d) => d).length;
    if (mine) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          const SizedBox(height: 16),
          Text(
            'خلصت. استنى الباقيين ($doneCount من ${e.names.length})',
            key: const Key('grp_waiting'),
            style: _title(17),
          ),
          if (me == 0) ...[
            const SizedBox(height: 12),
            _btn(
              const Key('grp_close'),
              'اقفل الجولة دلوقتي',
              () => c.act({'a': 'close', 'round': e.round}),
              color: const Color(0xFFFF8A3D),
            ),
          ],
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          Text('حرف ${e.letter}', key: const Key('grp_letter'), style: _title(34)),
          Text('باقي $left ثانية', key: const Key('grp_timer'), style: _body(14)),
          const SizedBox(height: 6),
          for (final cat in e.cats)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: TextField(
                key: Key('grp_f_$cat'),
                controller: _fields.putIfAbsent(cat, TextEditingController.new),
                decoration: InputDecoration(
                  labelText: cat,
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          _btn(const Key('grp_submit'), 'خلصت', _submit),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- ranking --

class RankingLinkView extends StatefulWidget {
  final SeatedLinkGame<RankingEngine> c;
  const RankingLinkView(this.c, {super.key});

  @override
  State<RankingLinkView> createState() => _RankingLinkViewState();
}

class _RankingLinkViewState extends State<RankingLinkView> {
  List<String> _mine = [];
  int _forRound = -1;

  SeatedLinkGame<RankingEngine> get c => widget.c;
  RankingEngine get e => c.engine;

  void _sync() {
    if (_forRound != e.round || _mine.length != e.shuffled.length) {
      _forRound = e.round;
      _mine = List.of(e.shuffled);
    }
  }

  void _move(int i, int d) {
    final j = i + d;
    if (j < 0 || j >= _mine.length) return;
    setState(() {
      final t = _mine[i];
      _mine[i] = _mine[j];
      _mine[j] = t;
    });
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    if (e.names.isEmpty) return const SizedBox.shrink();
    _sync();
    final me = c.mySeat;
    if (e.phase == 'over') return _winnerBlock(e.names, e.totals, e.winners);
    final head = Column(
      children: [
        Text('تحدي الترتيب', style: _title(22)),
        Text('الجولة ${e.round + 1} من ${RankingEngine.rounds}', style: _body(14)),
        const SizedBox(height: 6),
        Text(e.topic, key: const Key('grp_topic'), textAlign: TextAlign.center, style: _title(17)),
      ],
    );
    if (e.phase == 'results') {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            head,
            const SizedBox(height: 6),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('الترتيب الصح', style: _title(15)),
                  for (var i = 0; i < e.truth.length; i++)
                    Text('${i + 1}. ${e.truth[i]}',
                        key: Key('grp_truth_$i'), style: _body(14)),
                ],
              ),
              border: const Color(0xFF2FB36B),
            ),
            for (var s = 0; s < e.names.length; s++)
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${e.names[s]}  (+${e.roundPts[s]})', style: _title(15)),
                    Text(
                      e.guesses[s] == null || e.guesses[s]!.isEmpty
                          ? 'ما رتّبش'
                          : e.guesses[s]!.join(' ، '),
                      style: _body(13),
                    ),
                  ],
                ),
              ),
            _scoreList(e.names, e.totals, const []),
            const SizedBox(height: 8),
            if (me == 0)
              _btn(
                const Key('grp_next'),
                e.round + 1 >= RankingEngine.rounds
                    ? 'النتيجة النهائية'
                    : 'الجولة الجاية',
                () => c.act({'a': 'next', 'round': e.round}),
              )
            else
              Text('استنى الهوست', style: _body(14)),
          ],
        ),
      );
    }
    final locked = e.guesses.length > me && e.guesses[me] != null;
    final doneCount = e.guesses.where((g) => g != null).length;
    if (locked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          const SizedBox(height: 14),
          Text(
            'رتّبت. استنى الباقيين ($doneCount من ${e.names.length})',
            key: const Key('grp_waiting'),
            style: _title(17),
          ),
          if (me == 0) ...[
            const SizedBox(height: 12),
            _btn(
              const Key('grp_close'),
              'اقفل الجولة دلوقتي',
              () => c.act({'a': 'close', 'round': e.round}),
              color: const Color(0xFFFF8A3D),
            ),
          ],
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          const SizedBox(height: 6),
          for (var i = 0; i < _mine.length; i++)
            _card(
              Row(
                children: [
                  Text('${i + 1}', style: _title(16)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(_mine[i], key: Key('grp_item_$i'), style: _title(16)),
                  ),
                  IconButton(
                    key: Key('grp_up_$i'),
                    icon: const Icon(Icons.keyboard_arrow_up_rounded),
                    onPressed: i == 0 ? null : () => _move(i, -1),
                  ),
                  IconButton(
                    key: Key('grp_down_$i'),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    onPressed: i == _mine.length - 1 ? null : () => _move(i, 1),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          _btn(
            const Key('grp_submit'),
            'ثبّت الترتيب',
            () => c.act({'a': 'submit', 'round': e.round, 'order': _mine}),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- would rather --

class WouldRatherLinkView extends StatelessWidget {
  final SeatedLinkGame<WouldRatherEngine> c;
  const WouldRatherLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.forum_rounded, size: 50, color: Color(0xFF2BB8D9)),
          Text('خلصت الأسئلة', key: const Key('grp_result'), style: _title(22)),
        ],
      );
    }
    final myVote = e.votes.length > me ? e.votes[me] : -1;
    Widget option(int i, String text, Color color) {
      final chosen = myVote == i;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: OutlinedButton(
          key: Key('grp_opt_$i'),
          style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
            backgroundColor: chosen ? color.withValues(alpha: 0.18) : Colors.white,
            side: BorderSide(color: color, width: 2),
            padding: const EdgeInsets.all(16),
          ),
          onPressed: (myVote >= 0 || e.revealed)
              ? null
              : () => c.act({'a': 'vote', 'round': e.round, 'pick': i}),
          child: Text(text, textAlign: TextAlign.center, style: _title(17)),
        ),
      );
    }

    final doneCount = e.votes.where((v) => v >= 0 || v == -3).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('لو خيروك', style: _title(22)),
        Text('السؤال ${e.round + 1} من ${WouldRatherEngine.rounds}', style: _body(14)),
        const SizedBox(height: 10),
        option(0, e.optionA, const Color(0xFF2BB8D9)),
        Text('أو', style: _body(14)),
        option(1, e.optionB, const Color(0xFFFF8A3D)),
        const SizedBox(height: 6),
        if (!e.revealed) ...[
          Text(
            myVote >= 0
                ? 'اخترت. استنى الباقيين ($doneCount من ${e.names.length})'
                : 'اختار في السر',
            key: const Key('grp_waiting'),
            style: _body(14),
          ),
          if (me == 0 && myVote >= 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _btn(
                const Key('grp_close'),
                'اكشف دلوقتي',
                () => c.act({'a': 'reveal', 'round': e.round}),
                color: const Color(0xFFFF8A3D),
              ),
            ),
        ] else ...[
          for (var i = 0; i < e.names.length; i++)
            Text(
              '${e.names[i]}: ${e.votes[i] == 0 ? 'الأول' : e.votes[i] == 1 ? 'التاني' : 'ما اختارش'}',
              key: Key('grp_vote_$i'),
              style: _title(15),
            ),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('grp_next'),
              'السؤال الجاي',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ most likely --

class MostLikelyLinkView extends StatelessWidget {
  final SeatedLinkGame<MostLikelyEngine> c;
  const MostLikelyLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.forum_rounded, size: 50, color: Color(0xFF2BB8D9)),
          Text('خلصت الأسئلة', key: const Key('grp_result'), style: _title(22)),
        ],
      );
    }
    final myVote = e.votes.length > me ? e.votes[me] : -1;
    final doneCount = e.votes.where((v) => v >= 0 || v == -3).length;
    final tally = e.tally;
    var top = 0;
    for (var i = 1; i < tally.length; i++) {
      if (tally[i] > tally[top]) top = i;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('مين فينا؟', style: _title(22)),
        Text(
          'السؤال ${e.round + 1} من ${MostLikelyEngine.rounds}',
          style: _body(14),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            e.prompt,
            key: const Key('grp_prompt'),
            textAlign: TextAlign.center,
            style: _title(18),
          ),
        ),
        const SizedBox(height: 10),
        if (!e.revealed) ...[
          for (var i = 0; i < e.names.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton(
                key: Key('grp_pick_$i'),
                style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                  backgroundColor: myVote == i
                      ? const Color(0xFF2BB8D9).withValues(alpha: 0.18)
                      : Colors.white,
                  side: const BorderSide(color: Color(0xFF2BB8D9), width: 2),
                  padding: const EdgeInsets.all(14),
                  minimumSize: const Size(double.infinity, 0),
                ),
                onPressed: myVote >= 0
                    ? null
                    : () => c.act({
                        'a': 'vote',
                        'round': e.round,
                        'pick': i,
                      }),
                child: Text(e.names[i], style: _title(17)),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            myVote >= 0
                ? 'اخترت. استنى الباقيين ($doneCount من ${e.names.length})'
                : 'اختار في السر',
            key: const Key('grp_waiting'),
            style: _body(14),
          ),
          if (me == 0 && myVote >= 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _btn(
                const Key('grp_close'),
                'اكشف دلوقتي',
                () => c.act({'a': 'reveal', 'round': e.round}),
                color: const Color(0xFFFF8A3D),
              ),
            ),
        ] else ...[
          for (var i = 0; i < e.names.length; i++)
            Text(
              '${e.names[i]}: '
              '${e.votes[i] >= 0 && e.votes[i] < e.names.length ? e.names[e.votes[i]] : 'ما اختارش'}',
              key: Key('grp_vote_$i'),
              style: _title(15),
            ),
          const SizedBox(height: 6),
          Text(
            'أكتر واحد اتاخد أصوات: ${e.names[top]} (${tally[top]})',
            key: const Key('grp_tally'),
            style: _body(15),
          ),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('grp_next'),
              'السؤال الجاي',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ word story --

class WordStoryLinkView extends StatefulWidget {
  final SeatedLinkGame<WordStoryEngine> c;
  const WordStoryLinkView(this.c, {super.key});

  @override
  State<WordStoryLinkView> createState() => _WordStoryLinkViewState();
}

class _WordStoryLinkViewState extends State<WordStoryLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final w = _ctrl.text.trim();
    if (w.isEmpty) return;
    widget.c.act({'a': 'word', 'word': w});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.menu_book_rounded,
            size: 50,
            color: Color(0xFF2BB8D9),
          ),
          Text('خلصت القصة', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              e.story,
              key: const Key('ws_story'),
              textAlign: TextAlign.center,
              style: _title(18),
            ),
          ),
        ],
      );
    }
    final myTurn = e.seatOnTurn == me;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('كلمة بكلمة', style: _title(22)),
        Text(
          'كلمة ${e.words.length + 1} من ${WordStoryEngine.wordsPerStory}',
          style: _body(14),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            e.words.isEmpty ? 'ابدأ القصة بأول كلمة' : e.story,
            key: const Key('ws_story'),
            textAlign: TextAlign.center,
            style: _title(17),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          myTurn ? 'دورك' : 'دور ${e.names[e.seatOnTurn]}',
          key: const Key('ws_turn'),
          style: _body(15),
        ),
        const SizedBox(height: 6),
        if (myTurn) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const Key('ws_input'),
              controller: _ctrl,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                hintText: 'كلمة واحدة بس',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(height: 8),
          _btn(const Key('ws_send'), 'ضيف الكلمة', _send),
        ] else
          Text('استنى دورك', style: _body(14)),
        if (me == 0 && e.words.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              key: const Key('ws_undo'),
              onPressed: () => c.act({'a': 'undo'}),
              child: Text('امسح آخر كلمة', style: _body(14)),
            ),
          ),
      ],
    );
  }
}


// ------------------------------------------------------------ word chain --

class WordChainLinkView extends StatefulWidget {
  final SeatedLinkGame<WordChainEngine> c;
  const WordChainLinkView(this.c, {super.key});

  @override
  State<WordChainLinkView> createState() => _WordChainLinkViewState();
}

class _WordChainLinkViewState extends State<WordChainLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final w = _ctrl.text.trim();
    if (w.isEmpty) return;
    widget.c.act({'a': 'word', 'word': w});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    final myTurn = !e.over && e.seatOnTurn == me;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('سلسلة الكلمات', style: _title(22)),
        Text(
          'دور ${e.names.isEmpty ? '' : e.seatOnTurn < e.names.length ? e.names[e.seatOnTurn] : ''}',
          key: const Key('wc_turn'),
          style: _body(15),
        ),
        const SizedBox(height: 6),
        _card(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(e.chain.join(' ← '), key: const Key('wc_chain'), textAlign: TextAlign.center, style: _title(17)),
              const SizedBox(height: 4),
              Text('الجاي يبدأ بـ «${e.need}»', key: const Key('wc_need'), style: _body(14)),
            ],
          ),
        ),
        _scoreList(e.names, e.scores, const []),
        if (e.over) ...[
          _winnerBlock(e.names, e.scores, e.winners),
        ] else if (myTurn) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const Key('wc_input'),
              controller: _ctrl,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                hintText: 'كلمة واحدة',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(height: 8),
          _btn(const Key('wc_send'), 'ضيف الكلمة', _send),
        ] else
          Text('استنى دورك', style: _body(14)),
      ],
    );
  }
}

// ---------------------------------------------------------- first letter --

class FirstLetterLinkView extends StatefulWidget {
  final SeatedLinkGame<FirstLetterEngine> c;
  const FirstLetterLinkView(this.c, {super.key});

  @override
  State<FirstLetterLinkView> createState() => _FirstLetterLinkViewState();
}

class _FirstLetterLinkViewState extends State<FirstLetterLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final w = _ctrl.text.trim();
    if (w.isEmpty) return;
    widget.c.act({'a': 'word', 'word': w});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    final myTurn = !e.over && e.seatOnTurn == me;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('أول حرف', style: _title(22)),
        Text(
          'الجولة ${e.round + 1} من ${FirstLetterEngine.roundsEach}',
          style: _body(14),
        ),
        const SizedBox(height: 6),
        _card(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${e.category} بـ«${e.letter}»',
                key: const Key('fl_cat'),
                style: _title(19),
              ),
              const SizedBox(height: 4),
              Text(
                e.roundWords.isEmpty ? 'مفيش كلمات لسه' : e.roundWords.join(' • '),
                key: const Key('fl_said'),
                textAlign: TextAlign.center,
                style: _body(14),
              ),
            ],
          ),
        ),
        _scoreList(e.names, e.scores, const []),
        if (e.over) ...[
          _winnerBlock(e.names, e.scores, e.winners),
        ] else if (myTurn) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const Key('fl_input'),
              controller: _ctrl,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                hintText: 'كلمة واحدة',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(height: 8),
          _btn(const Key('fl_send'), 'قول كلمتك', _send),
        ] else
          Text('استنى دورك', style: _body(14)),
      ],
    );
  }
}

// ------------------------------------------------------------------ bluff --

class BluffLinkView extends StatefulWidget {
  final SeatedLinkGame<BluffEngine> c;
  const BluffLinkView(this.c, {super.key});

  @override
  State<BluffLinkView> createState() => _BluffLinkViewState();
}

class _BluffLinkViewState extends State<BluffLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final w = _ctrl.text.trim();
    if (w.isEmpty) return;
    widget.c.act({'a': 'fake', 'round': widget.c.engine.round, 'text': w});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('خلصت الأسئلة', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 6),
          _winnerBlock(e.names, e.scores, e.winners),
        ],
      );
    }
    final sentCount = e.sent.where((s) => s).length;
    final votedCount = e.votes.where((v) => v >= 0).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('الخدعة', style: _title(22)),
        Text('السؤال ${e.round + 1} من ${BluffEngine.rounds}', style: _body(14)),
        const SizedBox(height: 6),
        _card(
          Text(
            e.promptText,
            key: const Key('bl_prompt'),
            textAlign: TextAlign.center,
            style: _title(18),
          ),
        ),
        if (e.phase == 'write') ...[
          if (e.fakeOf(me).isNotEmpty) ...[
            Text('خدعتك: ${e.fakeOf(me)}', key: const Key('bl_mine'), style: _body(15)),
            const SizedBox(height: 6),
            Text('استنى الباقيين ($sentCount من ${e.names.length})', key: const Key('bl_waiting'), style: _body(14)),
          ] else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('bl_input'),
                controller: _ctrl,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  hintText: 'اكتب إجابة مقنعة (مش الصح)',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(height: 8),
            _btn(const Key('bl_send'), 'ابعت خدعتك', _send),
          ],
        ] else if (e.phase == 'vote') ...[
          for (var i = 0; i < e.options.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton(
                key: Key('bl_opt_$i'),
                style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                  backgroundColor: e.myPick == i
                      ? const Color(0xFF2BB8D9).withValues(alpha: 0.18)
                      : Colors.white,
                  side: const BorderSide(color: Color(0xFF2BB8D9), width: 2),
                  padding: const EdgeInsets.all(12),
                  minimumSize: const Size(double.infinity, 0),
                ),
                onPressed: e.myPick >= 0
                    ? null
                    : () => c.act({'a': 'vote', 'round': e.round, 'pick': i}),
                child: Text(e.options[i], textAlign: TextAlign.center, style: _title(16)),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            e.myPick >= 0
                ? 'اخترت. استنى الباقيين ($votedCount من ${e.names.length})'
                : 'اختار الإجابة اللي تفتكرها الصح',
            key: const Key('bl_waiting'),
            style: _body(14),
          ),
        ] else ...[
          Text(
            'الإجابة الصح: ${e.truthText}',
            key: const Key('bl_truth'),
            style: _title(18),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < e.options.length; i++)
            Text(
              '${e.options[i]}${e.options[i] == e.truthText ? ' (الصح)' : ''} — ${e.countList.length > i ? e.countList[i] : 0} صوت',
              key: Key('bl_count_$i'),
              style: _body(15),
            ),
          const SizedBox(height: 6),
          _scoreList(e.names, e.scores, e.roundPts),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('bl_next'),
              'السؤال الجاي',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}


// -------------------------------------------------------------------- spy --

class SpyLinkView extends StatefulWidget {
  final SeatedLinkGame<SpyEngine> c;
  const SpyLinkView(this.c, {super.key});

  @override
  State<SpyLinkView> createState() => _SpyLinkViewState();
}

class _SpyLinkViewState extends State<SpyLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final w = _ctrl.text.trim();
    if (w.isEmpty) return;
    widget.c.act({'a': 'clue', 'round': widget.c.engine.round, 'text': w});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('خلصت الجولات', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 6),
          _winnerBlock(e.names, e.scores, e.winners),
        ],
      );
    }
    final myTurn = e.phase == 'clues' && e.seatOnTurn == me;
    // The host holds the real engine and knows the spy's seat; a guest only
    // carries the flag the host sent it.
    final isSpy = e.isSpy || me == e.spySeat;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('الجاسوس', style: _title(22)),
        Text(
          'الجولة ${e.round + 1} من ${SpyEngine.rounds}',
          style: _body(14),
        ),
        const SizedBox(height: 6),
        _card(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isSpy ? 'انت الجاسوس!' : 'الكلمة: ${e.word}',
                key: const Key('sp_word'),
                style: _title(20, color: isSpy ? const Color(0xFFE5484D) : null),
              ),
              const SizedBox(height: 4),
              Text(
                isSpy
                    ? 'مش عارف الكلمة. اسمع الكلام وخمّن من بعيد.'
                    : 'الموضوع: ${e.categoryText}',
                key: const Key('sp_role'),
                textAlign: TextAlign.center,
                style: _body(14),
              ),
            ],
          ),
        ),
        if (e.clues.isNotEmpty)
          Text(
            [
              for (var i = 0; i < e.clues.length; i++)
                '${e.names[i < e.clueBy.length ? e.clueBy[i] : 0]}: ${e.clues[i]}',
            ].join('  •  '),
            key: const Key('sp_clues'),
            textAlign: TextAlign.center,
            style: _body(15),
          ),
        const SizedBox(height: 6),
        if (e.phase == 'clues') ...[
          Text(
            myTurn ? 'دورك: قول كلمة واحدة' : 'دور ${e.names[e.seatOnTurn]}',
            key: const Key('sp_turn'),
            style: _body(15),
          ),
          if (myTurn) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('sp_input'),
                controller: _ctrl,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  hintText: 'كلمة واحدة بس',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(height: 8),
            _btn(const Key('sp_send'), 'قول الكلمة', _send),
          ],
        ] else if (e.phase == 'vote') ...[
          Text('مين الجاسوس في رأيك؟', style: _body(15)),
          const SizedBox(height: 4),
          for (var i = 0; i < e.names.length; i++)
            if (i != me)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: OutlinedButton(
                  key: Key('sp_vote_$i'),
                  style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: e.myPick == i
                        ? const Color(0xFF2BB8D9).withValues(alpha: 0.18)
                        : Colors.white,
                    side: const BorderSide(color: Color(0xFF2BB8D9), width: 2),
                    padding: const EdgeInsets.all(12),
                    minimumSize: const Size(double.infinity, 0),
                  ),
                  onPressed: e.myPick >= 0
                      ? null
                      : () => c.act({'a': 'vote', 'round': e.round, 'pick': i}),
                  child: Text(e.names[i], style: _title(16)),
                ),
              ),
          const SizedBox(height: 6),
          Text(
            e.myPick >= 0
                ? 'صوّتت. استنى الباقيين (${e.votes.where((v) => v >= 0).length} من ${e.names.length})'
                : 'اختار واحد',
            key: const Key('sp_waiting'),
            style: _body(14),
          ),
        ] else ...[
          Text(
            e.spyCaught == 1
                ? 'مسكنا الجاسوس: ${e.names[e.spySeat]}'
                : 'الجاسوس كان ${e.names[e.spySeat]} وهرب',
            key: const Key('sp_result'),
            textAlign: TextAlign.center,
            style: _title(18),
          ),
          const SizedBox(height: 4),
          Text(
            'الكلمة كانت: ${e.word}',
            key: const Key('sp_word_reveal'),
            style: _body(15),
          ),
          const SizedBox(height: 6),
          _scoreList(e.names, e.scores, e.roundPts),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('sp_next'),
              'الجولة الجاية',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}


// ------------------------------------------------------------- travel bag --

class TravelBagLinkView extends StatefulWidget {
  final SeatedLinkGame<TravelBagEngine> c;
  const TravelBagLinkView(this.c, {super.key});

  @override
  State<TravelBagLinkView> createState() => _TravelBagLinkViewState();
}

class _TravelBagLinkViewState extends State<TravelBagLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final w = _ctrl.text.trim();
    if (w.isEmpty) return;
    widget.c.act({'a': 'recall', 'text': w});
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    final myTurn = !e.over && e.seatOnTurn == me;
    // The bag is hidden from whoever has to remember it.
    final hideBag = e.hidden || myTurn;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('خلصت الشنطة', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 6),
          _scoreList(e.names, e.scores, const []),
          const SizedBox(height: 6),
          _winnerBlock(e.names, e.scores, e.winners),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('شنطة السفر', style: _title(22)),
        Text(
          'الشيلة ${e.bag.length} • دور ${e.names[e.seatOnTurn]}',
          key: const Key('tb_turn'),
          style: _body(15),
        ),
        const SizedBox(height: 6),
        _card(
          hideBag
              ? Text(
                  'الشنطة مخفية عنك. افتكرها كلها واكتبها بالترتيب.',
                  key: const Key('tb_hidden'),
                  textAlign: TextAlign.center,
                  style: _title(16),
                )
              : Text(
                  e.bag.join(' • '),
                  key: const Key('tb_bag'),
                  textAlign: TextAlign.center,
                  style: _title(17),
                ),
        ),
        _scoreList(e.names, e.scores, const []),
        if (myTurn) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const Key('tb_input'),
              controller: _ctrl,
              textAlign: TextAlign.center,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                hintText: 'اكتب الشنطة كلها وبعدها حاجتك، بفاصلة',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(height: 8),
          _btn(const Key('tb_send'), 'ضيف للشنطة', _send),
        ] else
          Text('استنى دورك', style: _body(14)),
      ],
    );
  }
}


// --------------------------------------------------------- truth or lie --

class TruthOrLieLinkView extends StatelessWidget {
  final SeatedLinkGame<TruthOrLieEngine> c;
  const TruthOrLieLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('خلصت الجمل', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 6),
          _winnerBlock(e.names, e.scores, e.winners),
        ],
      );
    }
    final myVote = e.myPick;
    final doneCount = e.votes.where((v) => v >= 0 || v == -3).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('حقيقة أو هبد', style: _title(22)),
        Text('الجملة ${e.round + 1} من ${TruthOrLieEngine.rounds}', style: _body(14)),
        const SizedBox(height: 6),
        _card(
          Text(
            e.statementText,
            key: const Key('tl_statement'),
            textAlign: TextAlign.center,
            style: _title(17),
          ),
        ),
        if (!e.revealed) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _btn(
                const Key('tl_true'),
                'حقيقة',
                myVote >= 0
                    ? null
                    : () => c.act({'a': 'vote', 'round': e.round, 'pick': 1}),
                color: const Color(0xFF2BB8D9),
              ),
              const SizedBox(width: 12),
              _btn(
                const Key('tl_lie'),
                'هبد',
                myVote >= 0
                    ? null
                    : () => c.act({'a': 'vote', 'round': e.round, 'pick': 0}),
                color: const Color(0xFFFF8A3D),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            myVote >= 0
                ? 'جاوبت. استنى الباقيين ($doneCount من ${e.names.length})'
                : 'اختار في السر',
            key: const Key('tl_waiting'),
            style: _body(14),
          ),
          if (me == 0 && myVote >= 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton(
                key: const Key('tl_close'),
                onPressed: () => c.act({'a': 'close', 'round': e.round}),
                child: Text('اكشف دلوقتي', style: _body(14)),
              ),
            ),
        ] else ...[
          Text(
            e.answerTrue ? 'حقيقة' : 'هبد',
            key: const Key('tl_answer'),
            style: _title(20, color: const Color(0xFF2BB8D9)),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              e.explainText,
              key: const Key('tl_explain'),
              textAlign: TextAlign.center,
              style: _body(14),
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < e.names.length; i++)
            Text(
              '${e.names[i]}: ${e.votes[i] == 1 ? 'حقيقة' : e.votes[i] == 0 ? 'هبد' : 'ما جاوبش'}',
              key: Key('tl_vote_$i'),
              style: _body(14),
            ),
          const SizedBox(height: 6),
          _scoreList(e.names, e.scores, e.roundPts),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('tl_next'),
              'الجملة الجاية',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- auction --

class AuctionLinkView extends StatelessWidget {
  final SeatedLinkGame<AuctionEngine> c;
  const AuctionLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('خلص المزاد', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 6),
          _winnerBlock(e.names, e.scores, e.winnersList),
        ],
      );
    }
    final myBid = e.myBid;
    final doneCount = e.bids.where((b) => b >= 0).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('المزاد', style: _title(22)),
        Text('المزاد ${e.round + 1} من ${AuctionEngine.rounds}', style: _body(14)),
        const SizedBox(height: 6),
        _card(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(e.prizeText, key: const Key('au_prize'), style: _title(19)),
              const SizedBox(height: 4),
              Text(
                e.phase == 'results'
                    ? 'قيمته ${e.value} نقطة'
                    : 'قيمته مخفية لحد ما المزاد يقفل',
                key: const Key('au_value'),
                style: _body(14),
              ),
            ],
          ),
        ),
        if (e.phase == 'bid') ...[
          Text('زايد في السر: من ٠ لـ${AuctionEngine.maxBid}', style: _body(14)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var b = 0; b <= AuctionEngine.maxBid; b++)
                OutlinedButton(
                  key: Key('au_bid_$b'),
                  style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: myBid == b
                        ? const Color(0xFF2BB8D9).withValues(alpha: 0.18)
                        : Colors.white,
                    side: const BorderSide(color: Color(0xFF2BB8D9), width: 2),
                    minimumSize: const Size(56, 44),
                  ),
                  onPressed: myBid >= 0
                      ? null
                      : () => c.act({'a': 'bid', 'round': e.round, 'bid': b}),
                  child: Text('$b', style: _title(16)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            myBid >= 0
                ? 'زايدت. استنى الباقيين ($doneCount من ${e.names.length})'
                : 'اختار مزايدتك في السر',
            key: const Key('au_waiting'),
            style: _body(14),
          ),
        ] else ...[
          for (var i = 0; i < e.names.length; i++)
            Text(
              '${e.names[i]}: ${e.bids.length > i && e.bids[i] >= 0 ? 'زايد ${e.bids[i]}' : 'ما زايدش'}',
              key: Key('au_bid_of_$i'),
              style: _body(14),
            ),
          const SizedBox(height: 4),
          Text(
            e.winner >= 0
                ? 'خدها ${e.names[e.winner]}'
                : 'محدش خدها، المزايدة اتساوت',
            key: const Key('au_winner'),
            style: _title(17),
          ),
          const SizedBox(height: 6),
          _scoreList(e.names, e.scores, e.roundPts),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('au_next'),
              'المزاد الجاي',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}


// --------------------------------------------------------- secret number --

class SecretNumberLinkView extends StatefulWidget {
  final SeatedLinkGame<SecretNumberEngine> c;
  const SecretNumberLinkView(this.c, {super.key});

  @override
  State<SecretNumberLinkView> createState() => _SecretNumberLinkViewState();
}

class _SecretNumberLinkViewState extends State<SecretNumberLinkView> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final v = int.tryParse(_ctrl.text.trim());
    if (v == null) return;
    final e = widget.c.engine;
    widget.c.act({
      'a': e.phase == 'set' ? 'set' : 'guess',
      'round': e.round,
      'value': v,
    });
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.c, builder: (_, _) => _build());

  Widget _build() {
    final c = widget.c;
    final e = c.engine;
    if (e.names.isEmpty) return const SizedBox.shrink();
    final me = c.mySeat;
    if (e.over) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('خلصت الأرقام', key: const Key('grp_result'), style: _title(22)),
          const SizedBox(height: 6),
          _winnerBlock(e.names, e.scores, e.winners),
        ],
      );
    }
    final picker = e.pickerSeat;
    final iPick = picker == me;
    final myTurn = e.phase == 'guess' && e.seatOnTurn == me;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('الرقم السري', style: _title(22)),
        Text('الدور ${e.round + 1} من ${e.names.length}', style: _body(14)),
        const SizedBox(height: 6),
        _card(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                e.phase == 'results'
                    ? 'الرقم كان ${e.secret}'
                    : 'من ${e.low} لـ${e.high}',
                key: const Key('sn_range'),
                style: _title(18),
              ),
              const SizedBox(height: 4),
              Text(
                iPick
                    ? 'انت اللي اخترت الرقم. خليه في سرك.'
                    : 'اللي بيختار: ${e.names[picker]}',
                key: const Key('sn_picker'),
                style: _body(14),
              ),
            ],
          ),
        ),
        if (e.guesses.isNotEmpty)
          Text(
            [
              for (var i = 0; i < e.guesses.length; i++)
                '${e.names[i < e.guessBy.length ? e.guessBy[i] : 0]}: ${e.guesses[i]}',
            ].join('  •  '),
            key: const Key('sn_guesses'),
            textAlign: TextAlign.center,
            style: _body(14),
          ),
        const SizedBox(height: 6),
        if (e.phase == 'set') ...[
          if (iPick) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('sn_input'),
                controller: _ctrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  hintText: 'رقم من ١ لـ١٠٠',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(height: 8),
            _btn(const Key('sn_send'), 'حدد الرقم', _send),
          ] else
            Text('استنى ${e.names[picker]} يختار', style: _body(14)),
        ] else if (e.phase == 'guess') ...[
          if (myTurn) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('sn_input'),
                controller: _ctrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  hintText: 'خمّن',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(height: 8),
            _btn(const Key('sn_send'), 'خمّن', _send),
          ] else
            Text(
              'دور ${e.names[e.seatOnTurn]}',
              key: const Key('sn_turn'),
              style: _body(14),
            ),
        ] else ...[
          Text(
            e.guesser >= 0 ? 'خداها ${e.names[e.guesser]}' : 'خلص الدور',
            key: const Key('sn_result'),
            style: _title(18),
          ),
          const SizedBox(height: 6),
          _scoreList(e.names, e.scores, e.roundPts),
          const SizedBox(height: 8),
          if (me == 0)
            _btn(
              const Key('sn_next'),
              'الدور الجاي',
              () => c.act({'a': 'next', 'round': e.round}),
            )
          else
            Text('استنى الهوست', style: _body(14)),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------- connect 4 --

class Connect4LinkView extends StatelessWidget {
  final SeatedLinkGame<Connect4LinkEngine> c;
  const Connect4LinkView(this.c, {super.key});

  static const _p1 = Color(0xFFE5484D);
  static const _p2 = Color(0xFFF5B800);

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    final e = c.engine;
    if (e.names.length != 2) return const SizedBox.shrink();
    final me = c.mySeat;
    final g = e.game;
    final myTurn = !e.over && e.turnSeat == me;
    final status = g.winner != null
        ? 'الفايز: ${e.names[g.winner! - 1]}'
        : g.isDraw
        ? 'تعادل'
        : myTurn
        ? 'دورك'
        : 'دور ${e.names[e.turnSeat]}';
    final line = {for (final (r, col) in g.winningLine) r * 10 + col};
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('أربعة في صف', style: _title(22)),
        Text('انت ${me == 0 ? 'الأحمر' : 'الأصفر'}  |  ${e.wins0} : ${e.wins1}',
            style: _body(14)),
        const SizedBox(height: 4),
        Text(status, key: const Key('grp_status'), style: _title(18)),
        const SizedBox(height: 8),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF2B6CFF),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                for (var r = Connect4Engine.rows - 1; r >= 0; r--)
                  Row(
                    children: [
                      for (var col = 0; col < Connect4Engine.columns; col++)
                        Expanded(
                          child: GestureDetector(
                            key: Key('c4_${r}_$col'),
                            behavior: HitTestBehavior.opaque,
                            onTap: myTurn
                                ? () => c.act({'a': 'drop', 'col': col})
                                : null,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Container(
                                margin: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: g.board[r][col] == 0
                                      ? Colors.white
                                      : g.board[r][col] == 1
                                      ? _p1
                                      : _p2,
                                  border: line.contains(r * 10 + col)
                                      ? Border.all(color: Colors.white, width: 4)
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- checkers --

/// الضامة over two phones. Each player sees their own pieces at the bottom:
/// the second phone shows the board turned around.
class CheckersLinkView extends StatefulWidget {
  final SeatedLinkGame<CheckersLinkEngine> c;
  const CheckersLinkView(this.c, {super.key});

  @override
  State<CheckersLinkView> createState() => _CheckersLinkViewState();
}

class _CheckersLinkViewState extends State<CheckersLinkView> {
  int? _selRow; // in real board coordinates
  int? _selCol;
  List<CheckersMove> _legal = const [];

  SeatedLinkGame<CheckersLinkEngine> get c => widget.c;
  CheckersLinkEngine get e => c.engine;
  bool get _flip => c.mySeat == 1;

  int _d(int v) => _flip ? 7 - v : v; // real <-> displayed (its own inverse)

  void _tap(int dr, int dc) {
    final r = _d(dr), col = _d(dc);
    final g = e.game;
    if (e.over || e.turnSeat != c.mySeat) return;
    if (_selRow != null) {
      for (final m in _legal) {
        if (m.toRow == r && m.toCol == col) {
          c.act({
            'a': 'move',
            'fr': m.fromRow,
            'fc': m.fromCol,
            'tr': m.toRow,
            'tc': m.toCol,
          });
          setState(() {
            _selRow = null;
            _selCol = null;
            _legal = const [];
          });
          return;
        }
      }
    }
    if (CheckersEngine.ownerOf(g.board[r][col]) == g.turn) {
      final moves = g.legalMovesFrom(r, col);
      setState(() {
        _selRow = moves.isEmpty ? null : r;
        _selCol = moves.isEmpty ? null : col;
        _legal = moves;
      });
    } else {
      setState(() {
        _selRow = null;
        _selCol = null;
        _legal = const [];
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (_, _) => _build());

  Widget _build() {
    if (e.names.length != 2) return const SizedBox.shrink();
    final g = e.game;
    final me = c.mySeat;
    final myTurn = !e.over && e.turnSeat == me;
    final status = g.winner != null
        ? 'الفايز: ${e.names[g.winner! - 1]}'
        : g.isDraw
        ? 'تعادل'
        : myTurn
        ? (g.inChain
              ? 'كمّل الأكل'
              : g.hasCapture(g.turn)
              ? 'الأكل إجباري'
              : 'دورك')
        : 'دور ${e.names[e.turnSeat]}';
    final shown = [
      for (var r = 0; r < 8; r++)
        [for (var col = 0; col < 8; col++) g.board[_d(r)][_d(col)]],
    ];
    // Selection and highlights are drawn on the turned board too.
    CheckersMove turned(CheckersMove m) => CheckersMove(
      fromRow: _d(m.fromRow),
      fromCol: _d(m.fromCol),
      toRow: _d(m.toRow),
      toCol: _d(m.toCol),
      capturedRow: m.capturedRow < 0 ? -1 : _d(m.capturedRow),
      capturedCol: m.capturedCol < 0 ? -1 : _d(m.capturedCol),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final side = (box.maxWidth.isFinite ? box.maxWidth : 360.0)
            .clamp(200.0, 420.0);
        final cell = side / 8;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('الضامة', style: _title(22)),
            Text(
              'انت ${me == 0 ? 'الأحمر' : 'الغامق'}  |  ${e.wins0} : ${e.wins1}',
              style: _body(14),
            ),
            const SizedBox(height: 4),
            Text(status, key: const Key('grp_status'), style: _title(18)),
            const SizedBox(height: 8),
            SizedBox(
              width: side,
              height: side,
              child: GestureDetector(
                key: const Key('ck_board'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  final col = (d.localPosition.dx / cell).floor();
                  final row = (d.localPosition.dy / cell).floor();
                  if (row < 0 || row > 7 || col < 0 || col > 7) return;
                  _tap(row, col);
                },
                child: CustomPaint(
                  painter: CheckersBoardPainter(
                    board: shown,
                    p1: kCheckersP1,
                    p2: kCheckersP2,
                    light: kCheckersLight,
                    dark: kCheckersDark,
                    selRow: _selRow == null ? null : _d(_selRow!),
                    selCol: _selCol == null ? null : _d(_selCol!),
                    legal: [for (final m in _legal) turned(m)],
                    chainRow: g.chainRow == null ? null : _d(g.chainRow!),
                    chainCol: g.chainCol == null ? null : _d(g.chainCol!),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
