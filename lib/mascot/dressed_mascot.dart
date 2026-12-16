import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'farfoush_rig.dart';
import 'outfit_registry.dart';

/// الطير لابس. اللبس كان بيتسجل في الخدمة ومبيترسمش خالص، فالتايل في الخزانة
/// كان بيتنور والطير ما بيتغيرش.
///
/// الطبقة متخبزة على فريم الأساس، فمكانها فيه مش صالح لأي فريم تاني: الجسم
/// بيتحرك ٣١ حركة، والفلاي بيلف الوش كله. عشان كده المكان بيتحسب لكل فريم من
/// `landmarks.json`: نقطة المرساة بتاعت الخانة بتتقاس على الفريم ده، والطبقة
/// بتتزح بمقدار الفرق بينها وبين نفس النقطة على فريم الأساس. الفرق صفر على
/// فريم الأساس (نفس الخبزة بالظبط)، وبيتبع الجسم على الباقي.
/// A character already drawn wearing one garment.
///
/// Pasting a flat garment drawing onto a body never read as worn: the edges do
/// not follow the silhouette and nothing casts on the body underneath. So each
/// (character, garment) pair can ship as one generated picture of that character
/// actually wearing it, and the app draws that picture instead of composing
/// layers. The index lists the pairs that exist; anything else keeps the layer
/// composite, so a missing picture can never blank a mascot.
class WornArt {
  static Map<String, Set<String>>? _index;

  static Future<void> preload() async {
    if (_index != null) return;
    try {
      final raw = jsonDecode(
              await rootBundle.loadString('assets/worn/index.json'))
          as Map<String, dynamic>;
      _index = raw.map((k, v) => MapEntry(
          k, (v as List).map((e) => e.toString()).toSet()));
    } catch (_) {
      _index = <String, Set<String>>{};
    }
  }

  static String path(String skin, String outfit) =>
      'assets/worn/$skin/$outfit.webp';

  static bool has(String skin, String outfit) =>
      skin.isNotEmpty && (_index?[skin]?.contains(outfit) ?? false);

  /// Garment layers cut out of the generated worn art, one per character and
  /// garment, in the base frame's own coordinate space. They are drawn 1:1 on
  /// the flight frames: the body does not move there, only the wings, so the
  /// garment keeps its fitted shape instead of being stretched over a body it
  /// was never drawn for.
  static Map<String, Set<String>>? _layers;

  static Future<void> preloadLayers() async {
    if (_layers != null) return;
    try {
      final raw = jsonDecode(
              await rootBundle.loadString('assets/worn_layers/index.json'))
          as Map<String, dynamic>;
      _layers = raw.map((k, v) => MapEntry(
          k, (v as List).map((e) => e.toString()).toSet()));
    } catch (_) {
      _layers = <String, Set<String>>{};
    }
  }

  static String? fittedLayer(String skin, String outfit) =>
      (skin.isNotEmpty && (_layers?[skin]?.contains(outfit) ?? false))
          ? 'assets/worn_layers/$skin/$outfit.webp'
          : null;
}

class Landmarks {
  /// Where a skin's own body measurements live.
  ///
  /// This used to be a fixed list of seven ids, so every character added after
  /// it wore clothes placed on the blue chick's chest and head: a cap landed
  /// across a goat's eyes. The path is derived from the id now, and the table
  /// itself is measured from the character's own frames by
  /// `tool/skin_landmarks.py`.
  static String _file(String skin) => skin.isEmpty
      ? 'assets/mascot_rig/frames/landmarks.json'
      : 'assets/mascot_skins/$skin/rig/frames/landmarks.json';

  static final Map<String, Map<String, dynamic>> _cache =
      <String, Map<String, dynamic>>{};
  static Map<String, dynamic>? _rules;

  static String _key(String skin) => skin;

  static Future<void> preload(String skin) async {
    await preloadFit();
    // the base rig is always needed: every delta is measured against it
    for (final k in <String>{'', skin}) {
      if (!_cache.containsKey(k)) {
        try {
          _cache[k] = jsonDecode(await rootBundle.loadString(_file(k)))
              as Map<String, dynamic>;
        } catch (_) {
          // A skin with no table of its own keeps the default body rather than
          // throwing the screen away.
          _cache[k] = <String, dynamic>{};
        }
      }
    }
    _rules ??= jsonDecode(await rootBundle
            .loadString('assets/mascot_skins/outfits/anchors.json'))
        as Map<String, dynamic>;
  }

  /// المراسي بتاعت فريم واحد: {اسم المرساة: [x, y]}.
  static Map<String, dynamic>? frame(String skin, String frame) {
    final m = _cache[_key(skin)]?[frame];
    return m is Map ? m.cast<String, dynamic>() : null;
  }

  /// قاعدة اللبس: {anchor, ref, dx, dy, width}.
  static Map<String, dynamic>? rule(String id) {
    final items = _rules?['items'];
    if (items is Map && items[id] is Map) {
      return (items[id] as Map).cast<String, dynamic>();
    }
    return null;
  }

  /// الهارنس بس: `?off=cap:0,-9;earmuffs:0,-14` — بيجرب إزاحة خانة بعينها من
  /// غير ما الرقم يتكتب في الملف ويتبني كل مرة.
  static Map<String, Offset>? debugOff;

  /// الهارنس بس: `?sco=cap:0.98` — مقاس خانة بعينها.
  static Map<String, double>? debugScale;

  /// إزاحة الخانة فوق مكانها المخبوز، بالبكسل على كانفس ٣٨٤.
  static Offset offsetFor(String id, [String skin = '']) {
    final dbg = debugOff?[id];
    if (dbg != null) return dbg;
    // إزاحة خاصة بجسم واحد: بعض الأجسام (البومة، الفينك، التمساح) راسها
    // أو وسطها في مكان مختلف، فالقطعة محتاجة رقمها هي، والرقم العام يفضل
    // لباقي الأجسام.
    final byBody = rule(id)?['off_by_body'];
    if (byBody is Map) {
      final v = byBody[skin.isEmpty ? 'base' : skin];
      if (v is List && v.length >= 2) {
        return Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
      }
    }
    final v = rule(id)?['off'];
    if (v is List && v.length >= 2) {
      return Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
    }
    return Offset.zero;
  }

  /// مقياس الخانة بالنسبة لجسم الفريم. مش كل خانة مرسومة على عرض الجسم ده.
  /// أصناف شكل الجسم: القطع اللي عليها `shape_fit` (١٩ قطعة هدوم جسم كامل)
  /// بتاخد مقاس صنفها بدل مقاسها الأساسي، فالفيت بيتظبط مرة واحدة لكل شكل
  /// جسم مش لكل حيوان. الحيوان اللي مش هنا بياخد مقاسه الأساسي، وأي حيوان
  /// جديد بيتضاف لصنفه أو يتعمل له صنف خامس.
  static const Map<String, double> _shapeScale = <String, double>{
    // رفيع وطويل: جسمه أضيق من الهدوم
    'flamingo': 0.80, 'hoopoe': 0.80, 'donkey': 0.80, 'goat': 0.80, 'fennec': 0.85,
    // عريض أو أجنحته مفتوحة
    'crocodile': 1.0, 'penguin': 1.0, 'duck': 1.0, 'toucan': 1.0,
    'rooster': 1.0, 'owl': 1.0, 'parrot': 1.0, 'hummingbird': 1.0,
    'pelican': 1.0, 'hedgehog': 1.0, 'chameleon': 1.0,
    // ديل بارز
    'jerboa': 1.0, 'peacock': 1.0,
    // زي الطير الأزرق
    'pharaoh': 1.0, 'ember': 1.0, 'honey': 1.0, 'ramadan': 1.0,
    'rose': 1.0, 'violet': 1.0, 'winter': 1.0,
  };

  static double? shapeScaleFor(String skin) =>
      _shapeScale[skin.isEmpty ? 'base' : skin];

  static double scaleFor(String id, String skin) {
    final dbg = debugScale?[id];
    if (dbg != null) return dbg;
    final r = rule(id);
    final byBody = r?['scale_by_body'];
    final fitted = byBody is Map ? byBody[skin.isEmpty ? 'base' : skin] : null;
    if (fitted == null && r?['shape_fit'] == true) {
      final byShape = shapeScaleFor(skin);
      if (byShape != null) return byShape;
    }
    final v = fitted ?? r?['scale'];
    return v is num && v.isFinite && v > 0 ? v.toDouble() : 1.0;
  }

  /// قطعة بتترسم ورا الجسم عادةً، بس على جسم معين لازم تترسم قدامه
  /// (الكيب على الطاووس: الذيل بيغطيه كله وهو ورا).
  static bool forceFront(String id, String skin) {
    final r = rule(id);
    final byBody = r?['front_by_body'];
    if (byBody is! List) return false;
    return byBody.contains(skin.isEmpty ? 'base' : skin);
  }

  /// قص اللبس من تحت على جسم معين (مثال: الكيب على الطاووس بيطلع
  /// ستارة لو ماسبش مقاسه). القيمة بتضرب الطول بس، والمرساة بتفضل في
  /// مكانها فالطرف اللي تحت هو اللي بيقصر.
  static double squashFor(String id, String skin) {
    final r = rule(id);
    final byBody = r?['squash_by_body'];
    final fitted = byBody is Map ? byBody[skin.isEmpty ? 'base' : skin] : null;
    final v = fitted ?? r?['squash'];
    return v is num && v.isFinite && v > 0 ? v.toDouble() : 1.0;
  }

  /// مقاس اللبس لكل فريم على حدة. مقاس واحد من فريم الوقوف بيكبر الطاقية على
  /// راس مرسومة أصغر (الزعل) فتنزل على عينه، ويصغّرها على راس أكبر. الأرقام
  /// في `assets/mascot_rig/frames/frame_fit.json`، ومفتاح `head` بيغطي
  /// خانات الراس والوش، وأي خانة مش مذكورة بتاخد ١.
  static Map<String, dynamic>? _fit;

  static Future<void> preloadFit() async {
    if (_fit != null) return;
    try {
      _fit = jsonDecode(await rootBundle
          .loadString('assets/mascot_rig/frames/frame_fit.json'))
          as Map<String, dynamic>;
    } catch (_) {
      _fit = <String, dynamic>{};
    }
  }

  /// الهارنس بس: `?fit=<frame>:<sc>:<dy>` بيجرب مقاس من غير ما يتكتب في الملف.
  static Map<String, (double, double, double)>? debugFit;

  static double frameFit(String frame, OutfitSlot slot) {
    final dbg = debugFit?[frame];
    if (dbg != null) return dbg.$1;
    final row = _fit?[frame];
    if (row is! Map) return 1.0;
    final group = switch (slot) {
      OutfitSlot.head || OutfitSlot.face || OutfitSlot.fun => 'head',
      OutfitSlot.neck => 'neck',
      OutfitSlot.body => 'body',
    };
    final v = row[group];
    return v is num && v > 0 ? v.toDouble() : 1.0;
  }

  /// دوران الراس في الفريم، بالدرجات. الكاب مش بيتزح بس: الراس في النوم
  /// ملفوفة وفي الزعل والأكل مايلة، فالقبعة لازم تدور معاها حوالين قاعدتها.
  static double headRot(String frame) {
    final dbg = debugFit?[frame];
    if (dbg != null) return dbg.$3;
    final row = _fit?[frame];
    if (row is! Map) return 0;
    final v = row['head_rot'];
    return v is num ? v.toDouble() : 0;
  }

  /// نفس الدوران بس محسوب من الفريم نفسه: محور الراس من قاعدة العرف للعين
  /// في الفريم، ناقص نفس المحور في فريم الوقوف. مش مستخدم في الرسم لحد ما
  /// يتأكد بالعين إنه بيوافق الفريمات المرسومة.
  static double computedHeadRot(String frame) {
    double? axis(String f) {
      final m = Landmarks.frame('', f);
      final crown = _point(m, 'crown');
      final eye = _point(m, 'eye');
      if (crown == null || eye == null) return null;
      return math.atan2(eye.dx - crown.dx, eye.dy - crown.dy);
    }

    final a = axis(frame);
    final b = axis('base');
    if (a == null || b == null) return 0;
    return (a - b) * 180 / math.pi;
  }

  /// إزاحة الخانة على الفريم نفسه، لما المرساة تطلع عالية أو واطية عن مكان
  /// اللبس الحقيقي. المفتاح `head_off` في `frame_fit.json`.
  static Offset frameFitOffset(String frame, OutfitSlot slot) {
    final dbg = debugFit?[frame];
    if (dbg != null) return Offset(0, dbg.$2);
    final row = _fit?[frame];
    if (row is! Map) return Offset.zero;
    final group = switch (slot) {
      OutfitSlot.head || OutfitSlot.face || OutfitSlot.fun => 'head',
      OutfitSlot.neck => 'neck',
      OutfitSlot.body => 'body',
    };
    final v = row['${group}_off'];
    if (v is List && v.length >= 2) {
      return Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
    }
    return Offset.zero;
  }

  /// ظل تلامس تحت الخانة، عشان تبان لابسة مش ملزوقة.
  static bool shadowFor(String id) => rule(id)?['shadow'] == true;

  static String anchorFor(String id) {
    final r = rule(id);
    final a = r?['anchor'];
    // A garment that covers the trunk has to follow the trunk, not one point on
    // it: anchored to the throat alone the hood slid down on the pitched frames.
    // 'trunk' is the point a bit below the throat on the way to the chest, so a
    // body-slot item tracks the body's own lean.
    if (r?['slot'] == 'body' && (a == 'throat' || a == 'chest')) return 'trunk';
    return a is String ? a : 'chest';
  }
}

Offset? _point(Map<String, dynamic>? m, String anchor) {
  final v = m?[anchor];
  if (v is List && v.length >= 2) {
    return Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
  }
  return null;
}

/// إزاحة المرساة من فريم الأساس للفريم الحالي، بالبكسل على كانفس ٣٨٤.
Offset? anchorPoint(String skin, String frameName, String anchor) {
  if (anchor == 'trunk') return _trunk(Landmarks.frame(skin, frameName));
  if (anchor == 'collar') return _collar(Landmarks.frame(skin, frameName));
  return _point(Landmarks.frame(skin, frameName), anchor);
}

Offset landmarkDelta(String skin, String frameName, String anchor) {
  if (anchor == 'collar') {
    final fa = _collar(Landmarks.frame(skin, frameName));
    final fb = _collar(Landmarks.frame('', 'base'));
    if (fa == null || fb == null) return Offset.zero;
    return fa - fb;
  }
  if (anchor == 'trunk') {
    final fa = _trunk(Landmarks.frame(skin, frameName));
    final fb = _trunk(Landmarks.frame('', 'base'));
    if (fa == null || fb == null) return Offset.zero;
    return fa - fb;
  }
  final a = _point(Landmarks.frame(skin, frameName), anchor);
  final b = _point(Landmarks.frame('', 'base'), anchor);
  if (a == null || b == null) return Offset.zero;
  return a - b;
}

/// Clockwise change of the torso axis from this body's rest pose. Measure from
/// the waist to the neck, not the eyes: the head can tilt independently.
double torsoRollDelta(String skin, String frame) {
  double? angle(String name) {
    final m = Landmarks.frame(skin, name);
    final neck = _point(m, 'neck');
    final waist = _point(m, 'waist');
    if (neck == null || waist == null || neck.dy >= waist.dy) return null;
    return math.atan2(neck.dx - waist.dx, waist.dy - neck.dy);
  }

  final rest = angle('base');
  final current = angle(frame);
  return rest == null || current == null ? 0 : current - rest;
}

/// 0.45 of the way from the throat to the chest: the middle of the trunk.
const double _trunkT = 0.45;

/// 0.22 of the way from the throat to the chest: the collar.
///
/// A neck item anchored to the throat follows the head, and on the frames where
/// the head droops (fr_sleepy) or blinks the throat drops 20 px while the body
/// does not, so the scarf went with the head and hung off the chest. The collar
/// point takes a fifth of that motion: it sits at the top of the torso, which is
/// what a scarf is worn on.
const double _collarT = 0.22;

Offset? _collar(Map<String, dynamic>? m) {
  final t = _point(m, 'throat');
  final c = _point(m, 'chest');
  if (t == null || c == null) return null;
  return Offset(t.dx + (c.dx - t.dx) * _collarT, t.dy + (c.dy - t.dy) * _collarT);
}

Offset? _trunk(Map<String, dynamic>? m) {
  final t = _point(m, 'throat');
  final c = _point(m, 'chest');
  if (t == null || c == null) return null;
  return Offset(t.dx + (c.dx - t.dx) * _trunkT, t.dy + (c.dy - t.dy) * _trunkT);
}

class DressedMascot extends StatefulWidget {
  const DressedMascot({
    super.key,
    required this.size,
    required this.frame,
    this.outfits = const <String>[],
    this.skin,
    this.calibrate = true,
    this.fitScale,
    this.fitDy,
    this.fitRot,
  });

  /// يمرر للطبقات؛ الهارنس بس بيقفله.
  final bool calibrate;

  /// الهارنس بس: مقاس وإزاحة الخانة عشان تتظبط بالعين قبل ما تتكتب في الملف.
  final double? fitScale;
  final double? fitDy;
  final double? fitRot;

  final double size;

  /// اسم الفريم من غير .png، زي fr_idle1 أو fl_mid.
  final String frame;
  final List<String> outfits;

  /// فاضي معناها الجسم اللي اللاعب واقف عليه.
  final String? skin;

  @override
  State<DressedMascot> createState() => _DressedMascotState();
}

class _DressedMascotState extends State<DressedMascot> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DressedMascot old) {
    super.didUpdateWidget(old);
    if (old.skin != widget.skin) _load();
  }

  Future<void> _load() async {
    await Landmarks.preload(widget.skin ?? FarfoushRig.skin);
    await WornArt.preload();
    if (mounted) setState(() => _loaded = true);
  }

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin ?? FarfoushRig.skin;
    final s = widget.size / 384.0;
    final items = widget.outfits
        .map(outfitById)
        .whereType<Outfit>()
        .where((o) => o.supportedOn(skin))
        .toList()..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    final behind = items
        .where((o) => o.behind && !Landmarks.forceFront(o.id, skin))
        .toList();
    final front = items
        .where((o) => !o.behind || Landmarks.forceFront(o.id, skin))
        .toList();
    final crestHidden = items.any((o) => o.coversCrest);

    // One garment, drawn on the character: the generated picture is the whole
    // answer, so no layer is composited at all.
    if (items.length == 1 && WornArt.has(skin, items.first.id)) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Image.asset(
          WornArt.path(skin, items.first.id),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Image.asset(
            '${FarfoushRig.framesFor(skin)}/${widget.frame}.webp',
            fit: BoxFit.contain,
          ),
        ),
      );
    }

    Widget layer(Outfit o) => _loaded
        ? Positioned.fill(
            child: WornLayer(
              outfit: o,
              skin: skin,
              frame: widget.frame,
              size: widget.size,
              calibrate: widget.calibrate,
              fitScale: widget.fitScale,
              fitDy: widget.fitDy,
              fitRot: widget.fitRot,
            ),
          )
        : Positioned.fill(
            child: Image.asset(
              o.layerFor(skin),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) => Image.asset(
                o.layer,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          );

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          for (final o in behind) layer(o),
          Image.asset(
            '${FarfoushRig.framesFor(skin, crestHidden: crestHidden)}/${widget.frame}.webp',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) => Image.asset(
              '${FarfoushRig.defaultRoot}/frames/${widget.frame}.webp',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          for (final o in front) layer(o),
        ],
      ),
    );
  }
}

/// خانة لبس واحدة مرسومة على فريم. اللبس مش بيتلزق: بيتزح لمرساة الفريم،
/// بيتقاس بعرض الجسم، وبيتظلل تحته ظل تلامس.
///
/// القاعدة (RIG_NOTES): الخانة مش متحطوطة غير لما يكون ليها مقياس بالنسبة
/// للجسم، وظل تلامس، وتغطية صح للجسم.
class WornLayer extends StatelessWidget {
  const WornLayer({
    super.key,
    required this.outfit,
    required this.skin,
    required this.frame,
    required this.size,
    this.calibrate = true,
    this.fitScale,
    this.fitDy,
    this.fitRot,
  });

  /// الهارنس بيقدر يقفل المعايرة عشان يطلع صورة "قبل" للمقارنة.
  final bool calibrate;
  final Outfit outfit;
  final String skin;
  final String frame;
  final double size;
  final double? fitScale;
  final double? fitDy;

  /// الهارنس بس: زاوية دوران الخانة بالدرجات.
  final double? fitRot;

  @override
  Widget build(BuildContext context) {
    final fitted = WornArt.fittedLayer(skin, outfit.id);
    if (fitted != null) {
      // This character's own garment, cut from its generated worn art and baked
      // into the frame's space, so it goes on with no landmark offset and no
      // per-item scale: the same drawing that was fitted to this body.
      return Image.asset(
        fitted,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    final s = size / 384.0;
    final anchor = Landmarks.anchorFor(outfit.id);
    final d = landmarkDelta(skin, frame, anchor) +
        (calibrate
            ? Landmarks.offsetFor(outfit.id, skin) +
                (fitDy != null
                    ? Offset(0, fitDy!)
                    : Landmarks.frameFitOffset(frame, outfit.slot))
            : Offset.zero);
    final sc = calibrate
        ? Landmarks.scaleFor(outfit.id, skin) *
            (fitScale ?? Landmarks.frameFit(frame, outfit.slot))
        : 1.0;
    final scY = calibrate ? Landmarks.squashFor(outfit.id, skin) : 1.0;
    final a = anchorPoint(skin, frame, anchor) ?? const Offset(192, 192);
    // Opt in item by item; the alternate silhouettes have not
    // been visually checked and do not all use the same coat layer.
    final followTorso = calibrate &&
        skin.isEmpty &&
        Landmarks.rule(outfit.id)?['torso_roll'] == true;
    final headSlot = outfit.slot == OutfitSlot.head ||
        outfit.slot == OutfitSlot.face ||
        outfit.slot == OutfitSlot.fun;
    final headRoll = calibrate && headSlot
        ? (fitRot ?? Landmarks.headRot(frame)) * math.pi / 180
        : 0.0;
    final roll = (followTorso ? torsoRollDelta(skin, frame) : 0.0) + headRoll;
    final pivot = followTorso
        ? (anchorPoint('', 'base', anchor) ?? a)
        : a + d;
    final px = pivot.dx * s;
    final py = pivot.dy * s;

    final art = Image.asset(
      outfit.layerFor(skin),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => Image.asset(
        outfit.layer,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
    // Two things happen here and they are not the same move.
    //   1. the layer rides the frame: translate it by how far the anchor
    //      travelled from the base frame (d), so a belt stays on a belly that
    //      leans and a scarf stays on a chest that dips.
    //   2. it is scaled about the anchor by the item's own scale (sc), so a
    //      garment drawn for a narrower body still spans this one.
    // A pivot-scale alone is the identity when sc == 1, which is most items:
    // for a while every garment in the app was nailed to the base pose because
    // the ride in (1) was folded into the pivot of (2) and disappeared.
    final placed = Transform(
      transform: Matrix4.identity()
        ..translate(d.dx * s, d.dy * s)
        ..translate(px, py)
        ..rotateZ(roll)
        ..scale(sc, sc * scY)
        ..translate(-px, -py),
      child: art,
    );
    if (!calibrate || !Landmarks.shadowFor(outfit.id)) return placed;

    // الظل تحت حرف القماش، مش على المرساة: المرساة عند قمة الراس، فالظل
    // عليها كان بيبان نقطة رمادية فوق الطاقية.
    final w = 58 * s * sc;
    final h = 14 * s * sc;
    final dy = 11 * s * sc;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned(
          left: px - w / 2,
          top: py + dy - h / 2,
          width: w,
          height: h,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: <Color>[Color(0x38000000), Color(0x00000000)],
              ),
            ),
          ),
        ),
        placed,
      ],
    );
  }
}
