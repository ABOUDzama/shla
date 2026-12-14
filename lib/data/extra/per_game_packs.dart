import '../pack_model.dart';

/// باكات كل لعبة: اللعبة اللي بتقرا باك ومكانش ليها باك خالص كان بيظهر لها
/// «مفيش باكات» في صفحة الباكات، رغم إن اللعبة نفسها بتدور على عناصر.
/// الباكات دي مكتوبة بلغة اللعبة نفسها (نفس مفاتيح العناصر اللي بتقراها)،
/// فبتشتغل من غير أي تعديل جوه اللعبة.
List<ContentPack> perGamePacks() {
  const charadesWords = <Map<String, dynamic>>[
    {'word': 'أسد', 'category': 'حيوانات'},
    {'word': 'فيل', 'category': 'حيوانات'},
    {'word': 'زرافة', 'category': 'حيوانات'},
    {'word': 'قطة', 'category': 'حيوانات'},
    {'word': 'تليفون', 'category': 'أشياء'},
    {'word': 'ساعة', 'category': 'أشياء'},
    {'word': 'مفتاح', 'category': 'أشياء'},
    {'word': 'مقص', 'category': 'أشياء'},
    {'word': 'بيسبول', 'category': 'رياضة'},
    {'word': 'سباحة', 'category': 'رياضة'},
    {'word': 'ملاكمة', 'category': 'رياضة'},
    {'word': 'كرة قدم', 'category': 'رياضة'},
    {'word': 'طيار', 'category': 'مهن'},
    {'word': 'دكتور', 'category': 'مهن'},
    {'word': 'طباخ', 'category': 'مهن'},
    {'word': 'نجار', 'category': 'مهن'},
    {'word': 'يضحك', 'category': 'أفعال'},
    {'word': 'بينام', 'category': 'أفعال'},
    {'word': 'بيجري', 'category': 'أفعال'},
    {'word': 'بيغني', 'category': 'أفعال'},
  ];

  const firstLetterItems = <Map<String, dynamic>>[
    {'letter': 'ب', 'category': 'فاكهة', 'examples': ['برتقان', 'بطيخ']},
    {'letter': 'ت', 'category': 'فاكهة', 'examples': ['تفاح', 'تين']},
    {'letter': 'م', 'category': 'فاكهة', 'examples': ['موز', 'مانجا']},
    {'letter': 'ع', 'category': 'فاكهة', 'examples': ['عنب']},
    {'letter': 'س', 'category': 'حيوان', 'examples': ['سمكة', 'سلحفاة']},
    {'letter': 'ق', 'category': 'حيوان', 'examples': ['قطة', 'قرد']},
    {'letter': 'ف', 'category': 'حيوان', 'examples': ['فيل', 'فرخة']},
    {'letter': 'ن', 'category': 'حيوان', 'examples': ['نمر', 'نحلة']},
    {'letter': 'م', 'category': 'مدينة', 'examples': ['مدريد', 'مسقط']},
    {'letter': 'ق', 'category': 'مدينة', 'examples': ['القاهرة', 'قنا']},
    {'letter': 'د', 'category': 'مدينة', 'examples': ['دمشق', 'دبي']},
    {'letter': 'ش', 'category': 'أكل', 'examples': ['شاورما', 'شوربة']},
    {'letter': 'ك', 'category': 'أكل', 'examples': ['كشري', 'كفتة']},
    {'letter': 'ط', 'category': 'أكل', 'examples': ['طعمية', 'طاجن']},
    {'letter': 'ح', 'category': 'لبس', 'examples': ['حزام', 'حجاب']},
    {'letter': 'ج', 'category': 'لبس', 'examples': ['جاكيت', 'جزم']},
  ];

  const justOneWords = <Map<String, dynamic>>[
    {'word': 'بحر'}, {'word': 'مدرسة'}, {'word': 'قهوة'}, {'word': 'ملعب'},
    {'word': 'عيادة'}, {'word': 'مطار'}, {'word': 'سوق'}, {'word': 'مطبخ'},
    {'word': 'سرير'}, {'word': 'شنطة'}, {'word': 'مفتاح'}, {'word': 'نظارة'},
    {'word': 'عربية'}, {'word': 'مروحة'}, {'word': 'سلم'}, {'word': 'شمعة'},
    {'word': 'لعبة'}, {'word': 'فيلم'}, {'word': 'عيد'}, {'word': 'مطر'},
  ];

  const oddOneOutItems = <Map<String, dynamic>>[
    {'items': ['تفاح', 'موز', 'عنب', 'عربية'], 'icon': '🍏', 'reason': 'الباقي فاكهة'},
    {'items': ['قطة', 'كلب', 'أسد', 'كرسي'], 'icon': '🐱', 'reason': 'الباقي حيوانات'},
    {'items': ['أحمر', 'أزرق', 'أصفر', 'مفتاح'], 'icon': '🎨', 'reason': 'الباقي ألوان'},
    {'items': ['قاهرة', 'أسكندرية', 'جيزة', 'شمس'], 'icon': '🏙️', 'reason': 'الباقي مدن'},
    {'items': ['عربية', 'طيارة', 'قطر', 'مدرسة'], 'icon': '🚗', 'reason': 'الباقي مواصلات'},
    {'items': ['دكتور', 'مهندس', 'معلم', 'قميص'], 'icon': '👨‍⚕️', 'reason': 'الباقي مهن'},
    {'items': ['قلم', 'كشكول', 'مسطرة', 'موز'], 'icon': '✏️', 'reason': 'الباقي أدوات مدرسة'},
    {'items': ['شتا', 'صيف', 'ربيع', 'ثلاجة'], 'icon': '🌦️', 'reason': 'الباقي فصول'},
    {'items': ['كرة', 'جول', 'حكم', 'قلم'], 'icon': '⚽', 'reason': 'الباقي كورة'},
    {'items': ['شاي', 'قهوة', 'ينسون', 'شبشب'], 'icon': '☕', 'reason': 'الباقي مشروبات'},
    {'items': ['مصر', 'السعودية', 'المغرب', 'النيل'], 'icon': '🌍', 'reason': 'الباقي دول'},
    {'items': ['عين', 'ودن', 'مناخير', 'جزمة'], 'icon': '👁️', 'reason': 'الباقي أجزاء جسم'},
  ];

  const oppositeItems = <Map<String, dynamic>>[
    {'question': 'حاجة بتشربها', 'forbidden': ['مياه', 'شاي']},
    {'question': 'حاجة بتلبسها في رجلك', 'forbidden': ['جزمة', 'شراب']},
    {'question': 'حاجة بتشوفها في السما', 'forbidden': ['شمس', 'قمر']},
    {'question': 'حاجة في المطبخ', 'forbidden': ['تلاجة', 'بوتاجاز']},
    {'question': 'حاجة بتستخدمها في المدرسة', 'forbidden': ['قلم', 'كشكول']},
    {'question': 'حيوان بيعيش في البحر', 'forbidden': ['سمكة', 'قرش']},
    {'question': 'حاجة بتحصل في الشتا', 'forbidden': ['مطر', 'برد']},
    {'question': 'لعبة بتتلعب بكورة', 'forbidden': ['كورة قدم', 'سلة']},
    {'question': 'حاجة بتلاقيها في الشارع', 'forbidden': ['عربية', 'رصيف']},
    {'question': 'حاجة بتعملها قبل ما تنام', 'forbidden': ['غسل', 'قراية']},
    {'question': 'حاجة بتشرب منها', 'forbidden': ['كوباية', 'كوب']},
    {'question': 'حاجة بتلبسها في الحر', 'forbidden': ['تيشيرت', 'شورت']},
  ];

  const pictionaryItems = <Map<String, dynamic>>[
    {'word': 'شمس', 'category': 'طبيعة'},
    {'word': 'بيت', 'category': 'أشياء'},
    {'word': 'شجرة', 'category': 'طبيعة'},
    {'word': 'عربية', 'category': 'مواصلات'},
    {'word': 'طيارة', 'category': 'مواصلات'},
    {'word': 'سمكة', 'category': 'حيوانات'},
    {'word': 'فرخة', 'category': 'حيوانات'},
    {'word': 'ساعة', 'category': 'أشياء'},
    {'word': 'قلم', 'category': 'أشياء'},
    {'word': 'كورة', 'category': 'رياضة'},
    {'word': 'مركب', 'category': 'مواصلات'},
    {'word': 'جبل', 'category': 'طبيعة'},
    {'word': 'باب', 'category': 'أشياء'},
    {'word': 'شباك', 'category': 'أشياء'},
    {'word': 'نظارة', 'category': 'أشياء'},
    {'word': 'مفتاح', 'category': 'أشياء'},
  ];

  const reverseQuizItems = <Map<String, dynamic>>[
    {'question': 'عاصمة مصر', 'answer': 'القاهرة'},
    {'question': 'أطول نهر في العالم', 'answer': 'النيل'},
    {'question': 'عدد أيام السنة', 'answer': '٣٦٥'},
    {'question': 'لون السماء في يوم صافي', 'answer': 'أزرق'},
    {'question': 'أكبر حيوان في العالم', 'answer': 'الحوت الأزرق'},
    {'question': 'حاجة بتسيح في الشمس', 'answer': 'التلج'},
    {'question': 'عكس طالع', 'answer': 'نازل'},
    {'question': 'عكس كبير', 'answer': 'صغير'},
    {'question': 'شهر رمضان بعد شهر إيه', 'answer': 'شعبان'},
    {'question': 'عدد أصابع اليد الواحدة', 'answer': '٥'},
    {'question': 'فاكهة لونها أصفر وطويلة', 'answer': 'الموز'},
    {'question': 'حاجة بتفصل الصيف عن الشتا', 'answer': 'الخريف'},
  ];

  const tickTockItems = <Map<String, dynamic>>[
    {'category': 'فاكهة', 'examples': ['تفاح', 'موز'], 'letter': 'ت'},
    {'category': 'حيوان', 'examples': ['قطة', 'قرد'], 'letter': 'ق'},
    {'category': 'مدينة', 'examples': ['القاهرة', 'قنا'], 'letter': 'ق'},
    {'category': 'أكل', 'examples': ['كشري', 'كفتة'], 'letter': 'ك'},
    {'category': 'لبس', 'examples': ['جاكيت', 'جزم'], 'letter': 'ج'},
    {'category': 'اسم ولد', 'examples': ['محمد', 'مصطفى'], 'letter': 'م'},
    {'category': 'اسم بنت', 'examples': ['منى', 'ملك'], 'letter': 'م'},
    {'category': 'حاجة في المطبخ', 'examples': ['تلاجة', 'طبق'], 'letter': 'ط'},
    {'category': 'لعبة', 'examples': ['شطرنج', 'سيجة'], 'letter': 'س'},
    {'category': 'مشروب', 'examples': ['شاي', 'شوربة'], 'letter': 'ش'},
    {'category': 'حيوان', 'examples': ['فيل', 'فرخة'], 'letter': 'ف'},
    {'category': 'أداة مدرسة', 'examples': ['قلم', 'كشكول'], 'letter': 'ق'},
  ];

  const truthOrDareItems = <Map<String, dynamic>>[
    {'type': 'truth', 'prompt': 'آخر حاجة عملتها واتكسفت منها؟'},
    {'type': 'truth', 'prompt': 'مين أكتر حد في الشلة بتثق فيه؟'},
    {'type': 'truth', 'prompt': 'أغرب حلم فاكره؟'},
    {'type': 'truth', 'prompt': 'حاجة فيك محدش يعرفها؟'},
    {'type': 'truth', 'prompt': 'آخر مرة عيطت امتى وليه؟'},
    {'type': 'truth', 'prompt': 'لو تعيد يوم من حياتك، تختار أنهي يوم؟'},
    {'type': 'truth', 'prompt': 'أكتر حاجة بتخاف منها؟'},
    {'type': 'truth', 'prompt': 'مين أول واحد في الشلة تعرفت عليه؟'},
    {'type': 'dare', 'prompt': 'قلد صوت حد في الشلة لحد ما يعرف نفسه.'},
    {'type': 'dare', 'prompt': 'غني كورس أغنية من غير موسيقى.'},
    {'type': 'dare', 'prompt': 'اعمل ١٠ طبطبات واقف على رجل واحدة.'},
    {'type': 'dare', 'prompt': 'كلم اللي جنبك ٣٠ ثانية بلهجة مش لهجتك.'},
    {'type': 'dare', 'prompt': 'مثل حيوان لحد ما الشلة تخمنه.'},
    {'type': 'dare', 'prompt': 'قول أسماء الشلة كلهم بالعكس في ١٥ ثانية.'},
    {'type': 'dare', 'prompt': 'ارقص ٢٠ ثانية من غير موسيقى.'},
    {'type': 'dare', 'prompt': 'ابعت لأول حد في قايمة الرسايل إيموجي عشوائي وقولنا رده.'},
  ];

  const wordChainItems = <Map<String, dynamic>>[
    {'category': 'فاكهة', 'words': ['تفاح', 'موز', 'عنب', 'مانجا', 'برتقان', 'جوافة']},
    {'category': 'حيوان', 'words': ['أسد', 'نمر', 'فيل', 'زرافة', 'قطة', 'كلب']},
    {'category': 'مدينة', 'words': ['القاهرة', 'الجيزة', 'أسكندرية', 'أسوان', 'طنطا', 'دمياط']},
    {'category': 'أكل', 'words': ['كشري', 'ملوخية', 'محشي', 'فتة', 'بامية', 'شاورما']},
    {'category': 'لبس', 'words': ['قميص', 'بنطلون', 'جاكيت', 'حزام', 'شراب', 'طاقية']},
    {'category': 'حاجة في البيت', 'words': ['سرير', 'كنبة', 'تلاجة', 'بوتاجاز', 'شباك', 'سجادة']},
    {'category': 'رياضة', 'words': ['كورة', 'سباحة', 'جري', 'ملاكمة', 'تنس', 'كاراتيه']},
    {'category': 'مهنة', 'words': ['دكتور', 'مهندس', 'نجار', 'حداد', 'طيار', 'طباخ']},
    {'category': 'مشروب', 'words': ['شاي', 'قهوة', 'ينسون', 'عصير', 'لبن', 'سحلب']},
    {'category': 'لون', 'words': ['أحمر', 'أزرق', 'أصفر', 'أخضر', 'بنفسجي', 'برتقاني']},
  ];

  return <ContentPack>[
    ContentPack(id: 'charades_start', gameId: 'charades', gameTitle: 'تمثيل صامت', name: 'بداية التمثيل', icon: '🎭', level: 'سهل', items: charadesWords),
    ContentPack(id: 'first_letter_start', gameId: 'first_letter', gameTitle: 'أول حرف', name: 'أول حرف — بداية', icon: '🔤', level: 'سهل', items: firstLetterItems),
    ContentPack(id: 'just_one_start', gameId: 'just_one', gameTitle: 'كلمة واحدة', name: 'كلمة واحدة — بداية', icon: '💬', level: 'سهل', items: justOneWords),
    ContentPack(id: 'odd_one_out_start', gameId: 'odd_one_out', gameTitle: 'طلع الغريب', name: 'طلع الغريب — بداية', icon: '🔍', level: 'سهل', items: oddOneOutItems),
    ContentPack(id: 'opposite_start', gameId: 'opposite', gameTitle: 'عكس العكاس', name: 'عكس العكاس — بداية', icon: '🔄', level: 'سهل', items: oppositeItems),
    ContentPack(id: 'pictionary_start', gameId: 'pictionary', gameTitle: 'ارسم وخمّن', name: 'ارسم وخمّن — بداية', icon: '🎨', level: 'سهل', items: pictionaryItems),
    ContentPack(id: 'reverse_quiz_start', gameId: 'reverse_quiz', gameTitle: 'الأسئلة المعكوسة', name: 'الأسئلة المعكوسة — بداية', icon: '🙃', level: 'سهل', items: reverseQuizItems),
    ContentPack(id: 'tick_tock_start', gameId: 'tick_tock', gameTitle: 'قنبلة الحروف', name: 'قنبلة الحروف — بداية', icon: '💣', level: 'سهل', items: tickTockItems),
    ContentPack(id: 'truth_or_dare_start', gameId: 'truth_or_dare', gameTitle: 'صراحة ولا جرأة', name: 'صراحة ولا جرأة — بداية', icon: '🎯', level: 'سهل', items: truthOrDareItems),
    ContentPack(id: 'word_chain_start', gameId: 'word_chain', gameTitle: 'سلسلة الكلمات', name: 'سلسلة الكلمات — بداية', icon: '🔗', level: 'سهل', items: wordChainItems),
  ];
}
