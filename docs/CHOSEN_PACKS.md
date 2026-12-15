# الباك المختار لكل لعبة — حالة التسليك

المستخدم يختار باك من صفحة الباكات، والاختيار بيتحفظ في
`SettingsService.setSelectedPackFor(gameId, packId)` (خريطة gameId → packId)،
وبيتقرأ من نقطة واحدة: `RawDataManager.chosenPackItems(gameId)`.

## متسلّك: ٢٣ لعبة

| اللعبة | إزاي بتقرأ الباك | شكل العنصر |
|---|---|---|
| quiz_game | اختيار باكاته الخاص (selectedPackIds) | question / answer |
| who_am_i | getGameData | name / hints |
| five_seconds | getGameData | question |
| truth_or_lie | getGameData | statement |
| codenames | chosenPackItems('codenames') | word / text |
| most_likely | chosenPackItems('most_likely') | question / text / prompt |
| psych | chosenPackItems('psych') | q / question / text |
| just_one | chosenPackItems('just_one') | word / text / question |
| wavelength | chosenPackItems('wavelength') | left / right |
| pair_quiz | chosenPackItems('pair_quiz') | q + options (٤ اختيارات) |
| ai_real | chosenPackItems('ai_real') | asset + isReal |
| heads_up | chosenPackItems('heads_up') | name + words |
| fake_artist | chosenPackItems('fake_artist') | name + words |
| ranking_challenge | chosenPackItems('ranking_challenge') | topic + items |
| emoji_guess | chosenPackItems('emoji_guess') | answer + emojis |
| taboo | chosenPackItems('taboo') | word + forbidden |
| bluff | chosenPackItems('bluff') | asset + isReal + claim |
| never_have_i | chosenPackItems('never_have_i') | text |
| travel_bag | chosenPackItems('travel_bag') | item |
| password | chosenPackItems('password') | word |
| bus_complete | chosenPackItems('bus_complete') | category |
| would_rather | chosenPackItems('would_rather') | a / b |
| proverb | chosenPackItems('proverb') | start / end |
| reactor_quiz | chosenPackItems('reactor_quiz') | statement + is_true |

كل لعبة بترجع لداتا الأصلية لو مفيش باك مختار أو لو الباك مفيهوش عناصر
بالشكل المطلوب، فمفيش لعبة بتفتح فاضية.

## محررات الباكات
كلها من زرار "باك من عندك" في صفحة الباكات، وفيه قائمة اختيار اللعبة:

- خلصان: لعبة الأسئلة (سؤال | إجابة) — `addQuizPack`
- خلصان: كلمة واحدة، مين فينا؟، الملاحظة النفسية، كود نيمز، ٥ ثواني
  (سطر لكل عنصر) — `addLinePack`
- خلصان: المؤشر (يسار | يمين) — `addPairPack`
- خلصان: خمّنها، الرسام المزيف (تصنيف | كلمة، كلمة) — `addCategoryPack`
- خلصان: كلمات ممنوعة، إيموجي إيه؟، مين يعرف مين؟، تحدي الترتيب،
  مين أنا؟، صح ولا كدب (الأول | الباقي بفواصل) — `addFieldsPack`
  - مين أنا؟: "الاسم | تلميح، تلميح" → `name` + `hints`
  - صح ولا كدب: "الجملة | صح" أو "الجملة | غلط" → `statement` + `is_true`
- خلصان: bluff (حقيقي ولا خدعة) و ai_real (حقيقي ولا AI) — اختيار صور من
  الجهاز بـ `image_picker` — `addImagePack`

## باكات الصور (bluff / ai_real)

الاختيار بـ `ImagePicker().pickMultiImage()` من الإضافة المجانية `image_picker`،
وبعدين كل صورة بتتنسخ جوّه مخزن التطبيق:

```
<appDocs>/user_packs/<packId>/img_00.jpg
<appDocs>/user_packs/<packId>/img_01.jpg
```

- الصور بتتنسخ مش بتتربط بمسارها، فلو المستخدم مسح الصورة الأصلية الباك يفضل شغال.
- مفيش نت ومفيش خدمة بفلوس: العرض بـ `Image.file` من المسار المحلي، والأصول
  اللي جوه التطبيق بـ `Image.asset` (الاتنين في `ImagePacks.image`).
- مسار الجذر بيتحدد بـ `path_provider` (اعتماد جديد في pubspec: `path_provider`).
- لو المستخدم قفل من غير ما يختار صور، الباك بيترفض بـ `ArgumentError` مش بيتحفظ فاضي.

**تصنيف كل صورة:** بعد ما تختار الصور، بتفتح شاشة "الصور دي حقيقية ولا مولّدة؟"
وفيها كل صورة بتصنيفها لوحدها (حقيقي / AI)، وزرارين "الكل حقيقي" و"الكل AI"،
وعدّاد بيوريك كام حقيقي وكام AI قبل الحفظ. الباك الواحد بيقدر يخلط الاتنين،
والعنصر بيتحفظ بـ `isReal` و`isAI` مع بعض عشان اللعبتين يقرّوا نفس الحاجة.
لو قفلت الشاشة من غير حفظ، مفيش باك بيتسجل.

اختبارات: test/image_pack_test.dart (الباك بيتحفظ، الصور بتتنسخ، التصنيف بيتحفظ
لكل صورة، لعبة bluff وai_real بيقروا نفس الباك، والاختيار الفاضي بيترفض)،
و test/image_tag_dialog_test.dart (شاشة التصنيف: الأصل حقيقي، تبديل صورة واحدة
لـAI، والحفظ بيسجل [حقيقي، AI]).

ملاحظة اتصلحت في نفس الدفعة: `bluff_game` كان بيقرا `bluffItems` مباشرة وبيسيب
الباك المختار، فبقى بيقرا `RawDataManager.chosenPackItems('bluff')` زي ai_real.
وكمان `ai_real_game` بقى يقرا `isReal` الأول ويرجع لـ`isAI` لو مش موجود.

ملاحظة مهمة: أسماء الألعاب مكتوبة بشكلين (who_am_i في السجل و who_am_i_game
في اللعبة)، و`RawDataManager.chosenPackItems` بيجرّب الشكلين، فأي لعبة جديدة
تتنادى بأي شكل.

**التغطية:** `test/pack_editor_coverage_test.dart` بيمشي على كل لعبة ليها
باكات في السجل (١٧) وبيتأكد إن كل واحدة ليها محرر، فأي لعبة جديدة متعديش
من غير محرر. اتصلح في ١١ ديسمبر: who_am_i و truth_or_lie مكانوش في قايمة
المحرر خالص، فبقى ليهم شكلهم واختبارهم في test/who_truth_pack_test.dart.

اختبارات: test/pack_editor_coverage_test.dart، test/who_truth_pack_test.dart،
test/chosen_pack_test.dart، test/chosen_pack_games_test.dart،
test/user_packs_test.dart، test/image_pack_test.dart، و
test/all_games_smoke_test.dart (١٠٠ لعبة بتفتح).
