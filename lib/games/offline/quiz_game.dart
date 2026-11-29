import 'package:flutter/material.dart';
import '../../screens/global_player_selection_screen.dart';

import 'dart:async';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../services/raw_data_manager.dart';
import '../../services/ai_service.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/audio_service.dart';
import '../../services/ai_cache_service.dart';
import '../../services/settings_service.dart';
import '../../services/played_history_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';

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
  List<String> selectedCategories = [];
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

  final Map<String, List<Map<String, String>>> _fallbackQuestions = {
    'ثقافة عامة': [
      {
        'question': 'ما هو أطول نهر في العالم؟',
        'answer': 'نهر النيل',
        'icon': '🌊',
      },
      {
        'question': 'ما هو أصل كلمة "أطلس" التي تطلق على كتاب الخرائط؟',
        'answer': 'يوناني',
        'icon': '🗺️',
      },
      {
        'question': 'ما هي أكبر دولة في العالم من حيث المساحة؟',
        'answer': 'روسيا',
        'icon': '🗺️',
      },
      {
        'question': 'ما هي عملة اليابان؟',
        'answer': 'الين',
        'icon': '💰',
      },
      {
        'question': 'كم عدد أيام السنة الكبيسة؟',
        'answer': '366',
        'icon': '📅',
      },
      {
        'question': 'ما هو أكبر حيوان في العالم؟',
        'answer': 'الحوت الأزرق',
        'icon': '🐋',
      },
      {
        'question': 'ما هي اللغة الرسمية للبرازيل؟',
        'answer': 'البرتغالية',
        'icon': '🇧🇷',
      },
      {
        'question': 'كم عدد كواكب المجموعة الشمسية؟',
        'answer': '8',
        'icon': '🪐',
      },
    ],
    'تاريخ': [
      {
        'question': 'من هو أول رئيس لجمهورية مصر بعد ثورة 1952؟',
        'answer': 'محمد نجيب',
        'icon': '🇪🇬',
      },
      {
        'question': 'من هو أول إنسان مشى على سطح القمر؟',
        'answer': 'نيل أرمسترونج',
        'icon': '🌙',
      },
      {
        'question': 'من هو أول رئيس للولايات المتحدة الأمريكية؟',
        'answer': 'جورج واشنطن',
        'icon': '🇺🇸',
      },
      {
        'question': 'في أي سنة بدأت الحرب العالمية الأولى؟',
        'answer': '1914',
        'icon': '📜',
      },
      {
        'question': 'في أي سنة انتهت الحرب العالمية الثانية؟',
        'answer': '1945',
        'icon': '📜',
      },
      {
        'question': 'من هو الرحالة الأوروبي الشهير الذي وصل إلى أمريكا عام 1492؟',
        'answer': 'كريستوفر كولومبوس',
        'icon': '⛵',
      },
      {
        'question': 'من هو القائد الذي حرر القدس من الصليبيين؟',
        'answer': 'صلاح الدين الأيوبي',
        'icon': '🛡️',
      },
      {
        'question': 'من هو مؤسس مدينة القاهرة؟',
        'answer': 'جوهر الصقلي',
        'icon': '🏙️',
      },
    ],
    'جغرافيا': [
      {
        'question': 'ما هي أكبر صحراء حارة في العالم؟',
        'answer': 'الصحراء الكبرى',
        'icon': '🏜️',
      },
      {
        'question': 'ما هي عاصمة اليابان؟',
        'answer': 'طوكيو',
        'icon': '🗺',
      },
      {
        'question': 'ما هي أكبر دولة أفريقية من حيث المساحة؟',
        'answer': 'الجزائر',
        'icon': '🌍',
      },
      {
        'question': 'ما هو أعلى جبل في العالم؟',
        'answer': 'إيفرست',
        'icon': '🏔️',
      },
      {
        'question': 'في أي قارة يقع نهر الأمازون؟',
        'answer': 'أمريكا الجنوبية',
        'icon': '🌎',
      },
      {
        'question': 'ما هي أكبر جزيرة في العالم؟',
        'answer': 'جرينلاند',
        'icon': '🏝️',
      },
      {
        'question': 'تربط قناة السويس البحر المتوسط بأي بحر؟',
        'answer': 'البحر الأحمر',
        'icon': '🚢',
      },
      {
        'question': 'ما هي عاصمة أستراليا؟',
        'answer': 'كانبرا',
        'icon': '🇦🇺',
      },
    ],
    'رياضة': [
      {
        'question': 'كم عدد لاعبي فريق كرة القدم داخل الملعب؟',
        'answer': '11',
        'icon': '⚽',
      },
      {
        'question': 'في أي دولة أقيم كأس العالم 2022؟',
        'answer': 'قطر',
        'icon': '🏆',
      },
      {
        'question': 'من فاز بكأس العالم 2022؟',
        'answer': 'الأرجنتين',
        'icon': '🥇',
      },
      {
        'question': 'كم عدد أشواط مباراة كرة القدم؟',
        'answer': '2',
        'icon': '⏱️',
      },
      {
        'question': 'من هو المحترف المصري الشهير في نادي ليفربول؟',
        'answer': 'محمد صلاح',
        'icon': '👑',
      },
      {
        'question': '"السلام دانك" حركة مشهورة في أي رياضة؟',
        'answer': 'كرة السلة',
        'icon': '🏀',
      },
      {
        'question': 'في أي رياضة تُمنح الكرة الذهبية؟',
        'answer': 'كرة القدم',
        'icon': '⚽',
      },
      {
        'question': 'كم دقيقة مدة الشوط الواحد في كرة القدم؟',
        'answer': '45',
        'icon': '⏱️',
      },
    ],
    'علوم': [
      {
        'question': 'ما هو الرمز الكيميائي للماء؟',
        'answer': 'H2O',
        'icon': '💦',
      },
      {
        'question': 'ما هو أكبر كوكب في المجموعة الشمسية؟',
        'answer': 'المشتري',
        'icon': '🪐',
      },
      {
        'question': 'ما هو الغاز الذي نتنفسه لنعيش؟',
        'answer': 'الأكسجين',
        'icon': '💨️',
      },
      {
        'question': 'كم عدد عظام جسم الإنسان البالغ؟',
        'answer': '206',
        'icon': '🦴',
      },
      {
        'question': 'ما هو الكوكب الملقب بالكوكب الأحمر؟',
        'answer': 'المريخ',
        'icon': '🔴',
      },
      {
        'question': 'ما هو أقرب نجم إلى الأرض؟',
        'answer': 'الشمس',
        'icon': '☀️',
      },
      {
        'question': 'ما هي وحدة قياس القوة في الفيزياء؟',
        'answer': 'النيوتن',
        'icon': '🍎',
      },
      {
        'question': 'ما هو الحيوان الأسرع في العالم البرّي؟',
        'answer': 'الفهد',
        'icon': '🐆',
      },
    ],
    'فن ومشاهير': [
      {
        'question': 'من الذي غنّى أغنية "الأطلال"؟',
        'answer': 'أم كلثوم',
        'icon': '🎤',
      },
      {
        'question': 'من هو صاحب شخصية "اللمبي"؟',
        'answer': 'محمد سعد',
        'icon': '🎭',
      },
      {
        'question': 'من هو مخرج فيلم "الرسالة"؟',
        'answer': 'مصطفى العقاد',
        'icon': '🎬',
      },
      {
        'question': 'من هو الفنان الملقب بـ "الهضبة"؟',
        'answer': 'عمرو دياب',
        'icon': '🎵',
      },
      {
        'question': 'من بطل فيلم "صعيدي في الجامعة الأمريكية"؟',
        'answer': 'محمد هنيدي',
        'icon': '🎬',
      },
      {
        'question': 'من هو رسام لوحة الموناليزا؟',
        'answer': 'ليوناردو دافينشي',
        'icon': '🖼️',
      },
      {
        'question': 'من هو بطل مسلسل "الكبير أوي"؟',
        'answer': 'أحمد مكي',
        'icon': '📺',
      },
      {
        'question': 'من الذي مثّل شخصية "جعفر العمدة"؟',
        'answer': 'محمد رمضان',
        'icon': '📺',
      },
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadGameData();
  }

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
    if (selectedCategories.isEmpty) return;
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
      final connectivityResult = await Connectivity().checkConnectivity();
      final isOnline =
          !(connectivityResult.contains(ConnectivityResult.none) &&
              connectivityResult.length == 1);

      gameQuestions = [];

      // Always load the offline library which includes both JSON and previously cached AI questions
      await _loadOfflineQuestions();

      if (isOnline && SettingsService.isAiEnabled) {
        for (var cat in selectedCategories) {
          final newQuestions = await AIService.fetchAiQuestions(cat, count: 10);
          for (var item in newQuestions) {
            gameQuestions.add({
              'question': item['question']?.toString() ?? '',
              'answer': item['answer']?.toString() ?? '',
              'icon': '✨',
            });
          }
        }
      }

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
    for (var cat in selectedCategories) {
      // 1. Load from default JSON
      if (questions.containsKey(cat)) {
        gameQuestions.addAll(questions[cat]!);
      }
      // 2. Load from internal DB cache
      try {
        final cached = await AICacheService.loadQuizQuestions(cat);
        if (cached.isNotEmpty) {
          gameQuestions.addAll(cached);
        }
      } catch (_) {}
    }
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
        body: const Center(
          child: CircularProgressIndicator(color: FlatColors.ink),
        ),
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
          description:
              'اختبر معلوماتك في مجالات مختلفة! جاوب على الأسئلة ونافس أصحابك في أكتر واحد عارف معلومات عامة.',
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
                const SizedBox(height: 50),
                Wrap(
                  spacing: 12,
                  runSpacing: 16,
                  alignment: WrapAlignment.center,
                  children: questions.keys.map((cat) {
                    final isSelected = selectedCategories.contains(cat);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            selectedCategories.remove(cat);
                          } else {
                            selectedCategories.add(cat);
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? FlatColors.tilePastels[1].withValues(alpha: 0.18)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: isSelected
                                ? FlatColors.tilePastels[1]
                                : FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: flatCairo(
                            color: isSelected
                                ? FlatColors.tilePastels[1]
                                : FlatColors.ink,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 60),
                AnimatedOpacity(
                  opacity: selectedCategories.isNotEmpty ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 300),
                  child: selectedCategories.isNotEmpty
                      ? SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _openPlayerSelection,
                            style: ElevatedButton.styleFrom(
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
      final bestScore =
          sorted.isEmpty ? 0 : (_playerScores[sorted.first] ?? 0);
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
                    'تعادل! محدش جاب ولا نقطة 🤝',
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
                    style: flatCairo(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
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
          icon: const Icon(Icons.refresh_rounded, color: FlatColors.ink),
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
                              style: flatCairo(
                                fontSize: 15,
                                color: FlatColors.ink.withValues(alpha: 0.75),
                                fontWeight: FontWeight.bold,
                              ).copyWith(
                                  fontFamilyFallback:
                                      FunkyText.emojiFallback),
                            )
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .fade(duration: 1.5.seconds)
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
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
                      const Padding(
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
                                  child: const Icon(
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
                                  decoration: const BoxDecoration(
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
