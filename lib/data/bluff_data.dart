/// Manifest for حقيقي ولا خدعة — the photo "real or fake?" voting game.
///
/// Each item is one photo shown to the whole group. Half are REAL photos of
/// ordinary scenes; half are fakes carrying one impossible or tampered
/// detail. [explain] is revealed after the vote and names the trick (or
/// confirms nothing was wrong). [prompt] is the image-generation brief used
/// to (re)create the asset — art is regenerated after the nightly quota
/// reset, alternating real-looking vs subtly-faked as flagged here.
const List<Map<String, dynamic>> bluffItems = [
  {
    'id': 'bluff_01',
    'asset': 'assets/bluff/bluff_01.jpg',
    'claim': 'قط قاعد جنب فنجان قهوة على ترابيزة خشب',
    'isReal': true,
    'explain':
        'صورة عادية جداً.. القط والفنجان والضل مظبوطين. مفيش أي حاجة متلعبة فيها!',
    'prompt':
        'realistic amateur smartphone photo of a ginger cat sitting next to a small Turkish coffee cup on a wooden table, natural window light, slightly imperfect framing, no edits',
  },
  {
    'id': 'bluff_02',
    'asset': 'assets/bluff/bluff_02.jpg',
    'claim': 'كلب بيشرب من نافورة في شارع',
    'isReal': false,
    'explain':
        'خدعة! بص على المية.. بتطلع من النافورة وبتلف لفوق بدل ما تنزل. المية مش بتطير كده!',
    'prompt':
        'photo of a dog drinking from a street water fountain but the water stream curves impossibly upward against gravity, otherwise photorealistic, subtle physics error, no text',
  },
  {
    'id': 'bluff_03',
    'asset': 'assets/bluff/bluff_03.jpg',
    'claim': 'غروب على كورنيش النيل والمراكب واقفة',
    'isReal': true,
    'explain':
        'حقيقية! الغروب والمراكب وانعكاسهم في المية كلهم طبيعيين.. عينك كانت سليمة.',
    'prompt':
        'realistic sunset photo over the Nile corniche with moored felucca boats, warm orange sky, natural water reflections, amateur photography style',
  },
  {
    'id': 'bluff_04',
    'asset': 'assets/bluff/bluff_04.jpg',
    'claim': 'بائع برتقان في السوق وقدامه طابور برتقان متراص',
    'isReal': false,
    'explain':
        'خدعة! في برتقانة واقفة في الهوا فوق الطابور من غير ما تمسك في حاجة. الجاذبية مش رأي!',
    'prompt':
        'photo of an orange seller stall in an Egyptian market with stacked oranges, but one orange floats impossibly in mid-air above the pile, otherwise photorealistic, subtle',
  },
  {
    'id': 'bluff_05',
    'asset': 'assets/bluff/bluff_05.jpg',
    'claim': 'بنت بتطير طائرة ورق على سطح بيت',
    'isReal': true,
    'explain':
        'حقيقية! البنت والطائرة والخيط والضل كلهم مظبوطين. الجولة دي كانت سهلة 😄',
    'prompt':
        'realistic photo of a girl flying a paper kite on a Cairo rooftop at golden hour, clothesline in background, natural pose, amateur smartphone quality',
  },
  {
    'id': 'bluff_06',
    'asset': 'assets/bluff/bluff_06.jpg',
    'claim': 'عربية كيا قديمة متوقفة جنب سور',
    'isReal': false,
    'explain':
        'خدعة! عدّ العجلات.. العربية واقفة على 3 عجلات بس، والرابعة مختفية خالص من الصورة!',
    'prompt':
        'photo of an old sedan parked by a wall but the car has only three wheels, the fourth wheel completely missing with the car still level, otherwise photorealistic, subtle',
  },
  {
    'id': 'bluff_07',
    'asset': 'assets/bluff/bluff_07.jpg',
    'claim': 'طبق كشري من محل شعبي',
    'isReal': true,
    'explain': 'حقيقية! الكشري والدقة واللمون.. كل حاجة في مكانها. حد جوع؟',
    'prompt':
        'realistic overhead photo of a plate of Egyptian koshari with lentils rice pasta fried onions and tomato sauce on a metal table in a casual restaurant, appetizing, natural light',
  },
  {
    'id': 'bluff_08',
    'asset': 'assets/bluff/bluff_08.jpg',
    'claim': 'راجل بيصطاد سمك من كوبري',
    'isReal': false,
    'explain':
        'خدعة! بص لإيديه.. عنده 6 صوابع في الإيد الماسكة الصنارة. التعديل نسي يعدّ الصوابع!',
    'prompt':
        'photo of a man fishing from a bridge holding a fishing rod, but his visible hand has six fingers, otherwise photorealistic, subtle anatomical error',
  },
  {
    'id': 'bluff_09',
    'asset': 'assets/bluff/bluff_09.jpg',
    'claim': 'عصير قصب طازة والكوبايات متصفطة',
    'isReal': true,
    'explain': 'حقيقية! القصب والعصارة والكوبايات طبيعيين.. ولا حاجة مشبوهة.',
    'prompt':
        'realistic photo of fresh sugarcane juice glasses lined up at an Egyptian juice cart, green stalks visible, condensation on glasses, natural daylight',
  },
  {
    'id': 'bluff_10',
    'asset': 'assets/bluff/bluff_10.jpg',
    'claim': 'حمامة واقفة على سلك كهربا',
    'isReal': false,
    'explain':
        'خدعة! الضل بتاع الحمامة واقع في الاتجاه المعاكس لضل العمود. الشمس عندها رأي واحد بس!',
    'prompt':
        'photo of a pigeon perched on an electric wire against a bright sky, but the pigeon shadow falls in the opposite direction of the pole shadow, inconsistent lighting, otherwise photorealistic',
  },
  {
    'id': 'bluff_11',
    'asset': 'assets/bluff/bluff_11.jpg',
    'claim': 'ولاد بيلعبوا كورة في حارة',
    'isReal': true,
    'explain':
        'حقيقية! الولاد والكورة والحارة كلها طبيعية.. حتى الكورة مش بتطير غلط.',
    'prompt':
        'realistic photo of kids playing football in a narrow Egyptian alley, ball mid-kick, laundry hanging overhead, motion and joy, amateur smartphone photo',
  },
  {
    'id': 'bluff_12',
    'asset': 'assets/bluff/bluff_12.jpg',
    'claim': 'كباية شاي على صاج قديم',
    'isReal': false,
    'explain':
        'خدعة! البخار طالع من الكباية بس الصاج تحتها ساكت.. والانعكاس في الصاج مفيهوش كباية أصلاً!',
    'prompt':
        'photo of a glass tea cup on an old shiny brass tray, steam rising, but the tray reflection shows no cup at all, missing reflection, otherwise photorealistic, subtle',
  },
  {
    'id': 'bluff_13',
    'asset': 'assets/bluff/bluff_13.jpg',
    'claim': 'شلال صغير بين صخور في وادي',
    'isReal': true,
    'explain': 'صورة حقيقية ومفيهاش أي تعديل. بعدسة Paul Jarvis.',
    'credit': 'Paul Jarvis / Unsplash via Picsum #15',
  },
  {
    'id': 'bluff_14',
    'asset': 'assets/bluff/bluff_14.jpg',
    'claim': 'عشب أخضر طويل وصنوبر ورا',
    'isReal': true,
    'explain': 'صورة حقيقية ومفيهاش أي تعديل. بعدسة Paul Jarvis.',
    'credit': 'Paul Jarvis / Unsplash via Picsum #18',
  },
  {
    'id': 'bluff_r01',
    'asset': 'assets/bluff/bluff_r01.jpg',
    'claim': 'فنجان قهوة على ترابيزة خشب',
    'isReal': true,
    'explain': 'حقيقية! صورة فنجان قهوة على ترابيزة خشب، مفيش فيها أي حاجة متلعبة.',
    'credit': 'Atichart Wongubon / stocksnap - CC0 - https://stocksnap.io/photo/coffee-latte-XDCJ69S9C1',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://stocksnap.io/photo/coffee-latte-XDCJ69S9C1',
  },
  {
    'id': 'bluff_r02',
    'asset': 'assets/bluff/bluff_r02.jpg',
    'claim': 'جزمة على سلة زبالة',
    'isReal': true,
    'explain': 'حقيقية! صورة جزمة على سلة زبالة، مفيش فيها أي حاجة متلعبة.',
    'credit': 'Nilo Velez / wordpress - CC0 - https://wordpress.org/photos/photo/753661e30a/',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://wordpress.org/photos/photo/753661e30a/',
  },
  {
    'id': 'bluff_r03',
    'asset': 'assets/bluff/bluff_r03.jpg',
    'claim': 'لافتة في الشارع',
    'isReal': true,
    'explain': 'حقيقية! صورة لافتة في الشارع، مفيش فيها أي حاجة متلعبة.',
    'credit': 'Woofiz / wikimedia - CC0 - https://commons.wikimedia.org/w/index.php?curid=9728580',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/deed.en/',
    'source': 'https://commons.wikimedia.org/w/index.php?curid=9728580',
  },
  {
    'id': 'bluff_r04',
    'asset': 'assets/bluff/bluff_r04.jpg',
    'claim': 'رف كتب',
    'isReal': true,
    'explain': 'حقيقية! صورة رف كتب، مفيش فيها أي حاجة متلعبة.',
    'credit': 'ChrisEdwardsCE / wordpress - CC0 - https://wordpress.org/photos/photo/1906322013/',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://wordpress.org/photos/photo/1906322013/',
  },
  {
    'id': 'bluff_r05',
    'asset': 'assets/bluff/bluff_r05.jpg',
    'claim': 'براد على البوتاجاز',
    'isReal': true,
    'explain': 'حقيقية! صورة براد على البوتاجاز، مفيش فيها أي حاجة متلعبة.',
    'credit': 'مصور / rawpixel - CC0 - https://www.rawpixel.com/image/3294982/free-photo-image-cc0-creative-commons',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://www.rawpixel.com/image/3294982/free-photo-image-cc0-creative-commons',
  },
  {
    'id': 'bluff_r06',
    'asset': 'assets/bluff/bluff_r06.jpg',
    'claim': 'نبتة على الشباك',
    'isReal': true,
    'explain': 'حقيقية! صورة نبتة على الشباك، مفيش فيها أي حاجة متلعبة.',
    'credit': 'مصور / rawpixel - CC0 - https://www.rawpixel.com/image/11176005/image-plant-hands-leaf',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://www.rawpixel.com/image/11176005/image-plant-hands-leaf',
  },
  {
    'id': 'bluff_r08',
    'asset': 'assets/bluff/bluff_r08.jpg',
    'claim': 'برواز مرايا على الحيطة',
    'isReal': true,
    'explain': 'حقيقية! صورة برواز مرايا على الحيطة، مفيش فيها أي حاجة متلعبة.',
    'credit': 'Ferdinand Berthoud / Jacques Caffieri / wikimedia - CC0 - https://commons.wikimedia.org/w/index.php?curid=60180831',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/deed.en/',
    'source': 'https://commons.wikimedia.org/w/index.php?curid=60180831',
  },
  {
    'id': 'bluff_r09',
    'asset': 'assets/bluff/bluff_r09.jpg',
    'claim': 'مغسلة هدوم من جوة',
    'isReal': true,
    'explain': 'حقيقية! صورة مغسلة هدوم من جوة، مفيش فيها أي حاجة متلعبة.',
    'credit': 'Ryan McGuire / stocksnap - CC0 - https://stocksnap.io/photo/laundry-laundromat-4876CF9B9C',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://stocksnap.io/photo/laundry-laundromat-4876CF9B9C',
  },
  {
    'id': 'bluff_r10',
    'asset': 'assets/bluff/bluff_r10.jpg',
    'claim': 'فاكهة على رخامة المطبخ',
    'isReal': true,
    'explain': 'حقيقية! صورة فاكهة على رخامة المطبخ، مفيش فيها أي حاجة متلعبة.',
    'credit': 'مصور / rawpixel - CC0 - https://www.rawpixel.com/image/5919498/image-background-public-domain-plant',
    'license': 'CC0',
    'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'source': 'https://www.rawpixel.com/image/5919498/image-background-public-domain-plant',
  },
  {
    'id': 'bluff_f01',
    'asset': 'assets/bluff/bluff_f01.jpg',
    'claim': 'مية الحنفية بتنزل في الحوض',
    'isReal': false,
    'explain': 'خدعة! المية طالعة من الحنفية وبترجع لفوق في قوس، مش بتنزل في الحوض.',
    'prompt': 'photorealistic ordinary kitchen tap with water, one subtle impossible detail: the water stream curves upward',
  },
  {
    'id': 'bluff_f02',
    'asset': 'assets/bluff/bluff_f02.jpg',
    'claim': 'فنجان شاي على طبق على ترابيزة',
    'isReal': false,
    'explain': 'خدعة! الفنجان طاير فوق الطبق بمسافة، وضله على الترابيزة تحته.',
    'prompt': 'photorealistic cup of tea and saucer on a wooden table, the cup floats a gap above the saucer',
  },
  {
    'id': 'bluff_f03',
    'asset': 'assets/bluff/bluff_f03.jpg',
    'claim': 'رصيف فاضي في يوم شمس',
    'isReal': false,
    'explain': 'خدعة! في ضل إنسان واضح على الأرض ومفيش حد واقف.',
    'prompt': 'photorealistic empty sunny pavement with a human shadow and nobody casting it',
  },
  {
    'id': 'bluff_f04',
    'asset': 'assets/bluff/bluff_f04.jpg',
    'claim': 'قطة قاعدة على كنبة',
    'isReal': false,
    'explain': 'خدعة! القطة ليها ديلين.',
    'prompt': 'photorealistic cat sitting on a sofa with two tails',
  },
  {
    'id': 'bluff_f05',
    'asset': 'assets/bluff/bluff_f05.jpg',
    'claim': 'عجلة مسندة على حيطة',
    'isReal': false,
    'explain': 'خدعة! العجلة اللي قدام مربعة مش دايرة.',
    'prompt': 'photorealistic bicycle against a wall with a square front wheel',
  },
  {
    'id': 'bluff_f07',
    'asset': 'assets/bluff/bluff_f07.jpg',
    'claim': 'كرسي خشب في أوضة فاضية',
    'isReal': false,
    'explain': 'خدعة! الكرسي واقف على رجل واحدة بس.',
    'prompt': 'photorealistic wooden chair in an empty room balanced on a single leg',
  },
  {
    'id': 'bluff_f08',
    'asset': 'assets/bluff/bluff_f08.jpg',
    'claim': 'مرايا على حيطة الأوضة',
    'isReal': false,
    'explain': 'خدعة! المرايا بتعكس أوضة تانية مش الأوضة اللي قدامها.',
    'prompt': 'photorealistic mirror on a living room wall reflecting a different room',
  },
  {
    'id': 'bluff_f09',
    'asset': 'assets/bluff/bluff_f09.jpg',
    'claim': 'معلقة على ترابيزة خشب',
    'isReal': false,
    'explain': 'خدعة! إيد المعلقة غاطسة في الخشب زي ما يكون سايل.',
    'prompt': 'photorealistic spoon on a wooden table, the handle sinks into the wood',
  },
  {
    'id': 'bluff_f10',
    'asset': 'assets/bluff/bluff_f10.jpg',
    'claim': 'كلب واقف على الرصيف',
    'isReal': false,
    'explain': 'خدعة! ضل الكلب على الأرض ضل قطة.',
    'prompt': 'photorealistic dog on a pavement whose shadow is the shadow of a cat',
  },
];
