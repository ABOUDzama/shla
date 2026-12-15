import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/online_game_meta.dart';
import '../widgets/online_intro_gate.dart';
import '../games/online/xo_game_online.dart';
import '../games/online/seega_game_online.dart';
import '../games/online/gobblet_game_online.dart';
import '../games/online/quiz_game_online.dart';
import '../games/online/tick_tock_boom_online.dart';
import '../games/online/multi_touch_screen_online.dart';
import '../games/online/balance_game_online.dart';
import '../games/online/five_seconds_game_online.dart';
import '../games/online/reverse_quiz_online.dart';
import '../games/online/odd_one_out_online.dart';
import '../games/online/first_letter_game_online.dart';
import '../games/online/opposite_day_online.dart';
import '../games/online/who_am_i_game_online.dart';
import '../games/online/word_chain_game_online.dart';
import '../games/online/truth_or_dare_game_online.dart';
import '../games/online/pictionary_game_online.dart';
import '../games/online/codenames_game_online.dart';
import '../games/online/spy_game_online.dart';
import '../games/online/undercover_game_online.dart';
import '../games/online/mafia_game_online.dart';
import '../games/online/wavelength_game_online.dart';
import '../games/online/heads_up_game_online.dart';
import '../games/online/just_one_game_online.dart';
import '../games/online/psych_game_online.dart';
import '../games/online/never_have_i_online.dart';
import '../games/online/proverb_online.dart';
import '../games/online/who_said_online.dart';
import '../games/online/ai_real_online.dart';
import '../games/online/ghost_word_online.dart';
import '../games/online/pair_quiz_online.dart';
import '../games/online/wink_murder_online.dart';
import '../games/online/three_rounds_online.dart';
import '../games/online/fake_artist_online.dart';
import '../games/online/reactor_quiz_online.dart';
import '../games/online/love_letter_online.dart';
import '../games/online/blocade_online.dart';
import '../games/online/domino_online.dart';
import '../games/online/ludo_online.dart';
import '../games/online/bluff_online.dart';
import '../games/online/password_online.dart';
import '../games/online/travel_bag_online.dart';
import '../games/online/word_story_online.dart';
import '../games/online/would_rather_game_online.dart';
import '../games/online/charades_game_online.dart';
import '../games/online/truth_or_lie_game_online.dart';
import '../games/online/bus_complete_game_online.dart';
import '../games/online/most_likely_game_online.dart';
import '../games/online/taboo_game_online.dart';
import '../games/online/memory_game_online.dart';
import '../games/online/emoji_guess_game_online.dart';
import '../games/online/ranking_challenge_game_online.dart';
import '../services/socket_service.dart' as ss;
import '../services/haptic_service.dart';
import '../widgets/voice_chat_widget.dart';
import '../widgets/chat_widget.dart';
import '../widgets/player_avatar.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'dart:ui';
import '../services/voice_chat_service.dart';
import '../widgets/reaction_overlay.dart';
import '../theme/flat_theme.dart';

/// Covers for the online game picker: the same artwork the offline tile
/// shows, so every game looks the same wherever it appears.
const Map<String, String> _onlineCovers = {
  'xo': 'assets/tiles/xo.webp',
  'seega': 'assets/tiles/seega.webp',
  'gobblet': 'assets/tiles/goblet.webp',
  'codenames': 'assets/tiles/codenames.webp',
  'spy': 'assets/tiles/spy.webp',
  'mafia': 'assets/tiles/mafia.webp',
  'undercover': 'assets/tiles/undercover.webp',
  'wavelength': 'assets/tiles/wavelength.webp',
  'heads_up': 'assets/tiles/heads_up.webp',
  'just_one': 'assets/tiles/just_one.webp',
  'psych': 'assets/tiles/psych.webp',
  'would_rather': 'assets/tiles/would_rather.webp',
  'five_seconds': 'assets/tiles/five_seconds.webp',
  'pictionary': 'assets/tiles/draw.webp',
  'truth_or_dare': 'assets/tiles/truth_dare.webp',
  'word_chain': 'assets/tiles/word_chain.webp',
  'first_letter': 'assets/tiles/first_letter.webp',
  'tick_tock_boom': 'assets/tiles/letter_bomb.webp',
  'quiz': 'assets/tiles/questions.webp',
  'who_am_i': 'assets/tiles/who_am_i.webp',
  'ranking_challenge': 'assets/tiles/ranking.webp',
  'bus_complete': 'assets/tiles/bus.webp',
  'most_likely': 'assets/tiles/most_likely.webp',
  'taboo': 'assets/tiles/taboo.webp',
  'memory_match': 'assets/tiles/memory.webp',
  'emoji_guess': 'assets/tiles/emoji_guess.webp',
  'multi_touch': 'assets/tiles/touch.webp',
  'balance_game': 'assets/tiles/balance.webp',
  'reverse_quiz': 'assets/tiles/reverse_quiz.webp',
  'odd_one_out': 'assets/tiles/odd_one.webp',
  'opposite_game': 'assets/tiles/opposite.webp',
  'truth_or_lie': 'assets/tiles/truth_cap.webp',
  'charades': 'assets/tiles/charades.webp',
  'never_have_i': 'assets/tiles/never_have_i.webp',
  'proverb': 'assets/tiles/proverb.jpg',
  'who_said': 'assets/tiles/who_said.webp',
  'travel_bag': 'assets/tiles/travel_bag.webp',
  'password': 'assets/tiles/password.webp',
  'ai_real': 'assets/tiles/ai_real.webp',
  'ghost_word': 'assets/tiles/ghost_word.webp',
  'pair_quiz': 'assets/tiles/pair_quiz.webp',
  'wink_murder': 'assets/tiles/wink_murder.webp',
  'three_rounds': 'assets/tiles/three_rounds.webp',
  'fake_artist': 'assets/tiles/fake_artist.webp',
  'reactor_quiz': 'assets/tiles/reactor_quiz.webp',
  'love_letter': 'assets/tiles/love_letter.webp',
  'blocade': 'assets/tiles/blocade.webp',
  'ludo': 'assets/tiles/ludo.webp',
  'domino': 'assets/tiles/domino.webp',
};

class RoomScreen extends StatefulWidget {
  final String roomCode;
  final bool isHost;
  final String playerName;
  final String? avatarBase64;

  const RoomScreen({
    super.key,
    required this.roomCode,
    required this.isHost,
    required this.playerName,
    this.avatarBase64,
  });

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _players = [];
  int _unreadMessages = 0;
  bool _isNavigating = false;
  StreamSubscription? _playerSub;
  StreamSubscription? _chatSub;
  Map<String, dynamic>? _previewMsg;
  Timer? _previewTimer;
  Timer? _hostGraceTimer;
  bool _isExitingExplicitly = false;
  StreamSubscription? _speakingSub;
  bool _anybodySpeaking = false;
  Timer? _autoSyncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Don't reset messages here, they are kept in SocketService for the session
    // Reset messages and players for the new room entry
    _unreadMessages = 0;

    // Always start with only the current player when entering a room to avoid ghosts
    _players = [
      {
        'name': widget.playerName,
        'avatar': widget.avatarBase64,
        'isHost': widget.isHost,
        'id': ss.SocketService().socket.id,
      },
    ];

    // Set room context for centralized re-joining and chat
    ss.SocketService().setRoomContext(
      widget.roomCode,
      widget.playerName,
      avatar: widget.avatarBase64,
    );

    _playerSub = ss.SocketService().playersStream.listen((updatedPlayers) {
      if (!mounted) return;
      setState(() {
        _players = List.from(updatedPlayers);

        // Host Exit Logic: If I am not host, check if host is still present
        if (!widget.isHost && _players.isNotEmpty) {
          final bool hostExists = _players.any(
            (p) =>
                p['isHost'] == true ||
                p['isHost'] == 1 ||
                p['isHost'] == 'true' ||
                p['isHost'] == '1',
          );

          if (!hostExists) {
            // Host is missing, start grace period if not already running
            _hostGraceTimer ??= Timer(const Duration(seconds: 5), () {
              if (mounted) {
                Navigator.popUntil(context, (route) => route.isFirst);
              }
            });
          } else {
            // Host is back! Cancel timer
            if (_hostGraceTimer != null) {
              _hostGraceTimer?.cancel();
              _hostGraceTimer = null;
            }
          }
        }
      });
    });

    ss.SocketService().socket.on('game_selected', _onGameSelected);
    ss.SocketService().socket.on('player_left', _onPlayerLeft);
    ss.SocketService().socket.on('room_closed', _onRoomClosed);
    ss.SocketService().socket.on('player_returned_msg', _onPlayerReturnedMsg);

    _chatSub = ss.SocketService().chatStream.listen((msg) {
      if (!mounted) return;

      // robust identification of sender to avoid self-previews if server echoes back
      final sender = (msg['playerName'] ?? msg['name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final isMe = sender == widget.playerName.trim().toLowerCase();

      if (!ss.SocketService().isChatOpen && !isMe) {
        setState(() {
          _unreadMessages++;
          _previewMsg = msg;
        });

        _previewTimer?.cancel();
        _previewTimer = Timer(const Duration(seconds: 5), () {
          if (mounted) {
            setState(() => _previewMsg = null);
          }
        });
      }
    });

    // Auto-sync mechanism (every 60 seconds)
    if (!ss.SocketService.isTesting)
      _autoSyncTimer = Timer.periodic(const Duration(seconds: 60), (timer) {
        if (mounted && ss.SocketService().isConnected) {
          ss.SocketService().forceRoomSync();
          if (VoiceChatService().isInitialized) {
            VoiceChatService().makeCall(
              widget.roomCode,
              (ss.SocketService().socket.id ?? '').toString(),
            );
          }
        }
      });

    _speakingSub = VoiceChatService().speakingStream.listen((ids) {
      if (!mounted) return;
      final bool someoneSpeaking = ids.isNotEmpty;
      if (someoneSpeaking != _anybodySpeaking) {
        setState(() => _anybodySpeaking = someoneSpeaking);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('RoomScreen: Lifecycle Resumed - Syncing Socket & Voice');
      ss.SocketService().revalidateSession();

      // Production fix: Mobile OS often kills WebRTC tracks when backgrounded
      if (VoiceChatService().isInitialized) {
        VoiceChatService().resetAndRetry(widget.roomCode);
      }
    }
  }

  void _onGameSelected(dynamic data) {
    if (!mounted) return;
    _navigateToGame(data['gameName']);
  }

  void _onPlayerLeft(dynamic data) {
    // Silence is golden, as requested
  }

  void _onRoomClosed(dynamic data) {
    if (!mounted) return;
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  void _onPlayerReturnedMsg(dynamic data) {
    // Silence is golden, as requested
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _playerSub?.cancel();
    _chatSub?.cancel();
    _previewTimer?.cancel();
    _autoSyncTimer?.cancel();
    _hostGraceTimer?.cancel();
    _speakingSub?.cancel();

    ss.SocketService().socket.off('game_selected', _onGameSelected);
    ss.SocketService().socket.off('player_left', _onPlayerLeft);
    ss.SocketService().socket.off('room_closed', _onRoomClosed);
    ss.SocketService().socket.off('player_returned_msg', _onPlayerReturnedMsg);

    // Clean up communication services
    VoiceChatService().dispose();

    // Only clear context if explicitly exiting or not host
    if (_isExitingExplicitly || !widget.isHost) {
      ss.SocketService().clearRoomContext();
    }
    super.dispose();
  }

  void _selectGame(String gameName) {
    if (_isNavigating) return;
    if (_players.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انتظر انضمام لاعب آخر على الأقل')),
      );
      return;
    }
    ss.SocketService().socket.emit('select_game', {
      'roomCode': widget.roomCode,
      'gameName': gameName,
    });
  }

  void _navigateToGame(String gameName) async {
    if (_isNavigating) return;
    _isNavigating = true;

    try {
      Widget? gameScreen;
      switch (gameName) {
        case 'xo':
          gameScreen = TicTacToeGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'seega':
        case 'Seega':
          gameScreen = SeegaGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'gobblet':
        case 'Gobblet':
          gameScreen = GobbletGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'quiz':
          gameScreen = QuizGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'multi_touch':
          gameScreen = MultiTouchScreenOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'balance_game':
          gameScreen = BalanceGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'five_seconds':
          gameScreen = FiveSecondsGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'reverse_quiz':
          gameScreen = ReverseQuizOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'odd_one_out':
          gameScreen = OddOneOutOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'first_letter':
          gameScreen = FirstLetterGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'opposite_game':
          gameScreen = OppositeDayOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'who_am_i':
          gameScreen = WhoAmIGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'word_chain':
          gameScreen = WordChainGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'truth_or_dare':
          gameScreen = TruthOrDareGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'spy':
          gameScreen = SpyGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'mafia':
          gameScreen = MafiaGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'undercover':
          gameScreen = UndercoverGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'wavelength':
          gameScreen = WavelengthGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'heads_up':
          gameScreen = HeadsUpGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'just_one':
          gameScreen = JustOneGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'psych':
          gameScreen = PsychGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'ai_real':
          gameScreen = AiRealOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'ghost_word':
          gameScreen = GhostWordOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'pair_quiz':
          gameScreen = PairQuizOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'wink_murder':
          gameScreen = WinkMurderOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'three_rounds':
          gameScreen = ThreeRoundsOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'fake_artist':
          gameScreen = FakeArtistOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'reactor_quiz':
          gameScreen = ReactorQuizOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'love_letter':
          gameScreen = LoveLetterOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'blocade':
          gameScreen = BlocadeOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'domino':
          gameScreen = DominoOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'ludo':
          gameScreen = LudoOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'bluff':
          gameScreen = BluffOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'password':
          gameScreen = PasswordOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'travel_bag':
          gameScreen = TravelBagOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'word_story':
          gameScreen = WordStoryOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'who_said':
          gameScreen = WhoSaidOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'proverb':
          gameScreen = ProverbOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'never_have_i':
          gameScreen = NeverHaveIOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'would_rather':
          gameScreen = WouldRatherGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'codenames':
          gameScreen = CodenamesGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'pictionary':
          gameScreen = PictionaryGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'charades':
          gameScreen = CharadesGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'truth_or_lie':
          gameScreen = TruthOrLieGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'tick_tock_boom':
          gameScreen = TickTockBoomOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'ranking_challenge':
          gameScreen = RankingChallengeGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'bus_complete':
          gameScreen = BusCompleteGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'most_likely':
          gameScreen = MostLikelyGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'taboo':
          gameScreen = TabooGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'memory_match':
          gameScreen = MemoryGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        case 'emoji_guess':
          gameScreen = EmojiGuessGameOnline(
            isHost: widget.isHost,
            roomCode: widget.roomCode,
            playerName: widget.playerName,
            roomPlayers: _players,
          );
          break;
        default:
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('اللعبة غير متوفرة أونلاين')),
            );
          }
          return;
      }
      // «إزاي تلعب» قبل اللعبة نفسها — نفس اللي بتعمله الألعاب الأوفلاين.
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OnlineIntroGate(
            gameId: gameName,
            child: gameScreen!,
          ),
        ),
      );

      if (mounted) {
        final me = _players.firstWhere(
          (p) => p['id'] == ss.SocketService().socket.id,
          orElse: () => {'name': widget.playerName},
        );
        ss.SocketService().socket.emit('player_returned', {
          'roomCode': widget.roomCode,
          'playerName': me['name'],
        });
      }
    } finally {
      _isNavigating = false;
    }
  }

  void _copyCode() {
    Clipboard.setData(ClipboardData(text: widget.roomCode));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ الكود'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isReady = _players.length >= 2;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        final bool? shouldClose = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: Colors.white,
            title: Text(
              'مغادرة الغرفة',
              style: flatCairo(color: FlatColors.ink),
            ),
            content: Text(
              widget.isHost
                  ? 'هل تريد إغلاق الغرفة نهائياً أم إبقائها مفتوحة للآخرين؟'
                  : 'هل أنت متأكد من مغادرة الغرفة؟',
              style: flatCairo(color: FlatColors.ink.withValues(alpha: 0.75)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  'إلغاء',
                  style: flatCairo(
                    color: FlatColors.ink.withValues(alpha: 0.55),
                  ),
                ),
              ),
              if (widget.isHost)
                TextButton(
                  onPressed: () {
                    _isExitingExplicitly =
                        false; // Just navigate away, keep room
                    Navigator.pop(context, true);
                  },
                  child: Text(
                    'إبقاء مفتوحة',
                    style: flatCairo(color: FlatColors.playerBlue),
                  ),
                ),
              TextButton(
                onPressed: () {
                  _isExitingExplicitly = true; // Close for real
                  // Notify others immediately
                  ss.SocketService().socket.emit('close_room', {
                    'roomCode': widget.roomCode,
                  });
                  Navigator.pop(context, true);
                },
                child: Text(
                  widget.isHost ? 'إغلاق الغرفة' : 'مغادرة',
                  style: flatCairo(color: FlatColors.playerRed),
                ),
              ),
            ],
          ),
        );

        if (shouldClose == true && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: FlatColors.bg,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  StreamBuilder<bool>(
                    stream: Stream.periodic(
                      const Duration(seconds: 2),
                      (_) => ss.SocketService().isConnected,
                    ),
                    initialData: ss.SocketService().isConnected,
                    builder: (context, snapshot) {
                      final bool connected = snapshot.data ?? true;
                      if (connected) return const SizedBox.shrink();
                      return Container(
                        width: double.infinity,
                        color: Colors.red.withAlpha(200),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'جاري استعادة الاتصال..',
                              style: flatCairo(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  _buildHeader(),
                  Expanded(
                    // Bottom inset keeps the scroll viewport above the
                    // floating emoji picker (bottom: 20, ~64px tall), so
                    // no content is ever hidden behind it at any scroll
                    // position, not only when scrolled to the end.
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 100),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _buildRoomCodeCard(),
                            const SizedBox(height: 28),
                            Row(
                              children: [
                                Icon(
                                  Icons.people_alt_rounded,
                                  color: FlatColors.ink.withValues(alpha: 0.5),
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'اللاعبون (${_players.length})',
                                    style: flatCairo(
                                      color: FlatColors.ink.withValues(
                                        alpha: 0.55,
                                      ),
                                      fontSize: 15,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (!isReady)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: FlatDecor.button(
                                      FlatColors.tilePastels[4],
                                      radius: 20,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 10,
                                          height: 10,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: FlatColors.ink,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'بانتظار لاعبين',
                                          style: flatCairo(
                                            color: FlatColors.ink,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: FlatDecor.button(
                                      FlatColors.tilePastels[2],
                                      radius: 20,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.check_circle,
                                          color: FlatColors.ink,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'جاهز للبدء',
                                          style: flatCairo(
                                            color: FlatColors.ink,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            RepaintBoundary(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: _players
                                    .map((p) => _buildPlayerCard(p))
                                    .toList(),
                              ),
                            ),
                            if (_players.isEmpty || _players.length == 1)
                              _buildEmptySlot(),
                            const SizedBox(height: 32),
                            Text(
                              widget.isHost
                                  ? (isReady
                                        ? 'اختر اللعبة لتبدأ:'
                                        : 'ستظهر الألعاب بعد انضمام لاعب آخر')
                                  : '🎮 الألعاب المتاحة (في انتظار اختيار المضيف):',
                              style: flatCairo(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: isReady
                                    ? FlatColors.ink
                                    : FlatColors.ink.withValues(alpha: 0.7),
                              ),
                            ),
                            const SizedBox(height: 16),
                            RepaintBoundary(
                              child: GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                childAspectRatio: 0.95,
                                children: [
                                  _GameCard(
                                    title: 'إكس أو',
                                    art: _onlineCovers['xo'],
                                    emoji: '❌⭕',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('xo')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'السيجة',
                                    art: _onlineCovers['seega'],
                                    emoji: '♟️',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('seega')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'جوبلت',
                                    art: _onlineCovers['gobblet'],
                                    emoji: '🔴🔵',
                                    color: FlatColors.tilePastels[0],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('gobblet')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'كود نيمز',
                                    art: _onlineCovers['codenames'],
                                    emoji: '🕵️',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('codenames')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'الجاسوس',
                                    art: _onlineCovers['spy'],
                                    emoji: '🕵️',
                                    color: FlatColors.tilePastels[0],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('spy')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'مافيا',
                                    art: _onlineCovers['mafia'],
                                    emoji: '🔫',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('mafia')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'أندر كافر',
                                    art: _onlineCovers['undercover'],
                                    emoji: '🥷',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('undercover')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'المؤشر',
                                    art: _onlineCovers['wavelength'],
                                    emoji: '📶',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('wavelength')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'خمّنها',
                                    art: _onlineCovers['heads_up'],
                                    emoji: '🤔',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('heads_up')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'كلمة واحدة',
                                    art: _onlineCovers['just_one'],
                                    emoji: '1️⃣',
                                    color: FlatColors.tilePastels[0],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('just_one')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'أقنعهم',
                                    art: _onlineCovers['psych'],
                                    emoji: '🤥',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('psych')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'لو خيروك',
                                    art: _onlineCovers['would_rather'],
                                    emoji: '🤔',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('would_rather')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'تحدي الـ ٥ ثواني',
                                    art: _onlineCovers['five_seconds'],
                                    emoji: '⏱️',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('five_seconds')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'ارسم وخمّن',
                                    art: _onlineCovers['pictionary'],
                                    emoji: '🎨',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('pictionary')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'صراحة ولا جرأة',
                                    art: _onlineCovers['truth_or_dare'],
                                    emoji: '😈',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('truth_or_dare')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'سلسلة الكلمات',
                                    art: _onlineCovers['word_chain'],
                                    emoji: '⏱️',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('word_chain')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'أول حرف',
                                    art: _onlineCovers['first_letter'],
                                    emoji: '🔤',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('first_letter')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'قنبلة الحروف',
                                    art: _onlineCovers['tick_tock_boom'],
                                    emoji: '💣',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('tick_tock_boom')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'لعبة الأسئلة',
                                    art: _onlineCovers['quiz'],
                                    emoji: '🧠',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('quiz')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'مين أنا؟',
                                    art: _onlineCovers['who_am_i'],
                                    emoji: '🎭',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('who_am_i')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'تحدي الترتيب',
                                    art: _onlineCovers['ranking_challenge'],
                                    emoji: '🎯',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('ranking_challenge')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'أتوبيس كومبليت',
                                    art: _onlineCovers['bus_complete'],
                                    emoji: '🚌',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('bus_complete')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'مين فينا؟',
                                    art: _onlineCovers['most_likely'],
                                    emoji: '🫵',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('most_likely')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'كلمات ممنوعة',
                                    art: _onlineCovers['taboo'],
                                    emoji: '🙊',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('taboo')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'ذاكرة الشلة',
                                    art: _onlineCovers['memory_match'],
                                    emoji: '🧠',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('memory_match')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'إيموجي إيه؟',
                                    art: _onlineCovers['emoji_guess'],
                                    emoji: '🧩',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('emoji_guess')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'تحدي اللمس',
                                    art: _onlineCovers['multi_touch'],
                                    emoji: '👆',
                                    color: FlatColors.tilePastels[0],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('multi_touch')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'تحدي التوازن',
                                    art: _onlineCovers['balance_game'],
                                    emoji: '⚖️',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('balance_game')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'الأسئلة المعكوسة',
                                    art: _onlineCovers['reverse_quiz'],
                                    emoji: '🔄',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('reverse_quiz')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'طلع الغريب',
                                    art: _onlineCovers['odd_one_out'],
                                    emoji: '🔍',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('odd_one_out')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'عكس العكاس',
                                    art: _onlineCovers['opposite_game'],
                                    emoji: '🙃',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('opposite_game')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'حقيقة أو هبد',
                                    art: _onlineCovers['truth_or_lie'],
                                    emoji: '💡',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('truth_or_lie')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'حقيقي ولا AI',
                                    art: _onlineCovers['ai_real'],
                                    emoji: '🤖',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('ai_real')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'كلمة عالحبل',
                                    art: _onlineCovers['ghost_word'],
                                    emoji: '👻',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('ghost_word')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'مين يعرف مين؟',
                                    art: _onlineCovers['pair_quiz'],
                                    emoji: '🤝',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('pair_quiz')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'الغمّاز',
                                    art: _onlineCovers['wink_murder'],
                                    emoji: '😉',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('wink_murder')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'ثلاث جولات',
                                    art: _onlineCovers['three_rounds'],
                                    emoji: '⏱️',
                                    color: FlatColors.tilePastels[0],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('three_rounds')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'الرسام المزيف',
                                    art: _onlineCovers['fake_artist'],
                                    emoji: '🖌️',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('fake_artist')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'صح ولا غلط؟',
                                    art: _onlineCovers['reactor_quiz'],
                                    emoji: '⚡',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('reactor_quiz')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'رسالة حب',
                                    art: _onlineCovers['love_letter'],
                                    emoji: '💌',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('love_letter')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'بلوكيد',
                                    art: _onlineCovers['blocade'],
                                    emoji: '🧱',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('blocade')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'دومينو',
                                    art: _onlineCovers['domino'],
                                    emoji: '🁣',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('domino')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'لودو',
                                    art: _onlineCovers['ludo'],
                                    emoji: '🎲',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('ludo')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'حقيقي ولا خدعة',
                                    art: _onlineCovers['bluff'],
                                    emoji: '🤥',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('bluff')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'كلمة السر',
                                    art: _onlineCovers['password'],
                                    emoji: '🔑',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('password')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'شنطة السفر',
                                    art: _onlineCovers['travel_bag'],
                                    emoji: '🧳',
                                    color: FlatColors.tilePastels[0],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('travel_bag')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'كلمة بكلمة',
                                    art: _onlineCovers['word_story'],
                                    emoji: '📖',
                                    color: FlatColors.tilePastels[5],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('word_story')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'مين قالها؟',
                                    art: _onlineCovers['who_said'],
                                    emoji: '🗣️',
                                    color: FlatColors.tilePastels[4],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('who_said')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'أكمل المثل',
                                    art: _onlineCovers['proverb'],
                                    emoji: '📜',
                                    color: FlatColors.tilePastels[1],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('proverb')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'أنا عمري ما',
                                    art: _onlineCovers['never_have_i'],
                                    emoji: '🙅',
                                    color: FlatColors.tilePastels[3],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('never_have_i')
                                        : null,
                                  ),
                                  _GameCard(
                                    title: 'تمثيل صامت',
                                    art: _onlineCovers['charades'],
                                    emoji: '🎭',
                                    color: FlatColors.tilePastels[2],
                                    onTap: (isReady && widget.isHost)
                                        ? () => _selectGame('charades')
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            // Clearance for the floating emoji picker
                            // (bottom: 20, ~64px tall) so it never overlaps
                            // the last content when fully scrolled.
                            const SizedBox(height: 110),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Floating Reaction UI
            Positioned(bottom: 20, right: 20, child: _EmojiPicker()),
            // Reaction Overlay (Flying Emojis)
            Positioned.fill(
              child: IgnorePointer(
                child: ReactionOverlay(
                  reactionStream: ss.SocketService().reactionStream,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChat() {
    setState(() {
      ss.SocketService().isChatOpen = true;
      _unreadMessages = 0;
    });
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ChatWidget(
        roomCode: widget.roomCode,
        playerName: widget.playerName,
        initialMessages: ss.SocketService().chatMessages,
      ),
    ).then((_) {
      if (mounted) {
        setState(() {
          ss.SocketService().isChatOpen = false;
        });
      }
    });
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: FlatDecor.card(radius: 22),
        child: Row(
          children: [
            // Back Button
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: FlatColors.border, width: 2),
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: FlatColors.ink,
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'غرفة الانتظار 🛋️',
                style: flatCairo(
                  color: FlatColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Communication Actions
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                VoiceChatWidget(
                  roomCode: widget.roomCode,
                  myId: ss.SocketService().socket.id ?? widget.playerName,
                ),
                const SizedBox(width: 8),
                Stack(
                  alignment: Alignment.topRight,
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      onTap: _showChat,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.forum_rounded,
                          color: FlatColors.playerBlue,
                          size: 18,
                        ),
                      ),
                    ),
                    if (_unreadMessages > 0)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: FlatColors.playerRed,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '$_unreadMessages',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    if (_previewMsg != null) _buildMessagePreview(_previewMsg!),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagePreview(Map<String, dynamic> msg) {
    final name = msg['playerName'] ?? msg['name'] ?? 'لاعب';
    final text = msg['message'] ?? '';

    return Positioned(
      right: 35, // Positioned to the left of the chat button
      top: -10, // Slightly above
      child:
          Dismissible(
                key: Key(
                  msg['msgId'] ??
                      msg['timestamp'] ??
                      'msg_${DateTime.now().millisecondsSinceEpoch}',
                ),
                direction: DismissDirection.horizontal,
                onDismissed: (_) {
                  if (mounted) setState(() => _previewMsg = null);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  constraints: const BoxConstraints(maxWidth: 160),
                  decoration: BoxDecoration(
                    color: FlatColors.tileWhite,
                    border: Border.all(color: FlatColors.border, width: 2),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: flatCairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: FlatColors.playerBlue,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        text,
                        style: flatCairo(
                          fontSize: 13,
                          color: FlatColors.ink,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              )
              .animate()
              .fadeIn()
              .slideX(begin: 0.3, end: 0)
              .scale(alignment: Alignment.bottomRight),
    );
  }

  Widget _buildRoomCodeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      decoration: FlatDecor.card(radius: 24),
      child: Column(
        children: [
          Text(
            'كود الغرفة',
            style: flatCairo(
              color: FlatColors.ink.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.roomCode,
              style: flatCairo(
                fontSize: 42,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
                letterSpacing: 10,
              ),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _copyCode,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: FlatDecor.button(
                FlatColors.tilePastels[0],
                radius: 20,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.copy_rounded,
                    color: FlatColors.ink,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'انسخ الكود وشاركه مع أصحابك',
                      style: flatCairo(
                        color: FlatColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildPlayerCard(Map<String, dynamic> player) {
    // Fail-safe for production: ignore malformed player data during rapid syncs
    if (player['name'] == null) return const SizedBox.shrink();

    final bool isMe = player['id'] == ss.SocketService().socket.id;
    final bool isHost = player['isHost'] == true;
    var b64 = player['avatar'] as String?;
    if (b64 != null && b64.contains(',')) {
      b64 = b64.split(',').last.trim();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isMe ? FlatColors.tilePastels[5] : FlatColors.border,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          PlayerAvatar(
            name: player['name'] ?? 'لاعب',
            avatar: b64,
            playerId: player['id']?.toString(),
            size: 48,
            enableSpeakingIndicator: true,
            isHost: isHost,
          ),
          SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        player['name'] as String? ?? 'لاعب',
                        style: flatCairo(
                          color: FlatColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMe) ...[
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '(أنت)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: flatCairo(
                            color: FlatColors.mintDark,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (isHost)
                  Text(
                    'مضيف',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      color: Color(0xFF9C6E00),
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          Icon(Icons.circle, color: FlatColors.mintDark, size: 12),
        ],
      ),
    );
  }

  Widget _buildEmptySlot() {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: FlatColors.bg,
              border: Border.all(color: FlatColors.border, width: 2),
            ),
            child: Icon(
              Icons.person_add_rounded,
              color: FlatColors.ink.withValues(alpha: 0.3),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'بانتظار لاعب...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: flatCairo(
                color: FlatColors.ink.withValues(alpha: 0.35),
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Game Card Widget ───────────────────────────────────
class _GameCard extends StatelessWidget {
  final String title;
  final String emoji;
  final String? art;
  final Color color;
  final VoidCallback? onTap;

  const _GameCard({
    required this.title,
    required this.emoji,
    this.art,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDisabled = onTap == null;

    return GestureDetector(
      onTap: () {
        if (!isDisabled) {
          HapticService.vibrate(duration: 40);
          onTap!();
        }
      },
      child: AnimatedOpacity(
        opacity: isDisabled ? 0.6 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          decoration: FlatDecor.card(radius: 24),
          clipBehavior: Clip.antiAlias,
          child: art == null
              ? Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // No cover for this game yet: a pastel emoji disc.
                          Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: Text(
                                    emoji,
                                    style: const TextStyle(
                                      fontSize: 40,
                                    ), // Increased font size since FittedBox will scale it down if needed
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: flatCairo(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: FlatColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Image.asset(
                        art!,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: flatCairo(
                            fontSize: 14,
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
    );
  }
}

class _EmojiPicker extends StatefulWidget {
  @override
  State<_EmojiPicker> createState() => _EmojiPickerState();
}

class _EmojiPickerState extends State<_EmojiPicker> {
  bool _expanded = false;
  final List<String> _emojis = ['🔥', '😂', '😮', '💩', '👏', '❤️'];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_expanded)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: FlatColors.border, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: _emojis
                  .map(
                    (e) => GestureDetector(
                      onTap: () {
                        HapticService.lightImpact();
                        ss.SocketService().emitReaction(e);
                        if (mounted) setState(() => _expanded = false);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(e, style: const TextStyle(fontSize: 32)),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ).animate().scale(alignment: Alignment.bottomRight).fadeIn(),

        GestureDetector(
          onTap: () {
            HapticService.vibrate(duration: 30);
            setState(() => _expanded = !_expanded);
          },
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: FlatColors.tilePastels[0],
              shape: BoxShape.circle,
            ),
            child: Center(
              // A drawn icon, not an emoji glyph.
              child: Icon(
                _expanded ? Icons.close_rounded : Icons.bolt_rounded,
                size: 28,
                color: const Color(0xFF6C5CE7),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
