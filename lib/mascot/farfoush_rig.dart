import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/outfit_service.dart';
import 'dressed_mascot.dart';
import 'outfit_registry.dart';

/// فرفوش, played as complete frames.
///
/// Nothing is cut into layers. Every frame is a whole render of the whole body,
/// which is what he asked for after he saw the crest seam: no joint can show if
/// there is no joint. The motion is the frame sequence; the only thing code
/// does is choose the frame and, on a reaction, scale the whole image.
/// الشخصيات اللي عندها فريمات خوف (بناها tool/flap_motion.py). الباقي بيرجع
/// لفريمات الطيران السريعة، فمفيش صورة ناقصة.
const Set<String> kFearSkins = <String>{
  // كل الشخصيات، بما فيها الطير الافتراضي والمواسم: tool/flap_motion.py
  // --fear-only بيكتب الست فريمات لكل فولدر فيه base.webp من غير ما يلمس
  // فريمات الطيران الأصلية.
  '', 'ramadan', 'ember', 'winter', 'violet', 'honey', 'rose',
  'penguin', 'duck', 'owl', 'parrot', 'rooster', 'peacock', 'flamingo',
  'hoopoe', 'toucan', 'hummingbird', 'pelican',
  'goat', 'donkey', 'crocodile', 'chameleon', 'jerboa', 'hedgehog',
  'fennec', 'pharaoh',
};

class FarfoushRig extends StatefulWidget {
  /// Which mascot skin to draw. Empty means the default blue bird, so anyone
  /// who has not picked a theme gets exactly what shipped before. The theme id
  /// is the only thing that selects a folder, and an unknown id falls back to
  /// the default through the image's errorBuilder rather than an empty box.
  static String skin = '';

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

  /// Play the idle loop.
  final bool idleMotion;

  /// Blink every few seconds.
  final bool blink;

  /// Change this to play a pop, as when a reaction lands.
  final int popToken;

  /// In the air: plays the flap cycle instead of the standing loop.
  final bool flying;

  /// ممسوك في إيد: فريمات الخوف بدل الطيران الهادي.
  final bool fear;

  /// سرعة الرفرفة. 1 = العادي، و2+ وهو ماسك في الإيد بيعافر، فالرفرفة تبقى
  /// أسرع من الطيران الحر.
  final double flapSpeed;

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
    this.crestHidden = false,
    this.flapSpeed = 1.0,
    this.fear = false,
  });

  @override
  State<FarfoushRig> createState() => _FarfoushRigState();
}

class _FarfoushRigState extends State<FarfoushRig>
    with SingleTickerProviderStateMixin {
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

  /// The flap cycle, in order: wings up, level, down, banked, glide.
  /// A full beat of the wing, in order: up, up-forty-five, level, down-forty-
  /// five, down, swept back, recovery, recovery low, recovery forty-five,
  /// recovery high, then the banked and glide frames for turning and coasting.
  /// Ten frames through the beat is what stops the flap reading as five poses.
  static const List<String> _flight = <String>[
    'fl_up', 'fl_up45', 'fl_mid', 'fl_dn45', 'fl_down', 'fl_dnback',
    'fl_recback', 'fl_reclow', 'fl_rec45', 'fl_rechi', 'fl_bank', 'fl_glide',
  ];

  /// A flap is quicker than a standing beat: the wings have to read as beating
  /// air, not as a slow sway.
  static const Duration _flightHold = Duration(milliseconds: 100);

  /// الشخصيات اللي عندها فريمات خوف (بناها tool/flap_motion.py). الباقي
  /// بيرجع لفريمات الطيران السريعة، فمفيش صورة ناقصة.

  /// الخوف مش إيقاع منتظم: رفرفة سريعة، تعثّر، لحظة تجمّد، وبعدها انطلاق.
  static const List<String> _fearFrames = <String>[
    'fe_flapL', 'fe_flapR', 'fe_tuck', 'fe_kick', 'fe_flapR', 'fe_freeze',
    'fe_flapL', 'fe_kick', 'fe_burst',
  ];

  /// The characters that walk the ground. Their action beat is slower than a
  /// wing beat: a paw has to lift, come down and push the soil before the next
  /// one starts, otherwise the dig reads as a twitch.
  static const Set<String> _ground = <String>{
    'goat', 'donkey', 'crocodile', 'chameleon', 'jerboa', 'hedgehog',
    'fennec', 'pharaoh',
  };
  static const Duration _groundHold = Duration(milliseconds: 175);
  static const Duration _blinkHold = Duration(milliseconds: 90);

  late final AnimationController _pop;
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
    Landmarks.preload(FarfoushRig.skin).then((_) async {
      await WornArt.preloadLayers();
      if (mounted) setState(() => _lmReady = true);
    });
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    if (widget.flying || (widget.idleMotion && _isIdle)) _startLoop();
    if (widget.blink) _scheduleBlink();
  }

  bool get _fearing => widget.fear && kFearSkins.contains(FarfoushRig.skin);

  List<String> get _frames =>
      _fearing ? _fearFrames : (widget.flying ? _flight : _idle);

  void _startLoop() {
    _loop?.cancel();
    _tick();
  }

  void _tick() {
    final bool slow = widget.flying && _ground.contains(FarfoushRig.skin);
    final double speed = widget.flapSpeed.clamp(0.25, 4.0);
    final base = widget.flying ? (slow ? _groundHold : _flightHold) : _hold;
    var hold = Duration(microseconds: (base.inMicroseconds / speed).round());
    if (_fearing) {
      // مش إيقاع: كل فريم ليه مدة مختلفة، وفريم التجمّد بيقعد أطول.
      final isFreeze = _frames[_i % _frames.length] == 'fe_freeze';
      hold = Duration(
        milliseconds: isFreeze ? 240 : 55 + _rnd.nextInt(45),
      );
    }
    _loop = Timer(_fearing || widget.flying ? hold : _hold, () {
      if (_disposed || !mounted) return;
      setState(() => _i = (_i + 1) % _frames.length);
      _tick();
    });
  }

  @override
  void didUpdateWidget(FarfoushRig old) {
    super.didUpdateWidget(old);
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
    if (old.fear != widget.fear) {
      _i = 0;
      _startLoop();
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
    super.dispose();
  }

  String get _frame {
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
    final frame = Image.asset(
      '${FarfoushRig.framesFor(skin0, crestHidden: hideCrest)}/$_frame.webp',
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => Image.asset(
        '${FarfoushRig.defaultRoot}/frames/$_frame.webp',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
      ),
    );
    if (!_lmReady || worn.isEmpty) return frame;
    final skin = skin0;
    final name = _frame;
    Widget layer(Outfit o) => Positioned.fill(
          child: WornLayer(
            outfit: o,
            skin: skin,
            frame: name,
            size: widget.size,
          ),
        );
    final back = worn.where((o) => o.behind).toList();
    final front = worn.where((o) => !o.behind).toList()
      ..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        for (final o in back) layer(o),
        frame,
        for (final o in front) layer(o),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _pop,
        builder: (context, _) {
          final p = Curves.easeOut.transform(_pop.value);
          final pop = 1 + 0.075 * math.sin(math.pi * p);
          return Transform.scale(
            scale: pop,
            alignment: Alignment.bottomCenter,
            child: ValueListenableBuilder<Map<OutfitSlot, String>>(
              valueListenable: OutfitService.worn,
              builder: (context, slots, _) =>
                  _dress(slots.values.toList()),
            ),
          );
        },
      ),
    );
  }
}
