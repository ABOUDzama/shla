import 'package:flutter/material.dart';

import '../bluetooth/link_game_controller.dart';
import '../games/offline/domino_logic.dart';
import '../games/offline/pass_rule.dart';
import '../games/shared/domino_link_engine.dart';
import '../theme/flat_theme.dart';
import '../widgets/domino_tile.dart';

/// دومينو over Bluetooth: the same board as the offline game, but each phone
/// shows only its own hand and the table between them.
class DominoLinkView extends StatefulWidget {
  final SeatedLinkGame<DominoLinkEngine> c;
  const DominoLinkView(this.c, {super.key});

  @override
  State<DominoLinkView> createState() => _DominoLinkViewState();
}

class _DominoLinkViewState extends State<DominoLinkView> {
  DominoTile? _choosing;

  SeatedLinkGame<DominoLinkEngine> get c => widget.c;

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    final g = e.game;
    final me = c.mySeat;
    final hand = e.myHand(me);
    final myTurn = !e.over && e.turnSeat == me;
    final chain = g.chain;

    List<String> sidesFor(DominoTile t) {
      if (chain.isEmpty) return const ['r'];
      final sides = <String>[];
      if (t.a == g.leftEnd || t.b == g.leftEnd) sides.add('l');
      if (t.a == g.rightEnd || t.b == g.rightEnd) sides.add('r');
      return sides;
    }

    final hasPlay = hand.any((t) => sidesFor(t).isNotEmpty);

    void play(DominoTile t, String side) {
      setState(() => _choosing = null);
      c.act({
        'a': 'play',
        't': [t.a, t.b],
        's': side,
      });
    }

    final status = e.over
        ? (g.winner == null
              ? 'السلسلة اتقفلت'
              : ((g.winner == me + 1 ||
                        (g.players == 4 && (g.winner! - 1 + 2) % 4 == me))
                    ? 'كسبت!'
                    : 'خسرت'))
        : myTurn
        ? 'دورك'
        : 'دور ${e.names.length > e.turnSeat ? e.names[e.turnSeat] : ''}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('دومينو', style: FlatDecor.title(size: 22)),
        Text(
          status,
          key: const Key('bt_domino_status'),
          style: FlatDecor.title(
            size: 18,
            color: myTurn ? const Color(0xFF35C99E) : FlatColors.ink,
          ),
        ),
        if (e.passedSeat != null && !e.over)
          Text(
            '${e.names[e.passedSeat!]}: ${PassRule.notice}',
            key: const Key('bt_pass_notice'),
            style: FlatDecor.body(size: 13),
          ),
        if (e.over) ...[
          const SizedBox(height: 4),
          Text(
            'نقاط الجولة: ${e.roundPoints}',
            style: FlatDecor.body(size: 14),
          ),
        ],
        const SizedBox(height: 10),
        // The table: the chain with its two open ends.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFC98A5E), Color(0xFFB06C45)],
            ),
            borderRadius: BorderRadius.zero,
          ),
          child: Row(
            children: [
              if (g.stock.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Center(
                    child: DominoPile(
                      count: g.stock.length,
                      active: myTurn && !hasPlay,
                      onTap: () => c.act({'a': 'draw'}),
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    // The opponent's hand: face-down stones at the top of the table.
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (var seat = 0; seat < g.players; seat++)
                            if (seat != me)
                              DominoHiddenHand(
                                count: g.handOf(seat + 1).length,
                                name: g.players == 4 && seat < e.names.length
                                    ? e.names[seat]
                                    : null,
                                tileWidth: g.players == 4 ? 15 : 16,
                              ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 250,
                      child: chain.isEmpty
                          ? Center(
                              child: Text(
                                'السلسلة فاضية، ابدأ بأي حجر',
                                style: FlatDecor.body(
                                  size: 13,
                                ).copyWith(color: Colors.white.withValues(alpha: 0.92)),
                              ),
                            )
                          : Center(
                              child: DominoChain(
                                chain: chain,
                                tileWidth: 88,
                                onLeft:
                                    _choosing != null &&
                                        sidesFor(_choosing!).contains('l')
                                    ? () => play(_choosing!, 'l')
                                    : null,
                                onRight:
                                    _choosing != null &&
                                        sidesFor(_choosing!).contains('r')
                                    ? () => play(_choosing!, 'r')
                                    : null,
                              ),
                            ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('الأطراف', style: FlatDecor.body(size: 11)),
                        const SizedBox(width: 6),
                        _endChip(chain.isEmpty ? '—' : '${g.leftEnd}'),
                        const SizedBox(width: 4),
                        _endChip(chain.isEmpty ? '—' : '${g.rightEnd}'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_choosing != null)
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (sidesFor(_choosing!).contains('l'))
                FilledButton(
                  key: const Key('bt_domino_left'),
                  onPressed: () => play(_choosing!, 'l'),
                  child: Text(
                    'شمال (${g.leftEnd})',
                    style: FlatDecor.title(size: 14, color: Colors.white),
                  ),
                ),
              if (sidesFor(_choosing!).contains('r'))
                FilledButton(
                  key: const Key('bt_domino_right'),
                  onPressed: () => play(_choosing!, 'r'),
                  child: Text(
                    'يمين (${g.rightEnd})',
                    style: FlatDecor.title(size: 14, color: Colors.white),
                  ),
                ),
              OutlinedButton(
                key: const Key('bt_domino_cancel'),
                onPressed: () => setState(() => _choosing = null),
                child: Text('إلغاء', style: FlatDecor.title(size: 14)),
              ),
            ],
          )
        else ...[
          Text('حجرك', style: FlatDecor.body(size: 13)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < hand.length; i++)
                GestureDetector(
                  key: Key('bt_domino_tile_$i'),
                  onTap: myTurn && sidesFor(hand[i]).isNotEmpty
                      ? () {
                          final sides = sidesFor(hand[i]);
                          if (sides.length > 1) {
                            setState(() => _choosing = hand[i]);
                          } else {
                            play(hand[i], sides.single);
                          }
                        }
                      : null,
                  child: DominoTileView(
                    tile: hand[i],
                    width: 76,
                    height: 38,
                    vertical: true,
                    playable: myTurn && sidesFor(hand[i]).isNotEmpty,
                  ),
                ),
            ],
          ),
          if (myTurn && !hasPlay && g.stock.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'دوس على الكومة اللي على الجنب',
              key: const Key('bt_domino_draw'),
              style: FlatDecor.body(size: 13),
            ),
          ],
        ],
      ],
    );
  }

  Widget _endChip(String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: FlatColors.tileWhite,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFF35C99E), width: 1.6),
    ),
    child: Text(value, style: FlatDecor.title(size: 13)),
  );
}
