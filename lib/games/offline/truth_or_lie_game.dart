import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../services/ai_service.dart';
import '../../services/settings_service.dart';
import '../../services/raw_data_manager.dart';
import '../../data/truth_or_lie_data.dart';
import '../../services/audio_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/pool_deck.dart';

class TruthOrLieGame extends StatefulWidget {
  const TruthOrLieGame({super.key, this.randomSeed});

  /// Fixed seed for deterministic tests; null in production.
  final int? randomSeed;

  @override
  State<TruthOrLieGame> createState() => _TruthOrLieGameState();
}

class _TruthOrLieGameState extends State<TruthOrLieGame> {
  late final Random _rng = widget.randomSeed != null
      ? Random(widget.randomSeed!)
      : Random();
  int _currentIndex = 0;
  bool _showExplanation = false;
  bool? _isCorrect;
  String _displayedText = "";
  Timer? _timer;
  int _charIndex = 0;
  List<int> _shuffledIndices = [];
  bool _showIntro = true;
  List<Map<String, dynamic>> _currentData = [];
  final List<String> _aiHistory = [];

  // Per-player scores, 10 facts per match, then a final leaderboard.
  static const int _matchFacts = 10;
  final List<Map<String, dynamic>> _players = [];
  int _currentPlayer = 0;
  bool _setupDone = false;
  int _factsAnswered = 0;
  bool _matchOver = false;

  void _generateAiContent() async {
    if (!SettingsService.isAiEnabled) return;

    try {
      final content = await AIService.fetchGameContent(
        'truth_or_lie',
        count: 15,
        history: _aiHistory,
      );
      List<Map<String, dynamic>> aiFacts = [];
      for (var item in content) {
        final statement = item['statement']?.toString() ?? '';
        if (statement.isNotEmpty) {
          _aiHistory.add(statement);
        }
        aiFacts.add({
          'statement': item['statement']?.toString() ?? '',
          'isTrue': item['is_true'] ?? true,
          'explanation': item['explanation']?.toString() ?? '',
          'icon': item['icon']?.toString() ?? '💡',
        });
      }

      if (_aiHistory.length > 50) {
        _aiHistory.removeRange(0, _aiHistory.length - 50);
      }

      if (aiFacts.isNotEmpty) {
        setState(() {
          _currentData = aiFacts;
          _shuffledIndices = List.generate(_currentData.length, (i) => i)
            ..shuffle(_rng);
          _currentIndex = 0;
          _showExplanation = false;
          _isCorrect = null;
        });
        _startTextAnimation();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم توليد حقائق جديدة بالذكاء الاصطناعي! ✨'),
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

  Future<void> _loadLocalData() async {
    final rawData = await RawDataManager.getGameData('truth_or_lie', {});
    if (!mounted) return;
    if (rawData.containsKey('items') && rawData['items'] is List) {
      List<Map<String, dynamic>> parsed = [];
      for (var item in rawData['items']) {
        if (item is Map) {
          final statement =
              (item['statement'] ?? item['text'])?.toString() ?? '';
          if (statement.isNotEmpty) {
            parsed.add({
              'statement': statement,
              'isTrue': item['isTrue'] ?? true,
              'explanation':
                  (item['explanation'] ?? item['exp'])?.toString() ??
                  'هذه هي الإجابة الصحيحة.',
              'icon': item['icon']?.toString() ?? '💡',
            });
          }
        }
      }
      if (parsed.isNotEmpty) {
        setState(() {
          _currentData = parsed;
          _shuffledIndices = List.generate(_currentData.length, (i) => i)
            ..shuffle(_rng);
          _currentIndex = 0;
        });
        _startTextAnimation();
        return;
      }
    }

    setState(() {
      _currentData = truthOrLieData;
      _shuffledIndices = PoolDeck(
        key: 'truth_or_lie.facts',
        size: _currentData.length,
        random: _rng,
      ).takeOrder(_currentData.length);
      _currentIndex = 0;
    });
    _startTextAnimation();
  }

  @override
  void initState() {
    super.initState();
    _loadLocalData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTextAnimation() {
    _displayedText = "";
    _charIndex = 0;
    _timer?.cancel();

    if (_shuffledIndices.isEmpty) return;

    final actualIndex = _shuffledIndices[_currentIndex];
    final statement = _currentData[actualIndex]['statement'] as String;

    _timer = Timer.periodic(const Duration(milliseconds: 60), (timer) {
      if (_charIndex < statement.length) {
        if (mounted) {
          setState(() {
            _displayedText += statement[_charIndex];
            _charIndex++;
          });
        }
      } else {
        timer.cancel();
      }
    });
  }

  void _handleAnswer(bool userSaidTruth) {
    if (_showExplanation) return;

    _timer?.cancel();
    final actualIndex = _shuffledIndices[_currentIndex];
    final bool isActuallyTrue = _currentData[actualIndex]['isTrue'];

    setState(() {
      _displayedText = _currentData[actualIndex]['statement'];
      _showExplanation = true;
      _isCorrect = (userSaidTruth == isActuallyTrue);
      if (_isCorrect! && _players.isNotEmpty) {
        _players[_currentPlayer]['score'] =
            (_players[_currentPlayer]['score'] as int) + 1;
      }
    });
    if (_isCorrect!) {
      AudioService.playSuccess();
    } else {
      AudioService.playFailure();
    }
  }

  void _nextQuestion() {
    setState(() {
      _factsAnswered++;
      if (_factsAnswered >= _matchFacts) {
        _matchOver = true;
        return;
      }
      if (_players.isNotEmpty) {
        _currentPlayer = (_currentPlayer + 1) % _players.length;
      }
      _currentIndex++;
      if (_currentIndex >= _shuffledIndices.length) {
        _currentIndex = 0;
        _shuffledIndices.shuffle();
      }
      _showExplanation = false;
      _isCorrect = null;
    });
    AudioService.playClick();
    if (!_matchOver) _startTextAnimation();
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'حقيقة أو هبد',
        backgroundColor: FunkyColors.cyan,
        showAi: false,
        body: GameIntroWidget(
          title: 'حقيقة أو هبد',
          icon: '🤥',
          description:
              'يا ترى المعلومة دي حقيقة بجد؟ ولا مجرد هبد؟ شغل دماغك وكشف الكدب من الحقيقة!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (_currentData.isEmpty || _shuffledIndices.isEmpty) {
      return OfflineGameScaffold(
        title: 'حقيقة أو هبد',
        backgroundColor: FunkyColors.cyan,
        showAi: false,
        body: Center(
          child: CircularProgressIndicator(color: FlatColors.ink),
        ),
      );
    }

    if (!_setupDone) {
      return OfflineGameScaffold(
        title: 'حقيقة أو هبد',
        backgroundColor: FunkyColors.cyan,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🤥', style: TextStyle(fontSize: 80)),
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
                  'كل واحد يخمّن في دوره، والصح ياخد نقطة!\n10 حقائق وبعدين نعرف الفايز 🏆',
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
                          gameTitle: 'حقيقة أو هبد',
                          minPlayers: 2,
                          onStartGame: (ctx, selectedPlayers) {
                            Navigator.pop(ctx);
                            setState(() {
                              _players.clear();
                              _players.addAll(
                                selectedPlayers.map(
                                  (name) => {'name': name, 'score': 0},
                                ),
                              );
                              _currentPlayer = 0;
                              _factsAnswered = 0;
                              _matchOver = false;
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
                    foregroundColor: FlatColors.ink,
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

    if (_matchOver) {
      final sorted = List<Map<String, dynamic>>.from(_players)
        ..sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));
      final bestScore = sorted.isEmpty ? 0 : sorted.first['score'] as int;
      final topNames = [
        for (final p in sorted)
          if ((p['score'] as int) == bestScore) p['name'] as String,
      ].join(' و ');
      return OfflineGameScaffold(
        title: 'حقيقة أو هبد',
        backgroundColor: FunkyColors.cyan,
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
                  'خلصت الـ 10 حقائق!',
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
                    _matchOver = false;
                    _setupDone = false;
                    _factsAnswered = 0;
                  }),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    'العب تاني',
                    style: flatCairo(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: FlatColors.tilePastels[2],
                    foregroundColor: FlatColors.ink,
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

    final actualIndex = _shuffledIndices[_currentIndex];
    final currentFact = _currentData[actualIndex];

    return OfflineGameScaffold(
      title: 'حقيقة أو هبد',
      backgroundColor: FunkyColors.cyan,
      showAi: false,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Live scoreboard + turn + progress.
              if (_players.isNotEmpty) ...[
                Text(
                  'دور: ${_players[_currentPlayer]['name']} • حقيقة ${_factsAnswered + 1} من $_matchFacts',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: _players.asMap().entries.map((entry) {
                    final i = entry.key;
                    final p = entry.value;
                    final isActive = i == _currentPlayer;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                        border: isActive
                            ? Border.all(color: FlatColors.mintDark, width: 2)
                            : null,
                      ),
                      child: Text(
                        '${p['name']}: ${p['score']} ⭐',
                        style: flatCairo(
                          fontSize: 13,
                          fontWeight: isActive
                              ? FontWeight.w900
                              : FontWeight.bold,
                          color: FlatColors.ink,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],
              // Emoji Icon
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: FlatColors.border, width: 2),
                ),
                child: Center(
                  child: Text(
                    currentFact['icon'],
                    style: const TextStyle(fontSize: 60),
                  ),
                ),
              ).animate().scale(duration: 500.ms, curve: Curves.easeOutBack),

              const SizedBox(height: 40),

              // Statement
              Container(
                constraints: const BoxConstraints(minHeight: 120),
                child: Text(
                  _displayedText,
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: FlatColors.ink,
                    height: 1.4,
                  ),
                ),
              ),

              const SizedBox(height: 60),

              // Buttons
              if (!_showExplanation)
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        label: 'حقـيقة',
                        color: FlatColors.tilePastels[2],
                        onPressed: () => _handleAnswer(true),
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _ActionButton(
                        label: 'هبـد',
                        color: FlatColors.tilePastels[3],
                        onPressed: () => _handleAnswer(false),
                        icon: Icons.cancel_outlined,
                      ),
                    ),
                  ],
                ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2),

              // Explanation
              if (_showExplanation)
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _isCorrect!
                            ? Colors.teal.withAlpha(50)
                            : Colors.red.withAlpha(50),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: _isCorrect! ? Colors.teal : Colors.red,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _isCorrect!
                                    ? Icons.verified_rounded
                                    : Icons.cancel_rounded,
                                color: _isCorrect!
                                    ? Colors.tealAccent
                                    : Colors.redAccent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isCorrect!
                                    ? (currentFact['isTrue']
                                          ? 'صح.. طلعت حقيقة!'
                                          : 'صح.. ده هبد فعلاً!')
                                    : (currentFact['isTrue']
                                          ? 'غلط.. دي حقيقة!'
                                          : 'غلط.. ده هبد!'),
                                style: flatCairo(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: _isCorrect!
                                      ? FlatColors.mintDark
                                      : FlatColors.mafia,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            currentFact['explanation'],
                            textAlign: TextAlign.center,
                            style: flatCairo(
                              fontSize: 18,
                              color: FlatColors.ink,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn().scale(),
                    const SizedBox(height: 30),
                    ElevatedButton.icon(
                      onPressed: _nextQuestion,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('اللي بعده'),
                      style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                        elevation: 0,
                        backgroundColor: FlatColors.tilePastels[0],
                        foregroundColor: FlatColors.ink,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 40,
                          vertical: 16,
                        ),
                      ),
                    ).animate().fadeIn(delay: 400.ms),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onPressed;
  final IconData icon;

  const _ActionButton({
    required this.label,
    required this.color,
    required this.onPressed,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
          backgroundColor: color,
          foregroundColor: FlatDecor.textOn(color),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 28),
            const SizedBox(height: 4),
            Text(
              label,
              style: flatCairo(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }
}
