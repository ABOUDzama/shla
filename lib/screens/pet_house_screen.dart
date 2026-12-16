import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../mascot/dressed_mascot.dart';
import '../mascot/farfoush_rig.dart';
import '../services/pet_house_service.dart';
import '../services/pet_shop_service.dart';
import '../services/pet_sfx.dart';
import '../services/pet_voice_service.dart';
import '../services/pet_messages_service.dart';
import '../services/pet_wallet_service.dart';
import '../widgets/pet_coin_pill.dart';
import 'pet_messages_screen.dart';
import 'pet_games_screen.dart';
import 'pet_shop_screen.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';

/// بيت الحيوان — نسخة شِلَّة من بيت Talking Tom.
///
/// المرجع (My Talking Tom، Outfit7 ٢٠١٣) فيه أربع أوض و«احتياجات» بتقل
/// بالوقت: الصالة للعب والتنغيز، المطبخ للأكل، الحمام للدش والتواليت، وأوضة
/// النوم للنور اللي بيتطفي فينام. كل حاجة في الشاشة دي متاخدة من المرجع:
/// الأوض الأربع، إن الحاجة تبقى مستعجلة عند ٣٠٪، والنور هو اللي بينوّمه.
///
/// كل حيوان بيشتغل هنا من غير تعديل: الشاشة بترسم `FarfoushRig.skin` اللي
/// اللاعب مختاره، والردود المرسومة بتتقرا من مجلد `reactions` بتاع نفس
/// الحيوان، ولو مش موجودة بترجع لفريماته العادية.
/// أرت الأوض المرسوم. اللي مش هنا بيترسم بالكود لحد ما أرتّه يخلص.
const Map<PetRoom, String> _roomArt = <PetRoom, String>{
  PetRoom.living: 'assets/pet_house/room_living.webp',
  PetRoom.kitchen: 'assets/pet_house/room_kitchen.webp',
  PetRoom.bathroom: 'assets/pet_house/room_bathroom.webp',
  PetRoom.bedroom: 'assets/pet_house/room_bedroom.webp',
};

class PetHouseScreen extends StatefulWidget {
  const PetHouseScreen({
    super.key,
    this.initialRoom,
    this.initialReaction,
    this.initialLightsOff,
    this.initialFood,
    this.initialTalking = false,
    this.autoEatFood,
    this.initialNeeds,
    this.initialWet = false,
  });

  /// للتصوير: نفتح الشاشة على غرفة/رد معيّن بدل ما نضرب لمسات.
  final PetRoom? initialRoom;
  final String? initialReaction;
  final bool? initialLightsOff;

  /// للتصوير بس: أكل مرمي على الأرض جاهز للسحب.
  final String? initialFood;

  /// للتصوير بس: يبدأ بيفتح بقّه كأنه بيتكلم.
  final bool initialTalking;

  /// للهارنس بس: يبدأ اللقمة لوحده بعد ثانية ونص، عشان نصور لحظة العض.
  final String? autoEatFood;

  /// للتصوير بس: أرقام احتياجات معروفة، زي 'hunger:4,joy:80'.
  final String? initialNeeds;

  /// فتح الشاشة وهو مبلول (للقطات)، عشان أنيميشن التنشيف يتصوّر من غير دش.
  final bool initialWet;

  @override
  State<PetHouseScreen> createState() => _PetHouseScreenState();
}

class _PetHouseScreenState extends State<PetHouseScreen>
    with TickerProviderStateMixin {
  late PetRoom _room = widget.initialRoom ?? PetRoom.living;

  /// الرد المرسوم اللي بيتعرض دلوقتي، وnull معناه إنه واقف عادي.
  String? _reaction;
  Timer? _reactionTimer;

  /// الرد اللي اتفتحت بيه الشاشة للتصوير بيفضل ثابت (مش بيتشال بعد ثانية).
  bool _frozenReaction = false;

  /// النور مطفّي في أوضة النوم.
  bool _lightsOff = false;

  /// مؤقت رسايل فرفوش.
  Timer? _messagesTimer;

  /// الدش شغال (فقاقيع).
  bool _shower = false;
  Timer? _showerTimer;

  /// مبلول من الدش: بينشف باللمس، والتنشيف هو اللي بيرفع النظافة.
  bool _wet = false;

  /// التنشيف أنيميشن: ينفّش جسمه → ينفض → القطرات تطير → الريش يرجع.
  bool _drying = false;
  late final AnimationController _dryCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );

  /// اللقمة وهي داخلة البق: الأكل بيسيب الأرض ويطير لبق فرفوش.
  late final AnimationController _biteCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  PetFood? _biting;

  /// بيتحرك صباع اللاعب على جسمه: تنغيز.
  double _petStroke = 0;

  /// الأكل اللي على الأرض في المطبخ، مستني اللاعب يسحبه لبق فرفوش.
  PetFood? _food;

  /// باب التلاجة مفتوح: الأكل جوه والسحب بيبدأ من التلاجة نفسها.
  bool _fridgeOpen = false;

  /// بيسجل صوت اللاعب دلوقتي.
  bool _recording = false;

  /// الغطا اتشال من السرير ومستني يتغطى بيه.
  bool _blanketOut = false;

  /// بيسجل دلوقتي من الاستماع المستمر (مش من زرار).
  bool _listening = false;

  /// نايم جوه السرير (الغطا اتسحب عليه) مش على السجادة.
  bool _inBed = false;

  /// مكان فرفوش وهو نايم على المرتبة، وغطاه اللي بيفضل عليه.
  static const Offset _bedOffset = Offset(79, -115);

  /// اللاعب رفض إذن المايك، فبقى فيه زرار بديل.
  bool _micDenied = false;

  /// بيكلّم بصوت اللاعب: البق بيتفتح ويقفل والراس بتتحرك.
  bool _talking = false;
  Timer? _talkTimer;
  double _talkTilt = 0;
  int _dotTick = 0;

  /// إزاحة فرفوش وهو بيهرب من الضرب.
  double _escapeX = 0;

  /// عدد الضربات المتتالية، وبعدها يزعل ويقف يستقبل.
  int _hits = 0;
  DateTime _lastHit = DateTime.fromMillisecondsSinceEpoch(0);
  bool _sulking = false;

  Timer? _ticker;


  @override
  void initState() {
    super.initState();
    // صور الغرف (والنسخ الليلية/التلاجة المفتوحة) بتتحمّل أول مرة تظهر،
    // فكانت بتلمع فاضية لحظة عند فتح التلاجة أو إطفاء النور. بنحمّلها كلها
    // مرة واحدة مع فتح البيت.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final a in <String>[
        ..._roomArt.values,
        'assets/pet_house/room_bedroom_sleep.webp',
        'assets/pet_house/room_kitchen_open.webp',
      ]) {
        precacheImage(AssetImage(a), context);
      }
    });
    final f = widget.initialFood;
    if (f != null) _food = PetFood.byId(f);
    _wet = widget.initialWet;
    final seed = widget.initialNeeds;
    if (seed != null && seed.isNotEmpty) {
      final n = PetNeeds();
      for (final part in seed.split(',')) {
        final kv = part.split(':');
        if (kv.length != 2) continue;
        final v = double.tryParse(kv[1]);
        if (v == null) continue;
        switch (kv[0].trim()) {
          case 'hunger':
            n.hunger = v;
          case 'energy':
            n.energy = v;
          case 'joy':
            n.joy = v;
          case 'hygiene':
            n.hygiene = v;
        }
      }
      PetHouseService.seed(n);
    }
    final autoEat = widget.autoEatFood;
    if (autoEat != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final f = PetFood.byId(autoEat);
        if (mounted && f != null) _eatFood(f);
      });
    }
    if (widget.initialTalking) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startTalking();
      });
    }
    final r = widget.initialReaction;
    if (r != null) {
      _reaction = r;
      _frozenReaction = true;
      if (widget.initialLightsOff == null) _lightsOff = r == 'sleep';
    }
    PetHouseService.ensureLoaded().then((_) {
      if (!mounted) return;
      setState(() {
        _lightsOff = widget.initialLightsOff ?? PetHouseService.sleeping.value;
        // لو الشاشة اتفتحت وهو نايم، يبان على السرير مش على السجادة.
        _inBed = _lightsOff;
      });
    });
    // رسايل فرفوش: كل دقيقة نشوف لو حاجة نزلت تحت ٣٠٪ فنبعت رسالة وإشعار.
    PetMessagesService.ensureLoaded();
    // عملة الشلة ومحل فرفوش، وعلامات الجسم اللي اللبس بيتظبط عليها.
    PetWalletService.init();
    PetShopService.init();
    Landmarks.preload(FarfoushRig.skin);
    WornArt.preload();
    _messagesTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      PetMessagesService.tick(PetHouseService.needs.value);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PetMessagesService.tick(PetHouseService.needs.value);
    });
    // فريمات الردود بتتحمّل مقدماً، عشان أول نقرة تطلع فورية.
    FarfoushRig.preloadReactions(context, const <String>[
      'tickle',
      'laugh',
      'angry',
      'sleep',
      'eat',
      'sad',
      'mouthopen',
      'chew',
      'hurt',
      'wet',
    ]);
    // استماع مستمر زي توم: بيفضل سامع، وأول ما يسكت اللاعب بيردّد اللي قاله.
    WidgetsBinding.instance.addPostFrameCallback((_) => _listenLoop());
    // الاحتياجات بتقل وهي مفتوحة، زي ما بتقل وهي مقفولة.
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      PetHouseService.tick();
      if (!mounted) return;
      setState(() {});
      // العواقب: لو حاجة فضلت ناقصة بيفضل مضايق، ولو بقى تعبان بيفضل زعلان.
      if (_lightsOff || _talking || _recording || _shower || _food != null) {
        return;
      }
      if (_reaction != null) return;
      if (PetHouseService.sick.value) {
        _react('sad', hold: const Duration(milliseconds: 2200));
        return;
      }
      switch (PetHouseService.urgent) {
        case PetNeed.hunger:
        case PetNeed.energy:
          _react('sad', hold: const Duration(milliseconds: 1800));
        case PetNeed.hygiene:
          _react('angry', hold: const Duration(milliseconds: 1600));
        case PetNeed.joy:
          _react('sad', hold: const Duration(milliseconds: 1400));
        case null:
          break;
      }
    });
  }

  @override
  void dispose() {
    // التايمرات الأول: أي حاجة بعد كده ممكن ترمي (بلجنات صوت مثلًا)،
    // ومش عايزين تايمر يفضل شغال بعد ما الشاشة تقفل.
    _messagesTimer?.cancel();
    _talkTimer?.cancel();
    _reactionTimer?.cancel();
    _showerTimer?.cancel();
    _ticker?.cancel();
    PetSfx.waterStop();
    PetVoiceService.dispose();
    _dryCtrl.dispose();
    _biteCtrl.dispose();
    super.dispose();
  }

  /// رد مرسوم لفترة قصيرة، وبعدها يرجع للوقوف.
  void _react(String r, {Duration hold = const Duration(milliseconds: 1500)}) {
    // كل ردّ مرسوم ليه صوته: الردّ من غير صوت بيبقى ناقص.
    switch (r) {
      case 'laugh':
        PetSfx.laugh();
      case 'sad':
        PetSfx.sad();
      case 'tickle':
        PetSfx.chirp();
    }
    _reactionTimer?.cancel();
    _frozenReaction = false;
    setState(() => _reaction = r);
    _reactionTimer = Timer(hold, () {
      if (!mounted || _frozenReaction) return;
      setState(() => _reaction = null);
    });
  }

  void _go(PetRoom r) {
    if (_room == r) return;
    PetSfx.steps();
    PetSfx.waterStop();
    // وقفة قصيرة: أول ما يغيّر أوضة، الاستماع والتشغيل بيقفوا.
    PetVoiceService.stopAutoListen();
    PetVoiceService.stopPlayback();
    _stopTalking();
    if (_listening) setState(() => _listening = false);
    setState(() {
      _room = r;
      _reaction = null;
      _shower = false;
      _inBed = false;
    });
    _reactionTimer?.cancel();
  }

  // ---- الكلام: بيسجل صوت اللاعب ويرجّعه بصوت أعلى ----

  /// الاستماع المستمر: بيفضل سامع طول ما إحنا في البيت، وبعد كل رد بيرجع يسمع.
  Future<void> _listenLoop() async {
    if (!mounted || _listening || _talking) return;
    final ok = await PetVoiceService.startAutoListen(
      onSpeechStart: () {
        if (mounted) setState(() => _listening = true);
      },
      onRecorded: (path) async {
        if (!mounted) return;
        setState(() => _listening = false);
        if (path == null) {
          _listenLoop();
          return;
        }
        _startTalking();
        final d = await PetVoiceService.playBack(semitones: 5);
        final hold = d == null || d.inMilliseconds < 300
            ? const Duration(milliseconds: 1200)
            : d;
        await Future<void>.delayed(hold);
        if (!mounted) return;
        _stopTalking();
        _listenLoop();
      },
    );
    if (!mounted) return;
    if (!ok) setState(() => _micDenied = true);
  }

  /// نقرة على المايك: أول مرة تسجيل، تاني مرة بيشغّل اللي اتسجل بصوت أعلى.
  Future<void> _talk() async {
    if (_recording) {
      final path = await PetVoiceService.stop();
      if (!mounted) return;
      setState(() => _recording = false);
      if (path == null) return;
      _startTalking();
      final d = await PetVoiceService.playBack(semitones: 5);
      if (!mounted) return;
      // سيب بقّه بيفتح وقفل لحد ما التسجيل يخلص.
      final hold = d == null || d.inMilliseconds < 300
          ? const Duration(milliseconds: 1200)
          : d;
      Timer(hold, () {
        if (!mounted) return;
        _stopTalking();
      });
      return;
    }
    var ok = false;
    try {
      ok = await PetVoiceService.start();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('محتاج إذن المايك عشان يسمعك')),
      );
      return;
    }
    setState(() => _recording = true);
  }

  void _startTalking() {
    _reactionTimer?.cancel();
    _talkTimer?.cancel();
    setState(() {
      _talking = true;
      _reaction = 'mouthopen';
    });
    var open = true;
    _talkTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (!mounted) return;
      open = !open;
      setState(() {
        _reaction = open ? 'mouthopen' : null;
        _talkTilt = open ? 0.035 : -0.035;
        _dotTick++;
      });
    });
  }

  void _stopTalking() {
    _talkTimer?.cancel();
    if (!_talking) return;
    setState(() {
      _talking = false;
      _talkTilt = 0;
      if (_reaction == 'mouthopen') _reaction = null;
    });
  }

  // ---- الصالة: لمس وتنغيز ----

  /// لمسة على جسمه: بينشّف لو مبلول، بيصحى لو نايم، وغير كده بيتدغدغ.
  /// لو رزّ عليه بسرعة تلات مرات بيفضل مضايق (زي المرجع).
  void _touchPet() {
    if (_lightsOff) return _wake();
    if (_wet) return _dry();
    final now = DateTime.now();
    if (now.difference(_lastHit) > const Duration(seconds: 7)) _hits = 0;
    _lastHit = now;
    _hits++;
    if (_hits >= 3) {
      _sulk();
      return;
    }
    PetHouseService.tickle();
    _react('laugh', hold: const Duration(milliseconds: 1200));
  }

  /// التنشيف: اللاعب بيدوس عليه وهو مبلول، فينفّش جسمه وينفض نفسه والقطرات
  /// تطير، وبعد ما الريش يرجع طبيعي النظافة بتزيد.
  void _dry() {
    if (_drying) return;
    PetSfx.dryWhoosh();
    setState(() => _drying = true);
    _dryCtrl.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _drying = false;
        _wet = false;
        _reaction = null;
      });
      PetHouseService.wash();
      PetWalletService.add(2);
      _react('laugh', hold: const Duration(milliseconds: 900));
    });
  }

  void _sulk() {
    _reactionTimer?.cancel();
    setState(() {
      _sulking = true;
      _escapeX = 0;
      _reaction = 'sad';
    });
    _reactionTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _sulking = false;
        _hits = 0;
        _reaction = null;
      });
    });
  }

  /// نقر الراس = ضربة. أول مرتين بيتوجّع ويبعد، والتالتة بيزعل ويقف.
  void _touchHead() {
    if (_lightsOff) return _wake();
    if (_sulking) return;
    final now = DateTime.now();
    if (now.difference(_lastHit) > const Duration(seconds: 7)) _hits = 0;
    _lastHit = now;
    _hits++;
    PetHouseService.poke();
    if (_hits >= 3) {
      _reactionTimer?.cancel();
      setState(() {
        _sulking = true;
        _escapeX = 0;
        _reaction = 'sad';
      });
      _reactionTimer = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        setState(() {
          _sulking = false;
          _hits = 0;
          _reaction = null;
        });
      });
      return;
    }
    setState(() => _escapeX = _escapeX > 0 ? -0.2 : 0.2);
    _react('hurt', hold: const Duration(milliseconds: 1300));
    Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() => _escapeX = 0);
    });
  }

  void _touchBelly() {
    if (_lightsOff) return _wake();
    if (_sulking) return;
    PetHouseService.poke();
    _react('laugh');
  }

  void _touchFeet() {
    if (_lightsOff) return _wake();
    if (_sulking) return;
    PetHouseService.tickle();
    _react('tickle');
  }

  void _petMove(double dx, double dy) {
    if (_lightsOff) return;
    _petStroke += math.sqrt(dx * dx + dy * dy);
    if (_petStroke < 90) return;
    _petStroke = 0;
    PetHouseService.pet();
    PetWalletService.add(1);
    _react('tickle', hold: const Duration(milliseconds: 900));
  }

  void _wake() {
    setState(() {
      _lightsOff = false;
      _inBed = false;
    });
    PetHouseService.setSleeping(false);
    _react('sad', hold: const Duration(milliseconds: 900));
  }

  // ---- المطبخ ----

  Future<void> _openFridge() async {
    final food = await showModalBottomSheet<PetFood>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _FridgeSheet(),
    );
    if (food == null || !mounted) return;
    // الأكل بيتحط على الأرض، واللاعب هو اللي بيسحبه لبق فرفوش.
    setState(() => _food = food);
  }

  /// اللاعب سحب الأكل لبقّه: البق يفتح، ياخد لقمة، يمضغ، وبعدها الجوع يقل.
  Future<void> _eatFood(PetFood food) async {
    _reactionTimer?.cancel();
    setState(() {
      _food = null;
      _fridgeOpen = false;
      _biting = food;
    });
    // اللقمة بتطير من الأرض لبقّه، وبعدها البق يفتح وياخدها.
    await _biteCtrl.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _biting = null;
      _reaction = 'mouthopen';
    });
    PetSfx.chirp();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    setState(() => _reaction = 'chew');
    PetSfx.chew();
    await Future<void>.delayed(const Duration(milliseconds: 950));
    if (!mounted) return;
    await PetHouseService.feed(food);
    if (!mounted) return;
    setState(() {});
    PetWalletService.add(3);
    _react('laugh', hold: const Duration(milliseconds: 700));
  }

  // ---- الحمام ----

  void _startShower() {
    setState(() {
      _shower = true;
      _wet = true;
    });
    PetSfx.waterStart();
    _react('wet', hold: const Duration(milliseconds: 2200));
    _showerTimer?.cancel();
    _showerTimer = Timer(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      PetSfx.waterStop();
      PetWalletService.add(4);
      setState(() => _shower = false);
    });
  }

  void _soap() {
    setState(() {
      _shower = true;
      _wet = true;
    });
    PetSfx.spray();
    _react('wet', hold: const Duration(milliseconds: 1600));
    _showerTimer?.cancel();
    _showerTimer = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      PetSfx.waterStop();
      setState(() => _shower = false);
    });
  }

  void _toilet() {
    PetHouseService.toilet();
    _react('sad', hold: const Duration(milliseconds: 1100));
  }

  // ---- أوضة النوم ----

  /// اللاعب سحب الغطا على فرفوش: بينام والطاقة بتزيد وهو نايم.
  Future<void> _tuckIn() async {
    setState(() {
      _blanketOut = false;
      _inBed = true;
      _lightsOff = true;
      _reaction = 'sleep';
    });
    _reactionTimer?.cancel();
    PetSfx.breathStart();
    await PetHouseService.setSleeping(true);
  }

  void _toggleLamp() {
    final off = !_lightsOff;
    setState(() {
      _lightsOff = off;
      // قفل النور بينوّمه على السرير كمان، مش على السجادة.
      _inBed = off;
    });
    PetHouseService.setSleeping(off);
    if (off) {
      // النور بيتطفي فينام — زي المرجع بالظبط.
      _reactionTimer?.cancel();
      setState(() => _reaction = 'sleep');
      PetSfx.breathStart();
    } else {
      PetSfx.breathStop();
      _react('sad', hold: const Duration(milliseconds: 900));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<PetNeeds>(
          valueListenable: PetHouseService.needs,
          builder: (context, needs, _) {
            return Column(
              children: <Widget>[
                _header(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Ds.gutter,
                    0,
                    Ds.gutter,
                    10,
                  ),
                  child: _NeedsStrip(needs: needs),
                ),
                Expanded(child: _stage(needs)),
                _roomTabs(),
                SizedBox(
                  height: 10 + MediaQuery.of(context).viewPadding.bottom,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, Ds.gutter, 6),
      child: Row(
        children: <Widget>[
          Semantics(
            button: true,
            label: 'رجوع',
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 42,
                height: 42,
                decoration: FlatDecor.card(radius: 14),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 22,
                  color: FlatColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'بيت فرفوش',
                  style: flatCairo(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                Text(
                  _hint(needs: PetHouseService.needs.value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: flatCairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: FlatColors.ink.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          // عملة الشلة: بتزيد قدام اللاعب بأنيميشن، ودوسها بيفتح المحل.
          PetCoinPill(
            compact: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PetShopScreen(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'محل الشلة',
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PetShopScreen(initialTab: 0),
                ),
              ),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 42,
                height: 42,
                decoration: FlatDecor.card(radius: 14),
                child: Icon(
                  Icons.storefront_rounded,
                  size: 21,
                  color: FlatColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // جرس الرسايل: بيفتح فيد رسايل فرفوش، وعليه عدد اللي لسه مقروءش.
          ValueListenableBuilder<List<PetMessage>>(
            valueListenable: PetMessagesService.messages,
            builder: (context, list, _) {
              final unread = list.where((m) => !m.read).length;
              return Semantics(
                button: true,
                label: unread > 0
                    ? 'رسايل فرفوش، $unread غير مقروء'
                    : 'رسايل فرفوش',
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PetMessagesScreen(),
                    ),
                  ),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: FlatDecor.card(radius: 14),
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.notifications_rounded,
                          size: 21,
                          color: FlatColors.ink,
                        ),
                        if (unread > 0)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              constraints: const BoxConstraints(minWidth: 15),
                              height: 15,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE53935),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// اللقمة وهي طايرة لبق فرفوش: بتصغر وبتلف شوية، وفي آخر الطريق بتطلع
  /// فتافيت صغيرة زي ما بيعضّها.
  Widget _flyingBite(PetFood food) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _biteCtrl,
        builder: (context, _) {
          final t = Curves.easeInCubic.transform(_biteCtrl.value);
          final align = Alignment(
            0.62 + (0.0 - 0.62) * t,
            0.62 + (-0.06 - 0.62) * t,
          );
          final scale = 1.0 - 0.86 * t;
          return Align(
            alignment: align,
            child: Transform.rotate(
              angle: 0.35 * t,
              child: Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: t > 0.9 ? (1 - (t - 0.9) / 0.1).clamp(0.0, 1.0) : 1.0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(food.emoji, style: const TextStyle(fontSize: 44)),
                      if (t > 0.65)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (var i = 0; i < 3; i++)
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD9A24A).withValues(
                                    alpha: 1 - (t - 0.65) / 0.35,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// سطر واحد بيقول المطلوب دلوقتي — المرجع بيعمل كده برضه: الحاجة المستعجلة
  /// بتوجّه اللاعب للغرفة الصح.
  String _hint({required PetNeeds needs}) {
    if (_listening) return '🎤 فرفوش بيسمعك… اتكلم وهو هيردّد';
    if (PetHouseService.sick.value) return '🤒 فرفوش تعبان — نضّفه وكّلّه';
    final urgent = needs.urgent;
    if (urgent != null)
      return '${urgent.emoji} ${urgent.label} — روح ${urgent.room.label}';
    if (_lightsOff) return 'نايم 😴 دوس عليه يصحى';
    return switch (_room) {
      PetRoom.living => 'دوس على راسه أو بطنه',
      PetRoom.kitchen => 'افتح التلاجة وكلّمه',
      PetRoom.bathroom => 'دش أو تواليت',
      PetRoom.bedroom => 'اقفل النور ينام',
    };
  }

  Widget _stage(PetNeeds needs) {
    final bg = _roomBackground(_room);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Ds.gutter),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Ds.rLg),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: FlatColors.border, width: 2),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // الغرف اللي ليها أرت مرسوم بتترسم بيه؛ اللي لسه بتترسم بالكود
              // لحد ما أرت كل واحدة يخلص.
              if (_roomArt[_room] != null)
                Image.asset(
                  // التلاجة مفتوحة ليها أرت تاني بنفس الكادر: الباب مفتوح
                  // والأكل جوه على الرفوف، مش كارت فوق الشاشة.
                  _room == PetRoom.bedroom && _inBed
                      // فرفوش نايم تحت اللحاف مرسوم جوه الصورة نفسها، مش
                      // طبقة كود فوق السبرايت.
                      ? 'assets/pet_house/room_bedroom_sleep.webp'
                      : _room == PetRoom.kitchen && _fridgeOpen
                      ? 'assets/pet_house/room_kitchen_open.webp'
                      : _roomArt[_room]!,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => CustomPaint(
                    painter: _RoomPainter(room: _room, dark: _lightsOff),
                  ),
                )
                    // الغرفة بتتنفّس: حركة تكبير بطيئة جدًا (٩ ثواني رايح
                    // وجاي) بتخلّي الصورة الثابتة تحس إنها حيّة من غير ما
                    // تلفت النظر.
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.022, 1.022),
                      duration: const Duration(seconds: 9),
                      curve: Curves.easeInOut,
                    )
              else
                CustomPaint(
                  painter: _RoomPainter(room: _room, dark: _lightsOff),
                ),
              // إضاءة الغرفة: ضوء دافي من فوق شمال + ظل خفيف على الأطراف،
              // عشان الأرت يبان متضوّي مش صورة مسطّحة.
              if (!_lightsOff)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.55, -0.75),
                          radius: 1.05,
                          colors: <Color>[
                            const Color(0x22FFE6B0),
                            const Color(0x00FFE6B0),
                            Colors.black.withValues(alpha: 0.10),
                          ],
                          stops: const <double>[0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              // تراب في الهوا: نقط صغيرة بتطلع لفوق ببطء، كل واحدة بسرعة
              // وتوقيت مختلف.
              if (!_lightsOff)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Stack(
                      children: <Widget>[
                        for (var i = 0; i < 7; i++)
                          Align(
                            alignment: Alignment(
                              -0.85 + i * 0.26,
                              0.55 - (i % 3) * 0.28,
                            ),
                            child: Container(
                              width: 5.0 + (i % 3) * 2,
                              height: 5.0 + (i % 3) * 2,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3D0)
                                    .withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                            )
                                .animate(
                                  onPlay: (c) => c.repeat(reverse: true),
                                  delay: Duration(milliseconds: 300 * i),
                                )
                                .moveY(
                                  begin: 0,
                                  end: -18 - (i % 4) * 7,
                                  duration: Duration(
                                      milliseconds: 2600 + i * 320),
                                  curve: Curves.easeInOut,
                                )
                                .fadeIn(duration: 900.ms),
                          ),
                      ],
                    ),
                  ),
                ),
              // لعبة الشلة السريعة: بتفتح من الصالة، وبتدي عملة تتصرف في المحل.
              if (_room == PetRoom.living && !_lightsOff)
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Semantics(
                    button: true,
                    label: 'العب واكسب عملات',
                    child: GestureDetector(
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const PetGamesScreen(),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3D6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: const Color(0xFFF2C14E), width: 1.6),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.sports_esports_rounded,
                                size: 17, color: Color(0xFFB37B00)),
                            const SizedBox(width: 6),
                            Text(
                              'ألعاب واكسب',
                              style: flatCairo(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF7A5200),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_biting != null) _flyingBite(_biting!),
              if (_shower) const _Shower(),
              if (_shower) const _Bubbles(),
              // وهو متغطي بينام على السرير نفسه، مش على السجادة.
              Opacity(
                // وهو نايم في أوضة النوم، النايم مرسوم في الأرت، فالسبرايت
                // بيتخفي بس بيفضل في الشجرة عشان النقرة تصحّيه.
                opacity: _room == PetRoom.bedroom && _inBed ? 0.0 : 1.0,
                child: Align(
                  // السرير مكانه في أوضة النوم بس. في أي غرفة تانية بينام
                  // مكانه على الأرض (كان بيتزح لفوق في الركن كأنه طاير).
                  alignment: _inBed && _room == PetRoom.bedroom
                      ? const Alignment(0.60, -0.60)
                      : Alignment.center,
                  child: Transform.translate(
                    offset: _inBed && _room == PetRoom.bedroom
                        ? _bedOffset
                        : Offset.zero,
                    child: Transform.scale(
                      scale: _inBed && _room == PetRoom.bedroom
                          ? 0.62
                          : (_inBed ? 0.9 : 1.0),
                      alignment: Alignment.center,
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: <Widget>[
                          _pet(needs),
                          // الغطا بيفضل على فرفوش وهو نايم، إلا في أوضة
                          // النوم اللي الغطا فيها مرسوم جوه الأرت.
                          if (_inBed && _room != PetRoom.bedroom)
                            Positioned(
                              // الغطا كان عريض لدرجة إنه كان بيغطي فرفوش
                              // كله ويبان كارت أبيض. صغّرناه ينزل على نص
                              // جسمه ويسيب راسه وظهره باينين.
                              bottom: 26,
                              child: Transform.rotate(
                                angle: -0.05,
                                child: Container(
                                  width: 138,
                                  height: 46,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF2E3C4),
                                    borderRadius: BorderRadius.only(
                                      topLeft: Radius.circular(26),
                                      topRight: Radius.circular(15),
                                      bottomLeft: Radius.circular(30),
                                      bottomRight: Radius.circular(20),
                                    ),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: Color(0x33000000),
                                        blurRadius: 6,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      for (var i = 0; i < 3; i++)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 5,
                                            horizontal: 18,
                                          ),
                                          child: Container(
                                            height: 2,
                                            color: const Color(0x33A9895C),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // فقاعة الكلام: بتظهر وهو بيسجل أو بيتكلم.
              if (_talking || _recording)
                Align(
                  alignment: const Alignment(0.40, 0.10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: FlatColors.tileWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: FlatColors.border, width: 2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (_recording) ...<Widget>[
                          Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE53935),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'بيسمعك',
                            style: flatCairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: FlatColors.ink,
                            ),
                          ),
                        ] else
                          Text(
                            '•' * (1 + _dotTick % 3),
                            style: flatCairo(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: FlatColors.ink,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              // أوضة النوم: الغطا بيتسحب من على السرير على فرفوش فينام.
              if (_room == PetRoom.bedroom && !_lightsOff) ...<Widget>[
                Align(
                  alignment: const Alignment(0, 0.10),
                  child: DragTarget<int>(
                    onAcceptWithDetails: (_) => _tuckIn(),
                    builder: (context, cand, rej) {
                      final hot = cand.isNotEmpty;
                      return IgnorePointer(
                        ignoring: !hot,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          width: hot ? 240 : 200,
                          height: hot ? 210 : 180,
                          decoration: BoxDecoration(
                            color: hot
                                ? const Color(0x33A5D6A7)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(70),
                            border: Border.all(
                              color: hot
                                  ? const Color(0xFF4CAF50)
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Align(
                  alignment: const Alignment(0.74, 0.02),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Draggable<int>(
                        data: 1,
                        feedback: _blanketChip(58, lifted: true),
                        childWhenDragging: Opacity(
                          opacity: 0.3,
                          child: _blanketChip(40),
                        ),
                        child: _blanketChip(40),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: FlatColors.border,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          'اسحب الغطا عليه',
                          style: flatCairo(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              // التلاجة في المطبخ: الباب بيتفتح بالسحب، والأكل بيتسحب من جواها.
              if (_room == PetRoom.kitchen)
                LayoutBuilder(
                  builder: (context, box) {
                    final w = box.maxWidth, h = box.maxHeight;
                    return Stack(
                      children: <Widget>[
                        if (!_fridgeOpen)
                          Positioned(
                            left: w * 0.63,
                            top: h * 0.06,
                            width: w * 0.34,
                            height: h * 0.50,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _fridgeOpen = true),
                              onHorizontalDragUpdate: (d) {
                                if (d.delta.dx < -2) {
                                  setState(() => _fridgeOpen = true);
                                }
                              },
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: FlatColors.tileWhite.withValues(
                                      alpha: 0.92,
                                    ),
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: FlatColors.border,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.swipe_left_rounded,
                                        size: 13,
                                        color: FlatColors.ink,
                                      ),
                                      const SizedBox(width: 3),
                                      // الشيب ده جوه باب التلاجة اللي عرضه
                                      // ٣٤٪ من الشاشة، فالنص لازم يصغر مش
                                      // يطلع بره الحد (كان بيعمل overflow ٢٨px).
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'اسحب الباب',
                                            maxLines: 1,
                                            softWrap: false,
                                            style: flatCairo(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              color: FlatColors.ink,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // الباب المفتوح: نقرة على حرف الباب تقفله. المنطقة دي
                        // بتتحط قبل الأكل عشان الأكل يفضل فوقها وينسحب، مش
                        // العكس (كان الأكل مستخبي تحتها ومستحيل يتسحب منها).
                        if (_fridgeOpen)
                          Positioned(
                            right: 0,
                            top: h * 0.14,
                            width: w * 0.14,
                            height: h * 0.38,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _fridgeOpen = false),
                            ),
                          ),
                        if (_fridgeOpen)
                          // الأكل على رفوف التلاجة المفتوحة: بيتسحب من رفّه.
                          for (final e in <(PetFood, double)>[
                            (PetFood.all[0], -0.55),
                            (PetFood.all[1], -0.48),
                            (PetFood.all[2], -0.41),
                            (PetFood.all[3], -0.33),
                          ])
                            Align(
                              alignment: Alignment(0.80, e.$2),
                              child: Draggable<PetFood>(
                                data: e.$1,
                                feedback: _foodChip(e.$1, 56, lifted: true),
                                childWhenDragging: const SizedBox(
                                  width: 38,
                                  height: 38,
                                ),
                                child: _foodGhost(38),
                              ),
                            ),
                      ],
                    );
                  },
                ),
              // الأكل على الأرض في المطبخ: بيتسحب بالإيد لبق فرفوش.
              if (_room == PetRoom.kitchen && _food != null) ...<Widget>[
                Align(
                  alignment: const Alignment(0.62, 0.62),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Draggable<PetFood>(
                        data: _food,
                        feedback: _foodChip(_food!, 64, lifted: true),
                        childWhenDragging: Opacity(
                          opacity: 0.25,
                          child: _foodChip(_food!, 46),
                        ),
                        child: _foodChip(_food!, 46),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: FlatColors.border,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          'اسحبه لبقّه',
                          style: flatCairo(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              // بقّه: منطقة استقبال الأكل، موجودة طول ما إحنا في المطبخ.
              if (_room == PetRoom.kitchen)
                Align(
                  alignment: const Alignment(0, 0.26),
                  child: DragTarget<PetFood>(
                    onAcceptWithDetails: (d) => _eatFood(d.data),
                    builder: (context, cand, rej) {
                      final hot = cand.isNotEmpty;
                      // من غير السحب، المنطقة دي متسيب اللمس يوصل لفرفوش.
                      return IgnorePointer(
                        ignoring: !hot,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          width: hot ? 150 : 120,
                          height: hot ? 132 : 104,
                          decoration: BoxDecoration(
                            color: hot
                                ? const Color(0x33FFD54F)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(70),
                            border: Border.all(
                              color: hot
                                  ? const Color(0xFFFFB300)
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Positioned(left: 10, right: 10, top: 10, child: _roomAction()),
            ],
          ),
        ),
      ),
    );
  }

  Color _roomBackground(PetRoom r) => switch (r) {
    PetRoom.living => const Color(0xFFFFF1DC),
    PetRoom.kitchen => const Color(0xFFEAF6FF),
    PetRoom.bathroom => const Color(0xFFE4F7F3),
    PetRoom.bedroom => const Color(0xFFEEE9FF),
  };

  /// مستوى الوسخ على ريشه من النظافة: نضيف / شوية / كتير.
  int _dirtLevel(PetNeeds needs) =>
      needs.hygiene >= 65 ? 0 : (needs.hygiene >= 30 ? 1 : 2);

  Widget _pet(PetNeeds needs) {
    return LayoutBuilder(
      builder: (context, box) {
        // المكان اللي الحيوان بيقف فيه بيتحدد من أرت الغرفة: في الصالة
        // الطربيزة في النص، فبيقف على السجادة قصادها مش فوقها.
        const standing = true;
        final size = math.min(
          box.maxWidth * (standing ? 0.80 : 0.80),
          box.maxHeight * (standing ? 0.66 : 0.78),
        );
        Widget body = SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => _petMove(d.delta.dx, d.delta.dy),
                  onPanEnd: (_) => _petStroke = 0,
                  // اللبس بيتحط من جوه الريج نفسه، على مراسي الفريم اللي
                  // بيتحرك دلوقتي (وقفة/مشي/رد). قبل كده البيت كان بيرسم
                  // طبقة تانية على فريم الوقوف بس، فالهدوم كانت بتفلت من
                  // الجسم أول ما فرفوش يتحرك وتتقفل مرتين.
                  child: FarfoushRig(
                    size: size,
                    dirt: _dirtLevel(needs),
                    reaction: _lightsOff ? 'sleep' : (_wet ? 'wet' : _reaction),
                    idleMotion: _reaction == null && !_lightsOff,
                    blink: !_lightsOff,
                  ),
                ),
              ),
              // مناطق اللمس على الجسم: الراس فوق، البطن في النص، الرجلين تحت.
              // نفس تقسيم المرجع (نقر الراس/البطن/الرجلين لكل واحدة رد مختلف).
              Align(
                alignment: const Alignment(0, -0.62),
                child: _zone(0.46, 0.34, _touchPet),
              ),
              Align(
                alignment: const Alignment(0, 0.02),
                child: _zone(0.44, 0.34, _touchPet),
              ),
              Align(
                alignment: const Alignment(0, 0.74),
                child: _zone(0.5, 0.24, _touchPet),
              ),
              // قطرات الميّة اللي بتطير منه وهو بينفض جسمه بعد الدش.
              Positioned(
                left: -size * 0.35,
                top: -size * 0.35,
                width: size * 1.7,
                height: size * 1.7,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _dryCtrl,
                    builder: (context, _) => _drying
                        ? CustomPaint(
                            painter: _DryDropsPainter(t: _dryCtrl.value),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        );
        // النفخة والنفضة: الجسم بيكبر ويبان مدوّر، وبعدين يهتز بسرعة يمين
        // وشمال لحد ما الريش يرجع طبيعي.
        body = AnimatedBuilder(
          animation: _dryCtrl,
          builder: (context, child) {
            if (!_drying) return child!;
            final t = _dryCtrl.value;
            var sx = 1.0, sy = 1.0, rot = 0.0, dx = 0.0;
            if (t < 0.30) {
              final p = Curves.easeOutBack.transform(
                (t / 0.30).clamp(0.0, 1.0),
              );
              sx = 1 + 0.17 * p;
              sy = 1 + 0.10 * p;
            } else if (t < 0.80) {
              final p = (t - 0.30) / 0.50;
              final damp = 1 - 0.30 * p;
              final wob = math.sin(p * math.pi * 2 * 5.5);
              rot = 0.12 * wob * damp;
              dx = 5.5 * wob * damp;
              sx = 1.17 - 0.02 * wob;
              sy = 1.10 + 0.02 * wob;
            } else {
              final p = Curves.easeOut.transform(
                ((t - 0.80) / 0.20).clamp(0.0, 1.0),
              );
              sx = 1 + 0.17 * (1 - p);
              sy = 1 + 0.10 * (1 - p);
              rot = 0.03 * (1 - p);
            }
            return Transform.translate(
              offset: Offset(dx, 0),
              child: Transform.rotate(
                angle: rot,
                alignment: Alignment.bottomCenter,
                child: Transform.scale(
                  scaleX: sx,
                  scaleY: sy,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
              ),
            );
          },
          child: body,
        );
        return AnimatedAlign(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
          alignment: Alignment(_escapeX, standing ? 0.96 : 0.6),
          child: Padding(
            padding: EdgeInsets.only(bottom: box.maxHeight * 0.015),
            child: AnimatedRotation(
              duration: const Duration(milliseconds: 140),
              turns: _talkTilt,
              alignment: Alignment.bottomCenter,
              child: body,
            ),
          ),
        );
      },
    );
  }

  /// حلقة شفافة فوق الأكل المرسوم على رف التلاجة: اللاعب بيمسك الأكل اللي
  /// شايفه في الأرت، والحلقة بس بتقول إنه بيتسحب.
  Widget _foodGhost(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: FlatColors.tileWhite.withValues(alpha: 0.85),
          width: 2,
        ),
      ),
    );
  }

  /// الغطا: مربع قماش بلون السرير.
  Widget _blanketChip(double size, {bool lifted = false}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF3E6C8),
        borderRadius: BorderRadius.circular(size * 0.18),
        border: Border.all(color: const Color(0xFFB99A6B), width: 2),
        boxShadow: lifted
            ? const <BoxShadow>[
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: size * 0.7,
            height: 2,
            color: const Color(0xFFB99A6B),
          ),
          SizedBox(height: size * 0.16),
          Container(
            width: size * 0.7,
            height: 2,
            color: const Color(0xFFB99A6B),
          ),
        ],
      ),
    );
  }

  Widget _foodChip(PetFood f, double size, {bool lifted = false}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        shape: BoxShape.circle,
        border: Border.all(color: FlatColors.border, width: 2),
        boxShadow: lifted
            ? const <BoxShadow>[
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Text(f.emoji, style: TextStyle(fontSize: size * 0.52)),
    );
  }

  Widget _zone(double w, double h, VoidCallback onTap) {
    return FractionallySizedBox(
      widthFactor: w,
      heightFactor: h,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: const SizedBox.expand(),
      ),
    );
  }

  /// أزرار الغرفة: التلاجة، الدش والتواليت، النور. المرجع بيحط فعل الغرفة
  /// على الأثاث نفسه (التلاجة، اللمبة، الدش)، وهنا على زرار شكله واضح.
  Widget _roomAction() {
    final actions = <(String, IconData, VoidCallback)>[
      // زرار المايك بيظهر بس لو اللاعب رفض الإذن؛ غير كده الاستماع شغال لوحده.
      if (_room == PetRoom.living && _micDenied)
        ('سمّح المايك', Icons.mic_rounded, _listenLoop),

      if (_room == PetRoom.bathroom) ...<(String, IconData, VoidCallback)>[
        ('دش', Icons.shower_rounded, _startShower),
        ('صابون', Icons.soap_rounded, _soap),
        ('تواليت', Icons.wc_rounded, _toilet),
      ],
      if (_room == PetRoom.bedroom)
        (
          _lightsOff ? 'نوّر' : 'اقفل النور',
          _lightsOff
              ? Icons.lightbulb_rounded
              : Icons.lightbulb_outline_rounded,
          _toggleLamp,
        ),
    ];
    // الزرار بيقف جنب الحاجة اللي بيعملها: التلاجة على اليمين في المطبخ،
    // والبانيو على اليمين في الحمام، واللمبة على الشمال في أوضة النوم.
    final align = switch (_room) {
      PetRoom.kitchen || PetRoom.bathroom => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    return Align(
      alignment: align,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final a in actions)
            GestureDetector(
              onTap: a.$3,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(Ds.rPill),
                  border: Border.all(color: FlatColors.border, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(a.$2, size: 16, color: FlatColors.ink),
                    const SizedBox(width: 5),
                    Text(
                      a.$1,
                      style: flatCairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _roomTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Ds.gutter, 10, Ds.gutter, 0),
      child: Row(
        children: <Widget>[
          for (final r in PetRoom.values) ...<Widget>[
            Expanded(
              child: GestureDetector(
                onTap: () => _go(r),
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  selected: _room == r,
                  label: r.label,
                  child: Container(
                    height: 58,
                    decoration: BoxDecoration(
                      color: _room == r
                          ? FlatColors.accent
                          : FlatColors.tileWhite,
                      borderRadius: BorderRadius.circular(Ds.rMd),
                      border: Border(
                        bottom: BorderSide(
                          color: _room == r
                              ? FlatColors.border
                              : FlatColors.border.withValues(alpha: 0.5),
                          width: _room == r ? 2 : 5,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(r.emoji, style: const TextStyle(fontSize: 18)),
                        Text(
                          r.label,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: flatCairo(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: _room == r
                                ? FlatDecor.textOn(FlatColors.accent)
                                : FlatColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (r != PetRoom.values.last) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// شريط الاحتياجات الأربعة فوق: كل واحدة اسمها وأيقونتها وقد إيه فاضل.
class _NeedsStrip extends StatelessWidget {
  const _NeedsStrip({required this.needs});

  final PetNeeds needs;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final n in PetNeed.values) ...<Widget>[
          Expanded(child: _bar(n, needs.valueOf(n))),
          if (n != PetNeed.values.last) const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _bar(PetNeed n, double v) {
    final low = v <= 30;
    final color = low
        ? const Color(0xFFE4572E)
        : v <= 60
        ? const Color(0xFFE9A93B)
        : FlatColors.mintDark;
    return Semantics(
      label: '${n.label} ${v.round()}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 5, 7, 6),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(Ds.rSm),
          border: Border.all(
            color: low ? color : FlatColors.border,
            width: low ? 2 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(n.emoji, style: const TextStyle(fontSize: 11)),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    n.label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: flatCairo(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: (v / 100).clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOut,
                builder: (context, val, _) => LinearProgressIndicator(
                  value: val,
                  minHeight: 5,
                  backgroundColor: FlatColors.bg2,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تلاجة المطبخ: أنواع الأكل. المرجع بيخلي الأكل بيتشرى من التلاجة، وهنا
/// مجاني ومفتوح — مفيش شراء ولا عملات في التطبيق.
class _FridgeSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'التلاجة',
            style: flatCairo(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (final f in PetFood.all) ...<Widget>[
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(f),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: FlatColors.bg2,
                        borderRadius: BorderRadius.circular(Ds.rMd),
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      child: Column(
                        children: <Widget>[
                          Text(f.emoji, style: const TextStyle(fontSize: 26)),
                          const SizedBox(height: 4),
                          Text(
                            f.name,
                            style: flatCairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: FlatColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (f != PetFood.all.last) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// فقاقيع الدش.
class _Bubbles extends StatefulWidget {
  const _Bubbles();

  @override
  State<_Bubbles> createState() => _BubblesState();
}

class _BubblesState extends State<_Bubbles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _BubblePainter(_c.value)),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.72 * (1 - t * 0.6));
    // الفقاقيع حوالين جسمه بس: في نطاق ضيق في نص الكادر تحت.
    final cx = size.width * 0.5;
    final rx = size.width * 0.20;
    for (var i = 0; i < 14; i++) {
      final seed = math.Random(i * 7 + 3);
      final x = cx + (seed.nextDouble() - 0.5) * 2 * rx;
      final r = 3 + seed.nextDouble() * 6;
      final y = size.height * (1 - t) * (0.52 + seed.nextDouble() * 0.36);
      canvas.drawCircle(Offset(x, y), r, p);
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.t != t;
}

/// الدش: مية بتنزل من فوق على فرفوش فعلاً (خطوط ونقط بتقع)، مع الفقاقيع.
class _Shower extends StatefulWidget {
  const _Shower();

  @override
  State<_Shower> createState() => _ShowerState();
}

class _ShowerState extends State<_Shower> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _WaterPainter(_c.value)),
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  _WaterPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // عمود المية من الشاور هيد (يمين فوق) لحد راس فرفوش (نص الكادر).
    final top = Offset(size.width * 0.78, size.height * 0.10);
    final bottom = Offset(size.width * 0.5, size.height * 0.66);
    final thin = Paint()
      ..color = const Color(0xFF7FD8F7).withValues(alpha: 0.35)
      ..strokeWidth = 2;
    canvas.drawLine(top, bottom, thin);
    final drop = Paint()
      ..color = const Color(0xFF9BE4FF).withValues(alpha: 0.85);
    for (var i = 0; i < 26; i++) {
      final seed = math.Random(i * 13 + 5);
      final spread = (seed.nextDouble() - 0.5) * size.width * 0.30;
      final phase = (t + seed.nextDouble()) % 1.0;
      final y = size.height * (0.10 + phase * 0.58);
      final x = size.width * (0.78 - phase * 0.28) + spread * phase;
      final len = 8 + seed.nextDouble() * 10;
      canvas.drawLine(
        Offset(x, y),
        Offset(x - 1, y + len),
        drop..strokeWidth = 1.6 + seed.nextDouble(),
      );
      if (y > size.height * 0.55) {
        canvas.drawCircle(
          Offset(x, size.height * 0.66 + (y - size.height * 0.55) * 0.2),
          1.6,
          drop,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_WaterPainter old) => old.t != t;
}

/// رسم الغرفة: حيطة وأرضية وأثاث بسيط بلون الغرفة، والنور بيتطفي في أوضة
/// النوم. مش أرت مرسوم زي المرجع — دي نسخة الشكل الأولى.
class _RoomPainter extends CustomPainter {
  _RoomPainter({required this.room, required this.dark});

  final PetRoom room;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final floorY = h * 0.74;
    final wall = Paint()..color = dark ? const Color(0xFF2A2340) : _wall(room);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, floorY), wall);
    // ورق حيطة: خطوط رفيعة
    final stripe = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.035)
      ..strokeWidth = 2;
    for (var x = 14.0; x < w; x += 26) {
      canvas.drawLine(Offset(x, 0), Offset(x, floorY), stripe);
    }
    // أرضية
    final floor = Paint()
      ..color = dark ? const Color(0xFF1D1830) : _floor(room);
    canvas.drawRect(Rect.fromLTWH(0, floorY, w, h - floorY), floor);
    final skirt = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.12)
      ..strokeWidth = 3;
    canvas.drawLine(Offset(0, floorY), Offset(w, floorY), skirt);

    final ink = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF2A2438)).withValues(
        alpha: dark ? 0.35 : 0.45,
      );
    // الأثاث بلون الغرفة نفسها، مش أبيض: الأبيض على حيطة فاتحة كان بيبان
    // كمربع فاضي.
    final fill = Paint()
      ..color = dark ? const Color(0xFF3A3152) : _furniture(room);

    switch (room) {
      case PetRoom.living:
        // كنبة على الشمال، سجادة، طبلية صغيرة
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.03, floorY - h * 0.20, w * 0.26, h * 0.20),
            const Radius.circular(14),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.03, floorY - h * 0.20, w * 0.26, h * 0.20),
            const Radius.circular(14),
          ),
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        ink.style = PaintingStyle.fill;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * 0.5, floorY + (h - floorY) * 0.45),
            width: w * 0.62,
            height: (h - floorY) * 0.8,
          ),
          Paint()
            ..color = (dark ? Colors.white : Colors.black).withValues(
              alpha: 0.06,
            ),
        );
      case PetRoom.kitchen:
        // رف والتلاجة على اليمين
        canvas.drawRect(
          Rect.fromLTWH(0, floorY - h * 0.10, w * 0.42, h * 0.10),
          fill,
        );
        canvas.drawLine(
          Offset(0, floorY - h * 0.10),
          Offset(w * 0.42, floorY - h * 0.10),
          ink,
        );
        final fr = Rect.fromLTWH(
          w * 0.78,
          floorY - h * 0.40,
          w * 0.19,
          h * 0.40,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(fr, const Radius.circular(8)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(fr, const Radius.circular(8)),
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        ink.style = PaintingStyle.fill;
        canvas.drawLine(
          Offset(fr.left, fr.top + fr.height * 0.38),
          Offset(fr.right, fr.top + fr.height * 0.38),
          ink,
        );
      case PetRoom.bathroom:
        // سيراميك + بانيو
        final tile = Paint()
          ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.06)
          ..strokeWidth = 2;
        for (var y = 0.0; y < floorY; y += 34) {
          canvas.drawLine(Offset(0, y), Offset(w, y), tile);
        }
        final bath = Rect.fromLTWH(
          w * 0.06,
          floorY - h * 0.16,
          w * 0.36,
          h * 0.16,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bath, const Radius.circular(12)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bath, const Radius.circular(12)),
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        ink.style = PaintingStyle.fill;
      case PetRoom.bedroom:
        // سرير + نور
        final bed = Rect.fromLTWH(
          w * 0.04,
          floorY - h * 0.15,
          w * 0.40,
          h * 0.15,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bed, const Radius.circular(10)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bed, const Radius.circular(10)),
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        ink.style = PaintingStyle.fill;
        final lampX = w * 0.86, lampY = floorY - h * 0.30;
        canvas.drawCircle(
          Offset(lampX, lampY),
          16,
          Paint()
            ..color = dark
                ? const Color(0xFF6C5CE7).withValues(alpha: 0.35)
                : const Color(0xFFFFD36E),
        );
        canvas.drawLine(Offset(lampX, lampY + 16), Offset(lampX, floorY), ink);
        if (dark) {
          // نجوم
          final star = Paint()..color = Colors.white.withValues(alpha: 0.75);
          for (var i = 0; i < 12; i++) {
            final seed = math.Random(i * 11 + 5);
            canvas.drawCircle(
              Offset(seed.nextDouble() * w, seed.nextDouble() * floorY * 0.8),
              1.6,
              star,
            );
          }
        }
    }
    if (dark) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..color = const Color(0xFF0B1020).withValues(alpha: 0.42),
      );
    }
  }

  Color _wall(PetRoom r) => switch (r) {
    PetRoom.living => const Color(0xFFFFE6C4),
    PetRoom.kitchen => const Color(0xFFD8EEFF),
    PetRoom.bathroom => const Color(0xFFCFF0E9),
    PetRoom.bedroom => const Color(0xFFDED6FF),
  };

  Color _furniture(PetRoom r) => switch (r) {
    PetRoom.living => const Color(0xFFD9A26A),
    PetRoom.kitchen => const Color(0xFFF3F7FB),
    PetRoom.bathroom => const Color(0xFFFFFFFF),
    PetRoom.bedroom => const Color(0xFFB9A8E8),
  };

  Color _floor(PetRoom r) => switch (r) {
    PetRoom.living => const Color(0xFFE9C79A),
    PetRoom.kitchen => const Color(0xFFBFD7E8),
    PetRoom.bathroom => const Color(0xFFAFD9D0),
    PetRoom.bedroom => const Color(0xFFC7BCE8),
  };

  @override
  bool shouldRepaint(_RoomPainter old) => old.room != room || old.dark != dark;
}

/// قطرات الميّة اللي بتطير من فرفوش وهو بينفض جسمه بعد الدش.
class _DryDropsPainter extends CustomPainter {
  _DryDropsPainter({required this.t});

  /// تقدّم أنيميشن التنشيف من ٠ لـ ١.
  final double t;

  static const double _start = 0.28;
  static const double _end = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (t < _start || t > _end) return;
    final p = ((t - _start) / (_end - _start)).clamp(0.0, 1.0);
    final rnd = math.Random(7);
    final center = Offset(size.width / 2, size.height * 0.56);
    for (var i = 0; i < 18; i++) {
      final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 2.9;
      final speed = 0.35 + rnd.nextDouble() * 0.75;
      final radius = 2.2 + rnd.nextDouble() * 3.2;
      final dist = p * speed * size.width * 0.52;
      final x = center.dx + math.cos(angle) * dist * 1.15;
      final y = center.dy + math.sin(angle) * dist + p * p * size.height * 0.14;
      final fade = (1 - p).clamp(0.0, 1.0);
      final drop = Paint()
        ..color = const Color(0xFF8FD4FF).withAlpha((0.9 * fade * 255).round());
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: radius * 2,
          height: radius * 2.6,
        ),
        drop,
      );
      final shine = Paint()
        ..color = Colors.white.withAlpha((0.75 * fade * 255).round());
      canvas.drawCircle(
        Offset(x - radius * 0.35, y - radius * 0.5),
        radius * 0.34,
        shine,
      );
    }
  }

  @override
  bool shouldRepaint(_DryDropsPainter old) => old.t != t;
}
