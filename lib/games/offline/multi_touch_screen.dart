import 'package:flutter/material.dart';
import 'dart:math';
import 'dart:async';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/game_intro_widget.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/audio_service.dart';

class MultiTouchScreen extends StatefulWidget {
  const MultiTouchScreen({super.key});

  @override
  State<MultiTouchScreen> createState() => _MultiTouchScreenState();
}

class _MultiTouchScreenState extends State<MultiTouchScreen>
    with TickerProviderStateMixin {
  Map<int, Offset> touches = {};
  int? selectedPointer;
  bool isSelecting = false;
  bool showResult = false;
  final Random random = Random();
  bool _showIntro = true;

  // Countdown for auto-selection
  int _countdown = 0;
  Timer? _countdownTimer;

  final List<Color> _circlePalette = FunkyColors.accents;

  void _startAutoSelection() {
    if (touches.length < 2) return;
    setState(() {
      isSelecting = true;
      showResult = false;
      _countdown = 3;
    });
    AudioService.playTick();

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        _doSelect();
      } else {
        setState(() => _countdown--);
        AudioService.playTick();
      }
    });
  }

  void _doSelect() {
    final keys = touches.keys.toList();
    final picked = keys[random.nextInt(keys.length)];
    setState(() {
      selectedPointer = picked;
      isSelecting = false;
      showResult = true;
    });
    AudioService.playSuccess();
  }

  void reset() {
    AudioService.playClick();
    _countdownTimer?.cancel();
    setState(() {
      touches.clear();
      selectedPointer = null;
      isSelecting = false;
      showResult = false;
      _countdown = 0;
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'تحدي اللمس',
        backgroundColor: FunkyColors.mint,
        showAi: false,
        body: GameIntroWidget(
          title: 'تحدي اللمس',
          icon: '🖐️',
          description:
              'مش عارفين تختاروا مين يبدأ؟ كل واحد يحط صباعه على الشاشة والتطبيق هيختار واحد عشوائي في ثواني!\n\nأسرع طريقة لفض الاشتباك!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    return OfflineGameScaffold(
      title: 'تحدي اللمس',
      backgroundColor: FlatColors.bg,
      showAi: false,
      actions: const [],
      body: Stack(
        children: [
          // Main Touch Area
          Listener(
            onPointerDown: (details) {
              // Only add touches before selection starts
              if (!showResult && !isSelecting) {
                setState(() {
                  touches[details.pointer] = details.position;
                });
                // Wait 1.5 seconds then auto-select
                if (touches.length >= 2) {
                  _countdownTimer?.cancel();
                  _countdownTimer = Timer(
                    const Duration(milliseconds: 1500),
                    () {
                      if (!mounted) return;
                      if (!showResult && !isSelecting && touches.length >= 2) {
                        _startAutoSelection();
                      }
                    },
                  );
                }
              }
            },
            onPointerUp: (details) {
              // Allow removing finger ONLY if we're in idle state
              if (!isSelecting && !showResult) {
                setState(() {
                  touches.remove(details.pointer);
                  if (touches.length < 2) _countdownTimer?.cancel();
                });
              }
              // During selecting or showing result: ignore pointer up (keep positions frozen)
            },
            onPointerMove: (details) {
              if (!isSelecting && !showResult) {
                if (touches.containsKey(details.pointer)) {
                  setState(() {
                    touches[details.pointer] = details.position;
                  });
                }
              }
            },
            child: Container(
              color: Colors.transparent,
              width: double.infinity,
              height: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    children: [
                      // Draw touch circles
                      ...touches.entries.map((entry) {
                        final index = touches.keys.toList().indexOf(entry.key);
                        final color =
                            _circlePalette[index % _circlePalette.length];
                        final isChosen =
                            showResult && selectedPointer == entry.key;
                        final isEliminated =
                            showResult && selectedPointer != entry.key;
                        final double size = isChosen ? 140 : 80;
                        // Clamp the circle inside the touch area so fingers
                        // near an edge never push it partly off-screen.
                        final left = (entry.value.dx - (size / 2))
                            .clamp(0.0, max(0.0, constraints.maxWidth - size))
                            .toDouble();
                        final top = (entry.value.dy - (size / 2) - 60)
                            .clamp(0.0, max(0.0, constraints.maxHeight - size))
                            .toDouble();

                        return Positioned(
                          // Center circle on finger position
                          left: left,
                          top: top,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 400),
                            opacity: isEliminated ? 0.0 : 1.0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.elasticOut,
                              width: size,
                              height: size,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color.withValues(alpha: 0.9),
                                border: Border.all(
                                  color: isChosen
                                      ? Colors.white
                                      : Colors.white60,
                                  width: isChosen ? 5 : 3,
                                ),
                              ),
                              child: Center(
                                child: isChosen
                                    ? Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Text(
                                            '🎯',
                                            style: TextStyle(fontSize: 36),
                                          ),
                                          Text(
                                            'أنت!',
                                            style: flatCairo(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w900,
                                              color: FlatDecor.textOn(color),
                                            ),
                                          ),
                                        ],
                                      )
                                    : Text(
                                        '${index + 1}',
                                        style: flatCairo(
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          color: FlatDecor.textOn(color),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        );
                      }),

                      // Instructions
                      if (!showResult && !isSelecting && touches.isEmpty)
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('👆', style: TextStyle(fontSize: 80)),
                              const SizedBox(height: 20),
                              Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 40,
                                ),
                                padding: const EdgeInsets.all(24),
                                decoration: FlatDecor.card(radius: 24),
                                child: Text(
                                  'كل واحد يحط صباعه\nعلى الشاشة\nوالاختيار هيبدأ لوحده! 🎲',
                                  textAlign: TextAlign.center,
                                  style: flatCairo(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: FlatColors.ink,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Waiting for more
                      if (!showResult && !isSelecting && touches.length == 1)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 60),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 14,
                              ),
                              decoration: FlatDecor.tag(),
                              child: Text(
                                'محتاج على الأقل شخصين! 👆👆',
                                style: flatCairo(
                                  color: FlatColors.ink,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Countdown
                      if (isSelecting)
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TweenAnimationBuilder<double>(
                                key: ValueKey(_countdown),
                                tween: Tween(begin: 1.5, end: 1.0),
                                duration: const Duration(milliseconds: 800),
                                curve: Curves.elasticOut,
                                builder: (ctx, scale, child) => Transform.scale(
                                  scale: scale,
                                  child: Text(
                                    '$_countdown',
                                    style: flatCairo(
                                      fontSize: 120,
                                      fontWeight: FontWeight.w900,
                                      color: FlatColors.ink,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                'جاري الاختيار...',
                                style: flatCairo(
                                  color: FlatColors.ink.withValues(alpha: 0.7),
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Result - play again button
                      if (showResult)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 50),
                            child: ElevatedButton.icon(
                              onPressed: reset,
                              icon: const Icon(Icons.play_arrow, size: 24),
                              label: Text(
                                'العب تاني',
                                style: flatCairo(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                                backgroundColor: Colors.white,
                                foregroundColor: FlatColors.ink,
                                side: BorderSide(
                                  color: FlatColors.border,
                                  width: 2,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 40,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
