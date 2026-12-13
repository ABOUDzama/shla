import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/game_table_surface.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'uno_logic.dart';

/// أونو — the card game for two players on one phone.
class UnoGame extends StatefulWidget {
  const UnoGame({super.key, this.debugPlayers, this.debugSeed});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  /// Test hook: fix the shuffle.
  final int? debugSeed;

  static const String gameTitle = 'أونو';

  @override
  State<UnoGame> createState() => _UnoGameState();
}

class _UnoGameState extends State<UnoGame> {
  final UnoEngine _game = UnoEngine();
  List<String> _players = const ['لاعب 1', 'لاعب 2'];
  bool _showIntro = true;
  UnoCard? _pendingWild;
  String _msg = '';
  bool _announced = false;

  static const String _title = UnoGame.gameTitle;

  static const Map<UnoColor, Color> _colors = {
    UnoColor.red: Color(0xFFE5484D),
    UnoColor.yellow: Color(0xFFF2B01E),
    UnoColor.green: Color(0xFF35C99E),
    UnoColor.blue: Color(0xFF4D8DFF),
    UnoColor.wild: Color(0xFF2B2140),
  };

  @override
  void initState() {
    super.initState();
    final names = widget.debugPlayers;
    if (names != null && names.length >= 2) {
      _players = names;
      _showIntro = false;
    } else {
      _players = [PlayerNames.name(0), PlayerNames.name(1)];
    }
    _game.deal(seed: widget.debugSeed ?? 3);
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  void _tapCard(UnoCard card) {
    if (_game.isOver) return;
    if (!_game.canPlay(card)) {
      setState(() => _msg = 'الكارت ده مش مطابق');
      return;
    }
    if (card.isWild) {
      setState(() {
        _pendingWild = card;
        _msg = '';
      });
      return;
    }
    _play(card);
  }

  void _play(UnoCard card, {UnoColor? chosenColor}) {
    final before = _game.winner;
    if (!_game.play(card, chosenColor: chosenColor)) {
      AudioService.playFailure();
      return;
    }
    AudioService.playClick();
    if (_game.winner != null && before == null) AudioService.playWinVoice();
    setState(() {
      _pendingWild = null;
      _msg = '';
      _announced = false;
    });
  }

  void _draw() {
    setState(() {
      if (!_game.drawOne()) {
        _msg = 'مفيش كروت في المخزن';
      } else {
        _msg = 'سحبت كارت';
        _announced = false;
      }
    });
  }

  void _pass() {
    setState(() {
      _game.pass();
      _msg = '';
      _announced = false;
    });
  }

  void _announce() {
    setState(() {
      _announced = true;
      _msg = 'أونو!';
    });
  }

  void _restart() {
    setState(() {
      _game.deal(seed: widget.debugSeed ?? 3);
      _showIntro = false;
      _pendingWild = null;
      _msg = '';
      _announced = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: _showIntro
          ? GameIntroWidget(
              icon: '🃏',
              title: _title,
              playersLabel: 'لاعبين على موبايل واحد',
              description:
                  '١٠٨ كارت. نزّل كارت بنفس لون أو رقم الكارت اللي على الأرض. الكروت الخاصة: تخطي، عكس، زائد ٢، والكارت الملوّن اللي بتختار لونه، وزائد ٤. لو مفيش عندك كارت ينفع اسحب واحد. اللي إيده تفضى الأول يكسب. 🃏',
              onStart: () => setState(() => _showIntro = false),
            )
          : _game.isOver
          ? _over()
          : _board(),
    );
  }

  Widget _chip(int player) {
    final active = _game.turn == player;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? FlatColors.tileWhite : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? FlatColors.ink : FlatColors.border,
          width: 2,
        ),
      ),
      child: Text(
        '${_players[player - 1]} · ${_game.handOf(player).length}',
        style: _t(13, w: active ? FontWeight.w900 : FontWeight.w700),
      ),
    );
  }

  Widget _card(
    UnoCard card, {
    double width = 60,
    double height = 84,
    bool playable = false,
    VoidCallback? onTap,
  }) {
    final color = _colors[card.color] ?? FlatColors.ink;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: playable
                ? Colors.white
                : Colors.black.withValues(alpha: 0.2),
            width: playable ? 3 : 1.5,
          ),
          boxShadow: playable
              ? [
                  const BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  card.label,
                  textDirection: TextDirection.ltr,
                  style: _t(
                    card.kind == UnoKind.skip || card.kind == UnoKind.reverse
                        ? height * 0.17
                        : height * 0.32,
                    w: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            if (card.kind == UnoKind.draw2 || card.kind == UnoKind.wildDraw4)
              Positioned(
                right: 4,
                top: 2,
                child: Text(
                  card.label,
                  style: _t(10, w: FontWeight.w900, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _board() {
    final hand = _game.handOf(_game.turn);
    final canPlayAny = _game.hasPlay(_game.turn);
    return Column(
      children: [
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [_chip(1), const SizedBox(width: 8), _chip(2)],
        ),
        const SizedBox(height: 4),
        Text(
          'دور ${_players[_game.turn - 1]}',
          style: _t(15, w: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        // The table fills the room between the header and the hand, the same
        // warm surface the board games use, with the opponent's hand and the
        // two piles centred inside it.
        Expanded(
          child: GameTableSurface(
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: LayoutBuilder(
              builder: (context, c) {
                final cardW = (c.maxWidth * 0.29).clamp(70.0, 130.0);
                final cardH = cardW * 1.42;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _opponentHand(),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Column(
                            children: [
                              _card(_game.top, width: cardW, height: cardH),
                              const SizedBox(height: 6),
                              Text(
                                'على الأرض',
                                style: _t(
                                  12,
                                  color: FlatColors.ink.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 28),
                          Column(
                            children: [
                              GestureDetector(
                                onTap: _draw,
                                child: Container(
                                  width: cardW,
                                  height: cardH,
                                  decoration: BoxDecoration(
                                    color: FlatColors.ink,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'اسحب\n${_game.cardsLeft}',
                                      textAlign: TextAlign.center,
                                      style: _t(
                                        16,
                                        w: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'المخزن',
                                style: _t(
                                  12,
                                  color: FlatColors.ink.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        if (_msg.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            _msg,
            style: _t(13, w: FontWeight.w900, color: FlatColors.mintDark),
          ),
        ],
        if (_pendingWild != null) _colorChooser(),
        if (hand.length == 1 && !_announced)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextButton(
              onPressed: _announce,
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFE5484D),
              ),
              child: Text(
                'أونو!',
                style: _t(15, w: FontWeight.w900, color: Colors.white),
              ),
            ),
          ),
        if (!canPlayAny)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextButton(
              onPressed: _pass,
              style: TextButton.styleFrom(backgroundColor: FlatColors.ink),
              child: Text(
                'مفيش كارت ينفع، عدّي الدور',
                style: _t(13, color: Colors.white),
              ),
            ),
          ),
        SizedBox(
          height: 96,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                for (final card in hand)
                  _card(
                    card,
                    playable: _game.canPlay(card),
                    onTap: () => _tapCard(card),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: 12 + MediaQuery.of(context).viewPadding.bottom),
      ],
    );
  }

  Widget _opponentHand() {
    final other = _game.turn == 1 ? 2 : 1;
    final count = _game.handOf(other).length;
    final shown = count > 10 ? 10 : count;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < shown; i++)
              Container(
                width: 16,
                height: 24,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: FlatColors.ink,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: Colors.white, width: 1),
                ),
              ),
            if (count > 10)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text('+${count - 10}', style: _t(11)),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'إيد ${_players[other - 1]} · $count',
          style: _t(11, color: FlatColors.ink.withValues(alpha: 0.6)),
        ),
      ],
    );
  }

  Widget _colorChooser() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Text('اختار اللون', style: _t(13, w: FontWeight.w900)),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final color in [
                UnoColor.red,
                UnoColor.yellow,
                UnoColor.green,
                UnoColor.blue,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GestureDetector(
                    onTap: () => _play(_pendingWild!, chosenColor: color),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _colors[color],
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _over() {
    final w = _game.winner;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (w == null)
              Text('تعادل! 🤝', style: _t(24, w: FontWeight.w900))
            else
              VictoryFriends(
                gameTitle: _title,
                winnerName: _players[w - 1],
                winnerSeats: [w - 1],
                playerCount: _players.length,
                roundId: 'uno-$w-${_game.handOf(w == 1 ? 2 : 1).length}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              w == null ? 'الجولة خلصت' : '${_players[w - 1]} خلّص كروته!',
              textAlign: TextAlign.center,
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                onPressed: _restart,
                child: Text(
                  'العبوا تاني',
                  style: _t(16, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
