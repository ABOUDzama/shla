import 'package:flutter/material.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../services/raw_data_manager.dart';
import '../../services/score_service.dart';
import '../../data/five_seconds_data.dart';
import '../../services/ai_service.dart';
import '../../services/settings_service.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/audio_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/pool_deck.dart';

class FiveSecondsGame extends StatefulWidget {
  const FiveSecondsGame({super.key});

  @override
  State<FiveSecondsGame> createState() => _FiveSecondsGameState();
}

class _FiveSecondsGameState extends State<FiveSecondsGame> {
  List<Map<String, dynamic>> questions = [];
  bool isLoadingData = true;
  bool _showIntro = true;

  final List<Map<String, dynamic>> _fallbackQuestions = fiveSecondsData;

  int currentQuestionIndex = 0;
  List<int> _shuffledIndices = [];
  int _pointer = 0;
  bool isTimerRunning = false;
  int timeLeft = 5;
  Timer? timer;
  bool showAnswer = false;
  bool isQuestionRevealed = false; // New flag for fair play
  final List<String> _aiHistory = [];

  // Players: the point goes to whoever's turn it is.
  final List<Map<String, dynamic>> _players = [];
  int _currentPlayer = 0;
  bool _setupDone = false;

  // Fixed match: 3 rounds per player, then a final winner screen.
  static const int _roundsPerPlayer = 3;
  int _roundsPlayed = 0;
  bool _gameOver = false;

  void _generateAiQuestions() async {
    if (!SettingsService.isAiEnabled) return;

    try {
      final content = await AIService.fetchGameContent(
        'five_seconds',
        count: 15,
        history: _aiHistory,
      );
      List<Map<String, dynamic>> parsedQuestions = [];
      for (var item in content) {
        final question = item['question']?.toString() ?? '';
        if (question.isNotEmpty) {
          _aiHistory.add(question);
        }
        parsedQuestions.add({
          'question': item['question']?.toString() ?? 'سؤال غير معروف',
          'answers': ['...', '...', '...'],
          'icon': '⏱️',
        });
      }

      if (parsedQuestions.isNotEmpty) {
        setState(() {
          questions = parsedQuestions;
          _setupInitialGame();
          _pointer = 0;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم توليد أسئلة جديدة بالذكاء الاصطناعي! ✨'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل توليد محتوى AI: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Done
    }
  }

  @override
  void initState() {
    super.initState();
    _loadGameData();
  }

  Future<void> _loadGameData() async {
    final rawData = await RawDataManager.getGameData('five_seconds_game', {});

    if (rawData.containsKey('items') && rawData['items'] is List) {
      List<Map<String, dynamic>> parsedQuestions = [];
      for (var item in rawData['items']) {
        if (item is String) {
          parsedQuestions.add({
            'question': item,
            'answers': ['...', '...', '...'],
            'icon': '⏱️',
          });
        } else if (item is Map) {
          parsedQuestions.add({
            'question': item['question']?.toString() ?? 'سؤال غير معروف',
            'answers': item['answers'] is List
                ? List<String>.from(item['answers'])
                : ['...', '...', '...'],
            'icon': item['icon']?.toString() ?? '⏱️',
          });
        }
      }

      if (parsedQuestions.isNotEmpty) {
        if (mounted) {
          setState(() {
            questions = parsedQuestions;
            _setupInitialGame();
            isLoadingData = false;
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        questions = _fallbackQuestions;
        _setupInitialGame();
        isLoadingData = false;
      });
    }
  }

  void _setupInitialGame() {
    _shuffledIndices = PoolDeck(
      key: 'five_seconds.questions',
      size: questions.length,
    ).takeOrder(questions.length);
    if (_shuffledIndices.isNotEmpty) {
      currentQuestionIndex = _shuffledIndices[0];
    }
  }

  void startTimer() {
    if (isTimerRunning) return;
    AudioService.playClick();
    setState(() {
      isTimerRunning = true;
      isQuestionRevealed = true; // REVEAL ON START
      timeLeft = 5;
      showAnswer = false;
    });
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        timeLeft--;
      });
      AudioService.playTick();
      if (timeLeft <= 0) {
        timer.cancel();
        setState(() {
          isTimerRunning = false;
          showAnswer = true;
        });
        AudioService.playFailure();
      }
    });
  }

  void nextQuestion() {
    AudioService.playClick();
    timer?.cancel();
    // A round is done when we move on: after 3 rounds per player the
    // match ends with a winner screen instead of reshuffling forever.
    if (_players.isNotEmpty) {
      _roundsPlayed++;
      if (_roundsPlayed >= _players.length * _roundsPerPlayer) {
        setState(() {
          _gameOver = true;
          showAnswer = false;
          isQuestionRevealed = false;
          timeLeft = 5;
          isTimerRunning = false;
        });
        return;
      }
    }
    setState(() {
      _pointer++;
      if (_pointer >= _shuffledIndices.length) {
        _shuffledIndices.shuffle();
        _pointer = 0;
      }
      currentQuestionIndex = _shuffledIndices[_pointer];
      showAnswer = false;
      isQuestionRevealed = false; // HIDE FOR NEXT
      timeLeft = 5;
      isTimerRunning = false;
      // Rotate to the next player.
      if (_players.isNotEmpty) {
        _currentPlayer = (_currentPlayer + 1) % _players.length;
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingData || questions.isEmpty) {
      return OfflineGameScaffold(
        title: '⏱ تحدي الـ ٥ ثواني',
        backgroundColor: FunkyColors.magenta, // Deeper Pink
        showAi: false,
        body: Center(
          child: CircularProgressIndicator(color: FlatColors.ink),
        ),
      );
    }

    if (_showIntro) {
      return OfflineGameScaffold(
        title: '⏱ تحدي الـ ٥ ثواني',
        backgroundColor: FunkyColors.magenta,
        showAi: false,
        body: GameIntroWidget(
          title: '⏱ تحدي الـ ٥ ثواني',
          icon: '⏱️',
          description:
              'قدامك 5 ثواني بس عشان تجاوب على السؤال! تفتكر هتلحق؟\n\nاللعبة دي محتاجة تركيز وسرعة رهيبة!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_setupDone) {
      return OfflineGameScaffold(
        title: '⏱ تحدي الـ ٥ ثواني',
        backgroundColor: FunkyColors.magenta,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('⏱️', style: TextStyle(fontSize: 80)),
                const SizedBox(height: 16),
                Text(
                  'مين اللي هيلعب؟',
                  style: flatCairo(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'كل واحد ياخد دوره، واللي يجاوب صح ياخد نقطة!',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 15,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 40),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => GlobalPlayerSelectionScreen(
                          gameTitle: 'تحدي الـ ٥ ثواني',
                          minPlayers: 2,
                          onStartGame: (ctx, selectedPlayers) {
                            Navigator.pop(ctx);
                            ScoreService().setPlayers(selectedPlayers);
                            setState(() {
                              _players.clear();
                              _players.addAll(
                                selectedPlayers.map(
                                  (name) => {'name': name, 'score': 0},
                                ),
                              );
                              _currentPlayer = 0;
                              _roundsPlayed = 0;
                              _gameOver = false;
                              _setupDone = true;
                            });
                          },
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.people_alt, size: 28),
                  label: Text(
                    'اختار شلتك وابدأ!',
                    style: flatCairo(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.pink,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 20,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_gameOver) {
      final sorted = List<Map<String, dynamic>>.from(_players)
        ..sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));
      final topScore = sorted.isNotEmpty ? sorted.first['score'] as int : 0;
      final tied = sorted.where((p) => p['score'] as int == topScore).toList();
      final isDraw = tied.length > 1;
      return OfflineGameScaffold(
        title: '⏱ تحدي الـ ٥ ثواني',
        backgroundColor: FunkyColors.magenta,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🏆', style: TextStyle(fontSize: 80)),
                const SizedBox(height: 12),
                Text(
                  'خلصت الجولات!',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isDraw
                      ? 'تعادل بين ${tied.map((p) => p['name']).join(' و ')}! 🤝'
                      : 'الفايز: ${sorted.first['name']} 🎉',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.mintDark,
                  ),
                ),
                const SizedBox(height: 24),
                ...sorted.map(
                  (p) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '${p['name']}: ${p['score']} نقطة',
                      style: flatCairo(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () => setState(() {
                    _gameOver = false;
                    _setupDone = false;
                    _roundsPlayed = 0;
                  }),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    'العب تاني',
                    style: flatCairo(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.pink,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final currentQuestion = questions[currentQuestionIndex];
    return OfflineGameScaffold(
      title: '⏱ تحدي الـ ٥ ثواني',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: SafeArea(
        child: Column(
          children: [
            // Live scoreboard + current turn.
            if (_players.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  'دور: ${_players[_currentPlayer]['name']}  •  الجولة ${_roundsPlayed + 1} من ${_players.length * _roundsPerPlayer}',
                  style: flatCairo(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: _players.asMap().entries.map((entry) {
                    final i = entry.key;
                    final p = entry.value;
                    final isActive = i == _currentPlayer;
                    return Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                        border: isActive
                            ? Border.all(color: Colors.pink, width: 2)
                            : null,
                      ),
                      child: Text(
                        '${p['name']}: ${p['score']} ⭐',
                        style: flatCairo(
                          fontSize: 14,
                          fontWeight: isActive
                              ? FontWeight.w900
                              : FontWeight.bold,
                          color: FlatColors.ink,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Timer Circle
                      _buildTimerUI(),

                      const SizedBox(height: 30),

                      // Question Card
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 500),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: _buildQuestionCard(currentQuestion),
                      ),

                      const SizedBox(height: 30),

                      // Action Buttons
                      _buildActionButtons(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerUI() {
    return Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: CircularProgressIndicator(
            value: isTimerRunning ? timeLeft / 5 : 1.0,
            strokeWidth: 8,
            backgroundColor: FlatColors.border,
            valueColor: AlwaysStoppedAnimation<Color>(
              isTimerRunning && timeLeft <= 2
                  ? FlatColors.mafia
                  : FlatColors.tilePastels[5],
            ),
          ),
        ),
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            shape: BoxShape.circle,
            border: Border.all(color: FlatColors.border, width: 2),
          ),
          child: Center(
            child: Text(
              '$timeLeft',
              style: flatCairo(
                fontSize: 60,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
          ),
        ),
      ],
    ).animate(target: isTimerRunning ? 1 : 0).shimmer(duration: 2.seconds);
  }

  Widget _buildQuestionCard(Map<String, dynamic> currentQuestion) {
    return Container(
      key: ValueKey(isQuestionRevealed ? currentQuestionIndex : -1),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isQuestionRevealed) ...[
            Icon(
              Icons.help_outline_rounded,
              size: 80,
              color: FlatColors.tilePastels[5],
            ),
            const SizedBox(height: 20),
            Text(
              'استعد...',
              style: flatCairo(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'اضغط ابدأ لإظهار السؤال',
              style: flatCairo(color: Colors.grey[600]),
            ),
          ] else ...[
            Text(currentQuestion['icon'], style: const TextStyle(fontSize: 70)),
            const SizedBox(height: 20),
            Text(
              currentQuestion['question'],
              style: flatCairo(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
              textAlign: TextAlign.center,
            ),
            if (showAnswer) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Divider(thickness: 2),
              ),
              Text(
                'إجابات مقترحة:',
                style: flatCairo(
                  fontWeight: FontWeight.bold,
                  color: Colors.blueGrey,
                ),
              ),
              const SizedBox(height: 12),
              _buildAnswersGrid(currentQuestion['answers']),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildAnswersGrid(List<dynamic> answers) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.5,
      children: answers
          .map(
            (a) => Container(
              decoration: BoxDecoration(
                color: Colors.pink.shade50,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.pink.withValues(alpha: 0.1)),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(4),
              child: Text(
                a,
                style: flatCairo(
                  color: Colors.pink[800],
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildActionButtons() {
    if (!isTimerRunning && !showAnswer) {
      return ElevatedButton(
        onPressed: startTimer,
        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
          backgroundColor: Colors.white,
          foregroundColor: Colors.pink,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 60),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 0,
        ),
        child: Text(
          'ابدأ التحدي',
          style: flatCairo(fontSize: 24, fontWeight: FontWeight.w900),
        ),
      ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 2.seconds);
    }

    if (isTimerRunning) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              // The point goes to whoever's turn it is — not players[0].
              if (_players.isNotEmpty) {
                final name = _players[_currentPlayer]['name'] as String;
                setState(() {
                  _players[_currentPlayer]['score'] =
                      (_players[_currentPlayer]['score'] as int) + 1;
                });
                ScoreService().addScore(name, 1);
              }
              timer?.cancel();
              AudioService.playSuccess();
              setState(() {
                isTimerRunning = false;
                showAnswer = true;
              });
            },
            icon: const Icon(Icons.check_circle_outline, size: 32),
            label: Text(
              'جاوبت صح! ✅',
              style: flatCairo(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
              backgroundColor: FlatColors.mintDark,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              elevation: 0,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: nextQuestion,
              icon: const Icon(Icons.bolt_rounded, size: 30),
              label: Text(
                'التحدي التالي',
                style: flatCairo(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                backgroundColor: Colors.white,
                foregroundColor: Colors.pink[800],
                padding: const EdgeInsets.symmetric(vertical: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
