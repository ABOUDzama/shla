/// Manifest for حقيقي ولا AI — the "real photograph or AI-generated?"
/// voting game. Half the items are REAL licensed photographs, half are
/// AI-generated images.
///
/// Real photos: Lorem Picsum (picsum.photos), which serves real Unsplash
/// photographs under the Unsplash license (free for commercial use, no
/// attribution required; authors credited in 'credit' anyway).
/// AI images: generated in-house after the nightly image-quota reset from
/// the 'prompt' briefs below (photorealistic, subtle tells, no text).
const List<Map<String, dynamic>> aiRealItems = [
  {
    'id': 'real_60',
    'asset': 'assets/aireal/real_60.jpg',
    'isAI': false,
    'explain': 'حقيقية! صورة مكتب حقيقية بعدسة المصور Vadim Sherbakov.',
    'credit': 'Vadim Sherbakov / Unsplash via Picsum #60',
  },
  {
    'id': 'ai_01',
    'asset': 'assets/aireal/ai_01.png',
    'isAI': true,
    'explain':
        'AI! الصورة متولدة.. الضل بيقع في اتجاهين مختلفين والحواف حوالين الكوباية مموهة.',
    'prompt':
        'photorealistic image of a glass of mint tea on a Cairo balcony table at sunset, AI-generated look with subtle inconsistencies: shadows falling in two directions, slightly waxy glass edges, no text',
  },
  {
    'id': 'real_61',
    'asset': 'assets/aireal/real_61.jpg',
    'isAI': false,
    'explain': 'حقيقية! صورة مدينة أوروبية بالأبيض والأسود من كاميرا حقيقية.',
    'credit': 'Alex / Unsplash via Picsum #61',
  },
  {
    'id': 'ai_02',
    'asset': 'assets/aireal/ai_02.png',
    'isAI': true,
    'explain':
        'AI! بص على إيد البنت.. الصوابع مدموجة ومش طبيعية، علامة توليد كلاسيكية.',
    'prompt':
        'photorealistic image of a girl laughing while holding a koshari bowl, AI-generated with subtly fused fingers on the visible hand, overly smooth skin, no text',
  },
  {
    'id': 'real_63',
    'asset': 'assets/aireal/real_63.jpg',
    'isAI': false,
    'explain':
        'حقيقية! فنجان قهوة باللبن على خلفية حمرا، إضاءة استوديو حقيقية.',
    'credit': 'Justin Leibow / Unsplash via Picsum #63',
  },
  {
    'id': 'ai_03',
    'asset': 'assets/aireal/ai_03.png',
    'isAI': true,
    'explain':
        'AI! عدّ عجلات التوك توك.. والكتابة على الاستيكر حروفها مبهدلة مش عربي صح.',
    'prompt':
        'photorealistic image of a tuk-tuk on a busy Egyptian street, AI-generated with garbled fake-Arabic sticker text and a slightly impossible wheel, no readable text',
  },
  {
    'id': 'real_66',
    'asset': 'assets/aireal/real_66.jpg',
    'isAI': false,
    'explain': 'حقيقية! وادي وجبال تحت سما غيم، صورة طبيعة حقيقية.',
    'credit': 'Nicholas Swanson / Unsplash via Picsum #66',
  },
  {
    'id': 'ai_04',
    'asset': 'assets/aireal/ai_04.png',
    'isAI': true,
    'explain':
        'AI! النجوم في السما متكررة بنفس الشكل، والقمر انعكاسه في البحر مش تحته.',
    'prompt':
        'photorealistic night seascape with a full moon over calm water, AI-generated with repeating identical star patterns and a moon reflection offset from the moon, no text',
  },
  {
    'id': 'real_74',
    'asset': 'assets/aireal/real_74.jpg',
    'isAI': false,
    'explain': 'حقيقية! بحر ومركب ومدينة على الضفة التانية.. صورة حقيقية.',
    'credit': 'Isaak Dury / Unsplash via Picsum #74',
  },
  {
    'id': 'ai_05',
    'asset': 'assets/aireal/ai_05.png',
    'isAI': true,
    'explain':
        'AI! القط عنده زايلتين لو بصيت كويس، وفره بينعكس غلط في المراية.',
    'prompt':
        'photorealistic image of an orange cat sleeping on a windowsill, AI-generated with a subtly doubled tail and slightly wrong fur detail, no text',
  },
  {
    'id': 'real_78',
    'asset': 'assets/aireal/real_78.jpg',
    'isAI': false,
    'explain': 'حقيقية! باب خشب قديم في شارع أوروبي، تفاصيل الحيطة طبيعية.',
    'credit': 'Paul Evans / Unsplash via Picsum #78',
  },
  {
    'id': 'ai_06',
    'asset': 'assets/aireal/ai_06.png',
    'isAI': true,
    'explain': 'AI! الفواكه كلها لمعة واحدة زي البلاستيك، والسكينة من غير ظل.',
    'prompt':
        'photorealistic still life of a fruit basket and a knife on a wooden table, AI-generated with uniformly plastic-looking fruit and a knife casting no shadow, no text',
  },
  {
    'id': 'ai_07',
    'asset': 'assets/aireal/ai_07.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (فندق على الساحل). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Hotel on the Coast - Flickr - Dennis S. Hurd.jpg - Dennis Sylvester Hurd - CC BY 4.0 - https://commons.wikimedia.org/wiki/File:Hotel_on_the_Coast_-_Flickr_-_Dennis_S._Hurd.jpg',
  },
  {
    'id': 'ai_08',
    'asset': 'assets/aireal/ai_08.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (كبائن شاطئ). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Cabine balneari.jpg - gemini - Public domain - https://commons.wikimedia.org/wiki/File:Cabine_balneari.jpg',
  },
  {
    'id': 'ai_09',
    'asset': 'assets/aireal/ai_09.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (دونات شوكولاتة). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Chocolate Donut With Sprinkles on it.jpg - Bango Renders - CC0 - https://commons.wikimedia.org/wiki/File:Chocolate_Donut_With_Sprinkles_on_it.jpg',
  },
  {
    'id': 'ai_10',
    'asset': 'assets/aireal/ai_10.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (فخدة خروف مشوية). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Gigot.png - chatgpt - Public domain - https://commons.wikimedia.org/wiki/File:Gigot.png',
  },
  {
    'id': 'ai_11',
    'asset': 'assets/aireal/ai_11.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (تفاحة خضرا). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Green apple gen.png - Midjourney; prompted by The masketta man - Public domain - https://commons.wikimedia.org/wiki/File:Green_apple_gen.png',
  },
  {
    'id': 'ai_12',
    'asset': 'assets/aireal/ai_12.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (سمك بالكاري). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Koi fish curry Bangladesh.png - chatgpt - Public domain - https://commons.wikimedia.org/wiki/File:Koi_fish_curry_Bangladesh.png',
  },
  {
    'id': 'ai_13',
    'asset': 'assets/aireal/ai_13.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (كراث). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Leek on a white background.png - Craiyon algorithm - Public domain - https://commons.wikimedia.org/wiki/File:Leek_on_a_white_background.png',
  },
  {
    'id': 'ai_14',
    'asset': 'assets/aireal/ai_14.jpg',
    'isAI': true,
    'explain':
        'AI! صورة متولدة بالذكاء الاصطناعي (شوربة مكرونة محشية). دقق في التفاصيل الصغيرة والنسيج، بيبان فيها شكل مثالي زيادة عن اللزوم.',
    'credit':
        'Flourdumplingsoup.jpg - Author: Perchance AI; prompted by John Doe - Public domain - https://commons.wikimedia.org/wiki/File:Flourdumplingsoup.jpg',
  },
  {
    'id': 'real_30',
    'asset': 'assets/aireal/real_30.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (كوباية قهوة بطبعة قديمة) بعدسة Shyamanta Baruah.',
    'credit': 'Shyamanta Baruah / Unsplash via Picsum #30',
  },
  {
    'id': 'real_42',
    'asset': 'assets/aireal/real_42.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (ترابيزة خشب في كافيه) بعدسة Luke Chesser.',
    'credit': 'Luke Chesser / Unsplash via Picsum #42',
  },
  {
    'id': 'real_43',
    'asset': 'assets/aireal/real_43.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (كوبري مدينة بالأبيض والأسود) بعدسة Oleg Chursin.',
    'credit': 'Oleg Chursin / Unsplash via Picsum #43',
  },
  {
    'id': 'real_28',
    'asset': 'assets/aireal/real_28.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (جدول ميه في غابة) بعدسة Jerry Adney.',
    'credit': 'Jerry Adney / Unsplash via Picsum #28',
  },
  {
    'id': 'real_29',
    'asset': 'assets/aireal/real_29.jpg',
    'isAI': false,
    'explain': 'حقيقية! صورة فوتوغرافية حقيقية (جبال متلجة) بعدسة Go Wild.',
    'credit': 'Go Wild / Unsplash via Picsum #29',
  },
  {
    'id': 'real_17',
    'asset': 'assets/aireal/real_17.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (مسار في حديقة) بعدسة Paul Jarvis.',
    'credit': 'Paul Jarvis / Unsplash via Picsum #17',
  },
  {
    'id': 'real_21',
    'asset': 'assets/aireal/real_21.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (جزمة بكعب أبيض) بعدسة Alejandro Escamilla.',
    'credit': 'Alejandro Escamilla / Unsplash via Picsum #21',
  },
  {
    'id': 'real_24',
    'asset': 'assets/aireal/real_24.jpg',
    'isAI': false,
    'explain':
        'حقيقية! صورة فوتوغرافية حقيقية (كتاب مفتوح) بعدسة Alejandro Escamilla.',
    'credit': 'Alejandro Escamilla / Unsplash via Picsum #24',
  },
];
