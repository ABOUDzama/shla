import 'package:flutter/material.dart';
import '../../services/results_service.dart';
import '../../services/resume_service.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/score_service.dart';
import '../../services/socket_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/audio_service.dart';
import 'pass_rule.dart';

class Piece {
  final int player; // 1 for Red, 2 for Blue
  final int size; // 1: Small, 2: Medium, 3: Large
  Piece({required this.player, required this.size});
}

/// للتصوير بس: بيختار أكبر قطعة عند البداية عشان اللقطة توري حالة
/// «مختارة» والنقط اللي بتوري فين تحط (متطفي في الإنتاج).
bool kAutoSelectGobletPiece = false;

class GobbletGame extends StatefulWidget {
  final bool online;
  final bool isHost;
  final String? roomCode;
  final String? opponentName;

  const GobbletGame({
    super.key,
    this.online = false,
    this.isHost = true,
    this.roomCode,
    this.opponentName,
  });

  @override
  State<GobbletGame> createState() => _GobbletGameState();
}

class _GobbletGameState extends State<GobbletGame> {
  /// مفتاح الاستكمال — لازم يطابق اسم اللعبة في الريجستري عشان كارت
  /// «تابع من حيث وقفت» يفتح نفس اللعبة.
  static const String _resumeKey = 'جوبلت';

  // 3x3 Board. Each cell is a stack of pieces.
  late List<List<List<Piece>>> _board;
  bool _showIntro = true;

  // Inventory available for each player: [smallCount, mediumCount, largeCount]
  late List<List<int>> _inventory;

  int _currentPlayer = 1; // 1: Red, 2: Blue
  bool _isGameOver = false;
  String? _passNotice;
  bool noMoves = false;

  bool _canMove(int player) => PassRule.gobbletCanMove(_inventory[player - 1], [
    for (final row in _board)
      for (final st in row) st.isEmpty ? 0 : st.last.size,
  ]);

  // Selection state
  // Can select from inventory (row = -1, col = size) or from board
  int? _selectedRow;
  int? _selectedCol;
  Piece? _selectedPiece;

  @override
  void initState() {
    super.initState();
    _initGame();
    if (kAutoSelectGobletPiece) {
      _selectedRow = -1;
      _selectedCol = 2;
    }
    if (widget.online) {
      _showIntro = false;
      SocketService().socket.on('game_move', _onGameMove);
      SocketService().socket.on('reset_game', _onResetGame);
    } else {
      _restoreResume();
    }
  }

  /// لو فيه ماتش متوقف بنرجّعه زي ما كان، وإلا بنبدأ جديد.
  Future<void> _restoreResume() async {
    final saved = await ResumeService.instance.loadGame(_resumeKey);
    if (!mounted || saved == null) return;
    final board = _boardFromJson(saved['b']);
    final inventory = _inventoryFromJson(saved['v']);
    if (board == null || inventory == null) {
      await ResumeService.instance.clear(_resumeKey);
      return;
    }
    final hasPiece = board.any((row) => row.any((st) => st.isNotEmpty));
    if (!hasPiece) {
      await ResumeService.instance.clear(_resumeKey);
      return;
    }
    setState(() {
      _board = board;
      _inventory = inventory;
      _currentPlayer = (saved['p'] as int?) == 2 ? 2 : 1;
      _isGameOver = false;
      noMoves = false;
      _passNotice = null;
      _selectedRow = null;
      _selectedCol = null;
      _selectedPiece = null;
      _showIntro = false;
    });
  }

  static List<List<List<Piece>>>? _boardFromJson(dynamic raw) {
    try {
      final rows = raw as List;
      if (rows.length != 3) return null;
      final out = <List<List<Piece>>>[];
      for (final row in rows) {
        final cells = row as List;
        if (cells.length != 3) return null;
        final outRow = <List<Piece>>[];
        for (final stack in cells) {
          final pieces = stack as List;
          outRow.add(<Piece>[
            for (final p in pieces)
              Piece(
                player: ((p as Map)['p'] as num).toInt(),
                size: (p['s'] as num).toInt(),
              ),
          ]);
        }
        out.add(outRow);
      }
      return out;
    } catch (e) {
      debugPrint('gobblet board restore failed: \$e');
      return null;
    }
  }

  static List<List<int>>? _inventoryFromJson(dynamic raw) {
    try {
      final list = raw as List;
      if (list.length != 2) return null;
      final out = <List<int>>[];
      for (final row in list) {
        final counts = (row as List).map((e) => (e as num).toInt()).toList();
        if (counts.length != 3) return null;
        out.add(counts);
      }
      return out;
    } catch (e) {
      debugPrint('gobblet inventory restore failed: \$e');
      return null;
    }
  }

  /// حفظ الماتش بعد كل نقلة، ومسحه أول ما يخلص.
  void _saveResume() {
    if (widget.online) return;
    if (_isGameOver) {
      ResumeService.instance.clear(_resumeKey);
      return;
    }
    ResumeService.instance.save(_resumeKey, <String, dynamic>{
      'b': <List<List<Map<String, int>>>>[
        for (final row in _board)
          <List<Map<String, int>>>[
            for (final stack in row)
              <Map<String, int>>[
                for (final piece in stack)
                  <String, int>{'p': piece.player, 's': piece.size},
              ],
          ],
      ],
      'v': _inventory,
      'p': _currentPlayer,
    });
  }

  @override
  void dispose() {
    if (widget.online) {
      SocketService().socket.off('game_move', _onGameMove);
      SocketService().socket.off('reset_game', _onResetGame);
    }
    super.dispose();
  }

  void _onGameMove(dynamic data) {
    if (!mounted) return;
    String type = data['type'];
    if (type == 'tap') {
      _processTap(data['row'], data['col'], isFromNetwork: true);
    } else if (type == 'inventory') {
      _processInventorySelect(data['sizeIndex'], isFromNetwork: true);
    }
  }

  void _onResetGame(dynamic data) {
    if (!mounted) return;
    _initGame();
    if (!widget.online) ResumeService.instance.clear(_resumeKey);
  }

  void _initGame() {
    setState(() {
      _board = List.generate(3, (_) => List.generate(3, (_) => []));
      // 3 small, 3 medium, 3 large per player
      _inventory = [
        [3, 3, 3], // Player 1 (Red)
        [3, 3, 3], // Player 2 (Blue)
      ];
      _currentPlayer = 1;
      _isGameOver = false;
      noMoves = false;
      _selectedRow = null;
      _selectedCol = null;
      _selectedPiece = null;
    });
  }

  void _handleTap(int row, int col) {
    _processTap(row, col, isFromNetwork: false);
  }

  void _processTap(int row, int col, {required bool isFromNetwork}) {
    if (_isGameOver) return;

    if (widget.online && !isFromNetwork) {
      bool myTurn =
          (widget.isHost && _currentPlayer == 1) ||
          (!widget.isHost && _currentPlayer == 2);
      if (!myTurn) return;
    }

    var placed = false;
    setState(() {
      final targetStack = _board[row][col];
      final topPiece = targetStack.isNotEmpty ? targetStack.last : null;

      if (_selectedPiece == null) {
        // SELECTING A PIECE FROM THE BOARD IS NOW DISABLED
        // Players can only place new pieces from inventory
        return;
      } else {
        // MOVING/PLACING THE SELECTED PIECE
        bool validMove = false;

        if (topPiece == null) {
          validMove = true;
        } else if (_selectedPiece!.size > topPiece.size) {
          validMove = true;
        }

        // Check if player is trying to place it exactly where it was
        if (_selectedRow == row && _selectedCol == col) {
          // just deselect
          _selectedRow = null;
          _selectedCol = null;
          _selectedPiece = null;
          return;
        }

        if (validMove) {
          // Remove from old location
          if (_selectedRow == -1) {
            // From inventory: _selectedCol held the piece size (0=Small, 1=Med, 2=Large)
            _inventory[_currentPlayer - 1][_selectedCol!]--;
          } else {
            // From board
            _board[_selectedRow!][_selectedCol!].removeLast();
          }

          // Add to new location
          _board[row][col].add(_selectedPiece!);
          placed = true;

          _checkWin();

          if (!_isGameOver) {
            final next = _currentPlayer == 1 ? 2 : 1;
            _selectedRow = null;
            _selectedCol = null;
            _selectedPiece = null;
            if (_canMove(next)) {
              _currentPlayer = next;
            } else if (_canMove(_currentPlayer)) {
              _passNotice = PassRule.notice; // next player has no legal move
            } else {
              _passNotice = PassRule.drawNotice;
              noMoves = true;
            }
          }
        } else {
          _selectedRow = null;
          _selectedCol = null;
          _selectedPiece = null;
        }

        if (placed && !isFromNetwork) _saveResume();

        if (widget.online && !isFromNetwork) {
          SocketService().socket.emit('game_move', {
            'roomCode': widget.roomCode,
            'moveData': {'type': 'tap', 'row': row, 'col': col},
          });
        }
      }
    });
    if (placed && !_isGameOver) {
      AudioService.playClick();
    }
    if (noMoves && !_isGameOver) {
      noMoves = false;
      _endGame(null);
    }
    final note = _passNotice;
    if (note != null) {
      _passNotice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                note,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      });
    }
  }

  void _selectFromInventory(int sizeIndex) {
    _processInventorySelect(sizeIndex, isFromNetwork: false);
  }

  void _processInventorySelect(int sizeIndex, {required bool isFromNetwork}) {
    if (_isGameOver) return;

    if (widget.online && !isFromNetwork) {
      bool myTurn =
          (widget.isHost && _currentPlayer == 1) ||
          (!widget.isHost && _currentPlayer == 2);
      if (!myTurn) return;
    }

    if (_inventory[_currentPlayer - 1][sizeIndex] > 0) {
      setState(() {
        _selectedRow = -1; // -1 means inventory
        _selectedCol = sizeIndex;
        _selectedPiece = Piece(player: _currentPlayer, size: sizeIndex + 1);
      });
      AudioService.playClick();

      if (widget.online && !isFromNetwork) {
        SocketService().socket.emit('game_move', {
          'roomCode': widget.roomCode,
          'moveData': {'type': 'inventory', 'sizeIndex': sizeIndex},
        });
      }
    }
  }

  void _checkWin() {
    // Check top pieces only
    Piece? getTop(int r, int c) =>
        _board[r][c].isNotEmpty ? _board[r][c].last : null;

    bool checkLine(Piece? p1, Piece? p2, Piece? p3) {
      if (p1 == null || p2 == null || p3 == null) return false;
      return p1.player == p2.player && p2.player == p3.player;
    }

    // Checking rows, cols, diags
    for (int i = 0; i < 3; i++) {
      if (checkLine(getTop(i, 0), getTop(i, 1), getTop(i, 2))) {
        _endGame(getTop(i, 0)!.player);
        return;
      }
      if (checkLine(getTop(0, i), getTop(1, i), getTop(2, i))) {
        _endGame(getTop(0, i)!.player);
        return;
      }
    }
    if (checkLine(getTop(0, 0), getTop(1, 1), getTop(2, 2))) {
      _endGame(getTop(0, 0)!.player);
      return;
    }
    if (checkLine(getTop(0, 2), getTop(1, 1), getTop(2, 0))) {
      _endGame(getTop(0, 2)!.player);
      return;
    }

    // Realistic draw check: All inventory pieces are used and no win detected
    bool allUsed = _inventory.every((p) => p.every((count) => count == 0));
    if (allUsed && !_isGameOver) {
      _endGame(null); // Draw
    }
  }

  void _endGame(int? winnerPlayer) {
    // Already ended (e.g. a second win line detected after the first):
    // do not record the win / award points twice.
    if (_isGameOver) return;
    if (winnerPlayer != null) {
      AudioService.playWinVoice();
    }
    setState(() {
      _isGameOver = true;
    });

    if (winnerPlayer != null) {
      final scoreService = ScoreService();
      if (scoreService.players.isNotEmpty) {
        final winnerIndex = winnerPlayer - 1;
        if (winnerIndex >= 0 && winnerIndex < scoreService.players.length) {
          scoreService.addScore(scoreService.players[winnerIndex].name, 10);
          ResultsService.instance.recordWin(
            game: 'جوبلت',
            winner: scoreService.players[winnerIndex].name,
            players: scoreService.players.map((p) => p.name).toList(),
          );
        }
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(
          winnerPlayer != null
              ? '🎉 مبروك اللاعب ${winnerPlayer == 1 ? "الأحمر" : "الأزرق"} فاز!'
              : 'تعادل!',
          style: flatCairo(fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'تحب تلعب دور تاني؟',
          style: flatCairo(),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _initGame();
              if (widget.online) {
                SocketService().socket.emit('reset_game', {
                  'roomCode': widget.roomCode,
                });
              }
            },
            style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
              elevation: 0,
              backgroundColor: FlatColors.mintDark,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'العب تاني',
              style: flatCairo(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPieceWidget(Piece piece, {bool isSelected = false}) {
    double sizePx = 0;
    switch (piece.size) {
      case 1:
        sizePx = 42;
        break; // Small
      case 2:
        sizePx = 62;
        break; // Medium
      case 3:
        sizePx = 84;
        break; // Large
    }

    Color baseColor = piece.player == 1 ? FunkyColors.coral : FunkyColors.sky;

    return AnimatedScale(
      duration: const Duration(milliseconds: 200),
      scale: isSelected ? 1.12 : 1,
      child: AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: sizePx,
      height: sizePx,
      decoration: BoxDecoration(
        color: baseColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: isSelected ? FlatColors.day : Colors.white,
          width: isSelected ? 4 : 3,
        ),
        boxShadow: [
          if (isSelected)
            BoxShadow(
              color: FlatColors.day.withValues(alpha: 0.55),
              blurRadius: 14,
              spreadRadius: 2,
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Eyes
          Positioned(
            top: sizePx * 0.25,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildEye(sizePx),
                SizedBox(width: sizePx * 0.1),
                _buildEye(sizePx),
              ],
            ),
          ),
          // Mouth (Teeth)
          Positioned(
            bottom: sizePx * 0.15,
            child: Container(
              width: sizePx * 0.6,
              height: sizePx * 0.25,
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(sizePx * 0.3),
                  bottomRight: Radius.circular(sizePx * 0.3),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(
                  3,
                  (index) => Container(
                    width: sizePx * 0.12,
                    height: sizePx * 0.15,
                    decoration: BoxDecoration(
                      color: FlatColors.tileWhite,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(sizePx * 0.05),
                        bottomRight: Radius.circular(sizePx * 0.05),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildEye(double sizePx) {
    return Container(
      width: sizePx * 0.25,
      height: sizePx * 0.25,
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Container(
          margin: EdgeInsets.only(top: sizePx * 0.05, right: sizePx * 0.05),
          width: sizePx * 0.1,
          height: sizePx * 0.1,
          decoration: const BoxDecoration(
            color: Colors.black,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _buildGridCell(int row, int col) {
    final stack = _board[row][col];
    final topPiece = stack.isNotEmpty ? stack.last : null;
    final isSelected = _selectedRow == row && _selectedCol == col;
    final hasSelection = _selectedRow != null || _selectedCol != null;
    final showDropHint = hasSelection && topPiece == null;

    return GestureDetector(
      key: ValueKey('gobblet_cell_${row}_$col'),
      onTap: () => _handleTap(row, col),
      child: Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: FlatColors.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? FlatColors.day : FlatColors.border,
            width: isSelected ? 4 : 2,
          ),
        ),
        child: Center(
          child: topPiece != null
              ? _buildPieceWidget(topPiece, isSelected: isSelected)
              : showDropHint
                  ? Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: FlatColors.ink.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
        ),
      ),
    );
  }

  Widget _buildInventory(int player) {
    final isOnlineMyTurn =
        !widget.online ||
        (widget.isHost && player == 1) ||
        (!widget.isHost && player == 2);
    final isCurrent =
        _currentPlayer == player && !_isGameOver && isOnlineMyTurn;
    final color = FlatColors.tileWhite;
    final borderColor = player == 1
        ? FlatColors.playerRed
        : FlatColors.playerBlue;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCurrent ? borderColor : FlatColors.border,
          width: isCurrent ? 3 : 2,
        ),
      ),
      child: Column(
        children: [
          Text(
            widget.online
                ? (widget.isHost && player == 1) ||
                          (!widget.isHost && player == 2)
                      ? 'أنت (${player == 1 ? 'أحمر' : 'أزرق'})'
                      : '${widget.opponentName ?? 'المنافس'} (${player == 1 ? 'أحمر' : 'أزرق'})'
                : player == 1
                ? 'اللاعب الأحمر'
                : 'اللاعب الأزرق',
            style: flatCairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: player == 1 ? FlatColors.playerRed : FlatColors.playerBlue,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(3, (sizeIndex) {
              final count = _inventory[player - 1][sizeIndex];
              final isSelected =
                  _selectedRow == -1 &&
                  _selectedCol == sizeIndex &&
                  _currentPlayer == player;

              return GestureDetector(
                key: ValueKey('gobblet_inv_${player}_$sizeIndex'),
                onTap: isCurrent ? () => _selectFromInventory(sizeIndex) : null,
                child: Opacity(
                  opacity: count > 0 ? 1.0 : 0.3,
                  child: Column(
                    children: [
                      _buildPieceWidget(
                        Piece(player: player, size: sizeIndex + 1),
                        isSelected: isSelected,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'x$count',
                        style: flatCairo(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'جوبلت',
        backgroundColor: FunkyColors.pink,
        showAi: false,
        body: GameIntroWidget(
          title: 'جوبلت',
          icon: '🔵',
          description:
              'اللعبة الاستراتيجية الممتعة! حاول تعمل صف من تلات قطع، بس خلي بالك.. القطع الكبيرة ممكن تاكل القطع الصغيرة!\n\nمين هيعرف يسيطر على البورد؟',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    return OfflineGameScaffold(
      title: 'جوبلت',
      backgroundColor: FlatColors.bg,
      showAi: false,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 8),

              // Player 2 Inventory (Top)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildInventory(2),
              ),

              const SizedBox(height: 6),

              // شريط الدور: مين عليه الدور وإيه المطلوب منه، من غير ما تقرا
              // البانلين وتحسبها بنفسك.
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: _currentPlayer == 1
                      ? FlatColors.playerRed.withValues(alpha: 0.12)
                      : FlatColors.playerBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _currentPlayer == 1
                        ? FlatColors.playerRed
                        : FlatColors.playerBlue,
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_circle_fill,
                        size: 20,
                        color: _currentPlayer == 1
                            ? FlatColors.playerRed
                            : FlatColors.playerBlue),
                    const SizedBox(width: 8),
                    Text(
                      'دور ${_currentPlayer == 1 ? 'اللاعب الأحمر' : 'اللاعب الأزرق'} — اختار قطعة من قطعك',
                      style: flatCairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _currentPlayer == 1
                            ? FlatColors.playerRed
                            : FlatColors.playerBlue,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Game Board
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(12),
                decoration: FlatDecor.card(radius: 24),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Column(
                    children: List.generate(3, (row) {
                      return Expanded(
                        child: Row(
                          children: List.generate(3, (col) {
                            return Expanded(child: _buildGridCell(row, col));
                          }),
                        ),
                      );
                    }),
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Player 1 Inventory (Bottom)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildInventory(1),
              ),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
