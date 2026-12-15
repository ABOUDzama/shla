import 'dart:math';

/// جملة «صح ولا غلط»: النص، والإجابة الصح.
class TruthStatement {
  const TruthStatement(this.text, this.isTrue);
  final String text;
  final bool isTrue;
}

/// بنك الجمل — حقائق بسيطة ومتفق عليها، من غير تواريخ ولا أرقام قابلة للجدل.
const List<TruthStatement> kTruthStatements = <TruthStatement>[
  TruthStatement('الشمس بتطلع من الشرق', true),
  TruthStatement('القمر أكبر من الأرض', false),
  TruthStatement('الماء بيتجمّد عند صفر درجة', true),
  TruthStatement('العنكبوت عنده ست رجلين', false),
  TruthStatement('القاهرة عاصمة مصر', true),
  TruthStatement('الزرافة أطول من الفيل', true),
  TruthStatement('الأسبوع فيه سبعة أيام', true),
  TruthStatement('الحوت بيتنفس بالخياشيم زي السمك', false),
  TruthStatement('الهرم الأكبر موجود في الجيزة', true),
  TruthStatement('صوت الرعد أسرع من الضوء', false),
  TruthStatement('الدلفين من الثدييات', true),
  TruthStatement('القطط بتمشي على رجلين', false),
  TruthStatement('المثلث عنده أربع أضلاع', false),
  TruthStatement('رقعة الشطرنج ٦٤ مربع', true),
  TruthStatement('البطريق بيطير في السما', false),
  TruthStatement('العسل بيعمله النحل', true),
  TruthStatement('الشمس كوكب مش نجم', false),
  TruthStatement('الثلج لونه أبيض', true),
  TruthStatement('الفراولة من الخضروات في الطبخ', false),
  TruthStatement('القطة بترمش عشان ترطّب عينها', true),
];

/// جولة: ٣ أرواح، وبتخلص لو الأرواح خلصت أو الجمل خلصت.
class TruthRun {
  TruthRun({this.lives = 3, List<TruthStatement>? statements, Random? random})
    : _random = random ?? Random(),
      _deck = List<TruthStatement>.from(statements ?? kTruthStatements) {
    _deck.shuffle(_random);
    livesLeft = lives;
  }

  final int lives;
  final Random _random;
  final List<TruthStatement> _deck;

  int livesLeft = 0;
  int correct = 0;
  int wrong = 0;
  int asked = 0;

  bool get isOver => livesLeft <= 0 || asked >= _deck.length;
  int get total => _deck.length;

  TruthStatement get current => _deck[asked.clamp(0, _deck.length - 1)];

  /// بيسجل إجابة ويرجّع true لو صح. بعد نهاية الجولة مش بيسجل.
  bool answer(bool saidTrue) {
    if (isOver) return false;
    final statement = _deck[asked];
    asked += 1;
    final ok = statement.isTrue == saidTrue;
    if (ok) {
      correct += 1;
    } else {
      wrong += 1;
      livesLeft -= 1;
    }
    return ok;
  }

  /// درجة من ١٠٠ على أساس نسبة الصح.
  int get score {
    if (asked == 0) return 0;
    return (correct * 100 / asked).round();
  }
}
