import 'package:flutter/material.dart';

import '../bluetooth/auction_engine.dart';
import '../bluetooth/bluff_engine.dart';
import '../bluetooth/bus_complete_engine.dart';
import '../bluetooth/first_letter_engine.dart';
import '../bluetooth/link_engine.dart';
import '../bluetooth/link_game_controller.dart';
import '../bluetooth/link_hub.dart';
import '../bluetooth/link_hub_controller.dart';
import '../bluetooth/link_transport.dart';
import '../bluetooth/most_likely_engine.dart';
import '../bluetooth/nearby_transport.dart';
import '../bluetooth/ranking_engine.dart';
import '../bluetooth/secret_number_engine.dart';
import '../bluetooth/spy_engine.dart';
import '../bluetooth/travel_bag_engine.dart';
import '../bluetooth/truth_or_lie_engine.dart';
import '../bluetooth/word_chain_engine.dart';
import '../bluetooth/word_story_engine.dart';
import '../bluetooth/would_rather_engine.dart';
import '../games/shared/domino_link_engine.dart';
import '../services/settings_service.dart';
import '../theme/flat_theme.dart';
import 'bluetooth_domino_view.dart';
import 'bluetooth_group_views.dart';

LinkHubController<LinkEngine> _mk<E extends LinkEngine>(LinkHub h, E e) =>
    LinkHubController<E>(h, e);

/// One game a group room (three or four phones) can play.
class GroupGameSpec {
  final String id;
  final String title;
  final String cover;
  final int minPlayers;
  final int maxPlayers;

  /// Two teams of two, partners opposite (domino only).
  final bool teams;
  final LinkHubController<LinkEngine> Function(LinkHub hub) make;
  final Widget Function(SeatedLinkGame<LinkEngine> c) view;

  const GroupGameSpec({
    required this.id,
    required this.title,
    required this.cover,
    required this.minPlayers,
    required this.maxPlayers,
    required this.make,
    required this.view,
    this.teams = false,
  });

  String get players => minPlayers == maxPlayers
      ? '$maxPlayers لاعبين'
      : 'من $minPlayers لـ$maxPlayers لاعبين';
}

/// The games that can run for more than two phones: everybody plays at the
/// same time on their own phone, or takes a turn at one table.
final List<GroupGameSpec> kGroupGames = [
  GroupGameSpec(
    id: 'domino',
    title: 'دومينو',
    cover: 'assets/tiles/domino.webp',
    minPlayers: 4,
    maxPlayers: 4,
    teams: true,
    make: (h) => _mk(h, DominoLinkEngine()),
    view: (c) => DominoLinkView(c as SeatedLinkGame<DominoLinkEngine>),
  ),
  GroupGameSpec(
    id: 'bus_complete',
    title: 'أتوبيس كومبليت',
    cover: 'assets/tiles/bus.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, BusCompleteEngine()),
    view: (c) => BusCompleteLinkView(c as SeatedLinkGame<BusCompleteEngine>),
  ),
  GroupGameSpec(
    id: 'ranking',
    title: 'تحدي الترتيب',
    cover: 'assets/tiles/ranking.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, RankingEngine()),
    view: (c) => RankingLinkView(c as SeatedLinkGame<RankingEngine>),
  ),
  GroupGameSpec(
    id: 'would_rather',
    title: 'لو خيروك',
    cover: 'assets/tiles/would_rather.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, WouldRatherEngine()),
    view: (c) => WouldRatherLinkView(c as SeatedLinkGame<WouldRatherEngine>),
  ),
  GroupGameSpec(
    id: 'most_likely',
    title: 'مين فينا؟',
    cover: 'assets/tiles/most_likely.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, MostLikelyEngine()),
    view: (c) => MostLikelyLinkView(c as SeatedLinkGame<MostLikelyEngine>),
  ),
  GroupGameSpec(
    id: 'word_story',
    title: 'كلمة بكلمة',
    cover: 'assets/tiles/story.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, WordStoryEngine()),
    view: (c) => WordStoryLinkView(c as SeatedLinkGame<WordStoryEngine>),
  ),
  GroupGameSpec(
    id: 'word_chain',
    title: 'سلسلة الكلمات',
    cover: 'assets/tiles/word_chain.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, WordChainEngine()),
    view: (c) => WordChainLinkView(c as SeatedLinkGame<WordChainEngine>),
  ),
  GroupGameSpec(
    id: 'first_letter',
    title: 'أول حرف',
    cover: 'assets/tiles/first_letter.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, FirstLetterEngine()),
    view: (c) => FirstLetterLinkView(c as SeatedLinkGame<FirstLetterEngine>),
  ),
  GroupGameSpec(
    id: 'bluff',
    title: 'الخدعة',
    cover: 'assets/tiles/truth_lie.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, BluffEngine()),
    view: (c) => BluffLinkView(c as SeatedLinkGame<BluffEngine>),
  ),
  GroupGameSpec(
    id: 'spy',
    title: 'الجاسوس',
    cover: 'assets/tiles/spy.webp',
    minPlayers: 3,
    maxPlayers: 4,
    make: (h) => _mk(h, SpyEngine()),
    view: (c) => SpyLinkView(c as SeatedLinkGame<SpyEngine>),
  ),
  GroupGameSpec(
    id: 'travel_bag',
    title: 'شنطة السفر',
    cover: 'assets/tiles/travel_bag.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, TravelBagEngine()),
    view: (c) => TravelBagLinkView(c as SeatedLinkGame<TravelBagEngine>),
  ),
  GroupGameSpec(
    id: 'truth_or_lie',
    title: 'حقيقة أو هبد',
    cover: 'assets/tiles/truth_cap.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, TruthOrLieEngine()),
    view: (c) =>
        TruthOrLieLinkView(c as SeatedLinkGame<TruthOrLieEngine>),
  ),
  GroupGameSpec(
    id: 'auction',
    title: 'المزاد',
    cover: 'assets/tiles/cup.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, AuctionEngine()),
    view: (c) => AuctionLinkView(c as SeatedLinkGame<AuctionEngine>),
  ),
  GroupGameSpec(
    id: 'secret_number',
    title: 'الرقم السري',
    cover: 'assets/tiles/questions.webp',
    minPlayers: 2,
    maxPlayers: 4,
    make: (h) => _mk(h, SecretNumberEngine()),
    view: (c) => SecretNumberLinkView(c as SeatedLinkGame<SecretNumberEngine>),
  ),
];

GroupGameSpec groupGame(String id) =>
    kGroupGames.firstWhere((g) => g.id == id);

/// The host's screen for a room of up to four phones. Friends join with the
/// ordinary «ادخل غرفة» button and each gets a seat; the host starts the game
/// when enough are in. The host is the referee: it holds the one game and
/// sends each phone only what that seat may see.
class BluetoothGroupRoom extends StatefulWidget {
  const BluetoothGroupRoom({
    super.key,
    required this.game,
    this.transportFactory,
  });

  final GroupGameSpec game;
  final LinkTransport Function()? transportFactory; // test seam

  @override
  State<BluetoothGroupRoom> createState() => _BluetoothGroupRoomState();
}

/// The four-phone دومينو room (kept as its own name).
class BluetoothDominoRoom extends BluetoothGroupRoom {
  BluetoothDominoRoom({super.key, super.transportFactory})
    : super(game: groupGame('domino'));
}

class _BluetoothGroupRoomState extends State<BluetoothGroupRoom> {
  late final LinkHub _hub;
  late final LinkHubController<LinkEngine> _ctl;

  GroupGameSpec get _g => widget.game;

  String get _myName {
    final n = SettingsService.userName.trim();
    return n.isEmpty ? 'لاعب' : n;
  }

  @override
  void initState() {
    super.initState();
    _hub = LinkHub(
      widget.transportFactory?.call() ?? NearbyTransport(),
      myName: _myName,
      myAvatar: SettingsService.userAvatar,
      maxGuests: _g.maxPlayers - 1,
    );
    _ctl = _g.make(_hub)..minPlayers = _g.minPlayers;
    _hub.addListener(_changed);
    _ctl.addListener(_changed);
    _hub.host();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _hub.removeListener(_changed);
    _ctl.removeListener(_changed);
    _hub.leave();
    _ctl.dispose();
    _hub.dispose();
    super.dispose();
  }

  Widget _lobby() {
    final guests = _hub.guests;
    final friends = _g.maxPlayers - 1;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _g.teams ? '${_g.title} ${_g.maxPlayers} لاعبين' : _g.title,
            style: FlatDecor.title(size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            _hub.failed
                ? 'مقدرناش نفتح الغرفة. اتأكد إن البلوتوث مفتوح.'
                : _g.minPlayers == _g.maxPlayers
                ? 'الغرفة مفتوحة باسم $_myName. كل صاحب يدوس «ادخل غرفة» ($friends أصحاب).'
                : 'الغرفة مفتوحة باسم $_myName. كل صاحب يدوس «ادخل غرفة»، وتبدأ لما يدخل ${_g.minPlayers - 1} على الأقل (لحد $friends).',
            textAlign: TextAlign.center,
            style: FlatDecor.body(size: 14),
          ),
          const SizedBox(height: 16),
          for (var seat = 0; seat < _g.maxPlayers; seat++)
            Container(
              key: Key('bt4_seat_$seat'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FlatColors.border, width: 2),
              ),
              child: Row(
                children: [
                  Icon(
                    seat == 0 || guests.any((g) => g.seat == seat)
                        ? Icons.check_circle_rounded
                        : Icons.hourglass_empty_rounded,
                    color: seat == 0 || guests.any((g) => g.seat == seat)
                        ? const Color(0xFF2FB36B)
                        : FlatColors.ink.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      seat == 0
                          ? '$_myName (انت، الهوست)'
                          : guests.where((g) => g.seat == seat).isEmpty
                          ? 'مكان فاضي'
                          : guests.firstWhere((g) => g.seat == seat).name,
                      style: FlatDecor.title(size: 16),
                    ),
                  ),
                  if (_g.teams)
                    Text(
                      seat.isEven ? 'فريق ١' : 'فريق ٢',
                      style: FlatDecor.body(size: 12),
                    ),
                ],
              ),
            ),
          if (_hub.lostGuest && !_ctl.canStart)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'واحد من الأصحاب فصل. استنى يدخل تاني.',
                style: FlatDecor.body(size: 13),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('bt4_start'),
            onPressed: _ctl.canStart ? _ctl.start : null,
            child: Text(
              'ابدأ اللعبة',
              style: FlatDecor.title(size: 16, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playing = _ctl.started;
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('bt4_back'),
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: !playing
                  ? Center(child: SingleChildScrollView(child: _lobby()))
                  : Column(
                      children: [
                        if (_hub.vacant.isNotEmpty)
                          Text(
                            'واحد من الأصحاب فصل. اللعبة واقفة لحد ما يرجع.',
                            key: const Key('bt4_lost'),
                            style: FlatDecor.body(size: 13),
                          ),
                        Expanded(
                          child: SingleChildScrollView(child: _g.view(_ctl)),
                        ),
                        if (_ctl.engine.over)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: FilledButton(
                              key: const Key('bt4_again'),
                              onPressed: _ctl.start,
                              child: Text(
                                'جولة تانية',
                                style: FlatDecor.title(
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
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
}

/// «غرفة جماعية»: pick which game the room will play.
class BluetoothGroupPicker extends StatelessWidget {
  const BluetoothGroupPicker({super.key, this.transportFactory});

  final LinkTransport Function()? transportFactory;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('bt_group_back'),
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('غرفة جماعية', style: FlatDecor.title(size: 24)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'اختار اللعبة، وأصحابك يدخلوا الغرفة',
                  style: FlatDecor.body(size: 14),
                ),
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
                  for (final g in kGroupGames)
                    GestureDetector(
                      key: Key('bt_group_${g.id}'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => BluetoothGroupRoom(
                            game: g,
                            transportFactory: transportFactory,
                          ),
                        ),
                      ),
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
                              child: SizedBox(
                                width: double.infinity,
                                child: Image.asset(
                                  g.cover,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    color: const Color(0xFFEDEBFF),
                                    child: const Icon(
                                      Icons.sports_esports_rounded,
                                      size: 44,
                                      color: Color(0xFF6C5CE7),
                                    ),
                                  ),
                                ),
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
                                        g.title,
                                        maxLines: 1,
                                        softWrap: false,
                                        style: FlatDecor.title(size: 14),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${g.players} · بلوتوث',
                                    style: FlatDecor.body(size: 10),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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
}
