import 'package:flutter/material.dart';

import '../bluetooth/link_hub.dart';
import '../bluetooth/link_hub_controller.dart';
import '../bluetooth/link_transport.dart';
import '../bluetooth/nearby_transport.dart';
import '../games/shared/domino_link_engine.dart';
import '../services/settings_service.dart';
import '../theme/flat_theme.dart';
import 'bluetooth_domino_view.dart';

/// The host's screen for a four-phone دومينو room. Three friends join the
/// room with the ordinary «ادخل غرفة» button, each gets a seat, and the host
/// starts the game when all three are in. The host is the referee: it holds
/// the one game and sends each phone only its own hand.
class BluetoothDominoRoom extends StatefulWidget {
  const BluetoothDominoRoom({super.key, this.transportFactory});

  final LinkTransport Function()? transportFactory; // test seam

  @override
  State<BluetoothDominoRoom> createState() => _BluetoothDominoRoomState();
}

class _BluetoothDominoRoomState extends State<BluetoothDominoRoom> {
  late final LinkHub _hub;
  late final LinkHubController<DominoLinkEngine> _ctl;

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
    );
    _ctl = LinkHubController<DominoLinkEngine>(_hub, DominoLinkEngine());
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
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('دومينو ٤ لاعبين', style: FlatDecor.title(size: 24)),
          const SizedBox(height: 6),
          Text(
            _hub.failed
                ? 'مقدرناش نفتح الغرفة. اتأكد إن البلوتوث مفتوح.'
                : 'الغرفة مفتوحة باسم $_myName. كل صاحب يدوس «ادخل غرفة» (٣ أصحاب).',
            textAlign: TextAlign.center,
            style: FlatDecor.body(size: 14),
          ),
          const SizedBox(height: 16),
          for (var seat = 0; seat < 4; seat++)
            Container(
              key: Key('bt4_seat_$seat'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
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
                  Text(
                    seat.isEven ? 'فريق ١' : 'فريق ٢',
                    style: FlatDecor.body(size: 12),
                  ),
                ],
              ),
            ),
          if (_hub.lostGuest && !_hub.full)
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
            onPressed: _hub.full ? _ctl.start : null,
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
                        if (!_hub.full)
                          Text(
                            'واحد من الأصحاب فصل. اللعبة واقفة لحد ما يرجع.',
                            key: const Key('bt4_lost'),
                            style: FlatDecor.body(size: 13),
                          ),
                        Expanded(
                          child: SingleChildScrollView(
                            child: DominoLinkView(_ctl),
                          ),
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
