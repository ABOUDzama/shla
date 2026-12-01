library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/online/mafia_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// Offline widget check: every مافيا online phase renders its screen. No
/// socket is opened (SocketService.debugSocket, no autoconnect).
void main() {
  testWidgets('mafia online: every phase renders', (tester) async {
    SocketService.debugSocket = io.io('http://127.0.0.1:1', <String, dynamic>{
      'autoConnect': false,
      'reconnection': false,
      'forceNew': true,
    });
    AudioService.mutedForTests = true;
    VoiceChatService.disabled = true;
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: const MafiaGameOnline(
        isHost: false,
        roomCode: 'X',
        playerName: 'جيست',
        minPlayers: 2,
      ),
    ));
    final st =
        tester.state<MafiaGameOnlineState>(find.byType(MafiaGameOnline));

    Map<String, dynamic> base(String phase) => {
          'type': 'state',
          'game': 1,
          'rev': 1,
          'phase': phase,
          'day': 1,
          'names': ['هوست', 'جيست'],
          'alive': [0, 1],
          'ready': [0, 1],
          'acted': [],
          'voted': [],
          'scores': [0, 0],
        };

    st.debugApplyRole({'game': 1, 'role': 'villager'});
    st.debugApplyState(base('deal'));
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_peek')), findsOneWidget);

    st.debugApplyState(base('night'));
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_act_done')), findsOneWidget,
        reason: 'villager night screen');

    final dawn = base('dawn')
      ..['night'] = {'victim': 1, 'saved': false}
      ..['endsAt'] = DateTime.now().millisecondsSinceEpoch + 60000;
    st.debugApplyState(dawn);
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_dawn')), findsOneWidget,
        reason: 'dawn screen');
    expect(find.textContaining('جيست'), findsWidgets);

    final vote = base('vote')
      ..['endsAt'] = DateTime.now().millisecondsSinceEpoch + 30000;
    st.debugApplyState(vote);
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_vote_1')), findsOneWidget,
        reason: 'ballot lists the other alive player');

    st.debugApplyState(base('eliminated')
      ..['eliminated'] = 0
      ..['elimRole'] = 'villager');
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_elim_name')), findsOneWidget);

    st.debugApplyState(base('over')
      ..['roles'] = ['mafia', 'villager']
      ..['winnerSide'] = 'village'
      ..['scores'] = [0, 3]);
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_over_title')), findsOneWidget);
    expect(find.textContaining('المدنيون كسبوا'), findsOneWidget);

    st.debugApplyRole({'game': 1, 'role': 'mafia'});
    st.debugApplyState(base('night'));
    await tester.pump();
    expect(find.byKey(const ValueKey('mafia_target_1')), findsOneWidget,
        reason: 'mafia night target list');
    expect(tester.takeException(), isNull);
  });
}
