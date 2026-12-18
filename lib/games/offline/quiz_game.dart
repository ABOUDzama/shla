import 'package:flutter/material.dart';
import '../../screens/global_player_selection_screen.dart';

import 'dart:async';
import 'package:flutter_animate/flutter_animate.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../services/raw_data_manager.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/audio_service.dart';
import '../../services/settings_service.dart';
import '../../services/played_history_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../data/arabic_count.dart';
import '../../data/quiz_data.dart';
import '../../data/quiz_packs.dart';

class QuizGame extends StatefulWidget {
  const QuizGame({super.key});
  @override
  State<QuizGame> createState() => _QuizGameState();
}

class _QuizGameState extends State<QuizGame> {
  Map<String, List<Map<String, String>>> questions = {};
  bool isLoadingData = true;
  bool isGeneratingAi = false;
  List<Map<String, String>> gameQuestions = [];
  int currentQuestionIndex = 0;
  bool showAnswer = false;
  // الباكات المختارة. الافتراضي الباك المختلط.
  List<String> selectedPackIds = [];
  final List<QuizPack> _packs = allQuizPacks();
  bool gameStarted = false;
  bool _offlineNoticeShown = false;
  bool _showIntro = true;

  // Multiplayer
  List<String> _players = [];
  Map<String, int> _playerScores = {};

  // Fixed 10-question match with a 15s/question timer.
  static const int _matchQuestions = 10;
  static const int _questionSeconds = 15;
  Timer? _questionTimer;
  int _secondsLeft = _questionSeconds;
  bool _matchOver = false;

  @override
  void dispose() {
    _questionTimer?.cancel();
    super.dispose();
  }

  // البنك كامل في lib/data/quiz_data.dart — ٥٤٨ سؤال في ١١ تصنيف، أوفلاين بالكامل.
  Map<String, List<Map<String, String>>> get _fallbackQuestions =>
      quizQuestionBank;

  @override
  void initState() {
    super.initState();
    _loadGameData();
    _loadSavedPacks();
  }

  Future<void> _loadSavedPacks() async {
    final saved = SettingsService.getSelectedQuizPacks();
    final valid = saved.where((id) => _packs.any((p) => p.id == id)).toList();
    if (!mounted) return;
    setState(() {
      selectedPackIds = valid.isEmpty ? [kMixedPackId] : valid;
    });
  }

  Future<void> _persistPacks() =>
      SettingsService.setSelectedQuizPacks(selectedPackIds);

  Future<void> _loadGameData() async {
    final rawData = await RawDataManager.loadLocalGameData('quiz_game') ?? {};

    if (rawData.containsKey('categories') && rawData['categories'] is Map) {
      Map<String, List<Map<String, String>>> parsedQuestions = {};
      final cats = rawData['categories'] as Map;
      cats.forEach((key, value) {
        if (value is List) {
          parsedQuestions[key.toString()] = List<Map<String, String>>.from(
            value.map(
              (e) => Map<String, String>.from(
                e.map((k, v) => MapEntry(k.toString(), v.toString())),
              ),
            ),
          );
        }
      });

      if (parsedQuestions.isNotEmpty) {
        if (mounted) {
          setState(() {
            questions = parsedQuestions;
            isLoadingData = false;
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        questions = _fallbackQuestions;
        isLoadingData = false;
      });
    }
  }

  void _openPlayerSelection() {
    if (selectedPackIds.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GlobalPlayerSelectionScreen(
          gameTitle: 'لعبة الأسئلة',
          minPlayers: 2,
          onStartGame: (ctx, selectedPlayers) {
            Navigator.pop(ctx);
            setState(() {
              _players = selectedPlayers;
              _playerScores = {for (var player in selectedPlayers) player: 0};
            });
            _startGame();
          },
        ),
      ),
    );
  }

  void _startGame() async {
    setState(() {
      isLoadingData = true;
      gameStarted = true;
    });

    try {
      gameQuestions = [];

      // الباكات أوفلاين بالكامل — مفيش أي طلب شبكة في اللعبة دي.
      await _loadOfflineQuestions();

      // Deduplicate questions by question text to ensure a clean library pool
      final uniqueQ = <String, Map<String, String>>{};
      for (var q in gameQuestions) {
        uniqueQ[q['question'] ?? ''] = q;
      }
      gameQuestions = uniqueQ.values.toList();

      // Filter out previously played questions
      final unplayed = await PlayedHistoryService.filterUnplayed(gameQuestions);
      if (unplayed.isNotEmpty) {
        gameQuestions = unplayed.map((e) {
          final m = Map<String, dynamic>.from(e);
          return m.map((k, v) => MapEntry(k.toString(), v.toString()));
        }).toList();
      }
    } catch (e) {
      debugPrint('Error fetching AI questions, falling back to local data: $e');
      if (gameQuestions.isEmpty) {
        await _loadOfflineQuestions();
      }
      if (mounted && !_offlineNoticeShown) {
        _offlineNoticeShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'أنت في وضع الأوفلاين أو حدث خطأ، تم تشغيل بنك الأسئلة المحلي',
            ),
          ),
        );
      }
    }

    gameQuestions.shuffle();

    // Fixed-length match: first 10 questions only.
    if (gameQuestions.length > _matchQuestions) {
      gameQuestions = gameQuestions.take(_matchQuestions).toList();
    }

    // Mark the first question as played immediately
    if (gameQuestions.isNotEmpty) {
      PlayedHistoryService.markAsPlayed(gameQuestions[0]['question'] ?? '');
    }

    if (!mounted) return;
    setState(() {
      currentQuestionIndex = 0;
      showAnswer = false;
      _matchOver = false;
      isLoadingData = false;
    });
    _startQuestionTimer();
  }

  void _startQuestionTimer() {
    _questionTimer?.cancel();
    _secondsLeft = _questionSeconds;
    _questionTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() {
          _secondsLeft = 0;
          showAnswer = true;
        });
        AudioService.playFailure();
      } else {
        setState(() => _secondsLeft--);
        AudioService.playTick();
      }
    });
  }

  Future<void> _loadOfflineQuestions() async {
    final ids = selectedPackIds.isEmpty ? [kMixedPackId] : selectedPackIds;
    // الباك المختلط بيسحب من الكل، فلو مختار مش محتاج غيره.
    final chosen = ids.contains(kMixedPackId)
        ? _packs.where((p) => p.id == kMixedPackId)
        : _packs.where((p) => ids.contains(p.id));
    for (final pack in chosen) {
      gameQuestions.addAll(pack.questions);
    }
  }

  Widget _buildPackCard(QuizPack pack) {
    final isSelected = selectedPackIds.contains(pack.id);
    return GestureDetector(
      onTap: () {
        setState(() {
          if (pack.id == kMixedPackId) {
            selectedPackIds = [kMixedPackId];
          } else {
            selectedPackIds.remove(kMixedPackId);
            if (isSelected) {
              selectedPackIds.remove(pack.id);
            } else {
              selectedPackIds.add(pack.id);
            }
          }
        });
        _persistPacks();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 156,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? FlatColors.tilePastels[1].withValues(alpha: 0.14)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? FlatColors.tilePastels[1] : FlatColors.border,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  pack.icon,
                  style: const TextStyle(
                    fontSize: 26,
                    fontFamilyFallback: FunkyText.emojiFallback,
                  ),
                ),
                const Spacer(),
                if (isSelected)
                  Icon(
                    Icons.check_circle,
                    size: 18,
                    color: FlatColors.tilePastels[1],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              pack.name,
              style: flatCairo(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              '${pack.level} · ${arabicQuestions(pack.count)}',
              style: flatCairo(
                fontSize: 12,
                color: FlatColors.ink.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _changeScore(String playerName, int delta) {
    setState(() {
      _playerScores[playerName] = (_playerScores[playerName] ?? 0) + delta;
    });
    if (delta > 0) {
      AudioService.playSuccess();
    } else {
      AudioService.playClick();
    }
  }

  void _nextQuestion() {
    _questionTimer?.cancel();
    setState(() {
      if (currentQuestionIndex + 1 < gameQuestions.length) {
        currentQuestionIndex++;
        showAnswer = false;
        // Mark as played when shown
        PlayedHistoryService.markAsPlayed(
          gameQuestions[currentQuestionIndex]['question'] ?? '',
        );
      } else {
        // Match over: fixed 10 questions, no reshuffle loop.
        _matchOver = true;
      }
    });
    if (!_matchOver) _startQuestionTimer();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingData) {
      return OfflineGameScaffold(
        title: 'تحدي المعرفة',
        backgroundColor: FunkyColors.amber,
        showAi: false,
        body: Center(child: CircularProgressIndicator(color: FlatColors.ink)),
      );
    }

    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'تحدي المعرفة',
        backgroundColor: FunkyColors.amber,
        showAi: false,
        body: GameIntroWidget(
          title: 'تحدي الأسئلة الكبرى',
          icon: '❓',
          variant: 'shot',
          description:
              'الموبايل واحد بيلف على اللاعبين، وكل واحد بيجاوب في دوره.\n'
              'قبل البداية بتختاروا الباك بتاع الأسئلة: ثقافة عامة، تاريخ، جغرافيا، علوم، رياضة، أو أي باك نزّلتوه.\n'
              'كل دور بيطلع سؤال بـ٤ اختيارات — تختار إجابة واحدة بس، والإجابة الصح بنقطة.\n'
              'مفيش وقت إجباري: خد وقتك في التفكير، بس مفيش رجوع بعد ما تختار.\n'
              'بعد آخر جولة، اللي جامع أكتر نقط هو اللي كسب. لو اتعادلوا، الشاشة بتقول تعادل ومحدش بياخد كأس لوحده.',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!gameStarted) {
      return OfflineGameScaffold(
        title: 'تحدي المعرفة',
        backgroundColor: FunkyColors.amber,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                Text(
                  'تحدي الأسئلة الكبرى',
                  style: flatCairo(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                    height: 1.3,
                  ),
                  textAlign: TextAlign.center,
                ),
                Text(
                  'اختار الباكات',
                  style: flatCairo(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: _packs.map(_buildPackCard).toList(),
                ),
                const SizedBox(height: 60),
                AnimatedOpacity(
                  opacity: selectedPackIds.isNotEmpty ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 300),
                  child: selectedPackIds.isNotEmpty
                      ? SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _openPlayerSelection,
                            style: ElevatedButton.styleFrom(
                              disabledBackgroundColor: FlatColors.ink
                                  .withValues(alpha: 0.14),
                              disabledForegroundColor: FlatColors.ink
                                  .withValues(alpha: 0.45),
                              backgroundColor: FlatColors.tilePastels[3],
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            child: Text(
                              'اختار الشلة وابدأ >',
                              style: flatCairo(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_matchOver) {
      final sorted = _playerScores.keys.toList()
        ..sort(
          (a, b) => (_playerScores[b] ?? 0).compareTo(_playerScores[a] ?? 0),
        );
      final bestScore = sorted.isEmpty ? 0 : (_playerScores[sorted.first] ?? 0);
      final topNames = sorted
          .where((p) => (_playerScores[p] ?? 0) == bestScore)
          .join(' و ');
      return OfflineGameScaffold(
        title: 'تحدي المعرفة',
        backgroundColor: FunkyColors.amber,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('🏆', style: flatCairo(fontSize: 80)),
                const SizedBox(height: 12),
                Text(
                  'خلصت الـ 10 أسئلة!',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                if (sorted.isEmpty) ...[
                  // No players: nothing to crown.
                ] else if (bestScore == 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'تعادل! محدش جاب ولا نقطة',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.mintDark,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Text(
                    'الفايز: $topNames 🎉',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.mintDark,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ...sorted.map(
                  (p) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '$p: ${_playerScores[p] ?? 0} نقطة',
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
                  onPressed: () {
                    setState(() {
                      gameStarted = false;
                      _matchOver = false;
                      _players.clear();
                      _playerScores.clear();
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    'العب تاني',
                    style: flatCairo(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    disabledBackgroundColor: FlatColors.ink.withValues(
                      alpha: 0.14,
                    ),
                    disabledForegroundColor: FlatColors.ink.withValues(
                      alpha: 0.45,
                    ),
                    backgroundColor: FlatColors.tilePastels[3],
                    foregroundColor: Colors.white,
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

    final currentQuestion = gameQuestions[currentQuestionIndex];
    final progress = (currentQuestionIndex + 1) / gameQuestions.length;

    return OfflineGameScaffold(
      title: 'تحدي المعرفة',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      actions: [
        IconButton(
          icon: Icon(Icons.refresh_rounded, color: FlatColors.ink),
          onPressed: () {
            _questionTimer?.cancel();
            setState(() {
              gameStarted = false;
              _matchOver = false;
              _players.clear();
            });
          },
        ),
      ],
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Progress Section
              Text(
                'سؤال ${currentQuestionIndex + 1} من ${gameQuestions.length}',
                style: flatCairo(
                  color: FlatColors.ink.withValues(alpha: 0.65),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: FlatColors.border,
                  color: FunkyColors.amber,
                  minHeight: 4,
                ),
              ),
              const SizedBox(height: 12),
              // Per-question countdown (15s).
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.timer,
                    size: 18,
                    color: _secondsLeft <= 5
                        ? FlatColors.mafia
                        : FlatColors.ink.withValues(alpha: 0.65),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$_secondsLeft ث',
                    style: flatCairo(
                      color: _secondsLeft <= 5
                          ? FlatColors.mafia
                          : FlatColors.ink.withValues(alpha: 0.65),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: _secondsLeft / _questionSeconds,
                  backgroundColor: FlatColors.border,
                  color: _secondsLeft <= 5
                      ? FlatColors.mafia
                      : FlatColors.tilePastels[2],
                  minHeight: 4,
                ),
              ),
              const SizedBox(height: 24),

              // Question Card
              GestureDetector(
                onTap: () {
                  if (!showAnswer) {
                    _questionTimer?.cancel();
                    setState(() => showAnswer = true);
                  }
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 40,
                  ),
                  decoration: FlatDecor.card(radius: 30),
                  child: Column(
                    children: [
                      Text(
                        currentQuestion['question'] ?? '',
                        textAlign: TextAlign.center,
                        style: flatCairo(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: FlatColors.ink,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 30),
                      if (!showAnswer)
                        Text(
                              'انقر لرؤية الإجابة 💡',
                              style:
                                  flatCairo(
                                    fontSize: 15,
                                    color: FlatColors.ink.withValues(
                                      alpha: 0.75,
                                    ),
                                    fontWeight: FontWeight.bold,
                                  ).copyWith(
                                    fontFamilyFallback: FunkyText.emojiFallback,
                                  ),
                            )
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .fade(duration: 1.5.seconds)
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: FlatColors.tileWhite,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: FlatColors.tilePastels[2],
                              width: 2,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'الإجابة الصحيحة:',
                                style: flatCairo(
                                  fontSize: 14,
                                  color: FlatColors.mintDark,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                currentQuestion['answer'] ?? '',
                                textAlign: TextAlign.center,
                                style: flatCairo(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: FlatColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ).animate().fadeIn().scale(),
                    ],
                  ),
                ),
              ).animate().slideY(begin: 0.1, end: 0, duration: 400.ms),

              const SizedBox(height: 24),

              // Scoreboard Section
              if (_players.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: FlatDecor.card(radius: 20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.stars,
                            color: Colors.amberAccent,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'لوحة النقاط',
                            style: flatCairo(
                              color: FlatColors.ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'لاعبين ${_players.length}',
                            style: flatCairo(
                              color: FlatColors.ink.withValues(alpha: 0.75),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Divider(color: FlatColors.border, height: 1),
                      ),
                      ..._players.map((pName) {
                        final score = _playerScores[pName] ?? 0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pName,
                                  style: flatCairo(
                                    color: FlatColors.ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '$score',
                                style: flatCairo(
                                  color: FlatColors.ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(width: 20),
                              GestureDetector(
                                onTap: () => _changeScore(pName, 1),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: FlatColors.tilePastels[2],
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.add,
                                    color: FlatColors.ink,
                                    size: 22,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: () => _changeScore(pName, -1),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: FlatColors.mafia,
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  child: const Icon(
                                    Icons.remove,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),

              const SizedBox(height: 30),

              // Bottom Area
              showAnswer
                  ? SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _nextQuestion,
                        style: ElevatedButton.styleFrom(
                          disabledBackgroundColor: FlatColors.ink.withValues(
                            alpha: 0.14,
                          ),
                          disabledForegroundColor: FlatColors.ink.withValues(
                            alpha: 0.45,
                          ),
                          backgroundColor: FlatColors.tilePastels[3],
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'السؤال التالي',
                              style: flatCairo(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_ios, size: 16),
                          ],
                        ),
                      ).animate().fadeIn().scale(),
                    )
                  : const SizedBox(
                      height: 50,
                    ), // Spacer spacing instead of button
            ],
          ),
        ),
      ),
    );
  }
}
