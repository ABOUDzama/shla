@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/services/socket_service.dart';

/// Client recovery state: the seat credential is stored when the server
/// issues it, is sent back on re-join, and is wiped when the room closes.
/// Run with SHLA_SERVER=<url> (defaults to local backend).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('resume token stored on join, wiped on room_closed', (t) async {
    final url = Platform.environment['SHLA_SERVER'] ?? 'http://127.0.0.1:3000';
    SocketService.debugServerUrl = url;
    SharedPreferences.setMockInitialValues({});

    Future<T> real<T>(Future<T> Function() f) async =>
        (await t.runAsync(f)) as T;
    Future<void> until(bool Function() c, [int ms = 30000]) async {
      final sw = Stopwatch()..start();
      while (!c() && sw.elapsedMilliseconds < ms) {
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 200)),
        );
      }
    }

    // Raw host client creates the room.
    String? code;
    late final io.Socket host;
    await t.runAsync(() async {
      host = io.io(
        url,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .disableAutoConnect()
            .build(),
      );
      host.on('room_created', (d) => code = (d as Map)['roomCode'].toString());
      host.connect();
    });
    await until(() => host.connected);
    await t.runAsync(
      () async => host.emit('create_room', {'playerName': 'H', 'avatar': null}),
    );
    await until(() => code != null);
    expect(code, isNotNull);

    // The app's SocketService joins as a guest.
    final svc = SocketService();
    await t.runAsync(() async => svc.initSocket());
    await until(() => svc.isConnected);
    var joined = false;
    svc.socket.on('join_success', (_) => joined = true);
    await real(() => svc.setRoomContext(code!, 'G'));
    await t.runAsync(
      () async =>
          svc.socket.emit('join_room', {'roomCode': code, 'playerName': 'G'}),
    );
    await until(() => joined);
    expect(joined, isTrue);
    await real(() => Future.delayed(const Duration(milliseconds: 300)));

    final prefs = await real(() => SharedPreferences.getInstance());
    final tok = prefs.getString('last_resume_token');
    expect(tok, isNotNull, reason: 'token was not stored');
    expect(tok!.length, greaterThanOrEqualTo(32));
    expect(prefs.getString('last_resume_room'), code);

    // Room closes: nothing left to recover.
    var closed = false;
    svc.socket.on('room_closed', (_) => closed = true);
    await t.runAsync(() async => host.emit('close_room', {'roomCode': code}));
    await until(() => closed);
    expect(closed, isTrue);
    await real(() => Future.delayed(const Duration(milliseconds: 500)));
    final after = await real(() => SharedPreferences.getInstance());
    expect(after.getString('last_resume_token'), isNull);
    expect(after.getString('last_room_code'), isNull);
    expect(svc.currentRoomCode, isNull);

    await t.runAsync(() async {
      host.dispose();
      svc.disposeService();
      await Future.delayed(const Duration(milliseconds: 300));
    });
  });
}
