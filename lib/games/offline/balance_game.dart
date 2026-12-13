import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'dart:math';
import 'dart:async';
import 'dart:ui';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/score_service.dart';
import '../../services/results_service.dart';
import '../../services/settings_service.dart';
import '../../services/audio_service.dart';
import '../../widgets/game_intro_widget.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../theme/flat_theme.dart';

class BalanceGame extends StatefulWidget {
  const BalanceGame({super.key});

  @override
  State<BalanceGame> createState() => _BalanceGameState();
}

class _BalanceGameState extends State<BalanceGame> {
  final List<String> motivationalMessages = [
    'ركز زي النينجا! 🥷',
    'خليك ثابت زي الجبل! 🏔️',
    'مين هيكسر الرقم القياسي؟ 🏆',
    'لو وقعت الكرة، حاول تاني! 💪',
    'أنت بطل التوازن! ⚖️',
    'حافظ على أعصابك! 😅',
    'مين أسرع واحد فيكم؟ ⏱️',
    'جرب تلعب بعين واحدة! 😉',
    'خلي صحابك يتحدوك! 🤝',
    'لو كسبت، صور الشاشة! 📸',
  ];
  String getRandomMessage() {
    return motivationalMessages[Random().nextInt(motivationalMessages.length)];
  }

  String? currentMessage;
  double ballX = 0;
  double ballY = 0;
  StreamSubscription? _accelerometerSubscription;
  bool isPlaying = false;
  int score = 0;
  Timer? _scoreTimer;
  Timer? _gameLoop;
  bool hasLost = false;
  double shrinkFactor = 1.0; // 1.0 = full size, shrinks after 30s
  List<_Obstacle> obstacles = [];
  final List<String> obstacleIcons = ['🪨', '📦', '🚧', '💥', '⚠️'];
  bool _showIntro = true;

  // Persisted best survival seconds (SettingsService highscore pattern).
  int _bestScore = 0;
  bool _isNewRecord = false;

  // Party setup: who plays, in which mode.
  List<String> _players = [];
  int _currentPlayerIndex = 0;
  String _mode = ''; // 'target' (survive 60s) or 'party' (one run each)
  bool _playersPicked = false;
  bool _modePicked = false;
  String _roundId = '';

  /// Survival seconds per player in party mode (one run each).
  final Map<String, int> _partyTimes = {};

  bool _wonTarget = false;
  double _speedBoost = 0; // milestone speed-up for obstacles
  String? _milestoneMsg;

  String get _currentPlayer =>
      _players.isEmpty ? '' : _players[_currentPlayerIndex];

  /// Target-mode goal: survive this many seconds to win.
  static const int _targetSeconds = 60;
  static const List<int> _milestones = [15, 30, 45];

  /// Play-area size, clamped so small screens never get a zero/negative area.
  (double, double) _dims() {
    final size = MediaQuery.of(context).size;
    return (max(240.0, size.width - 40), max(240.0, size.height - 300));
  }

  void _stopRun() {
    _accelerometerSubscription?.cancel();
    _accelerometerSubscription = null;
    _scoreTimer?.cancel();
    _scoreTimer = null;
    _gameLoop?.cancel();
    _gameLoop = null;
  }

  @override
  void initState() {
    super.initState();
    _loadBest();
  }

  Future<void> _loadBest() async {
    final best = await SettingsService.getHighScore('balance_game');
    if (mounted) setState(() => _bestScore = best);
  }

  @override
  void dispose() {
    _stopRun();
    super.dispose();
  }

  void startGame() {
    if (isPlaying) return;
    // Fresh round identity per run: the id minted at player selection is
    // reused by every replay otherwise, and the 2nd match win is dropped
    // by the record-once dedupe.
    _roundId = ResultsService.newRoundId();
    _stopRun();
    AudioService.playClick();
    setState(() {
      isPlaying = true;
      hasLost = false;
      _wonTarget = false;
      _isNewRecord = false;
      ballX = 0;
      ballY = 0;
      score = 0;
      shrinkFactor = 1.0;
      _speedBoost = 0;
      _milestoneMsg = null;
      obstacles = [];
      currentMessage = getRandomMessage();
    });

    _accelerometerSubscription = accelerometerEventStream().listen((event) {
      if (!isPlaying || hasLost) return;
      String? loseReason;
      setState(() {
        ballX -= event.x * 2;
        ballY += event.y * 2;

        // Full area dimensions (clamped minimums, see _dims).
        final (fullW, fullH) = _dims();

        // Current shrunken area bounds (half-width / half-height minus ball radius)
        final maxX = (fullW * shrinkFactor) / 2 - 38;
        final maxY = (fullH * shrinkFactor) / 2 - 38;

        // Clamp to full area so ball stays on screen
        ballX = ballX.clamp(-(fullW / 2 - 38), fullW / 2 - 38);
        ballY = ballY.clamp(-(fullH / 2 - 38), fullH / 2 - 38);

        // Lose if ball crosses the shrunken boundary
        if (ballX.abs() >= maxX || ballY.abs() >= maxY) {
          loseReason = 'الكرة وقعت!';
        }
      });
      // lose() outside setState: it sets state and cancels timers itself.
      if (loseReason != null && !hasLost) lose(loseReason!);
    });

    // Start score timer
    _scoreTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !isPlaying || hasLost) return;
      final hitMilestone = _milestones.contains(score + 1);
      setState(() {
        score++;
        // After 30 seconds, start shrinking the playing area gradually
        if (score > 30) {
          shrinkFactor = (shrinkFactor - 0.008).clamp(0.3, 1.0);
        }
        if (_milestones.contains(score)) {
          _speedBoost += 1.5;
          final delta = _bestScore - score;
          _milestoneMsg = _bestScore <= 0
              ? 'وصلت $score ثانية! السرعة زادت 🔥'
              : delta > 0
              ? 'وصلت $score ثانية! السرعة زادت 🔥 فاضل $delta ثانية على رقمك القياسي'
              : 'وصلت $score ثانية! السرعة زادت 🔥 وعدّيت رقمك القياسي!';
        }
      });
      if (hitMilestone) AudioService.playTick();
      if (_mode == 'target' && score >= _targetSeconds) _winTarget();
    });

    // Start game loop for obstacles and collision detection
    _gameLoop = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!isPlaying || hasLost) return;

      String? hitReason;
      setState(() {
        final (fullW, fullH) = _dims();
        final maxY = (fullH * shrinkFactor) / 2;
        final maxX = (fullW * shrinkFactor) / 2;

        // Spawn obstacles
        // Intensity increases with score
        double spawnProbability = 0.02 + (score / 1000);
        if (Random().nextDouble() < spawnProbability.clamp(0.02, 0.15)) {
          obstacles.add(
            _Obstacle(
              x: Random().nextDouble() * (maxX * 2) - maxX,
              y: -maxY - 50,
              speed: 3.0 + _speedBoost + (score / 20).clamp(0.0, 10.0),
              icon: obstacleIcons[Random().nextInt(obstacleIcons.length)],
            ),
          );
        }

        // Move obstacles and check collisions
        List<_Obstacle> toRemove = [];
        for (var obstacle in obstacles) {
          obstacle.y += obstacle.speed;

          // Collision detection (ball radius ~30, obstacle radius ~15)
          double dx = ballX - obstacle.x;
          double dy = ballY - obstacle.y;
          double distance = sqrt(dx * dx + dy * dy);

          if (distance < 45) {
            // 30 (ball radius) + 15 (obstacle estimated radius)
            hitReason = 'خبطت في عائق!';
            break;
          }

          // Remove off-screen obstacles
          if (obstacle.y > maxY + 50) {
            toRemove.add(obstacle);
          }
        }
        obstacles.removeWhere((o) => toRemove.contains(o));
      });
      if (hitReason != null && !hasLost) lose(hitReason!);
    });
  }

  void lose(String reason) {
    if (hasLost) return;
    // Record/award once per player per party round: after a loss the
    // "القائمة" button leaves the game, but a replayed run used to land
    // back here and overwrite the banked time + award points twice.
    final alreadyBanked =
        _mode == 'party' &&
        _currentPlayer.isNotEmpty &&
        _partyTimes.containsKey(_currentPlayer);
    if (_mode == 'party' && _currentPlayer.isNotEmpty && !alreadyBanked) {
      _partyTimes[_currentPlayer] = score;
    }
    setState(() {
      hasLost = true;
      isPlaying = false;
      currentMessage = reason;
      if (score > _bestScore) {
        _isNewRecord = true;
        _bestScore = score;
        SettingsService.setHighScore('balance_game', score);
      }
    });
    _stopRun();

    // Award points to the player who actually played:
    // 1 point per 10 seconds survived (once per banked run only).
    if (score >= 10 && _currentPlayer.isNotEmpty && !alreadyBanked) {
      ScoreService().addScore(_currentPlayer, score ~/ 10);
    }
    AudioService.playExplosion();
  }

  /// Target mode: surviving 60 seconds wins the match.
  void _winTarget() {
    if (!isPlaying || hasLost) return;
    _stopRun();
    setState(() {
      _wonTarget = true;
      isPlaying = false;
      if (score > _bestScore) {
        _isNewRecord = true;
        _bestScore = score;
        SettingsService.setHighScore('balance_game', score);
      }
    });
    if (_currentPlayer.isNotEmpty) {
      ScoreService().addScore(_currentPlayer, _targetSeconds ~/ 10);
    }
    AudioService.playWinVoice();
  }

  /// "القائمة" really leaves the game: back to the mode picker. It used to
  /// call resetGame(), which left the player on the pre-game screen where
  /// "ابدأ دور X" replayed the same party turn and overwrote the banked
  /// time (lose() also guards against that now).
  void _leaveToMenu() {
    _stopRun();
    setState(() {
      isPlaying = false;
      hasLost = false;
      _wonTarget = false;
      _modePicked = false;
    });
  }

  void resetGame() {
    _stopRun();
    setState(() {
      isPlaying = false;
      hasLost = false;
      _wonTarget = false;
      ballX = 0;
      ballY = 0;
      score = 0;
      obstacles = [];
      shrinkFactor = 1.0;
      _speedBoost = 0;
      _milestoneMsg = null;
    });
  }

  Widget _modeButton(String title, String subtitle, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
          backgroundColor: Colors.white,
          foregroundColor: FlatColors.ink,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: FlatColors.border, width: 2),
          ),
          elevation: 0,
        ),
        child: Column(
          children: [
            Text(
              title,
              style: flatCairo(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 14,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTargetWin() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 100)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFC928),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: FlatColors.ink, width: 3),
          ),
          child: Text(
            'صمدت ٦٠ ثانية! 🎉',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
          ),
        ),
        const SizedBox(height: 16),
        VictoryFriends(
          gameTitle: 'تحدي التوازن',
          winnerName: _currentPlayer,
          winnerSeats: [_currentPlayerIndex],
          playerCount: _players.length,
          roundId: _roundId,
          players: _players,
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              onPressed: _leaveToMenu,
              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                elevation: 0,
                backgroundColor: FlatColors.tileWhite,
                foregroundColor: FlatColors.ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: 25,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.home_rounded),
              label: const Text('القائمة'),
            ),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: startGame,
              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                elevation: 0,
                backgroundColor: FlatColors.tilePastels[2],
                foregroundColor: FlatColors.ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: 25,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('العب تاني'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPartyResults() {
    final ranked = _partyTimes.keys.toList()
      ..sort((a, b) => _partyTimes[b]!.compareTo(_partyTimes[a]!));
    final best = ranked.isEmpty ? 0 : _partyTimes[ranked.first]!;
    final topNames = ranked.where((n) => _partyTimes[n] == best).toList();
    final topSeats = topNames.map((n) => _players.indexOf(n)).toList();
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 80)),
        const SizedBox(height: 12),
        Text(
          'انتهت الأدوار!',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        if (best > 0) ...[
          VictoryFriends(
            gameTitle: 'تحدي التوازن',
            winnerName: topNames.join(' و '),
            winnerSeats: topSeats,
            playerCount: _players.length,
            roundId: _roundId,
            players: _players,
          ),
          const SizedBox(height: 16),
        ] else ...[
          Text(
            'محدش صمد ولا ثانية! 😅',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
          ),
          const SizedBox(height: 16),
        ],
        for (final n in ranked)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '$n: ${_partyTimes[n]} ثانية',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: FlatColors.ink,
              ),
            ),
          ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              onPressed: _leaveToMenu,
              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                elevation: 0,
                backgroundColor: FlatColors.tileWhite,
                foregroundColor: FlatColors.ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: 25,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.home_rounded),
              label: const Text('القائمة'),
            ),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _partyTimes.clear();
                  _currentPlayerIndex = 0;
                });
                startGame();
              },
              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                elevation: 0,
                backgroundColor: FlatColors.tilePastels[2],
                foregroundColor: FlatColors.ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: 25,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('العب تاني'),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'تحدي التوازن',
        backgroundColor: FlatColors.bg,
        showAi: false,
        body: GameIntroWidget(
          title: 'تحدي التوازن',
          icon: '⚖️',
          description:
              'حافظ على الكرة في النص! حط الموبايل على إيدك وحاول متخليش الكرة توصل للحافة أو تخبط في العوائق!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_playersPicked) {
      return GlobalPlayerSelectionScreen(
        gameTitle: 'تحدي التوازن',
        minPlayers: 1,
        onStartGame: (ctx, selected) {
          ScoreService().setPlayers(selected);
          setState(() {
            _players = selected;
            _currentPlayerIndex = 0;
            _partyTimes.clear();
            _playersPicked = true;
            _roundId = ResultsService.newRoundId();
          });
        },
      );
    }

    if (!_modePicked) {
      return OfflineGameScaffold(
        title: 'تحدي التوازن',
        backgroundColor: FlatColors.bg,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('⚖️', style: TextStyle(fontSize: 80)),
                const SizedBox(height: 12),
                Text(
                  'اختار طريقة اللعب',
                  style: flatCairo(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'اللاعبين: ${_players.join('، ')}',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 15,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 32),
                _modeButton(
                  'تحدي الـ ٦٠ ثانية 🎯',
                  'اصمد ٦٠ ثانية من غير ما تقع وتكسب!',
                  () => setState(() {
                    _mode = 'target';
                    _modePicked = true;
                  }),
                ),
                const SizedBox(height: 16),
                _modeButton(
                  'دور لكل لاعب 👥',
                  'كل واحد يلعب دور واحد، وأطول وقت يكسب!',
                  () => setState(() {
                    _mode = 'party';
                    _modePicked = true;
                  }),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final (fullW, fullH) = _dims();

    return OfflineGameScaffold(
      title: 'تحدي التوازن',
      backgroundColor: FlatColors.bg,
      showAi: false,
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_wonTarget)
                  _buildTargetWin()
                else if (_mode == 'party' &&
                    hasLost &&
                    _players.isNotEmpty &&
                    _partyTimes.length >= _players.length)
                  _buildPartyResults()
                else if (!isPlaying && !hasLost) ...[
                  // Original content removed because it's now in GameIntroWidget
                  const Text('⚖️', style: TextStyle(fontSize: 100)),
                  if (_bestScore > 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      '🏆 أفضل نتيجة: $_bestScore ثانية',
                      style: flatCairo(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: FlatColors.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                  if (_players.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _mode == 'party'
                          ? 'دور: $_currentPlayer 👤'
                          : 'اللاعب: $_currentPlayer — الهدف: ٦٠ ثانية 🎯',
                      textAlign: TextAlign.center,
                      style:
                          flatCairo(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: FlatColors.ink.withValues(alpha: 0.75),
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                    ),
                  ],
                  const SizedBox(height: 40),
                  ElevatedButton.icon(
                    onPressed: startGame,
                    style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                      backgroundColor: FlatColors.tilePastels[2],
                      foregroundColor: FlatColors.ink,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 50,
                        vertical: 20,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 30),
                    label: Text(
                      _mode == 'party'
                          ? 'ابدأ دور $_currentPlayer'
                          : 'ابدأ اللعبة',
                      style:
                          flatCairo(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => setState(() => _modePicked = false),
                    child: Text(
                      'غيّر طريقة اللعب',
                      style: flatCairo(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: FlatColors.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ] else if (hasLost) ...[
                  Text('💥', style: TextStyle(fontSize: 100)),
                  const SizedBox(height: 20),
                  Text(
                    currentMessage ?? 'الكرة وقعت!',
                    style: flatCairo(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  if (_mode == 'party') ...[
                    const SizedBox(height: 8),
                    Text(
                      'دور $_currentPlayer — لعب ${_partyTimes.length} من ${_players.length}',
                      textAlign: TextAlign.center,
                      style: flatCairo(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: FlatColors.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        margin: const EdgeInsets.all(20),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '⏱️ النتيجة',
                              style: flatCairo(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: FlatColors.ink.withValues(alpha: 0.75),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '$score ثانية',
                              style: flatCairo(
                                fontSize: 56,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.mintDark,
                              ),
                            ),
                            if (_isNewRecord) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: FlatColors.tilePastels[4],
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '🏆 رقم قياسي جديد!',
                                  style: flatCairo(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: FlatColors.ink,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              'أفضل نتيجة: $_bestScore ثانية',
                              style: flatCairo(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: FlatColors.ink.withValues(alpha: 0.75),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              getRandomMessage(),
                              style: flatCairo(
                                fontSize: 20,
                                color: FlatColors.ink,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _leaveToMenu,
                        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                          elevation: 0,
                          backgroundColor: FlatColors.tileWhite,
                          foregroundColor: FlatColors.ink,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 25,
                            vertical: 15,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        icon: const Icon(Icons.home_rounded),
                        label: const Text('القائمة'),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton.icon(
                        onPressed:
                            _mode == 'party' &&
                                _currentPlayerIndex + 1 < _players.length
                            ? () {
                                setState(() => _currentPlayerIndex++);
                                startGame();
                              }
                            : startGame,
                        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                          elevation: 0,
                          backgroundColor: FlatColors.tilePastels[2],
                          foregroundColor: FlatColors.ink,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 25,
                            vertical: 15,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          _mode == 'party' &&
                                  _currentPlayerIndex + 1 < _players.length
                              ? 'دور ${_players[_currentPlayerIndex + 1]} ⏭'
                              : 'العب تاني',
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (isPlaying) ...[
            Positioned(
              top: 20,
              left: 0,
              right: 0,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: FlatColors.tileWhite,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.timer_rounded,
                            color: FlatColors.mintDark,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$score ثانية',
                            style: flatCairo(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: FlatColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_milestoneMsg != null)
              Positioned(
                top: 88,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: FlatColors.tilePastels[4],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: FlatColors.border, width: 2),
                    ),
                    child: Text(
                      _milestoneMsg!,
                      textAlign: TextAlign.center,
                      style:
                          flatCairo(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: FlatColors.ink,
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                    ),
                  ),
                ),
              ),
            Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOut,
                width: fullW * shrinkFactor,
                height: fullH * shrinkFactor,
                decoration: BoxDecoration(
                  color: score > 30
                      ? const Color(0xFFFFE9D6)
                      : FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: score > 30
                        ? const Color(0xFFFF8A5C)
                        : FlatColors.tilePastels[2],
                    width: 4,
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: FlatColors.bg,
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: const Center(
                          child: Text('🎯', style: TextStyle(fontSize: 40)),
                        ),
                      ),
                    ),
                    Center(
                      child: Transform.translate(
                        offset: Offset(ballX, ballY),
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const RadialGradient(
                              colors: [Colors.orangeAccent, Colors.deepOrange],
                            ),
                          ),
                          child: const Center(
                            child: Text('⚽', style: TextStyle(fontSize: 40)),
                          ),
                        ),
                      ),
                    ),
                    // Render Obstacles
                    ...obstacles.map((obstacle) {
                      return Positioned(
                        left: (fullW * shrinkFactor) / 2 + obstacle.x - 15,
                        top: (fullH * shrinkFactor) / 2 + obstacle.y - 15,
                        child: Text(
                          obstacle.icon,
                          style: const TextStyle(fontSize: 30),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Obstacle {
  double x;
  double y;
  double speed;
  String icon;

  _Obstacle({
    required this.x,
    required this.y,
    required this.speed,
    required this.icon,
  });
}
