import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_animate/flutter_animate.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../services/raw_data_manager.dart';
import '../../services/ai_service.dart';
import '../../services/settings_service.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/audio_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/pool_deck.dart';

class OddOneOut extends StatefulWidget {
  const OddOneOut({super.key});

  @override
  State<OddOneOut> createState() => _OddOneOutState();
}

class _OddOneOutState extends State<OddOneOut> {
  List<Map<String, dynamic>> questions = [];
  bool isLoadingData = true;
  bool _showIntro = true;
  final List<Map<String, dynamic>> _fallbackQuestions = [
    {
      'items': ['تفاح', 'موز', 'برتقال', 'مانجو', 'فراولة', 'خيار'],
      'oddOne': 'خيار',
      'reason': 'كلهم فواكه ما عدا الخيار خضار 🥕',
      'icon': '🍎',
    },
    {
      'items': ['أسد', 'نمر', 'فهد', 'قطة', 'كلب', 'تمساح'],
      'oddOne': 'تمساح',
      'reason': 'كلهم ثدييات ما عدا التمساح زواحف 🐊',
      'icon': '🦁',
    },
    {
      'items': ['مصر', 'السعودية', 'الكويت', 'الإمارات', 'الأردن', 'فرنسا'],
      'oddOne': 'فرنسا',
      'reason': 'كلهم دول عربية ما عدا فرنسا دولة أوروبية 🇫🇷',
      'icon': '🌍',
    },
  ];

  int currentIndex = 0;
  List<int> _shuffledIndices = [];
  int _pointer = 0;
  String? selectedAnswer;
  bool answered = false;
  int lives = 3;
  int timeLeft = 10;
  Timer? _timer;
  bool isGameOver = false;
  // Correct-answer score + persisted best (SettingsService highscore).
  int _score = 0;
  int _bestScore = 0;
  final List<String> _aiHistory = [];

  late List<String> _shuffledItems;

  @override
  void initState() {
    super.initState();
    _loadBest();
    _loadGameData();
  }

  Future<void> _loadBest() async {
    final best = await SettingsService.getHighScore('odd_one_out');
    if (mounted) setState(() => _bestScore = best);
  }

  void _saveBest() {
    if (_score > _bestScore) {
      _bestScore = _score;
      SettingsService.setHighScore('odd_one_out', _score);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadGameData() async {
    final rawData = await RawDataManager.getGameData('odd_one_out', {});
    List<Map<String, dynamic>> parsedQuestions = [];

    if (rawData.containsKey('questions') && rawData['questions'] is List) {
      for (var item in rawData['questions']) {
        if (item is Map && item['items'] is List) {
          parsedQuestions.add({
            'items': List<String>.from(item['items'].map((e) => e.toString())),
            'oddOne': item['oddOne']?.toString() ?? '',
            'reason': item['reason']?.toString() ?? '',
            'icon': item['icon']?.toString() ?? '❓',
          });
        }
      }
    }

    if (mounted) {
      setState(() {
        questions = parsedQuestions.isNotEmpty
            ? parsedQuestions
            : List.from(_fallbackQuestions);
        _shuffledIndices = PoolDeck(
          key: 'odd_one_out.questions',
          size: questions.length,
        ).takeOrder(questions.length);
        _pointer = 0;
        currentIndex = _shuffledIndices[0];
        _prepareQuestion();
        isLoadingData = false;
      });
    }
  }

  void _prepareQuestion() {
    final q = questions[currentIndex];
    List<String> items = List<String>.from(q['items']);

    // Only add decoys if we don't already have 6 items (related items)
    if (items.length < 6) {
      List<String> decoys = [];
      // Try to find decoys from other questions, but this is still "unrelated"
      // The AI will provide 6 related items, which is the preferred solution.
      for (var otherQ in questions) {
        if (otherQ == q) continue;
        for (var item in otherQ['items']) {
          if (!items.contains(item) && !decoys.contains(item)) {
            decoys.add(item);
          }
          if (decoys.length + items.length >= 6) break;
        }
        if (decoys.length + items.length >= 6) break;
      }
      items.addAll(decoys);
    }

    _shuffledItems = items..shuffle();
    timeLeft = 10;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timeLeft > 0) {
        setState(() {
          timeLeft--;
        });
        AudioService.playTick();
      } else {
        timer.cancel();
        _handleTimeout();
      }
    });
  }

  void _handleTimeout() {
    if (answered || isGameOver) return;
    setState(() {
      answered = true;
      lives--;
      if (lives <= 0) isGameOver = true;
    });
    if (isGameOver) _saveBest();
  }

  void _generateAiContent() async {
    if (!SettingsService.isAiEnabled) return;

    try {
      final content = await AIService.fetchGameContent(
        'odd_one_out',
        count: 10,
        history: _aiHistory,
      );
      if (!mounted) return;
      List<Map<String, dynamic>> aiQuestions = [];

      for (var item in content) {
        final oddOne = item['oddOne']?.toString() ?? '';
        if (oddOne.isNotEmpty) {
          _aiHistory.add(oddOne);
        }
        if (item['items'] is List && item['oddOne'] != null) {
          aiQuestions.add({
            'items': List<String>.from(item['items'].map((e) => e.toString())),
            'oddOne': item['oddOne'].toString(),
            'reason': item['reason']?.toString() ?? 'لا يوجد سبب محدد',
            'icon': item['icon']?.toString() ?? '✨',
          });
        }
      }
      if (_aiHistory.length > 50) {
        _aiHistory.removeRange(0, _aiHistory.length - 50);
      }

      if (aiQuestions.isNotEmpty) {
        setState(() {
          questions = aiQuestions;
          _shuffledIndices = List.generate(questions.length, (i) => i)
            ..shuffle();
          _pointer = 0;
          currentIndex = _shuffledIndices[0];
          selectedAnswer = null;
          answered = false;
          lives = 3;
          _score = 0;
          isGameOver = false;
          _prepareQuestion();
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم توليد أسئلة ذكية وجديدة! 🎯'),
              backgroundColor: FlatColors.mintDark,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل توليد محتوى AI: $e'),
            backgroundColor: FlatColors.mafia,
          ),
        );
      }
    } finally {
      // Done
    }
  }

  void _pickAnswer(String answer) {
    if (answered || isGameOver) return;
    _timer?.cancel();
    setState(() {
      selectedAnswer = answer;
      answered = true;
      if (answer != questions[currentIndex]['oddOne']) {
        AudioService.playFailure();
        lives--;
        if (lives <= 0) isGameOver = true;
      } else {
        AudioService.playSuccess();
        _score++;
      }
    });
    if (isGameOver) _saveBest();
  }

  void nextQuestion() {
    if (isGameOver) {
      _restartGame();
      return;
    }
    setState(() {
      _pointer++;
      if (_pointer >= _shuffledIndices.length) {
        _shuffledIndices = PoolDeck(
          key: 'odd_one_out.questions',
          size: questions.length,
        ).takeOrder(questions.length);
        _pointer = 0;
      }
      currentIndex = _shuffledIndices[_pointer];
      selectedAnswer = null;
      answered = false;
      _prepareQuestion();
    });
  }

  void _restartGame() {
    setState(() {
      lives = 3;
      _score = 0;
      isGameOver = false;
      _pointer = 0;
      _shuffledIndices = PoolDeck(
        key: 'odd_one_out.questions',
        size: questions.length,
      ).takeOrder(questions.length);
      currentIndex = _shuffledIndices[0];
      selectedAnswer = null;
      answered = false;
      _prepareQuestion();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'طلع الغريب',
        backgroundColor: FunkyColors.coral,
        showAi: false,
        body: GameIntroWidget(
          title: 'طلع الغريب',
          icon: '🔎',
          description:
              'هيظهرلك مجموعة حاجات، فيهم واحدة بس مختلفة ومكانها مش معاهم! تقدر تكتشفها في أقل من 10 ثواني؟\n\nاللعبة اللي بتمتحن ذكاءك وسرعة بديهتك!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (isLoadingData || questions.isEmpty) {
      return OfflineGameScaffold(
        title: 'طلع الغريب',
        backgroundColor: FunkyColors.amber,
        showAi: false,
        body: Center(
          child: CircularProgressIndicator(color: FlatColors.ink),
        ),
      );
    }

    final q = questions[currentIndex];
    final String oddOne = q['oddOne'] as String;

    return OfflineGameScaffold(
      title: 'طلع الغريب',
      backgroundColor: FunkyColors.amber,
      onAiRefresh: _generateAiContent,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // Lives and Timer Bar
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: List.generate(3, (index) {
                          return Icon(
                            index < lives
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: FlatColors.mafia,
                            size: 28,
                          );
                        }),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '⭐ $_score',
                          style: flatCairo(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: FlatColors.ink,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '00:${timeLeft.toString().padLeft(2, '0')}',
                          style: flatCairo(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: timeLeft <= 3
                                ? FlatColors.mafia
                                : FlatColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Timer Progress Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: timeLeft / 10,
                      backgroundColor: Colors.white,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        timeLeft <= 3 ? FlatColors.mafia : FlatColors.mintDark,
                      ),
                      minHeight: 8,
                    ),
                  ),
                ),

                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'أي واحد مش زي الباقيين؟',
                            style: flatCairo(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: FlatColors.ink,
                            ),
                          ),
                          const SizedBox(height: 24),
                          // 2x3 Grid of choices
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                            childAspectRatio: 2.2,
                            children: _shuffledItems.map((item) {
                              Color cardColor = Colors.white;
                              Color textColor = FlatColors.ink;
                              IconData? icon;

                              if (answered || isGameOver) {
                                if (item == oddOne) {
                                  cardColor = FlatColors.mintDark;
                                  textColor = Colors.white;
                                  icon = Icons.check_circle;
                                } else if (item == selectedAnswer) {
                                  cardColor = FlatColors.mafia;
                                  textColor = Colors.white;
                                  icon = Icons.cancel;
                                } else {
                                  cardColor = Colors.white.withValues(
                                    alpha: 0.6,
                                  );
                                  textColor = FlatColors.ink.withValues(
                                    alpha: 0.6,
                                  );
                                }
                              }

                              return GestureDetector(
                                    onTap: () => _pickAnswer(item),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cardColor,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Center(
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if ((answered || isGameOver) &&
                                                icon != null)
                                              Icon(
                                                icon,
                                                color: textColor,
                                                size: 18,
                                              ),
                                            if ((answered || isGameOver) &&
                                                icon != null)
                                              const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                item,
                                                style: flatCairo(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: textColor,
                                                ),
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                  .animate(
                                    delay:
                                        (_shuffledItems.indexOf(item) * 80).ms,
                                  )
                                  .fadeIn()
                                  .scale(
                                    begin: const Offset(0.85, 0.85),
                                    end: const Offset(1, 1),
                                  );
                            }).toList(),
                          ),
                          if (answered && !isGameOver) ...[
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.all(18),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: selectedAnswer == oddOne
                                    ? FlatColors.mintDark
                                    : FlatColors.mafia,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    selectedAnswer == oddOne
                                        ? '🎉 صح! الإجابة هي: $oddOne'
                                        : (selectedAnswer == null
                                              ? '⏰ خلص الوقت! الإجابة هي: $oddOne'
                                              : '❌ غلط! الإجابة الصح هي: $oddOne'),
                                    style: flatCairo(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    q['reason'],
                                    style: flatCairo(
                                      fontSize: 15,
                                      color: Colors.white,
                                      height: 1.4,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ).animate().fadeIn().moveY(begin: 20, end: 0),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: nextQuestion,
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: Text(
                                'سؤال جديد',
                                style: flatCairo(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                                elevation: 0,
                                backgroundColor: Colors.white,
                                foregroundColor: FlatColors.ink,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 40,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ).animate().fadeIn(),
                          ] else if (!isGameOver) ...[
                            const SizedBox(height: 20),
                            Text(
                              'اختار الإجابة الغريبة بسرعة! 👆',
                              style: flatCairo(
                                fontSize: 16,
                                color: FlatColors.ink,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Game Over Overlay
            if (isGameOver)
              Container(
                color: Colors.black.withValues(alpha: 0.85),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('💔', style: flatCairo(fontSize: 80)),
                      const SizedBox(height: 20),
                      Text(
                        'خسرت كل المحاولات!',
                        style: flatCairo(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'أجبت صح $_score',
                        style: flatCairo(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: FlatColors.day,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'أفضل نتيجة: $_bestScore',
                        style: flatCairo(fontSize: 16, color: Colors.white70),
                      ),
                      const SizedBox(height: 40),
                      ElevatedButton.icon(
                        onPressed: _restartGame,
                        icon: const Icon(Icons.play_arrow),
                        label: Text('حاول تاني'),
                        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                          elevation: 0,
                          backgroundColor: FlatColors.tilePastels[4],
                          foregroundColor: FlatColors.ink,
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
              ).animate().fadeIn(),
          ],
        ),
      ),
    );
  }
}
