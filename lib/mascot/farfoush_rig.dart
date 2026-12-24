import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/outfit_service.dart';
import 'dirt_layer.dart';
import 'frame_align.dart';
import 'dressed_mascot.dart';
import 'outfit_registry.dart';

/// فرفوش, played as complete frames.
///
/// Nothing is cut into layers. Every frame is a whole render of the whole body,
/// which is what he asked for after he saw the crest seam: no joint can show if
/// there is no joint. The motion is the frame sequence; the only thing code
/// does is choose the frame and, on a reaction, scale the whole image.
class FarfoushRig extends StatefulWidget {
  /// الشخصيات اللي بتمشي على الأرض (مش طير). نبضتها (fl_*) حفر/مشي،
  /// وأرجلها لازم تفضل على الأرض — مش رفرفة في الهوا.
  static const Set<String> groundSkins = <String>{
    'goat', 'donkey', 'crocodile', 'chameleon', 'jerboa', 'hedgehog',
    'fennec', 'pharaoh',
  };

  static bool isGroundSkin(String s) => groundSkins.contains(s);

  /// الأجسام اللي عندها فريمات حفر مرسومة باسم dg_* (زقزوق الأزرق).
  static const Set<String> digArtSkins = <String>{''};

  /// Which mascot skin to draw. Empty means the default blue bird, so anyone
  /// who has not picked a theme gets exactly what shipped before. The theme id
  /// is the only thing that selects a folder, and an unknown id falls back to
  /// the default through the image's errorBuilder rather than an empty box.
  /// الشخصية المختارة كـnotifier: الطبقة العايمة فوق كل الشاشات مش بتتبني
  /// من جديد لما الشكل يتغير، فلازم تسمع التغيير وتعيد رسم نفسها.
  static final ValueNotifier<String> skinNotifier = ValueNotifier<String>('');

  static String get skin => skinNotifier.value;

  static set skin(String value) => skinNotifier.value = value;

  static String get defaultRoot => 'assets/mascot_rig';

  static String rootFor(String s) =>
      s.isEmpty ? defaultRoot : 'assets/mascot_skins/$s/rig';

  /// الأجسام اللي ليها فريمات من غير عرف، عشان القبعة تغطيه بدل ما يخرقها.
  static const Set<String> crestFrameBodies = <String>{'ramadan', '', 'winter', 'ember', 'violet', 'honey', 'rose'};

  /// نفس الفريمات، بس من غير العرف. الجسم اللي ملوش المجموعة دي بيرجع
  /// للفريمات العادية، عشان ماينزلش على أرت الطير الأزرق بالغلط.
  static String framesFor(String s, {bool crestHidden = false}) =>
      crestHidden && crestFrameBodies.contains(s)
          ? '${rootFor(s)}/frames_nocrest'
          : '${rootFor(s)}/frames';


  /// القبعة بتغطي العرف، فالفريم بيتاخد من مجموعة من غيره.
  final bool crestHidden;

  /// Box height in logical pixels. The frames are square.
  final double size;

  /// Expression key, or 'idle' for the standing loop.
  final String expression;

  /// للتصوير بس: اسم فريم المراسي اللي الهدوم بتتقاس عليه. null = المراسي
  /// المقاسة للرد نفسه، و'fr_idle1' بيرجّع السلوك القديم (هدوم على مراسي
  /// الوقوف) عشان صورة «قبل/بعد» تبان.
  final String? landmarkFrame;

  /// الهارنس بس: تظبيط مقاس/إزاحة/دوران الخانة على فريم واحد بالعين.
  final double? fitScale;
  final double? fitDy;
  final double? fitRot;

  /// وسخ الريش: ٠ نضيف، ١ شوية، ٢ كتير.
  final int dirt;

  /// Play the idle loop.
  final bool idleMotion;

  /// Blink every few seconds.
  final bool blink;

  /// Change this to play a pop, as when a reaction lands.
  final int popToken;

  /// In the air: plays the flap cycle instead of the standing loop.
  final bool flying;

  /// على الأرض بيحفر (زقزوق): فريمات الحفر بدل الرفرفة. الحيوانات الأرضية
  /// بتحفر بفريماتها (fl_*) وده بيتظبط برّه.
  final bool digging;

  /// A drawn reaction frame (بيت الحيوان): tickle / laugh / angry / sleep /
  /// eat / sad. These are whole-body renders generated from the character's
  /// own base frame, so they are drawn on their own and never mixed with the
  /// breath loop. Null keeps the old behaviour exactly.
  final String? reaction;

  /// ما فيه فريم رد فعل مرسوم لجلد الحيوان ده: يرجع لتعبير قريب من الفريمات
  /// العادية بدل ما يقف على طير تاني أو يطلع مربع فاضي. عشان الحيوان الجديد
  /// يشتغل بمجرد ما فريماته تتحط في مجلد `reactions` بتاعه.
  static const Map<String, String> _reactionFallback = <String, String>{
    // الدغدغة ليها وش تاني غير الضحك (مندهش) عشان مايبقوش نفس الرد:
    // دغدغة = وش مندهش + رعشة، ضحك = وش ضحك + تنطيط.
    'tickle': 'wow',
    'laugh': 'laugh',
    'angry': 'angry',
    'sleep': 'sleepy',
    'eat': 'ok',
    'sad': 'sad',
  };


  /// تحميل فريمات الردود مقدماً، عشان أول نقرة تطلع فورية بدل ما يستنى
  /// الفريم وهو بيتحمّل من الأصول.
  static Future<void> preloadReactions(
    BuildContext context,
    List<String> reactions,
  ) async {
    final skin = FarfoushRig.skin;
    for (final noCrest in <bool>[true, false]) {
      final dir = reactionsFor(skin, noCrest: noCrest);
      for (final r in reactions) {
        final img = AssetImage('$dir/rx_$r.webp');
        try {
          await precacheImage(img, context);
        } catch (_) {
          // الفريم مش موجود للحيوان ده؛ الرسم بيرجع لفريم عادي وقت العرض.
        }
      }
    }
  }
  static String reactionsFor(String s, {bool noCrest = false}) =>
      '${rootFor(s)}/${noCrest ? 'reactions_nocrest' : 'reactions'}';

  static const List<String> expressions = <String>[
    'angry', 'cool', 'hi', 'laugh', 'love', 'nope',
    'ok', 'party', 'sad', 'sleepy', 'think', 'wow',
  ];

  const FarfoushRig({
    super.key,
    this.size = 160,
    this.expression = 'idle',
    this.idleMotion = true,
    this.blink = true,
    this.popToken = 0,
    this.flying = false,
    this.digging = false,
    this.crestHidden = false,
    this.reaction,
    this.landmarkFrame,
    this.fitScale,
    this.fitDy,
    this.fitRot,
    this.dirt = 0,
  });

  @override
  State<FarfoushRig> createState() => _FarfoushRigState();
}

class _FarfoushRigState extends State<FarfoushRig>
    // اتنين كنترولر (نبضة الظهور + حركة الرد)، فمش SingleTicker.
    with TickerProviderStateMixin {
  /// The idle loop, in order: chest lifted, then settling, then the weight
  /// shifting, then the low point of the breath. Four frames at 400ms.
  /// The neutral base frame is deliberately not in this list: its resting wing
  /// hangs about ten pixels wider at 384 than the four breath frames, which is
  /// two pixels at 88 and reads as a twitch once per loop. The breath itself is
  /// shading and posture only, the belly keeps its width to within 1.7%.
  static const List<String> _idle = <String>[
    'fr_idle1', 'fr_idle2', 'fr_idle3', 'fr_idle4',
  ];
  static const Duration _hold = Duration(milliseconds: 400);

  /// The flap beat, in order: up, up-forty-five, level, down-forty-five, down,
  /// swept back, recovery, recovery low, recovery forty-five, recovery high.
  /// Ten frames through the beat is what stops the flap reading as five poses.
  ///
  /// The banked and glide frames are NOT in the loop: they are turning and
  /// coasting poses, and putting them in the beat put a 31-unit jump at the
  /// loop point against a 21-unit median step (a visible pop every cycle).
  /// Out of the loop the wrap is rechi -> up at 13.6, smaller than a normal
  /// step, so the beat is seamless.
  static const List<String> _flight = <String>[
    'fl_up', 'fl_up45', 'fl_mid', 'fl_dn45', 'fl_down', 'fl_dnback',
    'fl_recback', 'fl_reclow', 'fl_rec45', 'fl_rechi',
  ];

  /// Turning and coasting poses, used on their own (not part of the beat).
  static const List<String> _coast = <String>['fl_bank', 'fl_glide'];

  /// A flap is quicker than a standing beat: the wings have to read as beating
  /// air, not as a slow sway.
  static const Duration _flightHold = Duration(milliseconds: 100);


  /// The characters that walk the ground. Their action beat is slower than a
  /// wing beat: a paw has to lift, come down and push the soil before the next
  /// one starts, otherwise the dig reads as a twitch.
  static const Set<String> _ground = FarfoushRig.groundSkins;
  static const Duration _groundHold = Duration(milliseconds: 175);

  /// فريمات حفر زقزوق (الطير الأزرق): ينزل براسه، المنقار في الأرض (مرتين)،
  /// وبعدها يرفع راسه والتراب بيتطاير. مرسومة من فريمه الأساسي.
  static const List<String> _dig = <String>['dg_1', 'dg_2', 'dg_2', 'dg_3'];

  static const Duration _digHold = Duration(milliseconds: 260);

  static const Duration _blinkHold = Duration(milliseconds: 90);

  late final AnimationController _pop;

  /// حركة الرد: الرد المرسوم لوحده بيبان كصورة تانية، فالجسم كله بيتحرك
  /// معاه (ميل، تنطيط، رعشة) عشان الرد يتشاف من نظرة واحدة حتى في صورة
  /// مصغّرة — مش فرق بكسل في العين.
  late final AnimationController _rx;
  late final Listenable _anim;
  Timer? _loop;
  Timer? _blinkTimer;
  Timer? _blinkOff;
  final math.Random _rnd = math.Random();
  int _i = 0;
  bool _blinking = false;
  bool _disposed = false;
  bool _lmReady = false;

  bool get _isIdle => widget.expression == 'idle';

  @override
  void initState() {
    super.initState();
    FrameAlign.preload();
    Landmarks.preload(FarfoushRig.skin).then((_) async {
      await WornArt.preloadLayers();
      if (mounted) setState(() => _lmReady = true);
    });
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _rx = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _anim = Listenable.merge(<Listenable>[_pop, _rx]);
    if (widget.reaction != null) _rx.repeat();
    if (widget.flying || widget.digging || (widget.idleMotion && _isIdle)) {
      _startLoop();
    }
    if (widget.blink) _scheduleBlink();
  }

  List<String> get _frames => widget.digging
      ? _dig
      : (widget.flying ? _flight : _idle);

  void _startLoop() {
    _loop?.cancel();
    _tick();
  }

  void _tick() {
    final bool slow = widget.flying && _ground.contains(FarfoushRig.skin);
    final Duration beat = widget.digging
        ? _digHold
        : (widget.flying ? (slow ? _groundHold : _flightHold) : _hold);
    _loop = Timer(beat, () {
      if (_disposed || !mounted) return;
      setState(() => _i = (_i + 1) % _frames.length);
      _tick();
    });
  }

  @override
  void didUpdateWidget(FarfoushRig old) {
    super.didUpdateWidget(old);
    if (old.reaction != widget.reaction) {
      if (widget.reaction == null) {
        _rx.stop();
        _rx.value = 0;
      } else {
        _rx.value = 0;
        _rx.repeat();
      }
    }
    if (old.expression != widget.expression) {
      _i = 0;
      if (widget.idleMotion && _isIdle) {
        _startLoop();
      } else {
        _loop?.cancel();
      }
      _kick();
    }
    if (old.popToken != widget.popToken) _kick();
    if (old.digging != widget.digging) {
      _i = 0;
      if (widget.digging) {
        _startLoop();
      } else if (!widget.flying && !(widget.idleMotion && _isIdle)) {
        _loop?.cancel();
      }
    }
    if (old.flying != widget.flying) {
      _i = 0;
      if (widget.flying || (widget.idleMotion && _isIdle)) {
        _startLoop();
      } else {
        _loop?.cancel();
      }
    }
    if (old.idleMotion != widget.idleMotion) {
      if (widget.idleMotion && _isIdle) {
        _startLoop();
      } else {
        _loop?.cancel();
        _i = 0;
      }
    }
    if (old.blink != widget.blink) {
      if (widget.blink) {
        _scheduleBlink();
      } else {
        _blinkTimer?.cancel();
        _blinkOff?.cancel();
        _blinking = false;
      }
    }
  }

  void _kick() => _pop.forward(from: 0);

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    final ms = 2400 + _rnd.nextInt(3400);
    _blinkTimer = Timer(Duration(milliseconds: ms), () {
      if (_disposed || !mounted) return;
      setState(() => _blinking = true);
      _blinkOff?.cancel();
      _blinkOff = Timer(_blinkHold, () {
        if (_disposed || !mounted) return;
        setState(() => _blinking = false);
        if (widget.blink) _scheduleBlink();
      });
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _loop?.cancel();
    _blinkTimer?.cancel();
    _blinkOff?.cancel();
    _pop.dispose();
    _rx.dispose();
    super.dispose();
  }

  String get _frame {
    if (widget.digging && FarfoushRig.digArtSkins.contains(FarfoushRig.skin)) {
      return _dig[_i % _dig.length];
    }
    if (widget.flying) return _flight[_i % _flight.length];
    if (_blinking && _isIdle) return 'fr_blink';
    if (_isIdle) return _idle[_i % _idle.length];
    return 'fr_${widget.expression}';
  }

  /// الطير لابس في كل مكان: الشاشة الرئيسية والألعاب والمعاينة. الطبقة
  /// بتتحط على مرساة الخانة في الفريم الحالي (Landmarks)، فمش بتقف على مكان
  /// واحد وتفلت من الجسم لما يتحرك.
  Widget _dress(List<String> ids) {
    final skin0 = FarfoushRig.skin;
    final worn = ids
        .map(outfitById)
        .whereType<Outfit>()
        .where((o) => o.supportedOn(skin0))
        .toList();
    // القبعة بتغطي العرف: الفريم بيتاخد من مجموعة من غير عرف، من جوه نفس
    // المسار اللي بيرسم الهدوم، عشان اللعبة والمعاينة يتصرفوا زي بعض.
    final hideCrest = widget.crestHidden || worn.any((o) => o.coversCrest);
    final frameDir = FarfoushRig.framesFor(skin0, crestHidden: hideCrest);
    final reaction = widget.reaction;
    final fallbackExpr =
        FarfoushRig._reactionFallback[reaction ?? ''] ?? 'ok';
    final frame = reaction == null
        ? Image.asset(
            '$frameDir/$_frame.webp',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Image.asset(
              '${FarfoushRig.defaultRoot}/frames/$_frame.webp',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
            ),
          )
        // الرد المرسوم بيترسم لوحده. لو الحيوان ده مالوش فريمات ردود، بيرجع
        // لتعبير من فريماته العادية — نفس الحركة اللي بيشوفها اللاعب، بس
        // مرسومة للحيوان الصح.
        : Image.asset(
            // هدوم بتغطي العرف (طاقية/بندانة/قبعة): الفريم بياخد النسخة اللي
            // من غير عرف، زي frames_nocrest بتاعة الوقوف بالظبط. الحيوان اللي
            // لسه مالهوش نسخة من غير عرف بيرجع للنسخة العادية.
            '${FarfoushRig.reactionsFor(skin0, noCrest: hideCrest)}/rx_$reaction.webp',
            scale: _rxScale[reaction] ?? 1.0,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Image.asset(
              '${FarfoushRig.reactionsFor(skin0)}/rx_$reaction.webp',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Image.asset(
                '$frameDir/fr_$fallbackExpr.webp',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                gaplessPlayback: true,
              ),
            ),
          );
    // الوسخ بيتحسب من نفس مراسي الفريم، فبيتحرك مع الجسم.
    final lmName = widget.landmarkFrame ??
        (reaction == null ? _frame : 'rx_$reaction');
    final dirtLayer = (_lmReady && widget.dirt > 0)
        ? Positioned.fill(
            child: DirtLayer(
              skin: skin0,
              frame: lmName,
              size: widget.size,
              level: widget.dirt,
            ),
          )
        : const SizedBox.shrink();
    Widget aligned(Widget child, String frameName) {
      final (s, dyFrac) = FrameAlign.forFrame(skin0, frameName);
      if (s == 1.0 && dyFrac == 0.0) return child;
      return Transform.translate(
        offset: Offset(0, dyFrac * widget.size),
        child: Transform.scale(
          scale: s,
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      );
    }

    if (!_lmReady || worn.isEmpty) {
      return aligned(
        Stack(
          fit: StackFit.expand,
          children: <Widget>[frame, dirtLayer],
        ),
        reaction == null ? _frame : 'rx_$reaction',
      );
    }
    final skin = skin0;
    // كل فريم رد مرسوم ليه مراسيه المقاسة (tool/reaction_landmarks.py)،
    // فالهدوم بتتبع الوضعية نفسها: القبعة على الراس في الدغدغة المايلة،
    // والنضارة على وشه في النوم الملفوف. الحيوان اللي لسه مالهوش فريمات
    // ردود بيرجع لمراسي الوقوف (إزاحة صفر).
    final name = lmName;
    Widget layer(Outfit o) => Positioned.fill(
          child: WornLayer(
            outfit: o,
            skin: skin,
            frame: name,
            size: widget.size,
            fitScale: widget.fitScale,
            fitDy: widget.fitDy,
            fitRot: widget.fitRot,
          ),
        );
    final back = worn
        .where((o) => o.behind && !Landmarks.forceFront(o.id, skin0))
        .toList();
    final front = worn
        .where((o) => !o.behind || Landmarks.forceFront(o.id, skin0))
        .toList()
      ..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    return aligned(
      Stack(
        fit: StackFit.expand,
        children: <Widget>[
          for (final o in back) layer(o),
          frame,
          dirtLayer,
          for (final o in front) layer(o),
        ],
      ),
      name,
    );
  }

  /// بعض فريمات الردود مرسومة أكبر جوه الكانفس بتاعها، فبنتقاس عليها هنا
  /// عشان تطلع بنفس حجم الوقوف.
  static const Map<String, double> _rxScale = <String, double>{
    'hurt': 0.82,
    'wet': 0.9,
  };

  /// (ميل, إزاحة أفقية, إزاحة رأسية, تكبير رأسي) لكل رد. الميل بالراديان
  /// والقيم بيكسل على مقاس ١٦٠.
  (double, double, double, double) _rxPose(double t) {
    final k = widget.size / 160.0;
    final w = math.sin(t * 2 * math.pi);
    switch (widget.reaction) {
      case 'tickle':
        // دغدغة: رعشة سريعة يمين وشمال — مش نفس الضحك.
        return (0.22 * w, 7 * k * w, -3 * k * w.abs(), 1.0);
      case 'laugh':
        // ضحك: ينط لفوق وينزل مع فتح البق.
        return (-0.09, 0, -12 * k * w.abs(), 1 + 0.06 * w.abs());
      case 'sad':
        // زعل: يهبط ويميل ويدخل راسه في جسمه.
        return (-0.13, 0, 13 * k, 0.93);
      case 'angry':
        // غضب: يرتعش ويتنفخ.
        return (0.05 * w, 9 * k * w, 0, 1.04);
      case 'sleep':
      case 'sleepy':
        // نوم: هدوء ونفس بطيء.
        return (0, 0, 5 * k, 0.96 + 0.02 * w);
      default:
        return (0, 0, 0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    // الشكل المختار بيتغير من الاستوديو، فلازم كل فرفوش في التطبيق (زرار
    // البيت، الأغلفة، المشاهد) يتحدّث على طول من غير ما يقفل ويفتح.
    return ValueListenableBuilder<String>(
      valueListenable: FarfoushRig.skinNotifier,
      builder: (BuildContext context, String _, Widget? __) => SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final p = Curves.easeOut.transform(_pop.value);
          final pop = 1 + 0.075 * math.sin(math.pi * p);
          final pose = _rxPose(_rx.value);
          return Transform.translate(
            offset: Offset(pose.$2, pose.$3),
            child: Transform.rotate(
              angle: pose.$1,
              alignment: Alignment.bottomCenter,
              child: Transform.scale(
                scale: pop * pose.$4,
                alignment: Alignment.bottomCenter,
                child: ValueListenableBuilder<Map<OutfitSlot, String>>(
                  valueListenable: OutfitService.worn,
                  builder: (context, slots, _) =>
                      _dress(slots.values.toList()),
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
  }
}
