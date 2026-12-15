import 'package:flutter/material.dart';

import '../data/online_game_meta.dart';
import '../services/game_registry.dart';
import '../theme/flat_theme.dart';
import 'game_intro_widget.dart';

/// شاشة «إزاي تلعب» قبل أي لعبة أونلاين.
///
/// الألعاب الأوفلاين كل واحدة بتعرض الإنترو بنفسها، أما الأونلاين فكلها بتتفتح
/// من غرفة واحدة، فالمكان الطبيعي للشرح هنا: مرة واحدة في الجلسة لكل لعبة،
/// واللعبة نفسها مش بتتبني غير بعد ما اللاعب يدوس «ابدأ» (عشان اتصال
/// السوكت ميبدأش واللاعب لسه بيقرأ).
class OnlineIntroGate extends StatefulWidget {
  const OnlineIntroGate({
    super.key,
    required this.gameId,
    required this.child,
  });

  final String gameId;
  final Widget child;

  static final Set<String> _seen = <String>{};

  @override
  State<OnlineIntroGate> createState() => _OnlineIntroGateState();
}

class _OnlineIntroGateState extends State<OnlineIntroGate> {
  late bool _show = !OnlineIntroGate._seen.contains(widget.gameId);

  static String _descriptionFor(String gameId, String title) {
    final steps = kOnlineGameSteps[gameId];
    if (steps != null && steps.isNotEmpty) return steps.join('\n');
    for (final g in GameRegistry.games) {
      if (g.title == title && g.description.isNotEmpty) return g.description;
    }
    return 'لعبة بتتلعب أونلاين مع أصحابك في نفس الغرفة. ';
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return widget.child;
    final meta = kOnlineGameMeta[widget.gameId] ??
        const OnlineGameMeta('لعبة أونلاين', '🎮');
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: GameIntroWidget(
          title: meta.title,
          icon: meta.emoji,
          description: _descriptionFor(widget.gameId, meta.title),
          onStart: () {
            OnlineIntroGate._seen.add(widget.gameId);
            setState(() => _show = false);
          },
        ),
      ),
    );
  }
}
