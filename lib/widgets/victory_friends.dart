import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/flat_theme.dart';
import '../services/audio_service.dart';
import '../services/results_service.dart';
import '../services/player_names.dart';
import '../mascot/mascot_controller.dart';
import '../mascot/farfoush_rig.dart';
import 'share_result_card.dart';

/// Light victory celebration: the Shla friends cheer the match winner.
/// Shown only on match-over screens — never during gameplay.
class VictoryFriends extends StatefulWidget {
  /// Winner display name, e.g. 'لاعب 2' or a saved friend's name.
  final String winnerName;

  /// When set, the win is recorded once in the الترتيب history.
  final String? gameTitle;

  /// Seats (0-3) that won, to crown. Defaults to every 'لاعب N' label found
  /// in the winnerName: a single winner ('لاعب 2') crowns one seat, a shared
  /// win ('لاعب 1 و لاعب 3') crowns each named seat. When the name carries no
  /// seat label (a friend name, a bot) nobody is crowned (we never guess a
  /// winner among the four avatars).
  final List<int>? winnerSeats;

  /// How many seats actually played the match: only that many friends show
  /// up (2 players -> 2 friends). Defaults to the full four.
  final int playerCount;

  /// Identity of this finished round (see [ResultsService.newRoundId]).
  /// When the same id is recorded twice the second record is ignored, so a
  /// remount of the over screen cannot double-record one match. When null
  /// a fresh id is generated (old callers keep working as before).
  final String? roundId;

  /// Human participants of this match, by display name (bots excluded).
  /// Recorded with the win so the cup knows how many friends actually
  /// played. Defaults to empty for older callers.
  final List<String> players;

  const VictoryFriends({
    super.key,
    required this.winnerName,
    this.gameTitle,
    this.winnerSeats,
    this.playerCount = 4,
    this.roundId,
    this.players = const [],
  });

  List<int> get seats {
    if (winnerSeats != null) return winnerSeats!;
    return RegExp(r'لاعب\s*([1-4])')
        .allMatches(winnerName.trim())
        .map((m) => int.parse(m.group(1)!) - 1)
        .toList(growable: false);
  }

  @override
  State<VictoryFriends> createState() => _VictoryFriendsState();
}

class _VictoryFriendsState extends State<VictoryFriends> {
  @override
  void initState() {
    super.initState();
    // The mascot takes the local player's outcome: seat 0 is 'لاعب 1' in every
    // offline match, so a win that does not include seat 0 is a loss here.
    MascotController.instance.matchOver(localWon: widget.seats.contains(0));
    // Every offline match-over screen shows this widget, so the end cue lives
    // here instead of in 56 separate games. A game that already fired its own
    // cue is covered by AudioService's repeat window.
    AudioService.playWinVoice();
    final g = widget.gameTitle;
    if (g != null) {
      ResultsService.instance.recordWin(
        game: g,
        winner: widget.winnerName,
        players: widget.players,
        roundId: widget.roundId,
      );
    }
  }

  static const _friends = [
    'assets/avatars/card_blue.webp',
    'assets/avatars/card_purple.webp',
    'assets/avatars/card_yellow.webp',
    'assets/avatars/card_hijab.webp',
  ];

  Widget _avatar(int i) {
    final crowned = widget.seats.contains(i);
    final dim = widget.seats.isNotEmpty && !crowned;
    final size = crowned ? 92.0 : 72.0;
    final avatar = Opacity(
      opacity: dim ? 0.55 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: crowned ? const Color(0xFFE0A800) : FlatColors.ink,
            width: crowned ? 4 : 2.5,
          ),
          image: DecorationImage(
            image: PlayerNames.avatar(i) ?? AssetImage(_friends[i]),
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: crowned
              ? CustomPaint(
                  key: ValueKey('crown_$i'),
                  size: const Size(44, 30),
                  painter: _CrownPainter(),
                )
              : null,
        ),
        avatar,
        const SizedBox(height: 2),
        if (widget.seats.isNotEmpty)
          Text(
            PlayerNames.name(i),
            textDirection: TextDirection.rtl,
            overflow: TextOverflow.ellipsis,
            style: flatCairo(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: FlatColors.ink,
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: crowned
          ? col
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(
                  begin: 0,
                  end: -8,
                  duration: 600.ms,
                  curve: Curves.easeInOut,
                )
          : col,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 150,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (
                var i = 0;
                i < widget.playerCount.clamp(1, _friends.length);
                i++
              )
                _avatar(i),
            ],
          ),
        ),
        const SizedBox(height: 2),
        // فرفوش takes the match's outcome beside the result line
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const FarfoushRig(size: 128, expression: 'party', popToken: 1),
            Flexible(
              child: Text(
                '${widget.winnerName} كسب!',
                textDirection: TextDirection.rtl,
                style: flatCairo(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
              ),
            ),
          ],
        ).animate().scale(
          begin: const Offset(0.8, 0.8),
          end: const Offset(1, 1),
          duration: 300.ms,
        ),
        // كارت النتيجة اللي بيتشارك: بياخد نفس اسم اللعبة اللي بيتسجل في
        // الترتيب، فالصورة بتقول نفس اللي الشاشة بتقوله.
        if (widget.gameTitle != null) ...<Widget>[
          const SizedBox(height: 14),
          ShareResultButton(
            gameTitle: widget.gameTitle!,
            resultText: '${widget.winnerName} كسب!',
            detail: widget.players.isEmpty
                ? null
                : '${widget.players.length} لاعبين',
            mood: 'party',
            compact: true,
          ),
        ],
      ],
    );
  }
}

class _CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(2, h - 2)
      ..lineTo(0, 6)
      ..lineTo(w * 0.25, h * 0.5)
      ..lineTo(w * 0.5, 0)
      ..lineTo(w * 0.75, h * 0.5)
      ..lineTo(w, 6)
      ..lineTo(w - 2, h - 2)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFC928));
    canvas.drawPath(
      path,
      Paint()
        ..color = FlatColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    for (final x in [0.25, 0.5, 0.75]) {
      canvas.drawCircle(
        Offset(w * x, h - 9),
        2.6,
        Paint()..color = const Color(0xFFE5483B),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CrownPainter old) => false;
}

/// Shared "bots won" label: records the bots win once (the way
/// [VictoryFriends] records human wins) so a cup round closes with no
/// points instead of looking abandoned, and renders the label.
class BotsWinLabel extends StatefulWidget {
  const BotsWinLabel({
    super.key,
    required this.gameTitle,
    this.style,
    this.roundId,
    this.players = const [],
  });

  /// The game's registry title, exactly as [VictoryFriends.gameTitle].
  final String gameTitle;
  final TextStyle? style;

  /// Same round identity as [VictoryFriends.roundId]: one match records
  /// once even if the over screen remounts.
  final String? roundId;

  /// Human participants of this match, as in [VictoryFriends.players].
  final List<String> players;

  @override
  State<BotsWinLabel> createState() => _BotsWinLabelState();
}

class _BotsWinLabelState extends State<BotsWinLabel> {
  @override
  void initState() {
    super.initState();
    AudioService.playLoseVoice();
    ResultsService.instance.recordWin(
      game: widget.gameTitle,
      winner: kBotsWinnerLabel,
      players: widget.players,
      roundId: widget.roundId,
    );
  }

  @override
  Widget build(BuildContext context) => Text(
    kBotsWinnerLabel,
    style: widget.style,
    textDirection: TextDirection.rtl,
  );
}
