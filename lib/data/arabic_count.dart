/// جمع الأعداد بالعربي الصح: 1 مفرد، 2 مثنى، 3-10 جمع قلة، 11+ تمييز مفرد منصوب.
String arabicCount(
  int n, {
  required String one,
  required String two,
  required String few,
  required String many,
}) {
  if (n == 1) return '$n $one';
  if (n == 2) return '$n $two';
  if (n >= 3 && n <= 10) return '$n $few';
  return '$n $many';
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
