import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import '../theme/funky_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/flat_theme.dart';
import '../theme/theme_world.dart';
import 'mascot_fx.dart';

/// Full-screen win/lose celebration overlay shown over online games.
class GameResultOverlay extends StatefulWidget {
  final bool isWin;
  final String title;
  final String subtitle;
  final VoidCallback onDismiss;

  const GameResultOverlay({
    super.key,
    required this.isWin,
    required this.title,
    required this.subtitle,
    required this.onDismiss,
  });

  @override
  State<GameResultOverlay> createState() => _GameResultOverlayState();
}

class _GameResultOverlayState extends State<GameResultOverlay> {
  @override
  void initState() {
    super.initState();
    // One place for the end-of-game cue: every game that shows this overlay
    // gets the same win/lose sound instead of each one inventing its own.
    if (widget.isWin) {
      AudioService.playWinVoice();
    } else {
      AudioService.playLoseVoice();
    }
  }

  /// مكان الهابتكس. لما نضيف الحزمة، دقة الفوز بتحصل هنا من غير ما نلمس شاشة.
  void _celebrateHaptics() {
    // TODO(haptics): HapticFeedback.heavyImpact() + success pattern.
  }

  @override
  Widget build(BuildContext context) {
    final isWin = widget.isWin;
    final accent = isWin ? FunkyColors.amber : FunkyColors.sky;
    return Positioned.fill(
      child: Stack(
        children: [
          // كونفيتي حقيقي: الفريمات موجودة أصلاً في mascot_fx، فالفوز بقى لحظة
          // بدل كارت ثابت مكتوب فيه «مبروك».
          if (isWin)
            Positioned.fill(
              child: IgnorePointer(
                child: MascotFxOverlay(
                  fx: MascotFx.confetti,
                  duration: const Duration(milliseconds: 2200),
                  spread: 2.6,
                  mascotHeight: 220,
                  onDone: _celebrateHaptics,
                ),
              ),
            ),
          Positioned.fill(
            child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        child: InkWell(
          onTap: () {
            AudioService.playClick();
            widget.onDismiss();
          },
          child: Center(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
              decoration: ShlaSurfaces.card(radius: 30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drawn icon, not an emoji: the win overlay is the most
                  // looked-at moment in the app and it follows the same rule as
                  // the rest of the chrome.
                  Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.16),
                        ),
                        child: Icon(
                          isWin
                              ? Icons.emoji_events_rounded
                              : Icons.sports_mma_rounded,
                          size: 60,
                          color: accent,
                        ),
                      )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(
                        begin: const Offset(1, 1),
                        end: const Offset(1.06, 1.06),
                        duration: 900.ms,
                      ),
                  const SizedBox(height: 20),
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.3),
                  const SizedBox(height: 12),
                  Text(
                    widget.subtitle,
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 17,
                      color: FlatColors.ink.withValues(alpha: 0.72),
                      height: 1.5,
                    ),
                  ).animate().fadeIn(delay: 200.ms, duration: 400.ms),
                  const SizedBox(height: 36),
                  ElevatedButton.icon(
                        onPressed: () {
                        AudioService.playClick();
                        widget.onDismiss();
                      },
                        icon: const Icon(Icons.check_circle_outline),
                        label: Text(
                          'تمام',
                          style: flatCairo(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: isWin
                              ? FlatColors.accent
                              : FlatColors.ink.withValues(alpha: 0.82),
                          foregroundColor: FlatColors.onTile,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 40,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      )
                      .animate()
                      .fadeIn(delay: 400.ms)
                      .scale(begin: const Offset(0.8, 0.8)),
                ],
              ),
            ),
          ),
        ),
      ),
          ),
        ],
      ),
    );
  }
}
