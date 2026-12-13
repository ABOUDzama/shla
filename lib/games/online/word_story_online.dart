import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// كلمة بكلمة (أونلاين): الشلة بتبني قصة كلمة كلمة بالدور، وبعدين القصة
/// بتتقري كلها. المضيف هو اللي بيدير الدور والترتيب.
class WordStoryOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const WordStoryOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<WordStoryOnline> createState() => _WordStoryOnlineState();
}

class _WordStoryOnlineState extends State<WordStoryOnline> {
  static const String _game = 'word_story';

  String _phase = 'lobby'; // lobby, writing, reveal
  int _story = 1;
  int _wordsPerStory = 12;
  String _currentPlayer = '';
  final List<Map<String, String>> _words = []; // {name, word}
  final TextEditingController _ctrl = TextEditingController();
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    SocketService().socket.off('game_move', _onMove);
    super.dispose();
  }

  void _emit(Map<String, dynamic> moveData) {
    moveData['gameName'] = _game;
    // The server relays a move to everyone except its sender, so a host would
    // never see its own state changes. Apply it locally first, exactly the way
    // guests apply it when it arrives.
    if (widget.isHost) {
      _onMove({'moveData': _ownMove(moveData)});
    }
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  /// A one-level copy of a move, so applying it locally cannot alias the
  /// host's own state: a handler that clears a map or list before refilling it
  /// from the move would otherwise wipe the very data it is reading.
  Map<String, dynamic> _ownMove(Map<String, dynamic> moveData) => {
    for (final e in moveData.entries)
      e.key: e.value is Map
          ? Map<String, dynamic>.from(e.value as Map)
          : e.value is List
          ? List<dynamic>.from(e.value as List)
          : e.value,
  };

  List<String> get _names {
    final out = <String>{};
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map) {
        final n = p['name']?.toString();
        if (n != null && n.isNotEmpty) out.add(n);
      }
    }
    if (widget.playerName != null) out.add(widget.playerName!);
    return out.toList();
  }

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data as Map);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'story_start':
        _story = (move['story'] as num?)?.toInt() ?? 1;
        _wordsPerStory = (move['wordsPerStory'] as num?)?.toInt() ?? 12;
        _currentPlayer = move['currentPlayer']?.toString() ?? '';
        _words.clear();
        _sent = false;
        _ctrl.clear();
        AudioService.playSuccess();
        setState(() => _phase = 'writing');
        break;
      case 'word':
        final name = move['playerName']?.toString() ?? 'لاعب';
        final word = move['word']?.toString() ?? '';
        if (word.isEmpty) return;
        setState(() {
          _words.add({'name': name, 'word': word});
          _sent = false;
          _ctrl.clear();
        });
        if (widget.isHost) _hostAdvance();
        break;
      case 'turn':
        _currentPlayer = move['currentPlayer']?.toString() ?? '';
        _sent = false;
        setState(() {});
        break;
      case 'story_end':
        if (move['words'] is List) {
          _words
            ..clear()
            ..addAll(
              (move['words'] as List).map(
                (e) => {
                  'name': (e as Map)['name']?.toString() ?? '',
                  'word': e['word']?.toString() ?? '',
                },
              ),
            );
        }
        HapticService.success();
        setState(() => _phase = 'reveal');
        break;
    }
  }

  // ---- Host ----

  void _hostStartStory() {
    if (!widget.isHost) return;
    final names = _names;
    _emit({
      'type': 'story_start',
      'story': _story,
      'wordsPerStory': _wordsPerStory,
      'currentPlayer': names.isEmpty
          ? (widget.playerName ?? 'لاعب')
          : names.first,
    });
  }

  void _hostAdvance() {
    if (!widget.isHost) return;
    if (_words.length >= _wordsPerStory) {
      _emit({'type': 'story_end', 'words': _words});
      return;
    }
    final names = _names;
    if (names.isEmpty) return;
    final next = names[_words.length % names.length];
    _emit({'type': 'turn', 'currentPlayer': next});
    setState(() => _currentPlayer = next);
  }

  // ---- Player ----

  void _sendWord() {
    final word = _ctrl.text.trim();
    if (word.isEmpty || _sent) return;
    if (_currentPlayer != (widget.playerName ?? '')) return;
    AudioService.playClick();
    setState(() => _sent = true);
    _emit({
      'type': 'word',
      'playerName': widget.playerName ?? 'لاعب',
      'word': word,
    });
  }

  String get _storyText => _words.map((e) => e['word']).join(' ');

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'كلمة بكلمة (أونلاين)',
      backgroundColor: FunkyColors.sky,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'writing' => _buildWriting(),
          'reveal' => _buildReveal(),
          _ => _buildLobby(),
        },
      ),
    );
  }

  Widget _buildLobby() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('📖', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'كلمة بكلمة',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'كل واحد بيضيف كلمة واحدة بالدور، وفي الآخر القصة كلها بتتقري. 12 كلمة في كل قصة.',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'ابدأ القصة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStartStory,
          )
        else
          Text(
            'مستنيين المضيف يبدأ',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildWriting() {
    final mine = _currentPlayer == (widget.playerName ?? '');
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'قصة $_story · ${_words.length}/$_wordsPerStory كلمة',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            constraints: const BoxConstraints(minHeight: 110),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: FlatColors.border),
            ),
            child: Text(
              _storyText.isEmpty ? '...' : _storyText,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: flatCairo(fontSize: 17, color: FlatColors.ink),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'دور $_currentPlayer',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (mine && !_sent) ...[
            TextField(
              controller: _ctrl,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: flatCairo(fontSize: 16, color: FlatColors.ink),
              decoration: InputDecoration(
                hintText: 'كلمة واحدة...',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onSubmitted: (_) => _sendWord(),
            ),
            const SizedBox(height: 10),
            FunkyButton(
              label: 'ضيف الكلمة',
              accent: FlatColors.tilePastels[2],
              icon: Icons.send_rounded,
              onPressed: _sendWord,
            ),
          ] else
            Text(
              mine ? 'الكلمة وصلت ✅' : 'مستنيين كلمة $_currentPlayer',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 14, color: FlatColors.ink),
            ),
          if (widget.isHost) ...[
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => _emit({'type': 'story_end', 'words': _words}),
              child: Text(
                'اقفل القصة واعرضها',
                style: flatCairo(fontSize: 13, color: FlatColors.ink),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReveal() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('📖', style: TextStyle(fontSize: 60)),
        const SizedBox(height: 10),
        Text(
          'قصتكم',
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: FlatColors.border),
          ),
          child: Text(
            _storyText,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: flatCairo(fontSize: 18, color: FlatColors.ink),
          ),
        ),
        const SizedBox(height: 18),
        if (widget.isHost)
          FunkyButton(
            label: 'قصة جديدة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.refresh_rounded,
            onPressed: () {
              setState(() => _story += 1);
              _hostStartStory();
            },
          ),
      ],
    );
  }
}
