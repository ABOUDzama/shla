import '../../theme/flat_theme.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import '../../services/socket_service.dart';
import '../../services/audio_service.dart';
import '../../widgets/base_game_scaffold.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/funky_theme.dart';

class MultiTouchScreenOnline extends StatefulWidget {
  final bool isHost;
  final String? roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const MultiTouchScreenOnline({
    super.key,
    required this.isHost,
    this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<MultiTouchScreenOnline> createState() => _MultiTouchScreenOnlineState();
}

class _MultiTouchScreenOnlineState extends State<MultiTouchScreenOnline> {
  Map<String, Offset> touches = {};
  bool isSelecting = false;
  bool showResult = false;
  String? selectedId;
  int _countdown = 0;
  Timer? _countdownTimer;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _setupSocket();
  }

  void _setupSocket() {
    SocketService().socket.on('game_move', _onGameMove);
  }

  void _onGameMove(dynamic data) {
    if (!mounted) return;

    final Map<String, dynamic> move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data);

    if (move['gameName'] != 'multi_touch') return;

    final type = move['type'];

    setState(() {
      if (type == 'touch_update') {
        // Coordinates arrive normalised (0..1); scale to this screen.
        final dx = (move['dx'] as num?)?.toDouble();
        final dy = (move['dy'] as num?)?.toDouble();
        final id = move['id']?.toString();
        if (dx != null && dy != null && id != null) {
          final size = MediaQuery.of(context).size;
          touches[id] = Offset(dx * size.width, dy * size.height);
        }
      } else if (type == 'touch_remove') {
        final id = move['id']?.toString();
        if (id != null) touches.remove(id);
      } else if (type == 'start_selection') {
        isSelecting = true;
        showResult = false;
        selectedId = null;
        _countdown = (move['countdown'] as num?)?.toInt() ?? 3;
        AudioService.playTick();
      } else if (type == 'countdown_tick') {
        _countdown = (move['countdown'] as num?)?.toInt() ?? _countdown;
        AudioService.playTick();
      } else if (type == 'result_revealed') {
        isSelecting = false;
        showResult = true;
        selectedId = move['winnerId']?.toString();
        AudioService.playSuccess();
      } else if (type == 'reset_game') {
        isSelecting = false;
        showResult = false;
        selectedId = null;
        touches.clear();
      }
    });
  }

  void _emitStart() {
    if (!widget.isHost || touches.length < 2) return;

    final startData = {
      'gameName': 'multi_touch',
      'type': 'start_selection',
      'countdown': 3,
    };
    SocketService().sendGameMove(widget.roomCode, startData);
    // Apply locally too: the host's own UI must not depend on a server echo.
    _onGameMove({'moveData': startData});

    int count = 3;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      count--;
      if (count <= 0) {
        timer.cancel();
        _emitResult();
      } else {
        final tickData = {
          'gameName': 'multi_touch',
          'type': 'countdown_tick',
          'countdown': count,
        };
        SocketService().sendGameMove(widget.roomCode, tickData);
        _onGameMove({'moveData': tickData});
      }
    });
  }

  void _emitResult() {
    if (touches.isEmpty) return;
    final keys = touches.keys.toList();
    final winner = keys[_random.nextInt(keys.length)];

    final resultData = {
      'gameName': 'multi_touch',
      'type': 'result_revealed',
      'winnerId': winner,
    };
    SocketService().sendGameMove(widget.roomCode, resultData);
    _onGameMove({'moveData': resultData});
  }

  void _emitReset() {
    final resetData = {'gameName': 'multi_touch', 'type': 'reset_game'};
    SocketService().sendGameMove(widget.roomCode, resetData);
    _onGameMove({'moveData': resetData});
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    SocketService().socket.off('game_move', _onGameMove);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'multi_touch',
      title: 'تحدى اللمس المتعدد (أونلاين)',
      backgroundColor: FlatColors.mintDark,
      showAi: false,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Listener(
        onPointerDown: (e) => _updateTouch(e.localPosition, e.pointer),
        onPointerMove: (e) => _updateTouch(e.localPosition, e.pointer),
        onPointerUp: (e) => _removeTouch(e.pointer),
        onPointerCancel: (e) => _removeTouch(e.pointer),
        child: Container(
          color: Colors.transparent,
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!isSelecting && !showResult)
                      Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 25,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: FlatColors.tileWhite,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: FlatColors.border),
                            ),
                            child: Text(
                              'الكل يحط صباعه! 👆',
                              style: flatCairo(
                                color: FlatColors.ink,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                          .animate(onPlay: (c) => c.repeat())
                          .shimmer(duration: 2.seconds),

                    if (isSelecting)
                      Text(
                            '$_countdown',
                            style: flatCairo(
                              fontSize: 120,
                              fontWeight: FontWeight.bold,
                              color: FlatColors.ink,
                              shadows: [
                                const Shadow(
                                  color: Colors.black26,
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          )
                          .animate(key: ValueKey(_countdown))
                          .scale(duration: 300.ms, curve: Curves.elasticOut),

                    if (showResult)
                      Text('🎯', style: const TextStyle(fontSize: 80))
                          .animate()
                          .scale(duration: 500.ms, curve: Curves.elasticOut),

                    const SizedBox(height: 20),
                    Text(
                      'الموجودين: ${touches.length}',
                      style: flatCairo(color: FlatColors.ink, fontSize: 16),
                    ),

                    if (widget.isHost &&
                        !isSelecting &&
                        !showResult &&
                        touches.length >= 2)
                      Padding(
                        padding: const EdgeInsets.only(top: 30),
                        child: ElevatedButton(
                          onPressed: _emitStart,
                          style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                            elevation: 0,
                            backgroundColor: Colors.greenAccent,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 40,
                              vertical: 15,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          child: Text(
                            'ابدأ الغرفة',
                            style: flatCairo(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ).animate().fadeIn().scale(),

                    if (widget.isHost && showResult)
                      Padding(
                        padding: const EdgeInsets.only(top: 30),
                        child: TextButton.icon(
                          onPressed: _emitReset,
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(
                            'إعادة تعيين',
                            style: flatCairo(color: FlatColors.ink),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              ...touches.entries.map(
                (entry) => _buildTouchIndicator(entry.key, entry.value),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _updateTouch(Offset pos, int pointer) {
    if (isSelecting || showResult) return;

    final id = "${SocketService().socket.id}_$pointer";
    setState(() => touches[id] = pos);

    // Send normalised coordinates so touch indicators land in the same
    // relative spot on other players' screens.
    final size = MediaQuery.of(context).size;
    final nx = size.width > 0 ? pos.dx / size.width : 0.0;
    final ny = size.height > 0 ? pos.dy / size.height : 0.0;
    // Touch streaming stays fire-and-forget on purpose: positions are
    // loss-tolerant (the next update corrects the last), and queueing
    // them for exactly-once replay would flush stale touches on reconnect.
    // Game events in this file (start/tick/result) use sendGameMove.
    SocketService().socket.emit('game_move', {
      'roomCode': widget.roomCode,
      'moveData': {
        'gameName': 'multi_touch',
        'type': 'touch_update',
        'dx': nx,
        'dy': ny,
        'id': id,
      },
    });
  }

  void _removeTouch(int pointer) {
    if (isSelecting || showResult) return;

    final id = "${SocketService().socket.id}_$pointer";
    setState(() => touches.remove(id));

    SocketService().socket.emit('game_move', {
      'roomCode': widget.roomCode,
      'moveData': {'gameName': 'multi_touch', 'type': 'touch_remove', 'id': id},
    });
  }

  Widget _buildTouchIndicator(String id, Offset pos) {
    final isWinner = showResult && selectedId == id;
    final isLoser = showResult && selectedId != id;

    if (isLoser) return const SizedBox.shrink();

    return Positioned(
      left: pos.dx - 60,
      top: pos.dy - 60,
      child:
          Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: isWinner
                      ? Colors.amberAccent.withValues(alpha: 0.3)
                      : Colors.greenAccent.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isWinner
                        ? Colors.amberAccent
                        : Colors.greenAccent.withValues(alpha: 0.3),
                    width: isWinner ? 4 : 2,
                  ),
                  boxShadow: [
                    if (isWinner)
                      BoxShadow(
                        color: Colors.amberAccent.withValues(alpha: 0.4),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    const BoxShadow(color: Colors.black26, blurRadius: 10),
                  ],
                ),
                child: isWinner
                    ? Center(child: Text('🏆', style: TextStyle(fontSize: 40)))
                    : null,
              )
              .animate(onPlay: (c) => isWinner ? null : c.repeat())
              .scale(
                begin: const Offset(0.8, 0.8),
                end: const Offset(1.1, 1.1),
                duration: 1.seconds,
                curve: Curves.easeInOut,
              ),
    );
  }
}
