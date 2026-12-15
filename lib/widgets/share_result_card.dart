import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../mascot/farfoush_rig.dart';
import '../mascot/mascot_controller.dart';
import '../services/audio_service.dart';
import '../services/pet_sfx.dart';
import '../services/streak_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';
import 'shla_coin.dart';

/// كارت النتيجة اللي بيتحوّل لصورة: اسم اللعبة، مين كسب، فرفوش، وهوية شلة.
/// الحجم ثابت (٣٦٠×٤٧٠) عشان الصورة تطلع زي ما هي على كل موبايل.
class ShareResultCard extends StatelessWidget {
  const ShareResultCard({
    super.key,
    required this.gameTitle,
    required this.resultText,
    this.detail,
    this.mood = 'party',
  });

  /// اسم اللعبة زي ما هو في التسجيل.
  final String gameTitle;

  /// سطر النتيجة: «أحمد كسب!» أو «٣ من ٥ صح».
  final String resultText;

  /// سطر صغير تحت النتيجة (عدد اللاعبين، النتيجة الرقمية…). اختياري.
  final String? detail;

  /// تعبير فرفوش في الكارت.
  final String mood;

  static const double width = 360;
  static const double height = 470;

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    final streak = StreakService.instance.streak;
    // الكارت بيترسم لوحده (مش جوه Material) وقت التصوير، ولو مفيش
    // DefaultTextStyle بيرث ستايل الخطأ (أحمر بخط أصفر تحت الكلام). بنحط
    // ستايل نظيف هنا عشان الصورة تطلع زي الشاشة بالظبط.
    return DefaultTextStyle(
      style: const TextStyle(decoration: TextDecoration.none),
      child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: p.border, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          // شريط علوي بلون الثيم: هوية شلة + السلسلة لو شغالة.
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            color: p.accent,
            child: Row(
              children: <Widget>[
                Text(
                  'شِلَّة',
                  style: FlatDecor.title(
                    size: 26,
                    color: p.isDark ? p.bg : Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.celebration_rounded,
                  size: 18,
                  color: p.isDark ? p.bg : Colors.white,
                ),
                const Spacer(),
                if (streak > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (p.isDark ? p.bg : Colors.white).withValues(
                        alpha: 0.22,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 15,
                          color: p.isDark ? p.bg : Colors.white,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '$streak',
                          style: flatCairo(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: p.isDark ? p.bg : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Column(
                children: <Widget>[
                  Text(
                    gameTitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: p.ink.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    resultText,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: p.accent,
                      height: 1.2,
                    ),
                  ),
                  if (detail != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      detail!,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: flatCairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.ink.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                  Expanded(
                    child: Center(
                      child: FarfoushRig(
                        size: 210,
                        expression: mood,
                        popToken: 1,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const ShlaCoin(size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'العب مع صحابك على شِلَّة',
                        textDirection: TextDirection.rtl,
                        style: flatCairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: p.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// زرار «شارك» اللي بيتحط في شاشة النتيجة. بيفتح معاينة الكارت، ومنها
/// الصورة بتتولّد من التطبيق نفسه (RepaintBoundary → PNG) وتتشارك على
/// واتساب/انستجرام أو أي تطبيق تاني.
class ShareResultButton extends StatelessWidget {
  const ShareResultButton({
    super.key,
    required this.gameTitle,
    required this.resultText,
    this.detail,
    this.mood = 'party',
    this.compact = false,
  });

  final String gameTitle;
  final String resultText;
  final String? detail;
  final String mood;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return GestureDetector(
      onTap: () {
        AudioService.playClick();
        openSharePreview(
          context,
          gameTitle: gameTitle,
          resultText: resultText,
          detail: detail,
          mood: mood,
        );
      },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 18,
          vertical: compact ? 8 : 11,
        ),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: p.isDark ? 0.26 : 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.accent, width: 1.6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.ios_share_rounded,
              size: compact ? 16 : 19,
              color: p.accent,
            ),
            const SizedBox(width: 6),
            Text(
              'شارك',
              style: flatCairo(
                fontSize: compact ? 13 : 15,
                fontWeight: FontWeight.w900,
                color: p.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// معاينة الكارت + تحويله لصورة ومشاركتها.
Future<void> openSharePreview(
  BuildContext context, {
  required String gameTitle,
  required String resultText,
  String? detail,
  String mood = 'party',
}) {
  final key = GlobalKey();
  // فرفوش بيعلّق على المشاركة بنكتة من بوله، والصوت بيروح معاها.
  MascotController.instance.pulse(MascotState.pop, trigger: 'share_card');
  PetSfx.chirp();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      final p = ThemeService.palette;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: p.ink.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 14),
              // الكارت نفسه: ده اللي بيتصوّر، مش الشاشة.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 520),
                child: RepaintBoundary(
                  key: key,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: ShareResultCard(
                      gameTitle: gameTitle,
                      resultText: resultText,
                      detail: detail,
                      mood: mood,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _SheetShareButton(
                boundaryKey: key,
                gameTitle: gameTitle,
                resultText: resultText,
              ),
              const SizedBox(height: 6),
              Text(
                'الصورة بتتولّد من التطبيق، مش سكرين شوت',
                textDirection: TextDirection.rtl,
                style: flatCairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: p.ink.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SheetShareButton extends StatefulWidget {
  const _SheetShareButton({
    required this.boundaryKey,
    required this.gameTitle,
    required this.resultText,
  });

  final GlobalKey boundaryKey;
  final String gameTitle;
  final String resultText;

  @override
  State<_SheetShareButton> createState() => _SheetShareButtonState();
}

class _SheetShareButtonState extends State<_SheetShareButton> {
  bool _busy = false;
  String? _error;

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    AudioService.playClick();
    try {
      // فريمات فرفوش لازم تكون متحمّلة قبل التصوير، وإلا الكارت يطلع من
      // غير الطير.
      await FarfoushRig.preloadReactions(context, <String>['party', 'sad']);
      await WidgetsBinding.instance.endOfFrame;
      final bytes = await captureBoundary(widget.boundaryKey);
      if (bytes == null) throw StateError('capture failed');
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/shla_result_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          text: '${widget.gameTitle} — ${widget.resultText}',
          subject: 'نتيجة ${widget.gameTitle}',
        ),
      );
    } catch (e) {
      debugPrint('share failed: $e');
      if (mounted) setState(() => _error = 'مشاركة الصورة مش متاحة هنا');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return Column(
      children: <Widget>[
        GestureDetector(
          onTap: _share,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 13),
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  _busy ? Icons.hourglass_top_rounded : Icons.ios_share_rounded,
                  size: 19,
                  color: p.isDark ? p.bg : Colors.white,
                ),
                const SizedBox(width: 8),
                Text(
                  _busy ? 'بنجهّز الصورة…' : 'شارك الصورة',
                  style: flatCairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: p.isDark ? p.bg : Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              textDirection: TextDirection.rtl,
              style: flatCairo(fontSize: 12, color: p.playerRed),
            ),
          ),
      ],
    );
  }
}

/// يصوّر أي RepaintBoundary لـPNG. بترجّع null لو الحاجة لسه ما اتعرضتش.
Future<Uint8List?> captureBoundary(GlobalKey key, {double pixelRatio = 3}) async {
  final obj = key.currentContext?.findRenderObject();
  if (obj is! RenderRepaintBoundary) return null;
  final image = await obj.toImage(pixelRatio: pixelRatio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List();
}
