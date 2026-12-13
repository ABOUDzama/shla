import 'package:flutter/material.dart';

import '../theme/design_system.dart';
import '../services/audio_service.dart';
import '../theme/flat_theme.dart';
import '../data/game_art.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Shared game intro in the flat home language: pastel icon tile, ink type,
/// info chips (players, bots, one phone) and one solid start button.
/// Plain content widget: callers embed it inside a scaffold
/// (OfflineGameScaffold) which supplies the back chrome.
class GameIntroWidget extends StatelessWidget {
  final String title;
  final String description;
  final String icon;
  final VoidCallback onStart;
  final Color? backgroundColor;

  /// Optional players chip, e.g. '١-٤ لاعبين'.
  final String? playersLabel;

  /// Shows a bots chip when the game can fill seats with bots.
  final bool showBotsChip;

  const GameIntroWidget({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.onStart,
    this.backgroundColor,
    this.playersLabel,
    this.showBotsChip = false,
  });

  /// The game's own cover art, matched from the title it already receives.
  /// Returns '' when the game has no cover so the caller can fall back.
  String _coverFor(String rawTitle) {
    final t = rawTitle
        .replaceAll(RegExp(r'[^\u0600-\u06FF\s]', unicode: true), '')
        .trim();
    if (t.isEmpty) return '';
    final direct = kGameArtAll[t];
    if (direct != null) return direct;
    for (final entry in kGameArtAll.entries) {
      if (t.contains(entry.key) || entry.key.contains(t)) return entry.value;
    }
    return '';
  }

  /// النص الطويل بيتقسم خطوات قصيرة: سطر جديد، أو نهاية جملة.
  List<String> _steps(String text) {
    final out = <String>[];
    for (final line in text.split('\n')) {
      for (var seg in line.split('. ')) {
        seg = seg.trim();
        if (seg.isEmpty) continue;
        if (!seg.endsWith('.') && !seg.endsWith('؟') && !seg.endsWith('!')) {
          seg = '$seg.';
        }
        out.add(seg);
      }
    }
    return out.isEmpty ? <String>[text.trim()] : out;
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: FlatColors.ink.withValues(alpha: 0.6)),
          const SizedBox(width: 6),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: FlatDecor.body(
              size: 13,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _iconTile(Color accent) => Container(
    width: 150,
    height: 150,
    decoration: FlatDecor.tile(accent, radius: 38),
    child: Center(
      child: Text(
        icon,
        style: const TextStyle(
          fontSize: 56,
          fontFamilyFallback: ['Noto Color Emoji'],
        ),
      ),
    ),
  ).animate().scale(duration: 500.ms, curve: Curves.elasticOut);

  @override
  Widget build(BuildContext context) {
    final accent = backgroundColor ?? FlatColors.tilePastels[3];
    final cover = _coverFor(title);
    // Deliberate vertical composition: the hero block sits above centre with
    // the action near the bottom, instead of a small block floating in a large
    // empty field. Scrolls only when the screen is genuinely too short.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Cover art is the hero and it takes the room the screen actually has,
        // so there is no dead band between the chips and the card: the hero
        // grows to fill it. Full bleed to the screen edges, rounded at the
        // bottom only, exactly as the top half of the intro.
        final heroHeight = (constraints.maxHeight - 430).clamp(
          240.0,
          constraints.maxHeight * 0.66,
        );
        return SingleChildScrollView(
          padding: EdgeInsets.zero,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 50).clamp(0.0, 4000.0),
            ),
            child: IntrinsicHeight(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The game's own cover art is the hero: the inside of a game
                  // should look like the outside, and a blank field with one
                  // button reads as unfinished on a tall phone.
                  if (cover.isNotEmpty)
                    SizedBox(
                      height: heroHeight,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(30),
                        ),
                        // نفس التاج بتاع التايل على الهوم: الغلاف بيطير من
                        // الكارت لجوه اللعبة، فالدخول بقى حركة واحدة مش قطع.
                        child: Hero(
                          tag: 'cover_$title',
                          child: Image.asset(
                            cover,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _iconTile(accent),
                          ),
                        ),
                      ),
                    ).animate().fadeIn(duration: 320.ms)
                  else
                    _iconTile(accent),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: FlatDecor.title(size: 32).copyWith(
                        letterSpacing: -0.6,
                        height: 1.15,
                      ),
                    ),
                  ).animate().fadeIn(delay: 150.ms),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (playersLabel != null)
                          _chip(Icons.groups_rounded, playersLabel!),
                        if (showBotsChip)
                          _chip(Icons.smart_toy_rounded, 'بوتات تكمّل'),
                        _chip(Icons.phone_android_rounded, 'موبايل واحد'),
                      ],
                    ),
                  ).animate().fadeIn(delay: 220.ms),
                  const Spacer(flex: 1),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    decoration: Ds.card(radius: Ds.rXl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: FlatColors.tilePastels[1].withValues(
                                  alpha: 0.22,
                                ),
                                borderRadius: BorderRadius.circular(Ds.rSm),
                                border: Border.all(
                                  color: FlatColors.ink.withValues(alpha: 0.10),
                                ),
                              ),
                              child: Icon(
                                Icons.sports_esports_rounded,
                                size: 19,
                                color: FlatColors.ink,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'إزاي تلعب؟',
                              style: FlatDecor.title(size: 17),
                              textDirection: TextDirection.rtl,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (final entry in _steps(description).asMap().entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 18,
                                  height: 18,
                                  margin: const EdgeInsets.only(top: 2),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: FlatColors.ink.withValues(
                                      alpha: 0.08,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${entry.key + 1}',
                                    style: FlatDecor.title(size: 10),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    entry.value,
                                    style: FlatDecor.body(size: 14.5).copyWith(
                                      height: 1.5,
                                      color: FlatColors.ink.withValues(
                                        alpha: 0.78,
                                      ),
                                    ),
                                    textDirection: TextDirection.rtl,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () {
                            AudioService.playClick();
                            onStart();
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: FlatColors.ink,
                              borderRadius: BorderRadius.circular(Ds.rMd),
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  width: 5,
                                ),
                              ),
                              boxShadow: Ds.raised,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'ابدأ اللعبة',
                                  textDirection: TextDirection.rtl,
                                  style: FlatDecor.title(
                                    size: 19,
                                    color: FlatDecor.textOn(FlatColors.ink),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.play_arrow_rounded,
                                  size: 24,
                                  color: FlatDecor.textOn(FlatColors.ink),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 300.ms),
                  const SizedBox(height: 26),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
