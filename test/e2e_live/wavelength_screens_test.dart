library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/online/wavelength_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// Offline widget check: every المؤشر online phase renders from an injected
/// state and the host's drag on the arc really moves the dial. No socket is
/// opened (SocketService.debugSocket, no autoconnect).
void main() {
  testWidgets('wavelength online: phases render, the host drag moves the dial',
      (tester) async {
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
      home: const WavelengthGameOnline(
        isHost: true,
        roomCode: 'X',
        playerName: 'هوست',
        minPlayers: 2,
      ),
    ));
    final st = tester
        .state<WavelengthGameOnlineState>(find.byType(WavelengthGameOnline));

    Map<String, dynamic> snap(String phase, {double dial = 50}) => {
          'type': 'state',
          'game': 1,
          'rev': 1,
          'phase': phase,
          'round': 0,
          'names': ['هوست', 'لاعب٢'],
          'teamA': [0],
          'teamB': [1],
          'scores': [0, 1],
          'teamATurn': true,
          'psychic': 0,
          'dial': dial,
          'clue': 'قهوة الصبح',
          if (phase != 'pass' && phase != 'clue')
            'pair': {'left': 'حار', 'right': 'ساقع'},
          if (phase == 'reveal' || phase == 'over') 'target': 52.0,
          if (phase == 'reveal' || phase == 'over') 'lastPts': 3,
          if (phase == 'reveal' || phase == 'over') 'lastLr': true,
          if (phase == 'reveal' || phase == 'over') 'lrLeft': true,
          if (phase == 'reveal' || phase == 'over') 'catchUp': false,
          if (phase == 'over') 'winner': 'b',
        };

    // pass: the host is the Psychic, so it gets the start button.
    st.debugApply(snap('pass'));
    await tester.pump();
    expect(find.byKey(const ValueKey('wv_im_psychic')), findsOneWidget);
    expect(find.byKey(const ValueKey('wv_psychic_name')), findsOneWidget);

    // clue: the private card and the target are on the psychic's screen only.
    st.debugApply(snap('clue'));
    st.debugApplySecret(
        {'game': 1, 'round': 0, 'left': 'حار', 'right': 'ساقع', 'target': 52.0});
    await tester.pump();
    expect(find.byKey(const ValueKey('wv_clue_field')), findsOneWidget);
    expect(find.byKey(const ValueKey('wv_dial')), findsOneWidget);
    expect(find.text('حار'), findsOneWidget);

    // team: the host drags the arc and the dial follows the finger.
    st.debugApply(snap('team'));
    await tester.pump();
    expect(find.byKey(const ValueKey('wv_clue_chip')), findsOneWidget);
    expect(find.byKey(const ValueKey('wv_lock')), findsOneWidget);
    final before = st.debugDial;
    await tester.drag(find.byKey(const ValueKey('wv_dial')), const Offset(70, 0));
    await tester.pump();
    final after = st.debugDial;
    expect(after, isNot(before),
        reason: 'the drag must move the dial ($before -> $after)');
    expect(after, inInclusiveRange(0, 100));
    expect(after, greaterThan(before),
        reason: 'dragging right of the pivot must move the needle right');

    // left/right: the host can record the other team's call.
    st.debugApply(snap('leftright'));
    await tester.pump();
    expect(find.byKey(const ValueKey('wv_left')), findsOneWidget);
    expect(find.byKey(const ValueKey('wv_right')), findsOneWidget);

    // reveal: the target wedge and the points headline.
    st.debugApply(snap('reveal'));
    await tester.pump();
    expect(find.byKey(const ValueKey('wv_headline')), findsOneWidget);
    expect(find.byKey(const ValueKey('wv_next')), findsOneWidget);

    // over: the winner, the score and the rematch button.
    st.debugApply(snap('over'));
    await tester.pump();
    expect(find.byKey(const ValueKey('wv_over_title')), findsOneWidget);
    expect(find.byKey(const ValueKey('wv_again')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
