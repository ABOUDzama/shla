import 'package:flutter/material.dart';

import 'farfoush_rig.dart';

/// الخانة اللي اللبس بيتلبس فيها. واحدة بس في كل خانة، فاللاعب يلبّس قبعة
/// ونضارة وسلسلة مع بعض، وكل تايل بيغيّر خانته هو بس.
enum OutfitSlot { head, face, neck, body, fun }

/// لبس فرفوش: طبقة لكل لبس، متسجلة على قاعدة الفريمات بتحويل واحد.
///
/// اللبس هو الطبقة المجانية: الطير بيفضل هو هو، اللي بيتغير الهدوم. الشخصيات
/// الكاملة هي المدفوعة، فمفيش هنا أي سعر ولا قفل.
class Outfit {
  /// اسم الفولدر تحت assets/mascot_skins/outfits/
  final String id;

  /// الاسم اللي بيتكتب تحت التايل.
  final String label;

  /// الخانة اللي بياخدها في الخزانة.
  final OutfitSlot slot;

  /// اللبس بيتحط تحت الطير مش فوقه (البرنس ورا الضهر).
  final bool behind;

  /// اللبس بيغطي العرف، فالفريم بيتاخد من مجموعة من غير عرف.
  /// تاج فرعون مش منهم: عنده فتحة العرف بتعدي منها.
  final bool coversCrest;

  const Outfit(this.id, this.label,
      {this.slot = OutfitSlot.body,
      this.behind = false,
      this.coversCrest = false});

  String get layer => 'assets/mascot_skins/outfits/$id/layer.webp';

  /// اللبس لوحده كامل، صورة منتج على أرضية شفافة، للتايل في الخزانة.
  /// (مش طبقة مقصوصة: مفيش فتحة راس ولا حاجة وراها.)
  String get icon => 'assets/mascot_skins/outfits/$id/icon.webp';

  /// اللبس مقصوص على جسم معين، لأن كل جسم بيحط العلامات في مكان مختلف.
  /// فاضي معناها الجسم الأصلي. اللي ملوش ملف بيرجع للقاعدة.
  String layerFor(String form) =>
      form.isEmpty ? layer : 'assets/mascot_skins/outfits/$id/layer_$form.webp';

  /// الأجسام اللي اللبس مش بيتلبس عليها خالص: الطوق بيلف حوالين رقبة،
  /// وشتا ملهاش رقبة، فالتايل بتاعه بيتشال وهي متختارة بدل ما يتحط غلط.
  /// نفس القايمة في tool/outfit_anchors.json تحت forms.<id>.unsupported.
  static const Map<String, Set<String>> unsupported = <String, Set<String>>{
    'winter': <String>{'goldchain', 'necktie', 'medal', 'wingscarf'},
  };

  /// كان فيه هنا ١٩ قطعة مقفولة على الطير الأزرق. القطع دي هدوم جسم كامل
  /// وبقت مفتوحة لكل الحيوانات، ومقاسها بيتظبط بالصنف (body_shapes.json).
  /// القايمة فضلت عشان أي قطعة تطلع مستحيلة على شكل معين تتقفل للشكل ده
  /// لوحده في `unsupported`، مش للكل.
  static const _baseOnly = <String>{};

  /// الهارنس بس: بيسمح بتجربة القطعة على كل الأجسام قبل ما نقرر.
  static bool allowAllFormsForTests = false;

  bool supportedOn(String form) =>
      (form.isEmpty || !_baseOnly.contains(id) || allowAllFormsForTests) &&
      !(Outfit.unsupported[form]?.contains(id) ?? false);
}

/// الفريم اللي بيتحط عليه اللبس في المعاينة والتايلات (ثابت، مش متحرك).
const String kOutfitBaseFrame = 'assets/mascot_rig/frames/base.webp';

const List<Outfit> kOutfits = <Outfit>[
  // حاجات الراس
  Outfit('cap', 'طاقية', slot: OutfitSlot.head, coversCrest: true),
  Outfit('earmuffs', 'غطا ودان', slot: OutfitSlot.head, coversCrest: true),
  Outfit('partyhat', 'طاقية حفلة', slot: OutfitSlot.head, coversCrest: true),
  Outfit('halo', 'هالة', slot: OutfitSlot.head),
  Outfit('bandana', 'بندانة', slot: OutfitSlot.head, coversCrest: true),
  Outfit('crown', 'تاج', slot: OutfitSlot.head),
  Outfit('crown2', 'تاج فضي', slot: OutfitSlot.head),
  Outfit('tophat', 'قبعة', slot: OutfitSlot.head, coversCrest: true),
  Outfit('gradcap', 'طاقية تخرج', slot: OutfitSlot.head, coversCrest: true),
  Outfit('wizard', 'طاقية ساحر', slot: OutfitSlot.head, coversCrest: true),
  Outfit('headphones', 'هيدفون', slot: OutfitSlot.head),
  Outfit('propbeanie', 'طاقية مروحة', slot: OutfitSlot.head, coversCrest: true),
  Outfit('pharaoh', 'فرعون', slot: OutfitSlot.head),
  // الوش
  Outfit('glasses', 'نضارة', slot: OutfitSlot.face),
  Outfit('sunglasses', 'نضارة سودة', slot: OutfitSlot.face),
  Outfit('sunglasses2', 'نضارة بيضا', slot: OutfitSlot.face),
  Outfit('sunglasses3', 'نضارة دهبي', slot: OutfitSlot.face),
  Outfit('goggles', 'نضارة سباحة', slot: OutfitSlot.face),
  Outfit('vr', 'هيدست', slot: OutfitSlot.face),
  Outfit('eyepatch', 'غطا عين', slot: OutfitSlot.face),
  Outfit('moustache', 'شنب', slot: OutfitSlot.face),
  // الرقبة والصدر
  Outfit('scarf', 'سكارف', slot: OutfitSlot.neck),
  Outfit('scarf2', 'سكارف أخضر', slot: OutfitSlot.neck),
  Outfit('trailscarf', 'سكارف طويل', slot: OutfitSlot.neck),
  Outfit('wingscarf', 'سكارف طاير', slot: OutfitSlot.neck),
  Outfit('bowtie', 'بابيون', slot: OutfitSlot.neck),
  Outfit('bowtie2', 'بابيون أحمر', slot: OutfitSlot.neck),
  Outfit('medal', 'ميدالية', slot: OutfitSlot.neck),
  Outfit('goldchain', 'سلسلة', slot: OutfitSlot.neck),
  Outfit('necktie', 'كرافة', slot: OutfitSlot.neck),
  Outfit('shawl', 'شال', slot: OutfitSlot.neck),
  // الجسم
  Outfit('apron', 'مرولة', slot: OutfitSlot.body),
  Outfit('sash', 'وشاح', slot: OutfitSlot.body),
  Outfit('hoodie', 'هودي', slot: OutfitSlot.body),
  Outfit('tuxedo', 'بدلة', slot: OutfitSlot.body),
  Outfit('jersey', 'تيشيرت فريق', slot: OutfitSlot.body),
  Outfit('labcoat', 'بالطو', slot: OutfitSlot.body),
  Outfit('longcoat', 'معطف طويل', slot: OutfitSlot.body),
  Outfit('poncho', 'بونشو', slot: OutfitSlot.body),
  Outfit('bomber', 'جاكيت برتقالي', slot: OutfitSlot.body),
  Outfit('trench', 'ترنش كوت', slot: OutfitSlot.body),
  Outfit('parka', 'باركا', slot: OutfitSlot.body),
  Outfit('raincoat', 'معطف مطر', slot: OutfitSlot.body),
  Outfit('puffer', 'فيست منفوخ', slot: OutfitSlot.body),
  Outfit('duffel', 'معطف دفّل', slot: OutfitSlot.body),
  Outfit('abaya', 'عباية', slot: OutfitSlot.body),
  Outfit('overalls', 'أوفرول', slot: OutfitSlot.body),
  Outfit('bathrobe', 'روب حمام', slot: OutfitSlot.body),
  Outfit('gown', 'فستان', slot: OutfitSlot.body),
  Outfit('galabeya', 'جلابية', slot: OutfitSlot.body),
  Outfit('wizardrobe', 'روب ساحر', slot: OutfitSlot.body),
  Outfit('kimono', 'كيمونو', slot: OutfitSlot.body),
  Outfit('haori', 'هاوري', slot: OutfitSlot.body),
  Outfit('lonetunic', 'تونيك', slot: OutfitSlot.body),
  Outfit('cardigan', 'كارديجان', slot: OutfitSlot.body),
  Outfit('quilt', 'فيست كويلت', slot: OutfitSlot.body),
  Outfit('belt', 'حزام', slot: OutfitSlot.body),
  // حاجات بهلوانية
  Outfit('cape', 'برنس', slot: OutfitSlot.fun, behind: true),
  Outfit('backpack', 'شنطة ضهر', slot: OutfitSlot.fun, behind: true),
  Outfit('angelwings', 'أجنحة', slot: OutfitSlot.fun, behind: true),
];

Outfit? outfitById(String id) {
  for (final o in kOutfits) {
    if (o.id == id) return o;
  }
  return null;
}

/// الطير لابس اللبس المختار، على فريم ثابت.
///
/// الطبقات بتتحط على نفس الفريم اللي اتسجلت عليه، فمفيش أي انزلاق بين البوزات:
/// اللي بيتحرك في التطبيق هو فريم كامل، واللبس هنا معاينة ثابتة.
class BirdWearing extends StatelessWidget {
  /// اللي متلبس، بالترتيب اللي جه بيه من OutfitService.
  final List<String> outfitIds;
  final double size;

  const BirdWearing({super.key, this.outfitIds = const <String>[], this.size = 120});

  /// طبقة واحدة بالمعرّف، للحتت اللي بتعرض لبسة واحدة بس.
  BirdWearing.outfit(String id, {super.key, this.size = 120})
      : outfitIds = <String>[id];

  Widget _layerOf(Outfit outfit) => Image.asset(
        outfit.layerFor(FarfoushRig.skin),
        fit: BoxFit.contain,
        // مفيش طبقة مقصوصة للجسم ده؟ نرجع للطبقة العادية، مش مربع أحمر.
        errorBuilder: (_, __, ___) => Image.asset(
          outfit.layer,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFFFF1744),
            alignment: Alignment.center,
            child: const Text('layer',
                style: TextStyle(color: Colors.white, fontSize: 9)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final outfits = <Outfit>[];
    for (final id in outfitIds) {
      final o = outfitById(id);
      if (o != null && !outfits.contains(o)) outfits.add(o);
    }
    final back = outfits.where((o) => o.behind).toList();
    final front = outfits.where((o) => !o.behind).toList()
      ..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final o in back) _layerOf(o),
          // الفريم بيتحمّل من نفس الودجت اللي بيرسم الطير في كل التطبيق، عشان
          // لو الصورة مش بتوصل يبان ده هنا كمان مش في الشاشة دي بس.
          IgnorePointer(
            child: FarfoushRig(
              size: size,
              idleMotion: false,
              blink: false,
              crestHidden: outfits.any((o) => o.coversCrest),
            ),
          ),
          for (final o in front) _layerOf(o),
        ],
      ),
    );
  }
}
