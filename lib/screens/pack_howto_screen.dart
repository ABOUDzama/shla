import 'package:flutter/material.dart';

import '../theme/design_system.dart';
import '../theme/flat_theme.dart';

/// «إزاي تضيف باك» — شاشة شرح بخطوات حقيقية وأمثلة لكل شكل باك.
/// كل اللي مكتوب هنا هو نفس اللي المحرر بيعمله فعلاً: الفاصل «|»،
/// وأي سطر مش على الشكل بيتشال، ولو مفيش سطر سليم الباك مش بيتحفظ.
class PackHowToScreen extends StatelessWidget {
  const PackHowToScreen({super.key});

  static const List<(String, String)> _steps = [
    ('١', 'افتح «الباكات» من الشريط اللي تحت في الرئيسية.'),
    ('٢', 'دوس على زرار «باك من عندك» اللي فوق جنب العنوان.'),
    ('٣', 'اختار اللعبة من القائمة: شكل الكتابة بيتغيّر لوحده حسب اللعبة.'),
    ('٤', 'اكتب اسم الباك، وبعدين العناصر: كل سطر عنصر واحد، وبين الجزئين فاصل «|».'),
    ('٥', 'دوس «احفظ»: الباك بيظهر في الشبكة باسمك، وتحت اسم اللعبة بتاعته.'),
  ];

  static const List<(String, String, String, String)> _formats = [
    ('لعبة الأسئلة', '✍️', 'السؤال | الإجابة', 'أطول نهر في العالم؟ | النيل'),
    ('كلمة واحدة، مين فينا؟، الملاحظة النفسية، كود نيمز، خمس ثواني، أنا عمري ما، شنطة السفر، كلمة السر، أتوبيس كومبليت',
        '🗣️', 'عنصر واحد في السطر', 'حاجة بتاكلها بالشوكة'),
    ('المؤشر، لو خيروك، أكمل المثل', '🎯', 'أ | ب', 'بارد | سخن'),
    ('صح ولا غلط؟', '⚡', 'الجملة | صح أو غلط', 'الشمس بتطلع من الشرق | صح'),
    ('خمّنها، الرسام المزيف', '🙌', 'التصنيف | كلمة، كلمة',
        'فواكه | مانجا، جوافة، تين'),
    ('كلمات ممنوعة، إيموجي إيه؟، مين يعرف مين؟، تحدي الترتيب، مين أنا؟، صح ولا كدب',
        '🚫', 'الأول | الباقي، الباقي', 'كلمة ممنوعة | بيت، شارع، قهوة'),
    ('حقيقي ولا خدعة، حقيقي ولا AI', '🖼️', 'صور من الموبايل',
        'تختار الصور، وكل صورة تحددها حقيقية ولا مولّدة'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _header(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Ds.gutter, 4, Ds.gutter, 28),
                children: <Widget>[
                  for (var i = 0; i < _steps.length; i++) _step(i),
                  const SizedBox(height: 14),
                  Text(
                    'شكل السطر حسب اللعبة',
                    style: Ds.display().copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  for (final f in _formats) _format(f),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: FlatDecor.card(radius: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.info_outline_rounded, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'أي سطر مش على الشكل بيتشال لوحده، ولو مفيش ولا سطر سليم الباك مش بيتحفظ. الباكات اللي تعملها بتتحفظ على جهازك وبتفضل موجودة.',
                            style: flatCairo(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                              color: FlatColors.ink.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      decoration: FlatDecor.card(radius: 22),
      clipBehavior: Clip.antiAlias,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[FlatColors.heroA, FlatColors.heroB],
          ),
        ),
        child: Row(
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            Expanded(
              child: Text(
                'إزاي تضيف باك',
                style: Ds.display().copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(int i) {
    final s = _steps[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: FlatDecor.card(radius: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: FlatColors.accent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              s.$1,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF2B2140),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              s.$2,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.45,
                color: FlatColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _format((String, String, String, String) f) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: FlatDecor.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(f.$2, style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  f.$1,
                  style: flatCairo(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: FlatColors.ink.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              f.$3,
              style: flatCairo(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink.withValues(alpha: 0.85),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'مثال: ${f.$4}',
            style: flatCairo(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}
