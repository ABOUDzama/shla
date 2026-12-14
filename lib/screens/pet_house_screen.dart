import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../mascot/farfoush_rig.dart';
import '../services/pet_house_service.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';

/// بيت الحيوان — نسخة شِلَّة من بيت Talking Tom.
///
/// المرجع (My Talking Tom، Outfit7 ٢٠١٣) فيه أربع أوض و«احتياجات» بتقل
/// بالوقت: الصالة للعب والتنغيز، المطبخ للأكل، الحمام للدش والتواليت، وأوضة
/// النوم للنور اللي بيتطفي فينام. كل حاجة في الشاشة دي متاخدة من المرجع:
/// الأوض الأربع، إن الحاجة تبقى مستعجلة عند ٣٠٪، والنور هو اللي بينوّمه.
///
/// كل حيوان بيشتغل هنا من غير تعديل: الشاشة بترسم `FarfoushRig.skin` اللي
/// اللاعب مختاره، والردود المرسومة بتتقرا من مجلد `reactions` بتاع نفس
/// الحيوان، ولو مش موجودة بترجع لفريماته العادية.
/// أرت الأوض المرسوم. اللي مش هنا بيترسم بالكود لحد ما أرتّه يخلص.
const Map<PetRoom, String> _roomArt = <PetRoom, String>{
  PetRoom.living: 'assets/pet_house/room_living.webp',
  PetRoom.kitchen: 'assets/pet_house/room_kitchen.webp',
  PetRoom.bathroom: 'assets/pet_house/room_bathroom.webp',
  PetRoom.bedroom: 'assets/pet_house/room_bedroom.webp',
};

class PetHouseScreen extends StatefulWidget {
  const PetHouseScreen({
    super.key,
    this.initialRoom,
    this.initialReaction,
    this.initialLightsOff,
  });

  /// للتصوير: نفتح الشاشة على غرفة/رد معيّن بدل ما نضرب لمسات.
  final PetRoom? initialRoom;
  final String? initialReaction;
  final bool? initialLightsOff;

  @override
  State<PetHouseScreen> createState() => _PetHouseScreenState();
}

class _PetHouseScreenState extends State<PetHouseScreen> {
  late PetRoom _room = widget.initialRoom ?? PetRoom.living;

  /// الرد المرسوم اللي بيتعرض دلوقتي، وnull معناه إنه واقف عادي.
  String? _reaction;
  Timer? _reactionTimer;

  /// الرد اللي اتفتحت بيه الشاشة للتصوير بيفضل ثابت (مش بيتشال بعد ثانية).
  bool _frozenReaction = false;

  /// النور مطفّي في أوضة النوم.
  bool _lightsOff = false;

  /// الدش شغال (فقاقيع).
  bool _shower = false;
  Timer? _showerTimer;

  /// بيتحرك صباع اللاعب على جسمه: تنغيز.
  double _petStroke = 0;

  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    final r = widget.initialReaction;
    if (r != null) {
      _reaction = r;
      _frozenReaction = true;
      if (widget.initialLightsOff == null) _lightsOff = r == 'sleep';
    }
    PetHouseService.ensureLoaded().then((_) {
      if (!mounted) return;
      setState(() => _lightsOff =
        widget.initialLightsOff ?? PetHouseService.sleeping.value);
    });
    // الاحتياجات بتقل وهي مفتوحة، زي ما بتقل وهي مقفولة.
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      PetHouseService.tick();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reactionTimer?.cancel();
    _showerTimer?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  /// رد مرسوم لفترة قصيرة، وبعدها يرجع للوقوف.
  void _react(String r, {Duration hold = const Duration(milliseconds: 1500)}) {
    _reactionTimer?.cancel();
    _frozenReaction = false;
    setState(() => _reaction = r);
    _reactionTimer = Timer(hold, () {
      if (!mounted || _frozenReaction) return;
      setState(() => _reaction = null);
    });
  }

  void _go(PetRoom r) {
    if (_room == r) return;
    setState(() {
      _room = r;
      _reaction = null;
      _shower = false;
    });
    _reactionTimer?.cancel();
  }

  // ---- الصالة: لمس وتنغيز ----

  void _touchHead() {
    if (_lightsOff) return _wake();
    PetHouseService.poke();
    _react('angry');
  }

  void _touchBelly() {
    if (_lightsOff) return _wake();
    PetHouseService.poke();
    _react('laugh');
  }

  void _touchFeet() {
    if (_lightsOff) return _wake();
    PetHouseService.tickle();
    _react('tickle');
  }

  void _petMove(double dx, double dy) {
    if (_lightsOff) return;
    _petStroke += math.sqrt(dx * dx + dy * dy);
    if (_petStroke < 90) return;
    _petStroke = 0;
    PetHouseService.pet();
    _react('tickle', hold: const Duration(milliseconds: 900));
  }

  void _wake() {
    setState(() => _lightsOff = false);
    PetHouseService.setSleeping(false);
    _react('sad', hold: const Duration(milliseconds: 900));
  }

  // ---- المطبخ ----

  Future<void> _openFridge() async {
    final food = await showModalBottomSheet<PetFood>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _FridgeSheet(),
    );
    if (food == null || !mounted) return;
    await PetHouseService.feed(food);
    if (!mounted) return;
    setState(() {});
    _react('eat', hold: const Duration(milliseconds: 1800));
  }

  // ---- الحمام ----

  void _startShower() {
    setState(() => _shower = true);
    PetHouseService.wash();
    _react('laugh', hold: const Duration(milliseconds: 2200));
    _showerTimer?.cancel();
    _showerTimer = Timer(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      setState(() => _shower = false);
    });
  }

  void _toilet() {
    PetHouseService.toilet();
    _react('sad', hold: const Duration(milliseconds: 1100));
  }

  // ---- أوضة النوم ----

  void _toggleLamp() {
    final off = !_lightsOff;
    setState(() => _lightsOff = off);
    PetHouseService.setSleeping(off);
    if (off) {
      // النور بيتطفي فينام — زي المرجع بالظبط.
      _reactionTimer?.cancel();
      setState(() => _reaction = 'sleep');
    } else {
      _react('sad', hold: const Duration(milliseconds: 900));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<PetNeeds>(
          valueListenable: PetHouseService.needs,
          builder: (context, needs, _) {
            return Column(
              children: <Widget>[
                _header(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Ds.gutter, 0, Ds.gutter, 10),
                  child: _NeedsStrip(needs: needs),
                ),
                Expanded(child: _stage(needs)),
                _roomTabs(),
                SizedBox(height: 10 + MediaQuery.of(context).viewPadding.bottom),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, Ds.gutter, 6),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 42,
              height: 42,
              decoration: FlatDecor.card(radius: 14),
              child: Icon(Icons.arrow_back_rounded,
                  size: 22, color: FlatColors.ink),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'بيت فرفوش',
                  style: flatCairo(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                Text(
                  _hint(needs: PetHouseService.needs.value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: flatCairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: FlatColors.ink.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// سطر واحد بيقول المطلوب دلوقتي — المرجع بيعمل كده برضه: الحاجة المستعجلة
  /// بتوجّه اللاعب للغرفة الصح.
  String _hint({required PetNeeds needs}) {
    final urgent = needs.urgent;
    if (urgent != null) return '${urgent.emoji} ${urgent.label} — روح ${urgent.room.label}';
    if (_lightsOff) return 'نايم 😴 دوس عليه يصحى';
    return switch (_room) {
      PetRoom.living => 'دوس على راسه أو بطنه، أو حرّك صباعك عليه',
      PetRoom.kitchen => 'افتح التلاجة وكلّمه',
      PetRoom.bathroom => 'دش أو تواليت',
      PetRoom.bedroom => 'اقفل النور ينام',
    };
  }

  Widget _stage(PetNeeds needs) {
    final bg = _roomBackground(_room);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Ds.gutter),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Ds.rLg),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: FlatColors.border, width: 2),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // الغرف اللي ليها أرت مرسوم بتترسم بيه؛ اللي لسه بتترسم بالكود
              // لحد ما أرت كل واحدة يخلص.
              if (_roomArt[_room] != null)
                Image.asset(
                  _roomArt[_room]!,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) =>
                      CustomPaint(painter: _RoomPainter(room: _room, dark: _lightsOff)),
                )
              else
                CustomPaint(painter: _RoomPainter(room: _room, dark: _lightsOff)),
              if (_shower) const _Bubbles(),
              Center(child: _pet(needs)),
              Positioned(
                left: 10,
                right: 10,
                top: 10,
                child: _roomAction(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _roomBackground(PetRoom r) => switch (r) {
        PetRoom.living => const Color(0xFFFFF1DC),
        PetRoom.kitchen => const Color(0xFFEAF6FF),
        PetRoom.bathroom => const Color(0xFFE4F7F3),
        PetRoom.bedroom => const Color(0xFFEEE9FF),
      };

  Widget _pet(PetNeeds needs) {
    return LayoutBuilder(
      builder: (context, box) {
        // المكان اللي الحيوان بيقف فيه بيتحدد من أرت الغرفة: في الصالة
        // الطربيزة في النص، فبيقف على السجادة قصادها مش فوقها.
        const standing = true;
        final size = math.min(
          box.maxWidth * (standing ? 0.80 : 0.80),
          box.maxHeight * (standing ? 0.66 : 0.78),
        );
        final body = SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => _petMove(d.delta.dx, d.delta.dy),
                  onPanEnd: (_) => _petStroke = 0,
                  child: FarfoushRig(
                    size: size,
                    reaction: _lightsOff ? 'sleep' : _reaction,
                    idleMotion: _reaction == null && !_lightsOff,
                    blink: !_lightsOff,
                  ),
                ),
              ),
              // مناطق اللمس على الجسم: الراس فوق، البطن في النص، الرجلين تحت.
              // نفس تقسيم المرجع (نقر الراس/البطن/الرجلين لكل واحدة رد مختلف).
              Align(
                alignment: const Alignment(0, -0.62),
                child: _zone(0.46, 0.34, _touchHead),
              ),
              Align(
                alignment: const Alignment(0, 0.02),
                child: _zone(0.44, 0.34, _touchBelly),
              ),
              Align(
                alignment: const Alignment(0, 0.74),
                child: _zone(0.5, 0.24, _touchFeet),
              ),
            ],
          ),
        );
        return Align(
          alignment: standing ? const Alignment(0, 0.96) : Alignment(0, 0.6),
          child: Padding(
            padding: EdgeInsets.only(bottom: box.maxHeight * 0.015),
            child: body,
          ),
        );
      },
    );
  }

  Widget _zone(double w, double h, VoidCallback onTap) {
    return FractionallySizedBox(
      widthFactor: w,
      heightFactor: h,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: const SizedBox.expand(),
      ),
    );
  }

  /// أزرار الغرفة: التلاجة، الدش والتواليت، النور. المرجع بيحط فعل الغرفة
  /// على الأثاث نفسه (التلاجة، اللمبة، الدش)، وهنا على زرار شكله واضح.
  Widget _roomAction() {
    final actions = <(String, IconData, VoidCallback)>[
      if (_room == PetRoom.living)
        ('دغدغة', Icons.back_hand_rounded, () {
          PetHouseService.tickle();
          _react('tickle', hold: const Duration(milliseconds: 1200));
        }),
      if (_room == PetRoom.kitchen)
        ('افتح التلاجة', Icons.kitchen_rounded, _openFridge),
      if (_room == PetRoom.bathroom) ...<(String, IconData, VoidCallback)>[
        ('دش', Icons.shower_rounded, _startShower),
        ('تواليت', Icons.wc_rounded, _toilet),
      ],
      if (_room == PetRoom.bedroom)
        (
          _lightsOff ? 'نوّر' : 'اقفل النور',
          _lightsOff ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded,
          _toggleLamp
        ),
    ];
    // الزرار بيقف جنب الحاجة اللي بيعملها: التلاجة على اليمين في المطبخ،
    // والبانيو على اليمين في الحمام، واللمبة على الشمال في أوضة النوم.
    final align = switch (_room) {
      PetRoom.kitchen || PetRoom.bathroom => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    return Align(
      alignment: align,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final a in actions)
            GestureDetector(
              onTap: a.$3,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(Ds.rPill),
                  border: Border.all(color: FlatColors.border, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(a.$2, size: 16, color: FlatColors.ink),
                    const SizedBox(width: 5),
                    Text(
                      a.$1,
                      style: flatCairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _roomTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Ds.gutter, 10, Ds.gutter, 0),
      child: Row(
        children: <Widget>[
          for (final r in PetRoom.values) ...<Widget>[
            Expanded(
              child: GestureDetector(
                onTap: () => _go(r),
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  selected: _room == r,
                  label: r.label,
                  child: Container(
                    height: 58,
                    decoration: BoxDecoration(
                      color: _room == r ? FlatColors.accent : FlatColors.tileWhite,
                      borderRadius: BorderRadius.circular(Ds.rMd),
                      border: Border(
                        bottom: BorderSide(
                          color: _room == r
                              ? FlatColors.border
                              : FlatColors.border.withValues(alpha: 0.5),
                          width: _room == r ? 2 : 5,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(r.emoji, style: const TextStyle(fontSize: 18)),
                        Text(
                          r.label,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: flatCairo(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: _room == r
                                ? FlatDecor.textOn(FlatColors.accent)
                                : FlatColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (r != PetRoom.values.last) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// شريط الاحتياجات الأربعة فوق: كل واحدة اسمها وأيقونتها وقد إيه فاضل.
class _NeedsStrip extends StatelessWidget {
  const _NeedsStrip({required this.needs});

  final PetNeeds needs;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final n in PetNeed.values) ...<Widget>[
          Expanded(child: _bar(n, needs.valueOf(n))),
          if (n != PetNeed.values.last) const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _bar(PetNeed n, double v) {
    final low = v <= 30;
    final color = low
        ? const Color(0xFFE4572E)
        : v <= 60
            ? const Color(0xFFE9A93B)
            : FlatColors.mintDark;
    return Semantics(
      label: '${n.label} ${v.round()}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 5, 7, 6),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(Ds.rSm),
          border: Border.all(
            color: low ? color : FlatColors.border,
            width: low ? 2 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(n.emoji, style: const TextStyle(fontSize: 11)),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    n.label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: flatCairo(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (v / 100).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: FlatColors.bg2,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تلاجة المطبخ: أنواع الأكل. المرجع بيخلي الأكل بيتشرى من التلاجة، وهنا
/// مجاني ومفتوح — مفيش شراء ولا عملات في التطبيق.
class _FridgeSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'التلاجة',
            style: flatCairo(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (final f in PetFood.all) ...<Widget>[
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(f),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: FlatColors.bg2,
                        borderRadius: BorderRadius.circular(Ds.rMd),
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      child: Column(
                        children: <Widget>[
                          Text(f.emoji, style: const TextStyle(fontSize: 26)),
                          const SizedBox(height: 4),
                          Text(
                            f.name,
                            style: flatCairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: FlatColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (f != PetFood.all.last) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// فقاقيع الدش.
class _Bubbles extends StatefulWidget {
  const _Bubbles();

  @override
  State<_Bubbles> createState() => _BubblesState();
}

class _BubblesState extends State<_Bubbles> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _BubblePainter(_c.value),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.72 * (1 - t * 0.6));
    for (var i = 0; i < 14; i++) {
      final seed = math.Random(i * 7 + 3);
      final x = seed.nextDouble() * size.width;
      final r = 4 + seed.nextDouble() * 9;
      final y = size.height * (1 - t) * (0.4 + seed.nextDouble() * 0.6);
      canvas.drawCircle(Offset(x, y), r, p);
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.t != t;
}

/// رسم الغرفة: حيطة وأرضية وأثاث بسيط بلون الغرفة، والنور بيتطفي في أوضة
/// النوم. مش أرت مرسوم زي المرجع — دي نسخة الشكل الأولى.
class _RoomPainter extends CustomPainter {
  _RoomPainter({required this.room, required this.dark});

  final PetRoom room;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final floorY = h * 0.74;
    final wall = Paint()
      ..color = dark ? const Color(0xFF2A2340) : _wall(room);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, floorY), wall);
    // ورق حيطة: خطوط رفيعة
    final stripe = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.035)
      ..strokeWidth = 2;
    for (var x = 14.0; x < w; x += 26) {
      canvas.drawLine(Offset(x, 0), Offset(x, floorY), stripe);
    }
    // أرضية
    final floor = Paint()..color = dark ? const Color(0xFF1D1830) : _floor(room);
    canvas.drawRect(Rect.fromLTWH(0, floorY, w, h - floorY), floor);
    final skirt = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.12)
      ..strokeWidth = 3;
    canvas.drawLine(Offset(0, floorY), Offset(w, floorY), skirt);

    final ink = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF2A2438))
          .withValues(alpha: dark ? 0.35 : 0.45);
    // الأثاث بلون الغرفة نفسها، مش أبيض: الأبيض على حيطة فاتحة كان بيبان
    // كمربع فاضي.
    final fill = Paint()
      ..color = dark ? const Color(0xFF3A3152) : _furniture(room);

    switch (room) {
      case PetRoom.living:
        // كنبة على الشمال، سجادة، طبلية صغيرة
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.03, floorY - h * 0.20, w * 0.26, h * 0.20),
              const Radius.circular(14)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.03, floorY - h * 0.20, w * 0.26, h * 0.20),
              const Radius.circular(14)),
          ink..style = PaintingStyle.stroke..strokeWidth = 2.5,
        );
        ink.style = PaintingStyle.fill;
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(w * 0.5, floorY + (h - floorY) * 0.45),
              width: w * 0.62,
              height: (h - floorY) * 0.8),
          Paint()..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.06),
        );
      case PetRoom.kitchen:
        // رف والتلاجة على اليمين
        canvas.drawRect(Rect.fromLTWH(0, floorY - h * 0.10, w * 0.42, h * 0.10), fill);
        canvas.drawLine(Offset(0, floorY - h * 0.10),
            Offset(w * 0.42, floorY - h * 0.10), ink);
        final fr = Rect.fromLTWH(w * 0.78, floorY - h * 0.40, w * 0.19, h * 0.40);
        canvas.drawRRect(
            RRect.fromRectAndRadius(fr, const Radius.circular(8)), fill);
        canvas.drawRRect(
            RRect.fromRectAndRadius(fr, const Radius.circular(8)),
            ink..style = PaintingStyle.stroke..strokeWidth = 2.5);
        ink.style = PaintingStyle.fill;
        canvas.drawLine(Offset(fr.left, fr.top + fr.height * 0.38),
            Offset(fr.right, fr.top + fr.height * 0.38), ink);
      case PetRoom.bathroom:
        // سيراميك + بانيو
        final tile = Paint()
          ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.06)
          ..strokeWidth = 2;
        for (var y = 0.0; y < floorY; y += 34) {
          canvas.drawLine(Offset(0, y), Offset(w, y), tile);
        }
        final bath = Rect.fromLTWH(w * 0.06, floorY - h * 0.16, w * 0.36, h * 0.16);
        canvas.drawRRect(
            RRect.fromRectAndRadius(bath, const Radius.circular(12)), fill);
        canvas.drawRRect(
            RRect.fromRectAndRadius(bath, const Radius.circular(12)),
            ink..style = PaintingStyle.stroke..strokeWidth = 2.5);
        ink.style = PaintingStyle.fill;
      case PetRoom.bedroom:
        // سرير + نور
        final bed = Rect.fromLTWH(w * 0.04, floorY - h * 0.15, w * 0.40, h * 0.15);
        canvas.drawRRect(
            RRect.fromRectAndRadius(bed, const Radius.circular(10)), fill);
        canvas.drawRRect(
            RRect.fromRectAndRadius(bed, const Radius.circular(10)),
            ink..style = PaintingStyle.stroke..strokeWidth = 2.5);
        ink.style = PaintingStyle.fill;
        final lampX = w * 0.86, lampY = floorY - h * 0.30;
        canvas.drawCircle(
          Offset(lampX, lampY),
          16,
          Paint()
            ..color = dark
                ? const Color(0xFF6C5CE7).withValues(alpha: 0.35)
                : const Color(0xFFFFD36E),
        );
        canvas.drawLine(Offset(lampX, lampY + 16), Offset(lampX, floorY), ink);
        if (dark) {
          // نجوم
          final star = Paint()..color = Colors.white.withValues(alpha: 0.75);
          for (var i = 0; i < 12; i++) {
            final seed = math.Random(i * 11 + 5);
            canvas.drawCircle(
              Offset(seed.nextDouble() * w, seed.nextDouble() * floorY * 0.8),
              1.6,
              star,
            );
          }
        }
    }
    if (dark) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..color = const Color(0xFF0B1020).withValues(alpha: 0.42),
      );
    }
  }

  Color _wall(PetRoom r) => switch (r) {
        PetRoom.living => const Color(0xFFFFE6C4),
        PetRoom.kitchen => const Color(0xFFD8EEFF),
        PetRoom.bathroom => const Color(0xFFCFF0E9),
        PetRoom.bedroom => const Color(0xFFDED6FF),
      };

  Color _furniture(PetRoom r) => switch (r) {
        PetRoom.living => const Color(0xFFD9A26A),
        PetRoom.kitchen => const Color(0xFFF3F7FB),
        PetRoom.bathroom => const Color(0xFFFFFFFF),
        PetRoom.bedroom => const Color(0xFFB9A8E8),
      };

  Color _floor(PetRoom r) => switch (r) {
        PetRoom.living => const Color(0xFFE9C79A),
        PetRoom.kitchen => const Color(0xFFBFD7E8),
        PetRoom.bathroom => const Color(0xFFAFD9D0),
        PetRoom.bedroom => const Color(0xFFC7BCE8),
      };

  @override
  bool shouldRepaint(_RoomPainter old) =>
      old.room != room || old.dark != dark;
}
