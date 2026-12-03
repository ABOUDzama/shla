import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/bluetooth/bt_permissions.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/screens/bluetooth_screen.dart';
import 'package:shella/services/settings_service.dart';

class FakePlatform implements BtPlatform {
  int sdk;
  bool grant;
  bool permanent;
  bool btOn;
  int requests = 0;
  List<Permission> lastAsked = [];
  bool settingsOpened = false;
  bool throwOnSdk = false;
  FakePlatform({this.sdk = 34, this.grant = true, this.permanent = false, this.btOn = true});
  @override
  Future<int> sdkInt() async {
    if (throwOnSdk) throw StateError('no plugin');
    return sdk;
  }
  @override
  Future<bool> request(List<Permission> p) async {
    requests++;
    lastAsked = p;
    return grant;
  }
  @override
  Future<bool> anyPermanentlyDenied(List<Permission> p) async => permanent;
  @override
  Future<bool> bluetoothOn() async => btOn;
  @override
  Future<void> openAppSettings() async => settingsOpened = true;
}


Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 30));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final l = FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await l.load();
  });
  group('games over two screens', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'current_user_name': 'Aboud'});
      await SettingsService.init();
    });

    Future<void> connect(WidgetTester t, FakeLink link) async {
      await t.binding.setSurfaceSize(const Size(900, 1700));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final hostW = BluetoothScreen(platform: FakePlatform(), transportFactory: () => link.a);
      final guestW = BluetoothScreen(platform: FakePlatform(), transportFactory: () => link.b);
      await t.pumpWidget(MaterialApp(
        home: Row(children: [
          Expanded(child: Directionality(textDirection: TextDirection.rtl, child: Navigator(onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => hostW)))),
          Expanded(child: Directionality(textDirection: TextDirection.rtl, child: Navigator(onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => guestW)))),
        ]),
      ));
      await settle(t);
      await t.tap(find.byKey(const Key('bt_host')).first);
      await settle(t);
      await t.tap(find.byKey(const Key('bt_join')).last);
      await settle(t);
      await t.tap(find.byKey(const Key('bt_room_A')));
      await settle(t);
    }

    Future<void> finish(WidgetTester t) async {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump(const Duration(milliseconds: 200));
    }

    testWidgets('كلمة السر: word only on giver phone, scoring, finish', (t) async {
      await connect(t, FakeLink());
      expect(find.byKey(const Key('bt_start_password')), findsNWidgets(2)); // both phones show the card, only the host's is enabled
      await t.tap(find.byKey(const Key('bt_start_password')).first);
      await settle(t);
      // round 1: host is the giver. Guest must not see a word or a show button.
      expect(find.byKey(const Key('bt_pw_show')), findsOneWidget);
      expect(find.byKey(const Key('bt_pw_word')), findsNothing);
      await t.tap(find.byKey(const Key('bt_pw_show')));
      await settle(t);
      expect(find.byKey(const Key('bt_pw_word')), findsOneWidget); // only one phone
      await t.tap(find.byKey(const Key('bt_pw_guessed')));
      await settle(t);
      // round 2: guest gives the clues.
      expect(find.byKey(const Key('bt_pw_show')), findsOneWidget);
      await t.tap(find.byKey(const Key('bt_pw_show')));
      await settle(t);
      expect(find.byKey(const Key('bt_pw_word')), findsOneWidget);
      await t.tap(find.byKey(const Key('bt_pw_none')));
      await settle(t);
      expect(find.byKey(const Key('bt_result')), findsNWidgets(2));
      expect(find.text('Aboud: 1'), findsNWidgets(2) , reason: 'giver +1 (host scored 1, guest 2)');
      await finish(t);
    });

    testWidgets('أنا عمري ما: confess, undo, next, game ends after 6 statements', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_never_have_i')).first);
      await settle(t);
      expect(find.byKey(const Key('bt_nhi_statement')), findsNWidgets(2));
      await t.tap(find.byKey(const Key('bt_nhi_toggle')).first);
      await settle(t);
      expect(find.text('Aboud: 1'), findsNWidgets(2)); // one per phone (same name on both in the harness)
      await t.tap(find.byKey(const Key('bt_nhi_toggle')).first);
      await settle(t);
      expect(find.text('Aboud: 0'), findsNWidgets(4));
      for (var i = 0; i < 6; i++) {
        await t.tap(find.byKey(const Key('bt_nhi_next')).first);
        await settle(t);
      }
      expect(find.byKey(const Key('bt_result')), findsNWidgets(2));
      await finish(t);
    });

    testWidgets('لودو: host rolls, both phones show the same die and turn', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_ludo')).first);
      await settle(t);
      expect(find.byKey(const Key('bt_ludo_die')), findsNWidgets(2));
      // guest taps the die on the host's turn: nothing happens
      await t.tap(find.byKey(const Key('bt_ludo_die')).last, warnIfMissed: false);
      await settle(t);
      expect(find.text('دورك: ارمي الزهر'), findsOneWidget);
      await t.tap(find.byKey(const Key('bt_ludo_die')).first);
      await settle(t);
      // a real roll happened: either a token must be picked, or the turn passed
      final pick = find.text('دوس على حجر يتحرك');
      final passed = find.text('دورك: ارمي الزهر');
      expect(pick.evaluate().length + passed.evaluate().length, 1);
      await finish(t);
    });

    testWidgets('بلوكيد: host steps, guest places a wall, guest cannot move out of turn', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_blocade')).first);
      await settle(t);
      final boards = find.byKey(const Key('bt_blocade_board'));
      expect(boards, findsNWidgets(2));
      final hb = t.getRect(boards.first);
      final px = hb.width / 9;
      // host pawn at row 8 col 4; tap row 7 col 4
      await t.tapAt(Offset(hb.left + 4.5 * px, hb.top + 7.5 * px));
      await settle(t);
      expect(find.text('دورك: حرّك أو حط حيطة'), findsOneWidget); // now the guest's turn
      await t.tap(find.byKey(const Key('bt_blocade_wall_mode')));
      await settle(t);
      final gb = t.getRect(boards.last);
      final gx = gb.width / 9;
      await t.tapAt(Offset(gb.left + 4 * gx, gb.top + 4 * gx));
      await settle(t);
      await t.tap(find.byKey(const Key('bt_blocade_confirm')));
      await settle(t);
      expect(find.text('حيطانك: 9  •  حيطان Aboud: 10'), findsOneWidget);
      await finish(t);
    });

    testWidgets('جوبلت: three in a row over two screens', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_gobblet')).first);
      await settle(t);
      Future<void> put(int side, int size, int cell) async {
        await t.tap(find.byKey(Key('bt_gob_hand_$size')).at(side));
        await settle(t);
        await t.tap(find.byKey(Key('bt_gob_cell_$cell')).at(side));
        await settle(t);
      }
      await put(0, 0, 0);
      await put(1, 0, 3);
      await put(0, 0, 1);
      await put(1, 0, 4);
      expect(find.byKey(const Key('bt_status')), findsWidgets);
      await put(0, 0, 2);
      expect(find.text('كسبت!'), findsOneWidget);
      expect(find.text('خسرت'), findsOneWidget);
      await finish(t);
    });

    testWidgets('السيجة: placement win shows on both phones', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_seega')).first);
      await settle(t);
      Future<void> tap(int side, int i) async {
        await t.tap(find.byKey(Key('bt_seega_cell_$i')).at(side));
        await settle(t);
      }
      await tap(0, 0);
      await tap(1, 3);
      await tap(0, 1);
      await tap(1, 4);
      await tap(0, 2);
      expect(find.text('كسبت!'), findsOneWidget);
      expect(find.text('خسرت'), findsOneWidget);
      await finish(t);
    });

    testWidgets('ذاكرة الشلة: flipping shows the face on both phones, mismatch flips back', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_memory')).first);
      await settle(t);
      expect(find.byIcon(Icons.question_mark_rounded), findsNWidgets(32));
      await t.tap(find.byKey(const Key('bt_mem_0')).first);
      await settle(t);
      expect(find.byIcon(Icons.question_mark_rounded), findsNWidgets(30)); // one card face up on each phone
      // guest cannot flip on host's turn
      await t.tap(find.byKey(const Key('bt_mem_5')).last, warnIfMissed: false);
      await settle(t);
      expect(find.byIcon(Icons.question_mark_rounded), findsNWidgets(30));
      await t.tap(find.byKey(const Key('bt_mem_1')).first);
      await settle(t);
      expect(find.byKey(const Key('bt_mem_1')), findsWidgets);
      // either matched (stay up) or mismatched (flip back after the pause)
      await t.pump(const Duration(milliseconds: 1200));
      await settle(t);
      final faceDown = find.byIcon(Icons.question_mark_rounded).evaluate().length;
      expect(faceDown == 32 || faceDown == 28, isTrue);
      await finish(t);
    });

    testWidgets('تمساح الشلة: pull teeth until someone is chomped', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_croc')).first);
      await settle(t);
      for (var n = 0; n < 10; n++) {
        if (find.byKey(const Key('bt_status')).evaluate().any((e) => (e.widget as Text).data!.contains('التمساح') || (e.widget as Text).data!.contains('اتقضمت'))) break;
        // whoever's turn it is pulls the first standing tooth
        final mine = find.text('دورك: اسحب سنة');
        if (mine.evaluate().isEmpty) break;
        final side = t.getRect(mine.first).left < 450 ? 0 : 1;
        final teeth = [for (var k = 0; k < 10; k++) k];
        var done = false;
        for (final k in teeth) {
          final f = find.byKey(Key('bt_croc_$k')).at(side);
          final txt = find.descendant(of: f, matching: find.byKey(const Key('bt_tooth')));
          if (txt.evaluate().isNotEmpty) {
            await t.tap(f);
            await settle(t);
            done = true;
            break;
          }
        }
        if (!done) break;
      }
      expect(find.text('كسبت! التمساح قضم صاحبك'), findsOneWidget);
      expect(find.text('اتقضمت!'), findsOneWidget);
      await finish(t);
    });

    testWidgets('حرب البطاريق: drag-shoot animates on both phones and passes the turn', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_penguins')).first);
      await settle(t);
      final field = find.byKey(const Key('bt_peng_field')).first;
      final r = t.getRect(field);
      final scale = min(r.width / 480, r.height / 300);
      final ox = r.left + (r.width - 480 * scale) / 2;
      final oy = r.top + (r.height - 300 * scale) / 2;
      final penguin = Offset(ox + 40 * scale, oy + 224 * scale);
      await t.dragFrom(penguin, const Offset(-60, 60));
      for (var i = 0; i < 25; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(MaterialApp), findsWidgets);
      for (var i = 0; i < 400; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(const Key('bt_peng_banner')), findsNWidgets(2));
      await finish(t);
    });
  });
}
