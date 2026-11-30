import 'package:flutter/material.dart';
import '../../widgets/base_game_scaffold.dart';
import '../../services/socket_service.dart';
import '../../services/audio_service.dart';
import 'dart:async';
import 'dart:math';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/funky_theme.dart';

class OddOneOutOnline extends StatefulWidget {
  final bool isHost;
  final String? roomCode;
  final String? opponentName;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const OddOneOutOnline({
    super.key,
    required this.isHost,
    this.roomCode,
    this.opponentName,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<OddOneOutOnline> createState() => _OddOneOutOnlineState();
}

class _OddOneOutOnlineState extends State<OddOneOutOnline> {
  bool answered = false;
  int lives = 3;
  int timeLeft = 10;
  List<String> _items = [];
  Timer? _timer;
  bool _started = false;

  // Current question (sent by the host with each round).
  String _oddOne = '';
  String _reason = '';
  String? _pickedAnswer;
  bool _isCorrect = false;
  bool _timedOut = false;
  // The answer is host-local until the round is judged: it is never in the
  // start/next broadcast (any client could read it off the wire and cheat).
  bool _revealed = false;
  String _hostOdd = '';
  String _hostReason = '';
  final List<int> _usedQuestions = [];

  // Same fallback bank as the offline game, plus a few extra rounds so
  // the game does not repeat after 3 questions when AI is off.
  static const List<Map<String, dynamic>> _questions = [
    {
      'items': ['تفاح', 'موز', 'برتقال', 'مانجو', 'فراولة', 'خيار'],
      'oddOne': 'خيار',
      'reason': 'كلهم فواكه ما عدا الخيار خضار 🥕',
    },
    {
      'items': ['أسد', 'نمر', 'فهد', 'قطة', 'كلب', 'تمساح'],
      'oddOne': 'تمساح',
      'reason': 'كلهم ثدييات ما عدا التمساح زواحف 🐊',
    },
    {
      'items': ['مصر', 'السعودية', 'الكويت', 'الإمارات', 'الأردن', 'فرنسا'],
      'oddOne': 'فرنسا',
      'reason': 'كلهم دول عربية ما عدا فرنسا دولة أوروبية 🇫🇷',
    },
    {
      'items': ['أحمر', 'أزرق', 'أخضر', 'أصفر', 'بنفسجي', 'دائرة'],
      'oddOne': 'دائرة',
      'reason': 'كلهم ألوان ما عدا الدائرة شكل هندسي 🔵',
    },
    {
      'items': ['سيارة', 'قطار', 'طائرة', 'سفينة', 'دراجة', 'كرسي'],
      'oddOne': 'كرسي',
      'reason': 'كلهم وسائل مواصلات ما عدا الكرسي أثاث 🪑',
    },
    {
      'items': ['قمر', 'شمس', 'نجم', 'كوكب', 'مذنب', 'سحابة'],
      'oddOne': 'سحابة',
      'reason': 'كلهم أجرام سماوية ما عدا السحابة في الغلاف الجوي ☁️',
    },
  ];

  @override
  void initState() {
    super.initState();
    _setupSocket();
  }

  void _setupSocket() {
    SocketService().socket.on('game_move', _onGameMoveHandler);
  }

  void _onGameMoveHandler(dynamic data) {
    if (!mounted) return;
    final Map<String, dynamic> move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data);

    if (move['game'] != 'odd_one_out') return;

    setState(() {
      if (move['type'] == 'start_game' || move['type'] == 'next_question') {
        final rawItems = move['shuffledItems'];
        if (rawItems is! List || rawItems.isEmpty) return;
        _started = true;
        answered = false;
        _pickedAnswer = null;
        _isCorrect = false;
        _timedOut = false;
        _revealed = false;
        _items = List<String>.from(rawItems.map((e) => e.toString()));
        _oddOne = '';
        _reason = '';
        timeLeft = 10;
        AudioService.playTick();
        _startTimer();
      } else if (move['type'] == 'pick_answer') {
        // Everyone locks on the first pick. Only the host knows the answer,
        // so it judges and broadcasts a 'reveal'; others wait for it.
        if (answered) return;
        answered = true;
        _timer?.cancel();
        _pickedAnswer = move['answer']?.toString();
        if (widget.isHost) {
          _judge(_pickedAnswer);
          return;
        }
      } else if (move['type'] == 'reveal') {
        answered = true;
        _timer?.cancel();
        _revealed = true;
        _timedOut = false;
        _pickedAnswer = move['answer']?.toString();
        _oddOne = move['oddOne']?.toString() ?? '';
        _reason = move['reason']?.toString() ?? '';
        _isCorrect = _pickedAnswer != null && _pickedAnswer == _oddOne;
        if (_isCorrect) {
          AudioService.playSuccess();
        } else {
          AudioService.playFailure();
        }
      } else if (move['type'] == 'timeout') {
        answered = true;
        _revealed = true;
        _timedOut = true;
        _timer?.cancel();
        _oddOne = move['oddOne']?.toString() ?? _oddOne;
        _reason = move['reason']?.toString() ?? _reason;
        AudioService.playFailure();
      }
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (timeLeft <= 0) {
        t.cancel();
        if (widget.isHost) _emitTimeout();
      } else {
        setState(() => timeLeft--);
      }
    });
  }

  // Host only: judge a pick (its own or a guest's) and broadcast the reveal.
  // Called from inside the move handler's setState, so no nested setState.
  void _judge(String? pick) {
    final reveal = {
      'game': 'odd_one_out',
      'type': 'reveal',
      'answer': pick,
      'oddOne': _hostOdd,
      'reason': _hostReason,
    };
    SocketService().sendGameMove(widget.roomCode, reveal);
    _revealed = true;
    _oddOne = _hostOdd;
    _reason = _hostReason;
    _isCorrect = pick != null && pick == _hostOdd;
    if (_isCorrect) {
      AudioService.playSuccess();
    } else {
      AudioService.playFailure();
    }
  }

  void _emitTimeout() {
    if (!widget.isHost) return;
    final moveData = {
      'game': 'odd_one_out',
      'type': 'timeout',
      'oddOne': _hostOdd,
      'reason': _hostReason,
    };
    SocketService().sendGameMove(widget.roomCode, moveData);
    _onGameMoveHandler(moveData);
  }

  @override
  void dispose() {
    _timer?.cancel();
    SocketService().socket.off('game_move', _onGameMoveHandler);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'odd_one_out',
      title: 'استخرج الغريب (أونلاين)',
      backgroundColor: FunkyColors.coral,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      body: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: AnimatedSwitcher(
                duration: 600.ms,
                child: _started ? _buildGameUI() : _buildWaitingUI(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingUI() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
              padding: const EdgeInsets.all(35),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white10),
              ),
              child: const Icon(
                Icons.search_rounded,
                size: 80,
                color: Colors.orangeAccent,
              ),
            )
            .animate(onPlay: (c) => c.repeat())
            .shimmer(duration: 2.seconds)
            .scale(duration: 800.ms, curve: Curves.elasticOut),
        const SizedBox(height: 30),
        Text(
          'طلع الغريب',
          style: GoogleFonts.cairo(
            fontSize: 40,
            fontWeight: FontWeight.bold,
            color: Colors.white,

          ),
        ),
        const SizedBox(height: 10),
        Text(
          'ركز وطلع الصورة المختلفة! 🔍',
          style: GoogleFonts.cairo(color: Colors.white54, fontSize: 16),
        ),

        const SizedBox(height: 50),

        if (widget.isHost)
          GestureDetector(
            onTap: _start,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.orangeAccent, Colors.deepOrangeAccent],
                ),
                borderRadius: BorderRadius.circular(35),
                boxShadow: [
                  const BoxShadow(color: Colors.black26, blurRadius: 10),
                ],
              ),
              child: Text(
                'ابدأ اللعبة 🚀',
                style: GoogleFonts.cairo(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ).animate().scale()
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'بانتظار المضيف يبدأ... 💤',
              style: GoogleFonts.cairo(color: Colors.white38, fontSize: 16),
            ),
          ),
      ],
    );
  }

  Widget _buildGameUI() {
    return Column(
      children: [
        // Timer
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
          decoration: BoxDecoration(
            color: (timeLeft < 4 ? Colors.redAccent : Colors.orangeAccent)
                .withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (timeLeft < 4 ? Colors.redAccent : Colors.orangeAccent)
                  .withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.timer_outlined,
                color: timeLeft < 4 ? Colors.redAccent : Colors.orangeAccent,
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                '$timeLeft',
                style: GoogleFonts.cairo(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: timeLeft < 4 ? Colors.redAccent : Colors.orangeAccent,
                ),
              ),
            ],
          ),
        ).animate(target: timeLeft < 4 ? 1 : 0).shake(),

        const SizedBox(height: 50),

        // Items Grid
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: Colors.white10),
            boxShadow: [const BoxShadow(color: Colors.black26, blurRadius: 10)],
          ),
          child: Wrap(
            spacing: 20,
            runSpacing: 20,
            alignment: WrapAlignment.center,
            children: _items.map((i) => _buildItemButton(i)).toList(),
          ),
        ).animate().fadeIn().scale(duration: 500.ms, curve: Curves.easeOutBack),

        if (answered && _revealed) ...[
          const SizedBox(height: 30),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                Text(
                  _timedOut
                      ? 'خلص الوقت! ⏰'
                      : (_isCorrect ? 'صح! 🎉' : 'غلط! 🙈'),
                  style: GoogleFonts.cairo(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _isCorrect && !_timedOut
                        ? Colors.greenAccent
                        : Colors.amberAccent,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'الغريب هو: $_oddOne',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (_reason.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _reason,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ],
            ),
          ).animate().fadeIn().scale(),
          if (widget.isHost) ...[
            const SizedBox(height: 30),
            GestureDetector(
              onTap: _nextQuestion,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 50,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Colors.orangeAccent, Colors.deepOrangeAccent],
                  ),
                  borderRadius: BorderRadius.circular(35),
                  boxShadow: [
                    const BoxShadow(color: Colors.black26, blurRadius: 10),
                  ],
                ),
                child: Text(
                  'السؤال اللي بعده ➡️',
                  style: GoogleFonts.cairo(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ).animate().scale(),
          ],
        ],
      ],
    );
  }

  Widget _buildItemButton(String icon) {
    return GestureDetector(
      onTap: answered ? null : () => _pick(icon),
      child:
          Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: Colors.white10),
                  boxShadow: [
                    const BoxShadow(color: Colors.black26, blurRadius: 10),
                  ],
                ),
                child: Center(
                  child: Text(icon, style: const TextStyle(fontSize: 50)),
                ),
              )
              .animate(target: answered ? 1 : 0)
              .scale(begin: const Offset(1, 1), end: const Offset(0.9, 0.9)),
    );
  }

  void _start() {
    if (!widget.isHost) return;
    _emitQuestion('start_game');
  }

  void _nextQuestion() {
    if (!widget.isHost) return;
    _emitQuestion('next_question');
  }

  void _emitQuestion(String type) {
    if (_usedQuestions.length >= _questions.length) _usedQuestions.clear();
    final available = List<int>.generate(_questions.length, (i) => i)
      ..removeWhere((i) => _usedQuestions.contains(i));
    final qIndex = available[Random().nextInt(available.length)];
    _usedQuestions.add(qIndex);
    final q = _questions[qIndex];
    final items = List<String>.from(q['items'] as List)..shuffle();
    // Broadcast WITHOUT oddOne/reason; the host keeps them locally.
    _hostOdd = q['oddOne'].toString();
    _hostReason = q['reason'].toString();
    final moveData = {
      'game': 'odd_one_out',
      'type': type,
      'shuffledItems': items,
      'timeLeft': 10,
    };
    SocketService().sendGameMove(widget.roomCode, moveData);
    _onGameMoveHandler(moveData);
  }

  void _pick(String i) {
    if (answered || !_started) return;
    final moveData = {
      'game': 'odd_one_out',
      'type': 'pick_answer',
      'answer': i,
    };
    SocketService().sendGameMove(widget.roomCode, moveData);
    // Host and guests alike run the same handler: it locks the round, and
    // on the host it also judges and broadcasts the reveal.
    _onGameMoveHandler(moveData);
  }
}
