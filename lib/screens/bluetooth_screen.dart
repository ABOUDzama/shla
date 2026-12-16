import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/bottom_nav.dart';
import '../bluetooth/bt_permissions.dart';
import '../bluetooth/link_session.dart';
import '../bluetooth/link_transport.dart';
import '../bluetooth/nearby_transport.dart';
import '../bluetooth/xo_link_game.dart';
import '../bluetooth/blocade_engine.dart';
import '../bluetooth/link_engine.dart';
import '../bluetooth/link_game_controller.dart';
import '../bluetooth/ludo_engine.dart';
import '../bluetooth/never_have_engine.dart';
import '../bluetooth/password_engine.dart';
import '../games/shared/domino_link_engine.dart';
import '../bluetooth/bus_complete_engine.dart';
import '../bluetooth/checkers_link_engine.dart';
import '../bluetooth/connect4_link_engine.dart';
import '../bluetooth/ranking_engine.dart';
import '../bluetooth/would_rather_engine.dart';
import '../bluetooth/auction_engine.dart';
import '../bluetooth/bluff_engine.dart';
import '../bluetooth/first_letter_engine.dart';
import '../bluetooth/most_likely_engine.dart';
import '../bluetooth/secret_number_engine.dart';
import '../bluetooth/spy_engine.dart';
import '../bluetooth/travel_bag_engine.dart';
import '../bluetooth/truth_or_lie_engine.dart';
import '../bluetooth/word_chain_engine.dart';
import '../bluetooth/word_story_engine.dart';
import 'bluetooth_group_views.dart';
import 'bluetooth_domino_view.dart';
import 'bluetooth_domino_room.dart';
import 'bluetooth_game_views.dart';
import 'bluetooth_duel_views.dart';
import '../bluetooth/croc_engine.dart';
import '../bluetooth/gobblet_engine.dart';
import '../bluetooth/memory_engine.dart';
import '../bluetooth/penguins_engine.dart';
import '../bluetooth/seega_engine.dart';
import '../services/settings_service.dart';
import '../theme/flat_theme.dart';
import '../widgets/player_avatar.dart';

/// بلوتوث: play with a friend's phone, no internet. Stage 0: XO only.
class BluetoothScreen extends StatefulWidget {
  final bool embedded;
  final BtPlatform? platform; // test seam
  final LinkTransport Function()? transportFactory; // test seam
  const BluetoothScreen({
    super.key,
    this.embedded = false,
    this.platform,
    this.transportFactory,
  });

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

enum _Step { checking, blocked, choose, lobby, playing }

class _BluetoothScreenState extends State<BluetoothScreen>
    with WidgetsBindingObserver {
  _Step _step = _Step.checking;
  BtGate _gate = BtGate.ok;
  LinkSession? _session;
  XoLinkGame? _game;
  final Map<String, LinkGameController> _ctl = {};
  String _active = 'xo';
  Timer? _slowHint;
  bool _slow = false;

  late final BtPlatform _platform = widget.platform ?? RealBtPlatform();

  String get _myName {
    final n = SettingsService.userName.trim();
    return n.isEmpty ? 'لاعب' : n;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _runGate();
  }

  /// Scanning only runs while this screen is in front of the player: leaving
  /// the app stops discovery and advertising, coming back restarts them.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = _session;
    if (s == null) return;
    if (state == AppLifecycleState.resumed) {
      s.resumeScanning();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      s.pauseScanning();
    }
  }

  Future<void> _runGate() async {
    setState(() => _step = _Step.checking);
    final g = await BtPermissionFlow(_platform).check();
    if (!mounted) return;
    setState(() {
      _gate = g;
      _step = g == BtGate.ok ? _Step.choose : _Step.blocked;
    });
  }

  LinkSession _newSession() {
    _closeSession();
    final t = widget.transportFactory?.call() ?? NearbyTransport();
    final s = LinkSession(
      t,
      myName: _myName,
      myAvatar: SettingsService.userAvatar,
    );
    s.addListener(_onSession);
    _session = s;
    return s;
  }

  void _closeSession() {
    _slowHint?.cancel();
    _game?.dispose();
    _game = null;
    for (final c in _ctl.values) {
      c.dispose();
    }
    _ctl.clear();
    _session?.removeListener(_onSession);
    _session?.dispose();
    _session = null;
    _slow = false;
  }

  void _onSession() {
    final s = _session;
    if (s == null || !mounted) return;
    if (s.state == LinkState.ready && _game == null) {
      _game = XoLinkGame(s)
        ..addListener(() {
          if (mounted) {
            setState(() {
              _active = 'xo';
              _step = _Step.playing;
            });
          }
        });
      void reg<E extends LinkEngine>(E engine) {
        final c = LinkGameController<E>(s, engine);
        _ctl[engine.id] = c;
        c.addListener(() {
          if (mounted && c.started) {
            setState(() {
              _active = engine.id;
              _step = _Step.playing;
            });
          }
        });
      }

      reg(PasswordEngine());
      reg(NeverHaveEngine());
      reg(LudoEngine());
      reg(BlocadeEngine());
      reg(GobbletEngine());
      reg(SeegaEngine());
      reg(MemoryEngine());
      reg(CrocEngine());
      reg(PenguinsEngine());
      reg(DominoLinkEngine());
      reg(BusCompleteEngine());
      reg(RankingEngine());
      reg(WouldRatherEngine());
      reg(MostLikelyEngine());
      reg(WordStoryEngine());
      reg(WordChainEngine());
      reg(FirstLetterEngine());
      reg(BluffEngine());
      reg(SpyEngine());
      reg(TravelBagEngine());
      reg(TruthOrLieEngine());
      reg(AuctionEngine());
      reg(SecretNumberEngine());
      reg(Connect4LinkEngine());
      reg(CheckersLinkEngine());
    }
    setState(() {});
  }

  Future<void> _host() async {
    final s = _newSession();
    setState(() => _step = _Step.lobby);
    await s.host();
  }

  Future<void> _search() async {
    final s = _newSession();
    setState(() => _step = _Step.lobby);
    await s.search();
    _slowHint = Timer(const Duration(seconds: 15), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  void _backToChoose() {
    _session?.leave();
    _closeSession();
    setState(() => _step = _Step.choose);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Leaving the screen stops discovery and advertising for good.
    _session?.leave();
    _closeSession();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_step) {
      _Step.checking => const Center(child: CircularProgressIndicator()),
      _Step.blocked => _blocked(),
      _Step.choose => _choose(),
      _Step.lobby => _lobby(),
      _Step.playing => _playing(),
    };
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: widget.embedded ? ShlaBottomNav.reserve(context) : 0,
          ),
          child: body,
        ),
      ),
    );
  }

  Widget _card(
    IconData icon,
    String title,
    String sub,
    Color color,
    VoidCallback onTap, {
    Key? key,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Icon(icon, size: 32, color: Colors.white),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: FlatDecor.title(size: 20, color: Colors.white),
                  ),
                  Text(
                    sub,
                    style: FlatDecor.body(size: 13, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blocked() {
    final (emoji, title, msg) = switch (_gate) {
      BtGate.bluetoothOff => (
        Icons.bluetooth_disabled_rounded,
        'البلوتوث مقفول',
        'افتح البلوتوث من إعدادات الموبايل أو من شريط الإشعارات، وارجع داس «جرّب تاني».',
      ),
      BtGate.unsupported => (
        Icons.phonelink_erase_rounded,
        'مش متاح هنا',
        'اللعب بالبلوتوث شغال على موبايلات أندرويد بس.',
      ),
      BtGate.permanentlyDenied => (
        Icons.lock_outline_rounded,
        'الصلاحية مرفوضة',
        'اللعب بالبلوتوث محتاج صلاحية «الأجهزة القريبة». افتح إعدادات التطبيق وسمح بيها.',
      ),
      _ => (
        Icons.bluetooth_searching_rounded,
        'محتاجين صلاحية',
        'اللعب بالبلوتوث محتاج صلاحية «الأجهزة القريبة» عشان موبايلك يلاقي موبايل صاحبك. مفيش نت ولا موقع بيتبعت.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              shape: BoxShape.circle,
              border: Border.all(color: FlatColors.border, width: 2),
            ),
            child: Icon(emoji, size: 46, color: FlatColors.ink),
          ),
          const SizedBox(height: 12),
          Text(title, style: FlatDecor.title(size: 22)),
          const SizedBox(height: 8),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: FlatDecor.body(size: 15),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('bt_retry'),
            onPressed: _runGate,
            child: Text(
              'جرّب تاني',
              style: FlatDecor.title(size: 16, color: Colors.white),
            ),
          ),
          if (_gate == BtGate.permanentlyDenied)
            TextButton(
              key: const Key('bt_settings'),
              onPressed: _platform.openAppSettings,
              child: Text(
                'افتح إعدادات التطبيق',
                style: FlatDecor.title(size: 15, color: FlatColors.ink),
              ),
            ),
        ],
      ),
    );
  }

  /// ٢١ rather than 21: the rest of the screen counts in Arabic numerals.
  static String _arabicNum(int n) =>
      '$n'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();

  /// The games the Bluetooth section can play, with the same covers the
  /// home grid uses.
  static const List<(String, String, String)> _catalogue = [
    ('xo', 'XO', 'assets/tiles/xo.webp'),
    ('password', 'كلمة السر', 'assets/tiles/password.webp'),
    ('never_have_i', 'أنا عمري ما', 'assets/tiles/never_have_i.webp'),
    ('ludo', 'لودو', 'assets/tiles/ludo.webp'),
    ('blocade', 'بلوكيد', 'assets/tiles/blocade.webp'),
    ('gobblet', 'جوبلت', 'assets/tiles/goblet.webp'),
    ('seega', 'السيجة', 'assets/tiles/seega.webp'),
    ('memory', 'ذاكرة الشلة', 'assets/tiles/memory.webp'),
    ('croc', 'تمساح الشلة', 'assets/tiles/crocodile.webp'),
    ('penguins', 'حرب البطاريق', 'assets/tiles/penguins.webp'),
    ('domino', 'دومينو', 'assets/tiles/domino.webp'),
    ('bus_complete', 'أتوبيس كومبليت', 'assets/tiles/bus.webp'),
    ('ranking', 'تحدي الترتيب', 'assets/tiles/ranking.webp'),
    ('would_rather', 'لو خيروك', 'assets/tiles/would_rather.webp'),
    ('most_likely', 'مين فينا؟', 'assets/tiles/most_likely.webp'),
    ('word_story', 'كلمة بكلمة', 'assets/tiles/story.webp'),
    ('word_chain', 'سلسلة الكلمات', 'assets/tiles/word_chain.webp'),
    ('first_letter', 'أول حرف', 'assets/tiles/first_letter.webp'),
    ('bluff', 'الخدعة', 'assets/tiles/truth_lie.webp'),
    ('spy', 'الجاسوس', 'assets/tiles/spy.webp'),
    ('travel_bag', 'شنطة السفر', 'assets/tiles/travel_bag.webp'),
    ('truth_or_lie', 'حقيقة أو هبد', 'assets/tiles/truth_cap.webp'),
    ('auction', 'المزاد', 'assets/tiles/cup.webp'),
    ('secret_number', 'الرقم السري', 'assets/tiles/questions.webp'),
    ('connect4', 'أربعة في صف', 'assets/tiles/connect4.webp'),
    ('checkers', 'الضامة', 'assets/tiles/checkers.webp'),
  ];

  /// الجاسوس محتاج ٣ موبايلات على الأقل، فبيدخل من الغرفة الجماعية
  /// بدل ما يبدأ لعبة موبايلين ناقصة.
  Future<void> _openGroupRoom() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            BluetoothGroupPicker(transportFactory: widget.transportFactory),
      ),
    );
  }

  void _needRoom() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('اعمل غرفة أو ادخل غرفة عشان تلعبها مع صاحبك'),
      ),
    );
  }

  Widget _choose() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bluetooth_rounded,
                    size: 26,
                    color: Color(0xFF2BB8D9),
                  ),
                  const SizedBox(width: 8),
                  Text('بلوتوث', style: FlatDecor.title(size: 26)),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'العب مع صاحبك موبايل لموبايل من غير نت',
                style: FlatDecor.body(size: 14),
              ),
              const SizedBox(height: 14),
              _card(
                Icons.home_rounded,
                'اعمل غرفة',
                'انت الهوست وصاحبك يدخل',
                const Color(0xFF4D8DFF),
                _host,
                key: const Key('bt_host'),
              ),
              _card(
                Icons.search_rounded,
                'ادخل غرفة',
                'دوّر على غرفة صاحبك',
                const Color(0xFF35C99E),
                _search,
                key: const Key('bt_join'),
              ),
              _card(
                Icons.groups_rounded,
                'غرفة جماعية',
                'من ٣ لـ٤ لاعبين: دومينو، أتوبيس كومبليت، تحدي الترتيب، لو خيروك',
                const Color(0xFFFF8A3D),
                () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BluetoothGroupPicker(
                      transportFactory: widget.transportFactory,
                    ),
                  ),
                ),
                key: const Key('bt_host_domino4'),
              ),
              const SizedBox(height: 4),
              Text(
                '${_arabicNum(_catalogue.length)} لعبة على البلوتوث',
                style: FlatDecor.title(size: 16),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 0.86,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              for (final g in _catalogue)
                _gameCard(
                  'bt_pick_${g.$1}',
                  g.$2,
                  g.$3,
                  () async => _needRoom(),
                  true,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _lobby() {
    final s = _session!;
    Widget inner;
    switch (s.state) {
      case LinkState.hosting:
        inner = _status(
          Icons.wifi_tethering_rounded,
          'الغرفة مفتوحة',
          'استنى صاحبك يدوس «ادخل غرفة» وهيلاقي اسمك: $_myName',
        );
      case LinkState.discovering:
        inner = s.rooms.isEmpty
            ? _status(
                Icons.search_rounded,
                'بندوّر...',
                _slow
                    ? 'لسه مفيش غرفة. اتأكد إن صاحبك عمل غرفة والبلوتوث مفتوح وإنكم قريبين.'
                    : 'استنى ثواني.',
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final r in s.rooms)
                    _card(
                      Icons.home_rounded,
                      r.name,
                      'اضغط للدخول',
                      const Color(0xFF4D8DFF),
                      () => s.join(r),
                      key: Key('bt_room_${r.id}'),
                    ),
                ],
              );
      case LinkState.connecting:
      case LinkState.handshaking:
        inner = _status(Icons.link_rounded, 'بنوصّل...', 'ثواني');
      case LinkState.ready:
        final g = _game!;
        inner = Column(
          children: [
            const SizedBox(height: 8),
            PlayerAvatar(
              name: s.peer?.name ?? '',
              avatar: s.peer?.avatar,
              size: 64,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: Color(0xFF2FB36B),
                ),
                const SizedBox(width: 6),
                Text(
                  'اتوصلت مع ${s.peer?.name ?? ''}',
                  style: FlatDecor.title(size: 18),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              s.isHost ? 'اختار لعبة' : 'استنى الهوست يختار اللعبة',
              style: FlatDecor.body(size: 13),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                childAspectRatio: 0.86,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                children: [
                  _gameCard(
                    'bt_start_xo',
                    'XO',
                    'assets/tiles/xo.webp',
                    g.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_password',
                    'كلمة السر',
                    'assets/tiles/password.webp',
                    _ctl['password']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_never_have_i',
                    'أنا عمري ما',
                    'assets/tiles/never_have_i.webp',
                    _ctl['never_have_i']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_ludo',
                    'لودو',
                    'assets/tiles/ludo.webp',
                    _ctl['ludo']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_blocade',
                    'بلوكيد',
                    'assets/tiles/blocade.webp',
                    _ctl['blocade']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_gobblet',
                    'جوبلت',
                    'assets/tiles/goblet.webp',
                    _ctl['gobblet']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_seega',
                    'السيجة',
                    'assets/tiles/seega.webp',
                    _ctl['seega']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_memory',
                    'ذاكرة الشلة',
                    'assets/tiles/memory.webp',
                    _ctl['memory']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_croc',
                    'تمساح الشلة',
                    'assets/tiles/crocodile.webp',
                    _ctl['croc']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_penguins',
                    'حرب البطاريق',
                    'assets/tiles/penguins.webp',
                    _ctl['penguins']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_domino',
                    'دومينو',
                    'assets/tiles/domino.webp',
                    _ctl['domino']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_bus_complete',
                    'أتوبيس كومبليت',
                    'assets/tiles/bus.webp',
                    _ctl['bus_complete']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_ranking',
                    'تحدي الترتيب',
                    'assets/tiles/ranking.webp',
                    _ctl['ranking']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_would_rather',
                    'لو خيروك',
                    'assets/tiles/would_rather.webp',
                    _ctl['would_rather']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_most_likely',
                    'مين فينا؟',
                    'assets/tiles/most_likely.webp',
                    _ctl['most_likely']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_word_story',
                    'كلمة بكلمة',
                    'assets/tiles/story.webp',
                    _ctl['word_story']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_word_chain',
                    'سلسلة الكلمات',
                    'assets/tiles/word_chain.webp',
                    _ctl['word_chain']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_first_letter',
                    'أول حرف',
                    'assets/tiles/first_letter.webp',
                    _ctl['first_letter']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_bluff',
                    'الخدعة',
                    'assets/tiles/truth_lie.webp',
                    _ctl['bluff']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_spy',
                    'الجاسوس',
                    'assets/tiles/spy.webp',
                    _openGroupRoom,
                    s.isHost,
                    needsPlayers: 3,
                  ),
                  _gameCard(
                    'bt_start_travel_bag',
                    'شنطة السفر',
                    'assets/tiles/travel_bag.webp',
                    _ctl['travel_bag']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_truth_or_lie',
                    'حقيقة أو هبد',
                    'assets/tiles/truth_cap.webp',
                    _ctl['truth_or_lie']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_auction',
                    'المزاد',
                    'assets/tiles/cup.webp',
                    _ctl['auction']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_secret_number',
                    'الرقم السري',
                    'assets/tiles/questions.webp',
                    _ctl['secret_number']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_checkers',
                    'الضامة',
                    'assets/tiles/checkers.webp',
                    _ctl['checkers']!.start,
                    s.isHost,
                  ),
                  _gameCard(
                    'bt_start_connect4',
                    'أربعة في صف',
                    'assets/tiles/connect4.webp',
                    _ctl['connect4']!.start,
                    s.isHost,
                  ),
                ],
              ),
            ),
          ],
        );
      case LinkState.versionMismatch:
        inner = _status(
          Icons.warning_amber_rounded,
          'نسخة التطبيق مختلفة',
          'لازم الموبايلين يكون عليهم نفس نسخة شلة. حدّث التطبيق على الموبايل الأقدم وجرّب تاني.',
        );
      case LinkState.reconnecting:
        inner = _status(
          Icons.sync_rounded,
          'بنحاول نوصل تاني',
          'الخط قطع. سيبوا الموبايلين قريبين من بعض لحظة، بنحاول نرجّع الغرفة زي ما هي.',
        );
      case LinkState.disconnected:
        inner = _status(
          Icons.link_off_rounded,
          s.droppedReason == 'hostLeft' ? 'الغرفة قفلت' : 'الاتصال اتقطع',
          s.droppedReason == 'hostLeft'
              ? 'الهوست خرج من الغرفة، فالغرفة قفلت. اعملوا غرفة جديدة من الأول.'
              : 'ابعدوا عن بعض أو البلوتوث اتقفل، وجهّزنا كذا مرة نوصل تاني وما نفعش. ارجع وادخل تاني.',
        );
      case LinkState.failed:
        inner = _status(
          Icons.error_outline_rounded,
          'الاتصال ما نفعش',
          'جرّب تاني، وتأكد إن البلوتوث مفتوح وإنكم قريبين من بعض.',
        );
      case LinkState.idle:
        inner = const SizedBox();
    }
    return _frame(inner);
  }

  /// One game in the Bluetooth lobby, in the same language as the home grid:
  /// illustrated cover, the game's name in a white pill, and the player count.
  Widget _gameCard(
    String key,
    String title,
    String cover,
    Future<void> Function() go,
    bool enabled, {
    int? needsPlayers,
  }) {
    return GestureDetector(
      key: Key(key),
      onTap: enabled ? () => go() : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FlatColors.border, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Image.asset(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: const Color(0xFFEDEBFF),
                        child: const Icon(
                          Icons.sports_esports_rounded,
                          size: 44,
                          color: Color(0xFF6C5CE7),
                        ),
                      ),
                    ),
                    if (needsPlayers != null)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF8A3D),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            'محتاج ${_arabicNum(needsPlayers)} موبايلات',
                            style: FlatDecor.title(
                              size: 9,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: FlatColors.tileWhite,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          maxLines: 1,
                          softWrap: false,
                          style: FlatDecor.title(size: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      needsPlayers == null
                          ? 'لاعبين اتنين · بلوتوث'
                          : 'غرفة جماعية · بلوتوث',
                      style: FlatDecor.body(size: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pick(String key, String label, Future<void> Function() go) =>
      FilledButton(
        key: Key(key),
        onPressed: () => go(),
        child: Text(
          label,
          style: FlatDecor.title(size: 16, color: Colors.white),
        ),
      );

  Widget _status(IconData icon, String t, String m) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          shape: BoxShape.circle,
          border: Border.all(color: FlatColors.border, width: 2),
        ),
        child: Icon(icon, size: 46, color: FlatColors.ink),
      ),
      const SizedBox(height: 12),
      Text(t, style: FlatDecor.title(size: 22)),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          m,
          textAlign: TextAlign.center,
          style: FlatDecor.body(size: 15),
        ),
      ),
    ],
  );

  Widget _frame(Widget inner) => Column(
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          key: const Key('bt_back'),
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: _backToChoose,
        ),
      ),
      Expanded(child: Center(child: inner)),
    ],
  );

  Widget _otherGame(LinkSession s) {
    final c = _ctl[_active]!;
    final view = switch (_active) {
      'password' => PasswordLinkView(c as LinkGameController<PasswordEngine>),
      'never_have_i' => NeverHaveLinkView(
        c as LinkGameController<NeverHaveEngine>,
      ),
      'ludo' => LudoLinkView(c as LinkGameController<LudoEngine>),
      'blocade' => BlocadeLinkView(c as LinkGameController<BlocadeEngine>),
      'gobblet' => GobbletLinkView(c as LinkGameController<GobbletEngine>),
      'seega' => SeegaLinkView(c as LinkGameController<SeegaEngine>),
      'memory' => MemoryLinkView(c as LinkGameController<MemoryEngine>),
      'croc' => CrocLinkView(c as LinkGameController<CrocEngine>),
      'domino' => DominoLinkView(c as LinkGameController<DominoLinkEngine>),
      'bus_complete' => BusCompleteLinkView(
        c as LinkGameController<BusCompleteEngine>,
      ),
      'ranking' => RankingLinkView(c as LinkGameController<RankingEngine>),
      'would_rather' => WouldRatherLinkView(
        c as LinkGameController<WouldRatherEngine>,
      ),
      'most_likely' => MostLikelyLinkView(
        c as LinkGameController<MostLikelyEngine>,
      ),
      'word_story' => WordStoryLinkView(
        c as LinkGameController<WordStoryEngine>,
      ),
      'word_chain' => WordChainLinkView(
        c as LinkGameController<WordChainEngine>,
      ),
      'first_letter' => FirstLetterLinkView(
        c as LinkGameController<FirstLetterEngine>,
      ),
      'bluff' => BluffLinkView(c as LinkGameController<BluffEngine>),
      'spy' => SpyLinkView(c as LinkGameController<SpyEngine>),
      'travel_bag' => TravelBagLinkView(
        c as LinkGameController<TravelBagEngine>,
      ),
      'truth_or_lie' => TruthOrLieLinkView(
        c as LinkGameController<TruthOrLieEngine>,
      ),
      'auction' => AuctionLinkView(c as LinkGameController<AuctionEngine>),
      'secret_number' => SecretNumberLinkView(
        c as LinkGameController<SecretNumberEngine>,
      ),
      'checkers' => CheckersLinkView(
        c as LinkGameController<CheckersLinkEngine>,
      ),
      'connect4' => Connect4LinkView(
        c as LinkGameController<Connect4LinkEngine>,
      ),
      _ => PenguinsLinkView(c as LinkGameController<PenguinsEngine>),
    };
    return _frame(
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: SingleChildScrollView(child: view)),
          if (c.engine.over && s.isHost)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    key: const Key('bt_again'),
                    onPressed: c.start,
                    child: Text(
                      'جولة تانية',
                      style: FlatDecor.title(size: 16, color: Colors.white),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('bt_menu'),
                    onPressed: () => setState(() {
                      _step = _Step.lobby;
                    }),
                    child: Text('لعبة تانية', style: FlatDecor.title(size: 16)),
                  ),
                ],
              ),
            )
          else if (c.engine.over)
            Text('استنى الهوست', style: FlatDecor.body(size: 14)),
        ],
      ),
    );
  }

  Widget _playing() {
    final s = _session!;
    final g = _game!;
    // Connection loss during a game replaces the board with a clear notice.
    if (s.state != LinkState.ready) return _lobby();
    if (_active != 'xo') return _otherGame(s);
    final e = g.engine;
    String status;
    if (e.winner != null) {
      status = e.winner == g.myMark ? 'كسبت!' : 'خسرت';
    } else if (e.isDraw) {
      status = 'تعادل';
    } else {
      status = g.myTurn
          ? 'دورك (${g.myMark})'
          : 'دور ${s.peer?.name ?? 'صاحبك'}';
    }
    return _frame(
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            status,
            key: const Key('bt_status'),
            style: FlatDecor.title(size: 24),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 300,
            height: 300,
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 9; i++)
                  GestureDetector(
                    key: Key('bt_cell_$i'),
                    onTap: () => g.tap(i),
                    child: Container(
                      decoration: BoxDecoration(
                        color: (e.line?.contains(i) ?? false)
                            ? FlatColors.accent
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        e.board[i],
                        style: FlatDecor.title(
                          size: 44,
                          color: e.board[i] == 'X'
                              ? FlatColors.playerRed
                              : FlatColors.playerBlue,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (e.over && s.isHost)
            FilledButton(
              key: const Key('bt_again'),
              onPressed: g.start,
              child: Text(
                'جولة تانية',
                style: FlatDecor.title(size: 16, color: Colors.white),
              ),
            )
          else if (e.over)
            Text(
              'استنى الهوست يبدأ جولة تانية',
              style: FlatDecor.body(size: 14),
            ),
        ],
      ),
    );
  }
}
