/// أرقام عربية-هندية (٠١٢…) زي باقي نص التطبيق، بدل 167 و23 اللاتينية.
String arabicDigits(int n) {
  const map = <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  final out = StringBuffer();
  for (final ch in n.abs().toString().split('')) {
    out.write(map[int.parse(ch)]);
  }
  return '${n < 0 ? '-' : ''}$out';
}

/// جمع الأعداد بالعربي الصح: 1 مفرد، 2 مثنى، 3-10 جمع قلة، 11+ تمييز مفرد منصوب.
String arabicCount(
  int n, {
  required String one,
  required String two,
  required String few,
  required String many,
}) {
  final d = arabicDigits(n);
  if (n == 1) return '$d $one';
  if (n == 2) return '$d $two';
  if (n >= 3 && n <= 10) return '$d $few';
  return '$d $many';
}

String arabicItems(int n) => arabicCount(
  n,
  one: 'عنصر',
  two: 'عنصران',
  few: 'عناصر',
  many: 'عنصراً',
);

String arabicPacks(int n) => arabicCount(
  n,
  one: 'باك',
  two: 'باكان',
  few: 'باكات',
  many: 'باكاً',
);

String arabicQuestions(int n) => arabicCount(
  n,
  one: 'سؤال',
  two: 'سؤالان',
  few: 'أسئلة',
  many: 'سؤالاً',
);
