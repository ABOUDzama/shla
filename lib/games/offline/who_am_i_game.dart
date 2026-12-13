import 'package:flutter/material.dart';
import '../../widgets/game_intro_widget.dart';
import '../../screens/global_player_selection_screen.dart';
import 'dart:math';
import '../../widgets/offline_game_scaffold.dart';
import '../../services/raw_data_manager.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../data/who_am_i_data.dart';
import '../../services/ai_service.dart';
import '../../services/settings_service.dart';
import '../../services/audio_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';

class WhoAmIGame extends StatefulWidget {
  const WhoAmIGame({super.key});

  @override
  State<WhoAmIGame> createState() => _WhoAmIGameState();
}

class _WhoAmIGameState extends State<WhoAmIGame> {
  List<Map<String, dynamic>> characters = [];
  bool _showIntro = true;
  bool isLoadingData = true;

  void _generateAiContent() async {
    if (!SettingsService.isAiEnabled) return;

    try {
      final content = await AIService.fetchGameContent(
        'who_am_i',
        count: 12,
        history: _aiHistory,
      );
      List<Map<String, dynamic>> parsedCharacters = [];
      for (var item in content) {
        String name = (item['name'] ?? item['character'] ?? 'مجهول').toString();
        if (name != 'مجهول') {
          _aiHistory.add(name);
        }
        // Handle multiple possible keys for better resilience
        List<String> hints = [];
        var hintsRaw = item['hints'] ?? item['clues'];
        if (hintsRaw is List) {
          hints = List<String>.from(hintsRaw.map((e) => e.toString()));
        } else {
          hints = ['لا يوجد معلومات إضافية'];
        }

        parsedCharacters.add({
          'name': name,
          'hints': hints,
          'icon': item['icon']?.toString() ?? '👤',
        });
      }

      if (_aiHistory.length > 50) {
        _aiHistory.removeRange(0, _aiHistory.length - 50);
      }

      if (parsedCharacters.isNotEmpty) {
        setState(() {
          characters = parsedCharacters;
          _shuffled = List.from(characters)..shuffle(_rand);
          _currentIndex = 0;
          _hintsRevealed = 0;
          _answered = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم توليد شخصيات جديدة بالذكاء الاصطناعي! ✨'),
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
    }
  }

  final List<Map<String, dynamic>> _fallbackCharacters = whoAmIData;

  List<Map<String, dynamic>> _shuffled = [];
  int _currentIndex = 0;
  int _hintsRevealed = 0;
  bool _answered = false;
  bool _showAllHints =
      false; // show all hints after reveal without changing _hintsRevealed
  final List<Map<String, dynamic>> _players = [];
  final TextEditingController _playerCtrl = TextEditingController();
  bool _gameStarted = false;
  int _currentPlayerTurn = 0;
  final Random _rand = Random();
  // Track last used character index to prevent repetition for next player
  int _lastUsedIndex = -1;
  final List<String> _aiHistory = [];

  // Fixed match: 3 cards per player, capped at 10 cards total.
  int _cardsPlayed = 0;
  bool _matchOver = false;
  int get _matchCap => (_players.length * 3).clamp(1, 10);

  @override
  void initState() {
    super.initState();
    _loadGameData();
  }

  Future<void> _loadGameData() async {
    final rawData = await RawDataManager.getGameData('who_am_i_game', {});

    if (rawData.containsKey('items') && rawData['items'] is List) {
      List<Map<String, dynamic>> parsedCharacters = [];
      for (var item in rawData['items']) {
        if (item is Map) {
          parsedCharacters.add({
            'name': item['name']?.toString() ?? 'مجهول',
            'hints': item['hints'] is List
                ? List<String>.from(item['hints'].map((e) => e.toString()))
                : ['لا يوجد معلومات إضافية'],
            'icon': item['icon']?.toString() ?? '👤',
          });
        }
      }

      if (parsedCharacters.isNotEmpty) {
        if (mounted) {
          setState(() {
            characters = parsedCharacters;
            _shuffled = List.from(characters)..shuffle(_rand);
            isLoadingData = false;
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        characters = _fallbackCharacters;
        _shuffled = List.from(characters)..shuffle(_rand);
        isLoadingData = false;
      });
    }
  }

  @override
  void dispose() {
    _playerCtrl.dispose();
    super.dispose();
  }

  // Points = max(1, 5 - hintsRevealed): hint1→4, hint2→3, hint3→2, reveal→1
  int get _currentPoints =>
      (_hintsRevealed >= 1) ? (5 - _hintsRevealed).clamp(1, 4) : 4;

  void _nextCard({bool correct = false}) {
    // Guessed right and moved on without a guess are different events.
    if (correct) {
      AudioService.playSuccess();
    } else {
      AudioService.playClick();
    }
    setState(() {
      if (correct && _players.isNotEmpty) {
        _players[_currentPlayerTurn]['score'] =
            (_players[_currentPlayerTurn]['score'] as int) + _currentPoints;
      }
      _cardsPlayed++;
      if (_players.isNotEmpty && _cardsPlayed >= _matchCap) {
        _matchOver = true;
        return;
      }
      _lastUsedIndex = _currentIndex;
      _currentPlayerTurn =
          (_currentPlayerTurn + 1) % _players.length.clamp(1, 99);
      // Move to next card, skip if same as last used
      _currentIndex = (_currentIndex + 1) % _shuffled.length;
      if (_currentIndex == _lastUsedIndex) {
        _currentIndex = (_currentIndex + 1) % _shuffled.length;
      }
      _hintsRevealed = 0;
      _answered = false;
      _showAllHints = false;
    });
  }

  void _revealHint() {
    if (_hintsRevealed < (_shuffled[_currentIndex]['hints'] as List).length) {
      setState(() => _hintsRevealed++);
      AudioService.playTick();
    }
  }

  void _showAnswer() {
    AudioService.playClick();
    setState(() {
      _answered = true;
      _showAllHints =
          true; // show all hints but keep _hintsRevealed for scoring
      // If no hint was revealed yet, count as 1 hint for scoring
      if (_hintsRevealed == 0) _hintsRevealed = 4; // revealed all = 1 point
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'مين أنا؟',
        backgroundColor: FunkyColors.sky,
        onAiRefresh: _generateAiContent,
        body: GameIntroWidget(
          title: 'مين أنا؟',
          icon: '👤',
          description:
              'البس التاج وخلي أصحابك يوصفولك أنت مين! ممثل؟ لاعب كورة؟ ولا حيوان؟ لازم تخمن قبل ما الوقت يخلص!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (isLoadingData || characters.isEmpty) {
      return OfflineGameScaffold(
        title: 'مين أنا؟',
        backgroundColor: FunkyColors.violet,
        body: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    if (!_gameStarted) {
      return OfflineGameScaffold(
        title: 'مين أنا؟',
        backgroundColor: FlatColors.bg,
        onAiRefresh: _generateAiContent,
        actions: const [],
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text('🎭', style: TextStyle(fontSize: 80)).animate().scale(),
                const SizedBox(height: 16),
                Text(
                  'لعبة مين أنا؟',
                  style: flatCairo(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ).animate().fadeIn(),
                const SizedBox(height: 8),
                Text(
                  'الشاشة تظهر شخصية معينة\nوالمطلوب تخمينها من التلميحات!',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 16,
                    color: FlatColors.ink.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 50),
                FunkyButton(
                      accent: FlatColors.day,
                      icon: Icons.people_alt,
                      label: 'اختار شلتك وابدأ!',
                      fontSize: 22,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => GlobalPlayerSelectionScreen(
                              gameTitle: 'مين أنا؟',
                              minPlayers: 2,
                              onStartGame: (ctx, selectedPlayers) {
                                Navigator.pop(ctx); // Close selection screen
                                setState(() {
                                  _players.clear();
                                  _players.addAll(
                                    selectedPlayers.map(
                                      (name) => {'name': name, 'score': 0},
                                    ),
                                  );
                                  _currentPlayerTurn = 0;
                                  _cardsPlayed = 0;
                                  _matchOver = false;
                                  _gameStarted = true;
                                });
                              },
                            ),
                          ),
                        );
                      },
                    )
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.05, 1.05),
                      duration: 1.seconds,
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
        title: 'مين أنا؟',
        backgroundColor: FlatColors.bg,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('🏆', style: flatCairo(fontSize: 80)),
                const SizedBox(height: 12),
                Text(
                  'خلصت الكروت!',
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
                    _gameStarted = false;
                    _cardsPlayed = 0;
                  }),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    'العب تاني',
                    style: flatCairo(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: FlatColors.day,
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

    final card = _shuffled[_currentIndex];
    final hints = card['hints'] as List<String>;

    return OfflineGameScaffold(
      title: 'مين أنا؟',
      backgroundColor: FlatColors.bg,
      onAiRefresh: _generateAiContent,
      body: SafeArea(
        child: Column(
          children: [
            if (_players.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: FlatDecor.card(radius: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _players.asMap().entries.map((entry) {
                    final i = entry.key;
                    final p = entry.value;
                    final isActive = i == _currentPlayerTurn;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? FlatColors.day.withValues(alpha: 0.25)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: isActive
                            ? Border.all(color: FlatColors.day, width: 2)
                            : null,
                      ),
                      child: Column(
                        children: [
                          Text(
                            p['name'],
                            style: flatCairo(
                              color: isActive
                                  ? FlatColors.ink
                                  : FlatColors.ink.withValues(alpha: 0.55),
                              fontWeight: isActive
                                  ? FontWeight.w900
                                  : FontWeight.normal,
                              fontSize: isActive ? 15 : 13,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('⭐', style: TextStyle(fontSize: 12)),
                              const SizedBox(width: 2),
                              Text(
                                '${p['score']}',
                                style: flatCairo(
                                  color: isActive
                                      ? FlatColors.ink
                                      : FlatColors.ink.withValues(alpha: 0.5),
                                  fontSize: isActive ? 18 : 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          if (isActive)
                            Text(
                              'دوره الحين',
                              style: flatCairo(
                                fontSize: 10,
                                color: FlatColors.ink.withValues(alpha: 0.6),
                              ),
                            ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_players.isNotEmpty)
                        Text(
                          'دور: ${_players[_currentPlayerTurn]['name']}',
                          style: flatCairo(
                            fontSize: 18,
                            color: FlatColors.ink,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      if (_players.isNotEmpty)
                        Text(
                          'كارت ${_cardsPlayed + 1} من $_matchCap',
                          style: flatCairo(
                            fontSize: 13,
                            color: FlatColors.ink.withValues(alpha: 0.6),
                          ),
                        ),
                      const SizedBox(height: 12),
                      // Character card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: FlatDecor.card(radius: 28),
                        child: Column(
                          children: [
                            Text(
                                  card['icon'],
                                  style: const TextStyle(fontSize: 60),
                                )
                                .animate(key: ValueKey(_currentIndex))
                                .scale(duration: 300.ms),
                            const SizedBox(height: 12),
                            if (_answered)
                              Text(
                                card['name'],
                                style: flatCairo(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  color: FunkyColors.violet,
                                ),
                              ).animate().fadeIn().scale(
                                curve: Curves.elasticOut,
                              )
                            else
                              Text(
                                '???',
                                style: flatCairo(
                                  fontSize: 48,
                                  fontWeight: FontWeight.w900,
                                  color: FlatColors.ink.withValues(alpha: 0.15),
                                ),
                              ),
                            const Divider(height: 30),
                            // Hints - use _showAllHints to show all after reveal
                            ...List.generate(
                              _showAllHints ? hints.length : _hintsRevealed,
                              (i) =>
                                  Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.lightbulb,
                                              color: i < _hintsRevealed
                                                  ? FlatColors.day
                                                  : FlatColors.ink.withValues(
                                                      alpha: 0.25,
                                                    ),
                                              size: 20,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                hints[i],
                                                style: flatCairo(
                                                  fontSize: 18,
                                                  color: i < _hintsRevealed
                                                      ? FlatColors.ink
                                                      : FlatColors.ink
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                      .animate(delay: (i * 200).ms)
                                      .fadeIn()
                                      .moveX(begin: -20),
                            ),
                            if (_hintsRevealed == 0 && !_showAllHints)
                              Text(
                                'اضغط "تلميح" لتبدأ!',
                                style: flatCairo(
                                  fontSize: 16,
                                  color: FlatColors.ink.withValues(alpha: 0.5),
                                ),
                              ),
                            if (_hintsRevealed > 0 && !_answered)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: FlatDecor.tag().copyWith(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'تلميح $_hintsRevealed من ${hints.length} • النقاط المتاحة: $_currentPoints ⭐',
                                    style: flatCairo(
                                      fontSize: 13,
                                      color: FlatColors.ink,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ).animate(key: ValueKey(_currentIndex)).fadeIn().moveY(begin: 20),
                      const SizedBox(height: 24),
                      if (!_answered) ...[
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _hintsRevealed < hints.length
                                    ? _revealHint
                                    : null,
                                icon: const Icon(Icons.lightbulb_outline),
                                label: Text(
                                  'تلميح 💡',
                                  style: flatCairo(fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                                  elevation: 0,
                                  backgroundColor: FlatColors.day,
                                  foregroundColor: FlatColors.ink,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _showAnswer,
                                icon: const Icon(Icons.visibility),
                                label: Text(
                                  'اكشف الجواب',
                                  style: flatCairo(fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                                  elevation: 0,
                                  backgroundColor: Colors.white,
                                  foregroundColor: FlatColors.ink,
                                  side: BorderSide(
                                    color: FlatColors.border,
                                    width: 2,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        if (_players.isNotEmpty) ...[
                          Text(
                            'هل عرف ${_players[_currentPlayerTurn]['name']}؟',
                            style: flatCairo(
                              fontSize: 18,
                              color: FlatColors.ink,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    _nextCard(correct: true);
                                    AudioService.playSuccess();
                                  },
                                  icon: const Icon(Icons.check_circle),
                                  label: Text(
                                    'عرفها ✅\n+$_currentPoints نقط',
                                    style: flatCairo(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                                    elevation: 0,
                                    backgroundColor: FlatColors.mintDark,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    _nextCard(correct: false);
                                    AudioService.playFailure();
                                  },
                                  icon: const Icon(Icons.cancel),
                                  label: Text(
                                    'ما عرفش ❌',
                                    style: flatCairo(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                                    elevation: 0,
                                    backgroundColor: FlatColors.mafia,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else
                          ElevatedButton.icon(
                            onPressed: () => _nextCard(),
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: Text(
                              'شخصية تانية 🔄',
                              style: flatCairo(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                              elevation: 0,
                              backgroundColor: FlatColors.day,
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
}
