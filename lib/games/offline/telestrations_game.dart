import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'telestrations_logic.dart';

/// تليفون الرسم — the Telestrations chain on one phone.
///
/// The first player draws the secret word. The phone is handed on: the next
/// player sees only the drawing and writes a guess, the next draws that guess,
/// the next guesses that drawing. Nobody sees the earlier steps, and the whole
/// chain is revealed at the end.
class TelestrationsGame extends StatefulWidget {
  const TelestrationsGame({super.key, this.debugPlayers});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  static const String gameTitle = 'تليفون الرسم';

  @override
  State<TelestrationsGame> createState() => _TelestrationsGameState();
}

enum _Phase { setup, handover, draw, guess, roundBreak, reveal }

/// للتصوير بس: خطوط جاهزة على الكانفس بدل الرسم بالإيد (متطفي في الإنتاج).
bool kSeedDrawStrokes = false;

class _Stroke {
  _Stroke(this.color, this.points);

  final Color color;
  final List<Offset> points;
}

class _ChainEntry {
  _ChainEntry({
    required this.drawing,
    required this.player,
    this.text = '',
    List<_Stroke>? strokes,
  }) : strokes = strokes ?? <_Stroke>[];

  final bool drawing;
  final int player;
  final String text;
  final List<_Stroke> strokes;
}

class _TelestrationsGameState extends State<TelestrationsGame> {
  List<String> _players = const ['لاعب 1', 'لاعب 2', 'لاعب 3', 'لاعب 4'];
  bool _showIntro = true;
  _Phase _phase = _Phase.setup;
  int _step = 0;

  /// عدد الجولات: كل جولة = كل اللاعبين بيلفّوا مرة كاملة. صفر يعني
  /// «لحد ما تخرجوا» — السلسلة بتكمّل لحد ما حد يدوس وقف.
  int _rounds = 3;

  /// إجمالي الخطوات، أو null في وضع «لحد ما تخرجوا».
  int? get _totalSteps =>
      TelestrationsRounds.totalSteps(_players.length, _rounds);

  int get _roundNumber =>
      TelestrationsRounds.roundNumber(_step, _players.length);
  String _word = '';
  List<String> _choices = const [];
  final List<_ChainEntry> _chain = [];
  final List<_Stroke> _strokes = [];
  Color _color = FlatColors.ink;
  final TextEditingController _input = TextEditingController();

  static const String _title = TelestrationsGame.gameTitle;

  static final List<Color> _palette = [
    FlatColors.ink,
    Color(0xFFE5484D),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFF2B01E),
    Color(0xFF9B7EDE),
  ];

  @override
  void initState() {
    super.initState();
    final names = widget.debugPlayers;
    if (names != null && names.length >= 3) {
      _players = names;
      _showIntro = false;
      _phase = _Phase.setup;
    } else {
      _players = List.generate(4, (i) => PlayerNames.name(i));
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  bool get _isDrawStep => _step.isEven;

  void _startChain(int playerCount) {
    setState(() {
      _players =
          widget.debugPlayers ??
          List.generate(playerCount, (i) => PlayerNames.name(i));
      if (_players.length > playerCount) {
        _players = _players.sublist(0, playerCount);
      }
      _choices = TelestrationsWords.choices(seed: 5 + playerCount);
      _word = _choices.first;
      _chain.clear();
      _strokes.clear();
      _step = 0;
      _phase = _Phase.handover;
      _showIntro = false;
    });
  }

  void _reveal(int step) {
    setState(() {
      _strokes.clear();
      _input.clear();
      _step = step;
      _phase = _Phase.handover;
    });
  }

  void _beginStep() {
    setState(() {
      _phase = _isDrawStep ? _Phase.draw : _Phase.guess;
      _input.clear();
      _strokes.clear();
      if (kSeedDrawStrokes && _isDrawStep) {
        // بيت بسيط: سقف + حيطة + باب، عشان اللقطة توري إن الكانفس بيرسم.
        _strokes.addAll([
          _Stroke(_color, const [
            Offset(.18, .72),
            Offset(.18, .42),
            Offset(.50, .22),
            Offset(.82, .42),
            Offset(.82, .72),
            Offset(.18, .72),
          ]),
          _Stroke(_color, const [
            Offset(.40, .72),
            Offset(.40, .55),
            Offset(.60, .55),
            Offset(.60, .72),
          ]),
          _Stroke(_color, const [Offset(.28, .36), Offset(.28, .36)]),
        ]);
      }
    });
  }

  void _finishDraw() {
    setState(() {
      _chain.add(
        _ChainEntry(
          drawing: true,
          player: _step,
          strokes: List<_Stroke>.from(_strokes),
        ),
      );
      AudioService.playClick();
    });
    _afterEntry();
  }

  void _finishGuess() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _chain.add(_ChainEntry(drawing: false, player: _step, text: text));
      AudioService.playClick();
    });
    _afterEntry();
  }

  void _afterEntry() {
    if (TelestrationsRounds.endsChain(_step, _players.length, _rounds)) {
      setState(() => _phase = _Phase.reveal);
      AudioService.playWinVoice();
      return;
    }
    if (TelestrationsRounds.breaksRound(_step, _players.length, _rounds)) {
      // وضع «لحد ما تخرجوا»: وقفة بعد كل لفة كاملة، الشلة تختار تكمّل أو تشوف.
      setState(() => _phase = _Phase.roundBreak);
      AudioService.playWinVoice();
      return;
    }
    _reveal(_step + 1);
  }

  void _endChain() {
    setState(() => _phase = _Phase.reveal);
    AudioService.playWinVoice();
  }

  void _restart() {
    setState(() {
      _showIntro = false;
      _phase = _Phase.setup;
      _chain.clear();
      _strokes.clear();
      _step = 0;
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: _showIntro
          ? GameIntroWidget(
              icon: '✏️',
              title: _title,
              playersLabel: 'من ٣ لـ ٤ لاعبين على موبايل واحد',
              description:
                  'موبايل واحد بيلف ومحدش بيشوف اللي قبله: الأول بيرسم كلمة سرية، اللي بعده يشوف الرسمة بس ويكتب تخمينه، اللي بعده يرسم التخمين، واللي بعده يخمّن الرسمة الجديدة. وفي الآخر بنفك السلسلة كلها من الكلمة الأصلية لآخر تخمين — ودي الضحكة. ✏️',
              onStart: () => setState(() => _showIntro = false),
            )
          : _body(),
    );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.setup:
        return _setup();
      case _Phase.handover:
        return _handover();
      case _Phase.draw:
        return _drawStep();
      case _Phase.guess:
        return _guessStep();
      case _Phase.roundBreak:
        return _roundBreak();
      case _Phase.reveal:
        return _revealScreen();
    }
  }

  Widget _setup() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('كام واحد بيلعب؟', style: _t(20, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'من ٣ لـ ٤، وكل واحد بيلعب دوره لوحده',
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 18),
            Text('وكام جولة؟', style: _t(20, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'الجولة = كل اللاعبين بيلفّوا مرة. «لحد ما تخرجوا» بتكمّل لحد ما حد يقف.',
              textAlign: TextAlign.center,
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final r in [2, 3, 4, 0])
                  ChoiceChip(
                    key: Key('tel_rounds_$r'),
                    label: Text(
                      r == 0 ? 'لحد ما تخرجوا' : '$r جولات',
                      style: _t(13, w: FontWeight.w800),
                    ),
                    selected: _rounds == r,
                    onSelected: (_) => setState(() => _rounds = r),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            for (final count in [3, 4])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: 220,
                  child: FilledButton(
                    onPressed: () => _startChain(count),
                    child: Text(
                      '$count لاعبين',
                      style: _t(16, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _handover() {
    final name =
        _players[TelestrationsRounds.playerIndex(_step, _players.length)];
    final isDraw = _isDrawStep;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDraw ? Icons.edit : Icons.keyboard,
              size: 44,
              color: FlatColors.ink,
            ),
            const SizedBox(height: 10),
            Text('سلّم الموبايل لـ $name', style: _t(20, w: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
              _rounds == 0
                  ? 'جولة $_roundNumber'
                  : 'جولة $_roundNumber من $_rounds',
              style: _t(13, w: FontWeight.w800, color: FlatColors.mintDark),
            ),
            const SizedBox(height: 6),
            Text(
              isDraw
                  ? 'هيرسم اللي قبله، ومش هيشوف الكلمة الأصلية'
                  : 'هيشوف الرسمة بس ويكتب تخمينه',
              textAlign: TextAlign.center,
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: FilledButton(
                onPressed: _beginStep,
                child: Text(
                  'أنا $name، يلا',
                  style: _t(15, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundBreak() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.refresh_rounded, size: 46),
            const SizedBox(height: 10),
            Text('خلصت جولة $_roundNumber', style: _t(22, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'السلسلة لسه ماشية ومحدش شاف حاجة. تكمّلوا ولا تشوفوا اللي وصلت له؟',
              textAlign: TextAlign.center,
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 240,
              child: FilledButton(
                key: const Key('tel_continue'),
                onPressed: () => _reveal(_step + 1),
                child: Text(
                  'كمّلوا جولة كمان ▶️',
                  style: _t(15, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: 240,
              child: OutlinedButton(
                key: const Key('tel_stop'),
                onPressed: _endChain,
                child: Text('كفاية، شوفوا السلسلة 🎬', style: _t(15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canvas({
    bool interactive = true,
    required List<_Stroke> strokes,
    double? height,
    bool fit = false,
  }) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: interactive
          ? LayoutBuilder(
              builder: (context, c) {
                final size = Size(c.maxWidth, c.maxHeight);
                void addPoint(Offset p, {bool start = false}) {
                  setState(() {
                    if (start || _strokes.isEmpty) {
                      _strokes.add(_Stroke(_color, [_normalize(p, size)]));
                    } else {
                      _strokes.last.points.add(_normalize(p, size));
                    }
                  });
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (d) => addPoint(d.localPosition, start: true),
                  onPanUpdate: (d) => addPoint(d.localPosition),
                  child: CustomPaint(
                    size: size,
                    painter: _StrokesPainter(strokes: _strokes),
                  ),
                );
              },
            )
          : CustomPaint(
              painter: _StrokesPainter(strokes: strokes, fit: fit),
              child: const SizedBox.expand(),
            ),
    );
  }

  Widget _drawStep() {
    final name =
        _players[TelestrationsRounds.playerIndex(_step, _players.length)];
    final prompt = _step == 0 ? _word : _chain.last.text;
    return Column(
      children: [
        const SizedBox(height: 6),
        Text('$name بيرسم', style: _t(15, w: FontWeight.w900)),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: FlatColors.border, width: 2),
          ),
          child: Text(
            _step == 0 ? 'الكلمة: $prompt' : 'المطلوب رسمه: $prompt',
            style: _t(15, w: FontWeight.w900, color: FlatColors.playerBlue),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _canvas(strokes: _strokes),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final color in _palette)
              GestureDetector(
                onTap: () => setState(() => _color = color),
                child: Container(
                  width: 26,
                  height: 26,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _color == color
                          ? FlatColors.ink
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => setState(() {
                if (_strokes.isNotEmpty) _strokes.removeLast();
              }),
              child: Text('تراجع', style: _t(13)),
            ),
            TextButton(
              onPressed: () => setState(_strokes.clear),
              child: Text('امسح', style: _t(13)),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: _strokes.isEmpty ? null : _finishDraw,
              child: Text('خلصت الرسم', style: _t(14, color: Colors.white)),
            ),
          ],
        ),
        SizedBox(height: 10 + MediaQuery.of(context).viewPadding.bottom),
      ],
    );
  }

  Widget _guessStep() {
    final name =
        _players[TelestrationsRounds.playerIndex(_step, _players.length)];
    final drawing = _chain.last.strokes;
    return Column(
      children: [
        const SizedBox(height: 6),
        Text('$name يخمّن', style: _t(15, w: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(
          'شوف الرسمة بس واكتب تخمينك',
          style: _t(12, color: FlatColors.ink.withValues(alpha: 0.6)),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _canvas(interactive: false, strokes: drawing, fit: true),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  textAlign: TextAlign.right,
                  style: _t(15),
                  decoration: InputDecoration(
                    hintText: 'اكتب تخمينك',
                    hintStyle: _t(
                      14,
                      color: FlatColors.ink.withValues(alpha: 0.4),
                    ),
                    filled: true,
                    fillColor: FlatColors.tileWhite,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: FlatColors.border,
                        width: 2,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _finishGuess(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _finishGuess,
                child: Text('تم', style: _t(14, color: Colors.white)),
              ),
            ],
          ),
        ),
        SizedBox(height: 14 + MediaQuery.of(context).viewPadding.bottom),
      ],
    );
  }

  Widget _revealScreen() {
    final last = _chain.last;
    final finalGuess = last.drawing ? '' : last.text;
    final matched =
        finalGuess.isNotEmpty &&
        TelestrationsWords.isCorrect(finalGuess, _word);
    return Column(
      children: [
        const SizedBox(height: 8),
        Text('فك السلسلة', style: _t(20, w: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(
          matched ? 'السلسلة وصلت سليمة! 🎉' : 'شوف السلسلة اتلخبطت إزاي 😄',
          style: _t(13, color: FlatColors.ink.withValues(alpha: 0.65)),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              _revealCard(
                title: 'الكلمة الأصلية',
                value: _word,
                accent: FlatColors.playerBlue,
              ),
              for (var i = 0; i < _chain.length; i++)
                _revealCard(
                  title: _chain[i].drawing
                      ? '${_players[TelestrationsRounds.playerIndex(_chain[i].player, _players.length)]} رسم'
                      : '${_players[TelestrationsRounds.playerIndex(_chain[i].player, _players.length)]} خمّن',
                  value: _chain[i].drawing ? '' : _chain[i].text,
                  drawing: _chain[i].drawing ? _chain[i].strokes : null,
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            bottom: 12 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: SizedBox(
            width: 240,
            child: FilledButton(
              onPressed: _restart,
              child: Text('العبوا تاني', style: _t(16, color: Colors.white)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _revealCard({
    required String title,
    required String value,
    List<_Stroke>? drawing,
    Color? accent,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: _t(
              12,
              w: FontWeight.w900,
              color: accent ?? FlatColors.ink.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 4),
          if (drawing != null)
            SizedBox(
              height: 150,
              child: _canvas(interactive: false, strokes: drawing, fit: true),
            )
          else
            Text(value, style: _t(17, w: FontWeight.w900)),
        ],
      ),
    );
  }

  Offset _normalize(Offset p, Size size) =>
      Offset(p.dx / size.width, p.dy / size.height);
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter({required this.strokes, this.fit = false});

  final List<_Stroke> strokes;
  final bool fit;

  @override
  void paint(Canvas canvas, Size size) {
    var mx = size.width;
    var my = size.height;
    var dx = 0.0;
    var dy = 0.0;
    if (fit && strokes.isNotEmpty) {
      var minX = 1.0, minY = 1.0, maxX = 0.0, maxY = 0.0;
      for (final s in strokes) {
        for (final p in s.points) {
          if (p.dx < minX) minX = p.dx;
          if (p.dy < minY) minY = p.dy;
          if (p.dx > maxX) maxX = p.dx;
          if (p.dy > maxY) maxY = p.dy;
        }
      }
      final w = (maxX - minX).clamp(0.02, 1.0);
      final h = (maxY - minY).clamp(0.02, 1.0);
      const pad = 0.10;
      final sx = size.width / (w * (1 + 2 * pad));
      final sy = size.height / (h * (1 + 2 * pad));
      final scale = sx < sy ? sx : sy;
      mx = scale;
      my = scale;
      dx = (size.width - w * scale) / 2 - minX * scale;
      dy = (size.height - h * scale) / 2 - minY * scale;
    }
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      if (stroke.points.length == 1) {
        final p = Offset(
          stroke.points.first.dx * mx + dx,
          stroke.points.first.dy * my + dy,
        );
        canvas.drawCircle(p, 2.5, Paint()..color = stroke.color);
        continue;
      }
      final path = Path();
      final first = Offset(
        stroke.points.first.dx * mx + dx,
        stroke.points.first.dy * my + dy,
      );
      path.moveTo(first.dx, first.dy);
      for (var i = 1; i < stroke.points.length; i++) {
        final p = Offset(
          stroke.points[i].dx * mx + dx,
          stroke.points[i].dy * my + dy,
        );
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StrokesPainter old) => true;
}
