import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:shared_preferences/shared_preferences.dart';

class SocketService {
  static final SocketService _instance = SocketService._internal();
  io.Socket? _socket;
  bool _initialized = false;
  int _lastPlayerSyncTime = 0; // Sequence tracker
  int _lastPlayerProcessTime = 0; // Throttling timer

  static const String _serverUrl = 'https://elshla-production.onrender.com';

  /// Test seam: point the client at another server (e.g. a local backend).
  static String? debugServerUrl;

  String? currentRoomCode;
  String? currentPlayerName;
  String? currentAvatar;
  final List<Map<String, dynamic>> chatMessages = [];
  bool isChatOpen = false;

  // Global player list for synchronization
  List<Map<String, dynamic>> currentPlayers = [];
  final _playersController =
      StreamController<List<Map<String, dynamic>>>.broadcast();
  Stream<List<Map<String, dynamic>>> get playersStream =>
      _playersController.stream;

  // Reaction handling
  final _reactionController = StreamController<String>.broadcast();
  Stream<String> get reactionStream => _reactionController.stream;

  // Chat broadcasting for previews
  final _chatController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get chatStream => _chatController.stream;

  factory SocketService() => _instance;
  SocketService._internal();

  /// Test seam: when set, [socket] returns this instance and [initSocket]
  /// never creates a real connection. Use a socket built with
  /// {'autoConnect': false, 'reconnection': false} so no timers are pending.
  @visibleForTesting
  static io.Socket? debugSocket;

  /// Test seam: when true, screens skip periodic socket timers that widget
  /// tests cannot cancel.
  @visibleForTesting
  static bool isTesting = false;

  io.Socket get socket {
    if (debugSocket != null) return debugSocket!;
    if (_socket == null) {
      _init();
    }
    return _socket!;
  }

  bool get isConnected => _socket?.connected ?? false;

  Future<void> setRoomContext(
    String code,
    String name, {
    String? avatar,
  }) async {
    // If room changed, clear stale data immediately
    if (currentRoomCode != code) {
      currentPlayers.clear();
      chatMessages.clear();
      _playersController.add([]);
      _lastMoveSeq = 0;
    }

    currentRoomCode = code;
    currentPlayerName = name;
    currentAvatar = avatar;

    // Persist for smart reconnect
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_room_code', code);
    await prefs.setString('last_player_name', name);
    if (avatar != null) await prefs.setString('last_avatar', avatar);
    await prefs.setInt(
      'last_session_time',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> clearRoomContext() async {
    currentRoomCode = null;
    currentPlayerName = null;
    currentAvatar = null;
    chatMessages.clear();
    currentPlayers.clear();
    _playersController.add([]);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_room_code');
    await prefs.remove('last_player_name');
    await prefs.remove('last_avatar');
    await prefs.remove('last_session_time');
    await prefs.remove('last_resume_token');
    await prefs.remove('last_resume_room');
    _resumeToken = null;
    _resumeTokenRoom = null;
  }

  Map<String, dynamic> buildRoomPayload(Map<String, dynamic> base) {
    if (currentRoomCode == null) return base;

    final code = currentRoomCode!;
    final int? codeInt = int.tryParse(code.toString());

    return {
      ...base,
      'roomCode': code,
      'room_code': code,
      'room': code,
      'roomId': code,
      'room_id': code,
      'roomName': code,
      'room_name': code,
      if (codeInt != null) ...{
        'roomCodeInt': codeInt,
        'roomIdInt': codeInt,
        'room_id_int': codeInt,
        'id': codeInt,
      },
    };
  }

  void emitReaction(String emoji) {
    if (currentRoomCode != null) {
      _reactionController.add(emoji);

      final payload = buildRoomPayload({
        'emoji': emoji,
        'text': emoji,
        'type': 'emoji',
      });

      // The server relays 'send_reaction' to the room as 'receive_reaction'.
      // (The old game_move fallback leaked emoji reactions into chat, and
      // the other event names have no server handler.)
      socket.emit('send_reaction', payload);
    }
  }

  void sendMessage(String text) {
    if (currentRoomCode == null) return;

    final String msgId =
        '${DateTime.now().millisecondsSinceEpoch}_${currentPlayerName}_local';
    final msgPayload = buildRoomPayload({
      'message': text,
      'text': text,
      'msg': text,
      'playerName': currentPlayerName,
      'name': currentPlayerName,
      'avatar': currentAvatar,
      'timestamp': DateTime.now().toIso8601String(),
      'msgId': msgId,
    });

    // 1. Local Echo for immediate feedback
    if (!chatMessages.any((m) => m['msgId'] == msgId)) {
      chatMessages.add(msgPayload);
      _chatController.add(msgPayload);
    }

    // 2. Broadcast to all possible event names for max compatibility
    socket.emit('chat_message', msgPayload);
    socket.emit('send_message', msgPayload);
    socket.emit('message', msgPayload);
    socket.emit('chat', msgPayload);

    // 3. Generic game move for specific server patterns. This is the path
    // that actually reaches other players on our server, so it goes
    // through sendGameMove: exactly-once even if the send races a drop,
    // and rejoining clients replay what they missed.
    sendGameMove(currentRoomCode, {'type': 'chat', ...msgPayload});
  }

  // Server-issued, unguessable credential for our seat in one room. The
  // server only reclaims a seat for the socket that presents it, so a
  // same-name stranger cannot take over a dropped seat or read its private
  // replay. Held in memory plus prefs (survives an app restart inside the
  // recovery window); tied to the room code it was issued for.
  String? _resumeToken;
  String? _resumeTokenRoom;

  void _storeResumeToken(dynamic data) {
    if (data is! Map) return;
    final t = data['resumeToken'];
    final code = (data['roomCode'] ?? currentRoomCode)?.toString();
    if (t is! String || t.isEmpty || code == null) return;
    _resumeToken = t;
    _resumeTokenRoom = code;
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('last_resume_token', t);
      prefs.setString('last_resume_room', code);
    });
  }

  // Highest game_move sequence number seen in the current room; sent with
  // join_room on reconnect so the server replays only what we missed.
  int _lastMoveSeq = 0;

  Timer? _keepAliveTimer;

  // Moves sent but not yet acked by the server. A send that races a
  // transport close is written into a dying connection and lost silently,
  // so "sent while connected" proves nothing: every move stays here until
  // the server's move_ack lands, and unacked moves are resent on rejoin
  // (the server dedupes by __moveId, so resends are exactly-once).
  final List<Map<String, dynamic>> _unackedMoves = [];
  int _moveCounter = 0;

  /// Send a game move exactly once, however the connection behaves.
  /// Games should call this, never socket.emit('game_move', ...).
  void sendGameMove(String? roomCode, Map<String, dynamic> moveData) {
    if (roomCode == null) {
      debugPrint('sendGameMove ignored: no room code');
      return;
    }
    final payload = <String, dynamic>{
      'roomCode': roomCode,
      'moveData': <String, dynamic>{
        ...moveData,
        '__moveId':
            'mv-${_moveCounter++}-${DateTime.now().microsecondsSinceEpoch}',
      },
    };
    _unackedMoves.add(payload);
    if (_unackedMoves.length > 200) _unackedMoves.removeAt(0);
    if (_socket != null && _socket!.connected) {
      _socket!.emit('game_move', payload);
    }
  }

  void _onMoveAck(dynamic data) {
    if (data is! Map) return;
    final mid = data['__moveId'];
    if (mid == null) return;
    _unackedMoves.removeWhere(
      (m) => m['moveData'] is Map && (m['moveData'] as Map)['__moveId'] == mid,
    );
  }

  /// Resend everything unacked (the server dedupes what it already saw).
  void _flushMoveOutbox() {
    if (_socket == null || !_socket!.connected) return;
    for (final m in List<Map<String, dynamic>>.from(_unackedMoves)) {
      _socket!.emit('game_move', m);
    }
  }

  /// Test/lifecycle seam: cancel the keep-alive and close the socket.
  /// The production app never calls this (the service is a singleton for
  /// the app's lifetime); widget tests need it so the periodic timer does
  /// not outlive the test.
  void disposeService() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    _socket?.dispose();
  }

  void initSocket() {
    if (debugSocket != null) return;
    if (_initialized && _socket != null) {
      if (!_socket!.connected) {
        _socket!.connect();
      }
      return;
    }
    _init();
  }

  void _init() {
    _initialized = true;

    // Try to load last session from SharedPreferences for auto-recovery
    _loadStoredSession();

    _socket = io.io(debugServerUrl ?? _serverUrl, <String, dynamic>{
      'transports': ['websocket'], // FORCED V2: Avoid polling upgrade issues
      'autoConnect': true,
      'forceNew': true,
      'multiplex': false,
      'reconnection': true,
      'reconnectionAttempts': 100, // Reasonable cap
      'reconnectionDelay': 1000,
      'timeout': 20000,
      // The server pings every 10s and waits 60s for the pong. The client
      // default (25s ping + 20s timeout) gives up after ~45s of silence,
      // which a cell handoff or a stalled tunnel can exceed - and a drop
      // mid-move is what loses a player's turn. Match the server's patience.
      'pingInterval': 25000,
      'pingTimeout': 60000,
      'extraHeaders': {
        'connection': 'keep-alive',
        'x-client-platform': kIsWeb ? 'web' : 'mobile',
      },
    });

    _socket!.onConnect((_) {
      debugPrint('Socket Connected: ${_socket!.id}');
      _performJoin();
      _addSystemMessage('متصل بالسيرفر ✅');
    });

    // Player update events
    final List<String> playerEvents = [
      'players_updated',
      'update_players',
      'room_players',
      'players',
      'player_list',
      'player_left',
      'room_users',
      'list_players',
      'sync_players',
      'host_joined',
      'host_info',
    ];

    for (var event in playerEvents) {
      _socket!.on(event, (data) {
        // Implement a 200ms throttle for incoming player updates
        _processIncomingPlayers(data);
      });
    }

    final List<String> reactionEvents = [
      'receive_reaction',
      'reaction',
      'new_reaction',
      'emoji',
      'reaction_received',
      'room_reaction',
      'room_emoji',
      'receive_emoji',
    ];
    for (var event in reactionEvents) {
      _socket!.on(event, (data) {
        final emoji = data['emoji']?.toString() ?? data['text']?.toString();
        if (emoji != null) {
          _reactionController.add(emoji);
        }
      });
    }

    // --- REFINED CHAT LISTENERS ---
    final List<String> chatEvents = [
      'receive_chat_message', 'chat_message', 'message', 'new_chat_message',
      'receive_message', 'send_message', 'new_message', 'chat', 'msg',
      'game_move', // Added for generic server compatibility
    ];

    for (var event in chatEvents) {
      _socket!.on(event, (data) => _processIncomingChat(data));
    }

    // Track the server's per-room move sequence for resync-on-rejoin.
    // move_ack carries the seq of our own moves (the relay skips the sender).
    for (final seqEvent in ['game_move', 'move_ack']) {
      _socket!.on(seqEvent, (data) {
        if (data is Map && data['__seq'] is int) {
          _lastMoveSeq = data['__seq'] as int;
        }
      });
    }
    _socket!.on('move_ack', _onMoveAck);
    _socket!.on('room_created', _storeResumeToken);
    _socket!.on('join_success', _storeResumeToken);
    // A closed or expired room leaves nothing to recover: drop the stored
    // session and credential so a later reconnect cannot chase a dead room.
    _socket!.on('room_closed', (_) => clearRoomContext());
    _socket!.on('error_message', (d) {
      final m = d is Map ? d['message']?.toString() ?? '' : '';
      if (m.contains('الغرفة غير موجودة')) clearRoomContext();
    });

    _socket!.onAny((event, data) {
      if ([
        'connect',
        'disconnect',
        'reconnect',
        'ping',
        'pong',
      ].contains(event)) {
        return;
      }
      // The resume credential must never reach logs.
      final shown = (data is Map && data.containsKey('resumeToken'))
          ? {...data, 'resumeToken': '<redacted>'}
          : data;
      debugPrint('SOCKET_ANY: $event -> $shown');
      // If we see an unknown event, let the user know for debugging
      if (!chatEvents.contains(event) && !playerEvents.contains(event)) {
        // _addSystemMessage('حدث مستلم: $event'); // Can be noisy, keep for deep debug
      }
    });

    // Removed redundant onConnect listener

    _socket!.onReconnect((_) {
      debugPrint('Socket Reconnected');
      revalidateSession();
      _addSystemMessage('تمت إعادة الاتصال 🔄');
    });

    _socket!.onDisconnect((data) {
      debugPrint('Socket Disconnected: $data');
      _addSystemMessage('فُقد الاتصال ⚠️');
    });

    _socket!.onConnectError((data) {
      debugPrint('Socket Connect Error: $data');
      _addSystemMessage('فشل الاتصال: $data ❌');
      // If stuck in connect error, try a hard reset after delay
      Timer(const Duration(seconds: 5), () {
        if (!_socket!.connected) {
          debugPrint('Stuck in error, forcing hard reconnect...');
          _socket!.connect();
        }
      });
    });
    _socket!.onError((data) {
      debugPrint('Socket Error: $data');
      _addSystemMessage('خطأ تقني: $data ⚠️');
    });

    // Keep-alive mechanism (Reduced to 12s to stay within Railway/Render timeouts)
    _keepAliveTimer = Timer.periodic(const Duration(seconds: 12), (timer) {
      if (_socket != null && _socket!.connected) {
        _socket!.emit('heartbeat', {
          'timestamp': DateTime.now().toIso8601String(),
          'roomId': currentRoomCode,
        });
      } else if (_socket != null && !_socket!.connected) {
        // Preventive reconnect try
        _socket!.connect();
      }
    });

    _socket!.connect();
  }

  Future<void> _loadStoredSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCode = prefs.getString('last_room_code');
      final lastName = prefs.getString('last_player_name');
      final lastAvatar = prefs.getString('last_avatar');
      final lastTime = prefs.getInt('last_session_time') ?? 0;
      _resumeToken ??= prefs.getString('last_resume_token');
      _resumeTokenRoom ??= prefs.getString('last_resume_room');

      // Only recover if session is less than 30 minutes old
      final now = DateTime.now().millisecondsSinceEpoch;
      if (lastCode != null && lastName != null && (now - lastTime < 1800000)) {
        currentRoomCode = lastCode;
        currentPlayerName = lastName;
        currentAvatar = lastAvatar;
        debugPrint('Recovered session for room: $currentRoomCode');

        // If socket is already connected but we weren't in the room, re-join
        if (_socket != null && _socket!.connected) {
          _performJoin();
        }
      }
    } catch (e) {
      debugPrint('Error loading stored session: $e');
    }
  }

  void _addSystemMessage(String text) {
    final msg = {
      'message': text,
      'playerName': 'النظام',
      'isSystem': true,
      'timestamp': DateTime.now().toIso8601String(),
    };
    chatMessages.add(msg);
    // Hard cap for production: Keep only the latest 100 messages to prevent OOM
    if (chatMessages.length > 100) {
      chatMessages.removeAt(0);
    }
    _chatController.add(msg);
  }

  void forceRoomSync() {
    revalidateSession();
  }

  /// Hard reconnect for a transport that looks alive but is not passing
  /// frames (a stalled proxy can keep the client's "connected" flag true).
  /// A soft rejoin writes into that dead pipe, so the move never leaves.
  void forceReconnect() {
    if (_socket == null) return;
    debugPrint('Forcing hard reconnect');
    _socket!.disconnect();
    _socket!.connect();
  }

  void revalidateSession() {
    if (currentRoomCode != null && isConnected) {
      debugPrint('Re-validating session for room $currentRoomCode');
      _performJoin();
    }
  }

  void _performJoin() {
    if (currentRoomCode != null && currentPlayerName != null) {
      final dynamic code = currentRoomCode;
      final int? codeInt = int.tryParse(code.toString());
      final Map<String, dynamic> joinPayload = {
        'roomCode': code,
        'room_code': code,
        'room': code,
        'roomId': code,
        'room_id': code,
        'roomName': code,
        'room_name': code,
        if (codeInt != null) ...{
          'roomCodeInt': codeInt,
          'roomIdInt': codeInt,
          'room_id_int': codeInt,
          'id': codeInt,
        },
        'playerName': currentPlayerName,
        'name': currentPlayerName,
        'nickname': currentPlayerName,
        'username': currentPlayerName,
        'avatar': currentAvatar,
        'lastMoveSeq': _lastMoveSeq,
        if (_resumeToken != null && _resumeTokenRoom == code.toString())
          'resumeToken': _resumeToken,
      };
      _socket!.emit('join_room', joinPayload);
      _socket!.emit('join', joinPayload);
      _socket!.emit('joinRoom', joinPayload);
      // Order is preserved on the socket: the server processes our join
      // before these moves, so they relay to the re-formed room.
      _flushMoveOutbox();

      debugPrint('Socket Emitted Join for $code');
    }
  }

  void _processIncomingPlayers(dynamic rawData) {
    if (rawData == null) return;

    final int now = DateTime.now().millisecondsSinceEpoch;
    // Throttle: Max 1 update per 200ms to keep UI smooth under load
    if (now - _lastPlayerProcessTime < 200) return;
    _lastPlayerProcessTime = now;

    // Production stability: Ignore stale updates if they arrive out of order
    if (now < _lastPlayerSyncTime) return;
    _lastPlayerSyncTime = now;

    try {
      final Map<String, dynamic> normalizedData;
      if (rawData is List) {
        // If the server sends a raw list of players, wrap it in a map for consistent processing
        normalizedData = <String, dynamic>{'players': rawData};
      } else if (rawData is Map) {
        normalizedData = Map<String, dynamic>.from(rawData);
      } else {
        return;
      }

      final List<dynamic> rawPlayers =
          normalizedData['players'] ??
          normalizedData['playerList'] ??
          normalizedData['users'] ??
          [];

      currentPlayers = rawPlayers.map((p) {
        final Map<String, dynamic> player = Map<String, dynamic>.from(p);
        // Normalize isHost to boolean
        final rawHost =
            player['isHost'] ?? player['host'] ?? player['isAdmin'] ?? false;
        player['isHost'] =
            (rawHost == true ||
            rawHost == 1 ||
            rawHost == 'true' ||
            rawHost == '1');
        return player;
      }).toList();

      _playersController.add(currentPlayers);
    } catch (e) {
      debugPrint('Error parsing players: $e');
    }
  }

  void _processIncomingChat(dynamic data) {
    if (data == null) return;

    Map<String, dynamic> msg = {};
    try {
      if (data is Map) {
        // Handle game_move structure: { roomCode: ..., moveData: { ... } }
        if (data.containsKey('moveData') && data['moveData'] is Map) {
          final moveData = Map<String, dynamic>.from(data['moveData']);
          // Only process if it looks like a chat or has a message.
          // Reactions (type emoji/reaction) are NOT chat: older builds
          // relayed them through game_move and they leaked into chat.
          if (moveData['type'] == 'emoji' || moveData['type'] == 'reaction') {
            return;
          }
          if (moveData['type'] == 'chat' ||
              moveData.containsKey('message') ||
              moveData.containsKey('text')) {
            msg = moveData;
          } else {
            return; // Ignore other game moves
          }
        } else {
          msg = Map<String, dynamic>.from(data);
        }
      } else if (data is String) {
        try {
          final decoded = jsonDecode(data);
          if (decoded is Map) {
            msg = Map<String, dynamic>.from(decoded);
          } else {
            msg = {'message': decoded.toString()};
          }
        } catch (_) {
          msg = {'message': data};
        }
      } else {
        msg = {'message': data.toString()};
      }
    } catch (e) {
      debugPrint('Error parsing chat message: $e');
      return;
    }

    if (msg.isEmpty) return;

    // Robust text extraction
    final rawText =
        msg['message']?.toString() ??
        msg['text']?.toString() ??
        msg['msg']?.toString() ??
        msg['content']?.toString() ??
        msg['body']?.toString() ??
        '';

    if (rawText.isEmpty && msg['type'] != 'chat') {
      return; // Skip empty non-chat messages
    }

    // Robust name extraction
    final rawName =
        msg['playerName']?.toString() ??
        msg['name']?.toString() ??
        msg['senderName']?.toString() ??
        msg['sender']?.toString() ??
        msg['nickname']?.toString() ??
        msg['username']?.toString() ??
        (msg['user'] is Map
            ? (msg['user']['name'] ?? msg['user']['nickname'])?.toString()
            : null) ??
        'لاعب';

    final String? msgId = (msg['msgId'] ?? msg['id'] ?? msg['messageId'])
        ?.toString();
    final String textLower = rawText.trim().toLowerCase();
    final String nameLower = rawName.trim().toLowerCase();

    // 1. Check by msgId (Primary)
    if (msgId != null) {
      bool exists = chatMessages.any(
        (m) => (m['msgId'] ?? m['id'])?.toString() == msgId,
      );
      if (exists) {
        debugPrint('DEDUPLICATION: Skipping message by ID: $msgId');
        return;
      }
    }

    // 2. Check by content + sender (Fallback for servers that strip msgId)
    final now = DateTime.now();
    bool contentExists = chatMessages.any((m) {
      if (m['isSystem'] == true) return false;
      final mText = (m['message'] ?? m['text'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final mName = (m['playerName'] ?? m['name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      // Use logical cross-check: if it has a timestamp, use it, otherwise assume it's recent
      String? mTimestamp = m['timestamp'];
      DateTime mTime = (mTimestamp != null)
          ? DateTime.tryParse(mTimestamp) ?? now
          : now;

      return mText == textLower &&
          mName == nameLower &&
          now.difference(mTime).inSeconds.abs() < 2;
    });

    if (contentExists) {
      debugPrint('DEDUPLICATION: Skipping message by content/sender proximity');
      return;
    }

    debugPrint('CHAT_MESSAGE RECEIVED: $msg');

    // Robust avatar extraction
    final rawAvatar =
        msg['avatar']?.toString() ??
        (msg['user'] is Map ? msg['user']['avatar']?.toString() : null);

    msg['playerName'] = rawName;
    msg['name'] = rawName;
    msg['message'] = rawText;
    msg['text'] = rawText;
    if (rawAvatar != null) msg['avatar'] = rawAvatar;

    if (msg['timestamp'] == null) {
      msg['timestamp'] = DateTime.now().toIso8601String();
    }

    chatMessages.add(msg);
    _chatController.add(msg);
  }
}
