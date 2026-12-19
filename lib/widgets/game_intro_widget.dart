import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/design_system.dart';
import '../services/audio_service.dart';
import '../theme/flat_theme.dart';
import 'theme_fx.dart';
import '../data/game_art.dart';
import '../data/intro_shots.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Harness only: لما يبقى true الإنترو بيدوس «ابدأ» لوحده بعد أول فريم،
/// عشان أداة تصوير «جوه اللعبة» توصل للملعب من غير ما تعرف مكان الزرار.
bool kIntroAutoStart = false;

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

  /// شكل بلوك الشرح: 'card' (الحالي)، 'plain' (من غير صندوق)،
  /// 'tinted' (بلون اللعبة نفسه)، 'steps' (خطوات أفقية بدواير).
  final String variant;

  const GameIntroWidget({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.onStart,
    this.backgroundColor,
    this.playersLabel,
    this.showBotsChip = false,
    this.variant = 'card',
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

  /// النص الطويل بيتقسم خطوات حقيقية: سطر جديد أو نهاية جملة.
  /// القطعة القصيرة (زي «إكس ولا أو؟») بتلزق في اللي قبلها، عشان ما يبقاش
  /// عندنا جملة واحدة مقسومة على نقطتين.
  List<String> _steps(String text) {
    final raw = <String>[];
    for (final line in text.split('\n')) {
      for (var seg in line.split('. ')) {
        seg = seg.trim();
        if (seg.isEmpty) continue;
        if (!seg.endsWith('.') && !seg.endsWith('؟') && !seg.endsWith('!')) {
          seg = '$seg.';
        }
        raw.add(seg);
      }
    }
    final out = <String>[];
    for (final seg in raw) {
      if (out.isNotEmpty && seg.runes.length < 22) {
        out[out.length - 1] = '${out.last} $seg';
      } else {
        out.add(seg);
      }
    }
    return out.isEmpty ? <String>[text.trim()] : out;
  }

  /// بديل (أ): مفيش صندوق — العنوان والشرح على خلفية الشاشة نفسها، سطرين كبار.
  Widget _plainPanel(Color accent) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'إزاي تلعب؟',
            style: FlatDecor.title(
              size: 15,
            ).copyWith(color: FlatColors.ink.withValues(alpha: 0.55)),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: FlatDecor.title(size: 20).copyWith(height: 1.5),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 18),
          _startButton(),
        ],
      ),
    );
  }

  /// بديل (ب): كارت بلون اللعبة نفسه، والنص غامق فوقه، والزرار جواه.
  Widget _tintedPanel(Color accent) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(Ds.rXl),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(Icons.sports_esports_rounded, size: 20, color: accent),
              const SizedBox(width: 8),
              Text(
                'إزاي تلعب؟',
                style: FlatDecor.title(size: 17),
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: FlatDecor.body(size: 15).copyWith(
              height: 1.55,
              color: FlatColors.ink.withValues(alpha: 0.85),
            ),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 16),
          _startButton(),
        ],
      ),
    );
  }

  /// بديل (ج): خطوات أفقية — دايرة رقم كبيرة وفوقها/تحتها سطر قصير.
  Widget _stepsPanel(Color accent) {
    final chunks = _hSteps(description);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Row(
            textDirection: TextDirection.rtl,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < chunks.length; i++)
                SizedBox(
                  width: 98,
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.28),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: 0.6),
                            width: 2,
                          ),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: FlatDecor.title(size: 18),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        chunks[i],
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: FlatDecor.body(size: 13.5).copyWith(
                          height: 1.4,
                          color: FlatColors.ink.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          _startButton(),
        ],
      ),
    );
  }

  /// الخلفية = لقطة حقيقية من جوه اللعبة، معمول لها بلور قوي وتغميق خفيف،
  /// والمحتوى فوقها على لوح شفاف (frosted) مش صندوق أبيض.
  Widget _shotStage(BuildContext context, Color accent) {
    final shotKey = introShotKey(title);
    final shot = shotKey == null ? null : kIntroShots[shotKey];
    final focus = (shotKey == null ? null : kIntroShotFocus[shotKey]) ?? 0.35;
    final zoom = (shotKey == null ? null : kIntroShotZoom[shotKey]) ?? 1.5;
    final steps = _steps(description);
    final white = Colors.white;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (shot != null)
          ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: 2.4,
              sigmaY: 2.4,
              tileMode: TileMode.clamp,
            ),
            child: ClipRect(
              child: Transform.scale(
                scale: zoom,
                alignment: Alignment(0, focus * 2 - 1),
                child: Image.asset(
                  shot,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: accent),
                ),
              ),
            ),
          )
        else
          Container(color: accent),
        // جزيئات الثيم فوق الصورة وتحت اللوح: كل ثيم ليه حركة مختلفة.
        const ThemeFxLayer(),
        // سكرم متدرّج: غامق تحت اللوح وبيفتح لفوق، عشان اللعبة تفضل باينة.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.06),
                Colors.black.withValues(alpha: 0.22),
                Colors.black.withValues(alpha: 0.60),
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
          child: const SizedBox.expand(),
        ),
        SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Ds.rXl),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          accent.withValues(alpha: 0.30),
                          white.withValues(alpha: 0.12),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(Ds.rXl),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          textDirection: TextDirection.rtl,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.sports_esports_rounded,
                                size: 18,
                                color: white,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                title,
                                textDirection: TextDirection.rtl,
                                style: FlatDecor.title(
                                  size: 26,
                                  color: white,
                                ).copyWith(height: 1.1),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: white.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                          child: Text(
                            'إزاي تلعب؟',
                            style: FlatDecor.title(
                              size: 15,
                            ).copyWith(color: white.withValues(alpha: 0.85)),
                            textDirection: TextDirection.rtl,
                          ),
                        ),
                        const SizedBox(height: 10),
                        // القواعد الكاملة أطول من الشاشة، فبتتزحلق جوه اللوح
                        // والزرار بيفضل ثابت تحت.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * 0.52,
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (steps.length == 1)
                                  Text(
                                    steps.first,
                                    style: FlatDecor.body(size: 15.5).copyWith(
                                      height: 1.5,
                                      color: white.withValues(alpha: 0.95),
                                    ),
                                    textDirection: TextDirection.rtl,
                                  )
                                else
                                  for (final entry in steps.asMap().entries)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        textDirection: TextDirection.rtl,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 20,
                                            height: 20,
                                            margin: const EdgeInsets.only(
                                              top: 1,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: white.withValues(
                                                alpha: 0.24,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '${entry.key + 1}',
                                              style: FlatDecor.title(
                                                size: 10,
                                                color: white,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              entry.value,
                                              style: FlatDecor.body(size: 15)
                                                  .copyWith(
                                                    height: 1.45,
                                                    color: white.withValues(
                                                      alpha: 0.95,
                                                    ),
                                                  ),
                                              textDirection: TextDirection.rtl,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _startButton(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// المسرح: الغلاف الداخلي هو الخلفية، وبلوك الشرح متدمج فيه من تحت
  /// (لوح واحد طالع فوق الصورة)، فمفيش صندوق منفصل تحت الصورة.
  Widget _stagePanel(Color accent) {
    final steps = _steps(description);
    return Transform.translate(
      offset: const Offset(0, -58),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(Ds.rXl),
          border: Border.all(color: FlatColors.border, width: 2),
          boxShadow: Ds.raised,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              textDirection: TextDirection.rtl,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.sports_esports_rounded,
                    size: 18,
                    color: FlatColors.ink,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    textDirection: TextDirection.rtl,
                    style: FlatDecor.title(size: 24).copyWith(height: 1.1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              textDirection: TextDirection.rtl,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (playersLabel != null)
                  _chip(Icons.groups_rounded, playersLabel!),
                if (showBotsChip) _chip(Icons.smart_toy_rounded, 'بوتات تكمّل'),
                _chip(Icons.phone_android_rounded, 'موبايل واحد'),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: FlatColors.ink.withValues(alpha: 0.10),
                  ),
                ),
              ),
              child: Text(
                'إزاي تلعب؟',
                style: FlatDecor.title(
                  size: 15,
                ).copyWith(color: FlatColors.ink.withValues(alpha: 0.6)),
                textDirection: TextDirection.rtl,
              ),
            ),
            const SizedBox(height: 12),
            if (steps.length == 1)
              Text(
                steps.first,
                style: FlatDecor.body(size: 15).copyWith(
                  height: 1.5,
                  color: FlatColors.ink.withValues(alpha: 0.82),
                ),
                textDirection: TextDirection.rtl,
              )
            else
              for (final entry in steps.asMap().entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 19,
                        height: 19,
                        margin: const EdgeInsets.only(top: 1),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${entry.key + 1}',
                          style: FlatDecor.title(size: 10),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: FlatDecor.body(size: 14.5).copyWith(
                            height: 1.45,
                            color: FlatColors.ink.withValues(alpha: 0.82),
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 10),
            _startButton(),
          ],
        ),
      ),
    );
  }

  /// خطوات أفقية: تقسم على نهاية جملة أو علامة تعجب/سؤال، وبحد أقصى ٣.
  List<String> _hSteps(String text) {
    final parts = text
        .split(RegExp(r'[.!؟\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length <= 3) return parts;
    return parts.take(3).toList();
  }

  Widget _startButton() {
    return GestureDetector(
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
    );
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
    decoration: BoxDecoration(
      color: accent,
      borderRadius: BorderRadius.circular(38),
      // الحلقة البيضا والظل بيخلّوا التايل باين حتى لو لونه نفس لون الخلفية.
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.10),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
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
    if (kIntroAutoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onStart());
    }
    final accent = backgroundColor ?? FlatColors.tilePastels[3];
    // كل لعبة ليها لقطة حقيقية من جوه اللعب بتتحوّل لنمط اللقطة تلقائيًا.
    // اللي ملهاش لقطة بيفضل على الغلاف القديم بدل ما يطلع بخلفية لون سادة.
    if (variant == 'shot' ||
        (variant == 'card' && introShotKey(title) != null)) {
      return _shotStage(context, accent);
    }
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
        // سقف ثابت للغلاف: من غيره الغلاف بيكبر مع طول الشاشة أسرع من
        // الكارت اللي تحته، فزرار «ابدأ اللعبة» بينزل تحت الطية على
        // الموبايلات الطويلة (٤١٢×٩٠٠ مثلًا).
        final heroHeight = (constraints.maxHeight - 466)
            .clamp(220.0, constraints.maxHeight * 0.60)
            .clamp(220.0, 300.0);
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
                  if (variant != 'stage')
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: FlatDecor.title(
                          size: 32,
                        ).copyWith(letterSpacing: -0.6, height: 1.15),
                      ),
                    ).animate().fadeIn(delay: 150.ms),
                  if (variant != 'stage') const SizedBox(height: 12),
                  if (variant != 'stage')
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
                  (variant == 'plain'
                          ? _plainPanel(accent)
                          : variant == 'tinted'
                          ? _tintedPanel(accent)
                          : variant == 'steps'
                          ? _stepsPanel(accent)
                          : variant == 'stage'
                          ? _stagePanel(accent)
                          : Container(
                              width: double.infinity,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              decoration: Ds.card(radius: Ds.rXl, raised: true),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(Ds.rXl - 2),
                                child: Builder(
                                  builder: (context) {
                                    final steps = _steps(description);
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // شريط الاسم: نفس لغة تايلات الهوم، فوق الكارت.
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: FlatColors.tilePastels[1]
                                                .withValues(alpha: 0.24),
                                            border: Border(
                                              bottom: BorderSide(
                                                color: FlatColors.border,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            textDirection: TextDirection.rtl,
                                            children: [
                                              Container(
                                                width: 32,
                                                height: 32,
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(
                                                  color: FlatColors.tileWhite,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: FlatColors.border,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: Icon(
                                                  Icons.sports_esports_rounded,
                                                  size: 18,
                                                  color: FlatColors.ink,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                'إزاي تلعب؟',
                                                style: FlatDecor.title(
                                                  size: 17,
                                                ),
                                                textDirection:
                                                    TextDirection.rtl,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            12,
                                            16,
                                            12,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              if (steps.length == 1)
                                                Text(
                                                  steps.first,
                                                  style:
                                                      FlatDecor.body(
                                                        size: 15,
                                                      ).copyWith(
                                                        height: 1.55,
                                                        color: FlatColors.ink
                                                            .withValues(
                                                              alpha: 0.8,
                                                            ),
                                                      ),
                                                  textDirection:
                                                      TextDirection.rtl,
                                                )
                                              else
                                                for (final entry
                                                    in steps.asMap().entries)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 9,
                                                        ),
                                                    child: Row(
                                                      textDirection:
                                                          TextDirection.rtl,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Container(
                                                          width: 19,
                                                          height: 19,
                                                          margin:
                                                              const EdgeInsets.only(
                                                                top: 1,
                                                              ),
                                                          alignment:
                                                              Alignment.center,
                                                          decoration: BoxDecoration(
                                                            color: FlatColors
                                                                .tilePastels[1]
                                                                .withValues(
                                                                  alpha: 0.35,
                                                                ),
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                          child: Text(
                                                            '${entry.key + 1}',
                                                            style:
                                                                FlatDecor.title(
                                                                  size: 10,
                                                                ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 9,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            entry.value,
                                                            style:
                                                                FlatDecor.body(
                                                                  size: 14.5,
                                                                ).copyWith(
                                                                  height: 1.5,
                                                                  color: FlatColors
                                                                      .ink
                                                                      .withValues(
                                                                        alpha:
                                                                            0.8,
                                                                      ),
                                                                ),
                                                            textDirection:
                                                                TextDirection
                                                                    .rtl,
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
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 16,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: FlatColors.ink,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          Ds.rMd,
                                                        ),
                                                    border: Border(
                                                      bottom: BorderSide(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                        width: 5,
                                                      ),
                                                    ),
                                                    boxShadow: Ds.raised,
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        'ابدأ اللعبة',
                                                        textDirection:
                                                            TextDirection.rtl,
                                                        style: FlatDecor.title(
                                                          size: 19,
                                                          color:
                                                              FlatDecor.textOn(
                                                                FlatColors.ink,
                                                              ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Icon(
                                                        Icons
                                                            .play_arrow_rounded,
                                                        size: 24,
                                                        color: FlatDecor.textOn(
                                                          FlatColors.ink,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ))
                      .animate()
                      .fadeIn(delay: 300.ms),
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
