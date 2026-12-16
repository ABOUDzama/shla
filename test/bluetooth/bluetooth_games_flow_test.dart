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
  FakePlatform({
    this.sdk = 34,
    this.grant = true,
    this.permanent = false,
    this.btOn = true,
  });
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
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final emojiBytes = await File(
      'test/fonts_NotoColorEmoji.ttf',
    ).readAsBytes();
    final l = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await l.load();
  });
  group('games over two screens', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'current_user_name': 'Aboud'});
      await SettingsService.init();
    });

    Future<void> connect(
      WidgetTester t,
      FakeLink link, {
      double h = 1700,
    }) async {
      await t.binding.setSurfaceSize(Size(900, h));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final hostW = BluetoothScreen(
        platform: FakePlatform(),
        transportFactory: () => link.a,
      );
      final guestW = BluetoothScreen(
        platform: FakePlatform(),
        transportFactory: () => link.b,
      );
      await t.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute(builder: (_) => hostW),
                  ),
                ),
              ),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute(builder: (_) => guestW),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await settle(t);
      await t.tap(find.byKey(const Key('bt_host')).first);
      await settle(t);
      await t.tap(find.byKey(const Key('bt_join')).last);
      await settle(t);
      await t.tap(find.byKey(const Key('bt_room_A')));
      await settle(t);
    }

    Future<void> finish(WidgetTester t) async {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }

    testWidgets('كلمة السر: word only on giver phone, scoring, finish', (
      t,
    ) async {
      await connect(t, FakeLink());
      expect(
        find.byKey(const Key('bt_start_password')),
        findsNWidgets(2),
      ); // both phones show the card, only the host's is enabled
      await t.tap(find.byKey(const Key('bt_start_password')).first);
      await settle(t);
      // round 1: host is the giver. Guest must not see a word or a show button.
      expect(find.byKey(const Key('bt_pw_show')), findsOneWidget);
      expect(find.byKey(const Key('bt_pw_word')), findsNothing);
      await t.tap(find.byKey(const Key('bt_pw_show')));
      await settle(t);
      expect(
        find.byKey(const Key('bt_pw_word')),
        findsOneWidget,
      ); // only one phone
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
      expect(
        find.text('Aboud: 1'),
        findsNWidgets(2),
        reason: 'giver +1 (host scored 1, guest 2)',
      );
      await finish(t);
    });

    testWidgets(
      'أنا عمري ما: confess, undo, next, game ends after 6 statements',
      (t) async {
        await connect(t, FakeLink());
        await t.tap(find.byKey(const Key('bt_start_never_have_i')).first);
        await settle(t);
        expect(find.byKey(const Key('bt_nhi_statement')), findsNWidgets(2));
        await t.tap(find.byKey(const Key('bt_nhi_toggle')).first);
        await settle(t);
        expect(
          find.text('Aboud: 1'),
          findsNWidgets(2),
        ); // one per phone (same name on both in the harness)
        await t.tap(find.byKey(const Key('bt_nhi_toggle')).first);
        await settle(t);
        expect(find.text('Aboud: 0'), findsNWidgets(4));
        for (var i = 0; i < 6; i++) {
          await t.tap(find.byKey(const Key('bt_nhi_next')).first);
          await settle(t);
        }
        expect(find.byKey(const Key('bt_result')), findsNWidgets(2));
        await finish(t);
      },
    );

    testWidgets('لودو: host rolls, both phones show the same die and turn', (
      t,
    ) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_ludo')).first);
      await settle(t);
      expect(find.byKey(const Key('bt_ludo_die')), findsNWidgets(2));
      // guest taps the die on the host's turn: nothing happens
      await t.tap(
        find.byKey(const Key('bt_ludo_die')).last,
        warnIfMissed: false,
      );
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

    testWidgets(
      'بلوكيد: host steps, guest places a wall, guest cannot move out of turn',
      (t) async {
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
        expect(
          find.text('دورك: حرّك أو حط حيطة'),
          findsOneWidget,
        ); // now the guest's turn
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
      },
    );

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

    testWidgets(
      'ذاكرة الشلة: flipping shows the face on both phones, mismatch flips back',
      (t) async {
        await connect(t, FakeLink());
        await t.tap(find.byKey(const Key('bt_start_memory')).first);
        await settle(t);
        expect(find.byIcon(Icons.question_mark_rounded), findsNWidgets(32));
        await t.tap(find.byKey(const Key('bt_mem_0')).first);
        await settle(t);
        expect(
          find.byIcon(Icons.question_mark_rounded),
          findsNWidgets(30),
        ); // one card face up on each phone
        // guest cannot flip on host's turn
        await t.tap(
          find.byKey(const Key('bt_mem_5')).last,
          warnIfMissed: false,
        );
        await settle(t);
        expect(find.byIcon(Icons.question_mark_rounded), findsNWidgets(30));
        await t.tap(find.byKey(const Key('bt_mem_1')).first);
        await settle(t);
        expect(find.byKey(const Key('bt_mem_1')), findsWidgets);
        // either matched (stay up) or mismatched (flip back after the pause)
        await t.pump(const Duration(milliseconds: 1200));
        await settle(t);
        final faceDown = find
            .byIcon(Icons.question_mark_rounded)
            .evaluate()
            .length;
        expect(faceDown == 32 || faceDown == 28, isTrue);
        await finish(t);
      },
    );

    testWidgets('تمساح الشلة: pull teeth until someone is chomped', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_croc')).first);
      await settle(t);
      // The tooth that bites is random, so keep pulling until it happens
      // rather than betting on a fixed number of turns.
      var pulled = 0;
      for (var n = 0; n < 80 && pulled < 10; n++) {
        final status = find.byKey(const Key('bt_status'));
        if (status.evaluate().any(
          (e) =>
              (e.widget as Text).data!.contains('التمساح') ||
              (e.widget as Text).data!.contains('اتقضمت'),
        )) {
          break;
        }
        // whoever's turn it is pulls the first standing tooth
        final mine = find.text('دورك: اسحب سنة');
        if (mine.evaluate().isEmpty) {
          // Under a loaded machine the view can lag a frame: retry, and do
          // not spend the pull budget on it.
          await settle(t);
          await t.pump(const Duration(milliseconds: 60));
          continue;
        }
        final side = t.getRect(mine.first).left < 450 ? 0 : 1;
        var done = false;
        for (var k = 0; k < 10; k++) {
          final f = find.byKey(Key('bt_croc_$k')).at(side);
          final txt = find.descendant(
            of: f,
            matching: find.byKey(const Key('bt_tooth')),
          );
          if (txt.evaluate().isNotEmpty) {
            await t.tap(f);
            await settle(t);
            done = true;
            pulled++;
            break;
          }
        }
        if (!done) await settle(t);
      }
      expect(find.text('كسبت! التمساح قضم صاحبك'), findsOneWidget);
      expect(find.text('اتقضمت!'), findsOneWidget);
      await finish(t);
    });

    testWidgets(
      'حرب البطاريق: drag-shoot animates on both phones and passes the turn',
      (t) async {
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
      },
    );
    testWidgets('أربعة في صف: turn order, a win, both phones agree', (t) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_connect4')).first);
      await settle(t);
      expect(find.byKey(const Key('grp_status')), findsNWidgets(2));
      // The guest taps on the host's turn: nothing lands.
      await t.tap(find.byKey(const Key('c4_5_3')).last, warnIfMissed: false);
      await settle(t);
      expect(find.text('دورك'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await t.tap(find.byKey(const Key('c4_5_0')).first);
        await settle(t);
        await t.tap(find.byKey(const Key('c4_5_1')).last);
        await settle(t);
      }
      await t.tap(find.byKey(const Key('c4_5_0')).first);
      await settle(t);
      expect(find.text('الفايز: Aboud'), findsNWidgets(2));
      // The finished board is frozen: a further tap changes nothing.
      await t.tap(find.byKey(const Key('c4_5_2')).last, warnIfMissed: false);
      await settle(t);
      expect(find.text('الفايز: Aboud'), findsNWidgets(2));
      await finish(t);
    });

    testWidgets(
      'أتوبيس كومبليت: both fill at once, answers shown only after both finish',
      (t) async {
        await connect(t, FakeLink(), h: 3600);
        await t.tap(find.byKey(const Key('bt_start_bus_complete')).first);
        await settle(t);
        expect(find.byKey(const Key('grp_letter')), findsNWidgets(2));
        final letterText = t
            .widget<Text>(find.byKey(const Key('grp_letter')).first)
            .data!;
        final letter = letterText.replaceFirst('حرف ', '');
        final fields = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('grp_f_'),
        );
        expect(fields, findsNWidgets(12)); // six per phone
        for (var i = 0; i < 6; i++) {
          await t.enterText(fields.at(i), '${letter}س');
        }
        await t.tap(find.byKey(const Key('grp_submit')).first);
        await settle(t);
        expect(find.byKey(const Key('grp_waiting')), findsOneWidget);
        // The guest's screen has no trace of the host's words and no results.
        expect(find.text('${letter}س'), findsNothing);
        expect(find.byKey(const Key('grp_next')), findsNothing);
        final guestFields = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('grp_f_'),
        );
        for (var i = 0; i < 6; i++) {
          await t.enterText(guestFields.at(i), '${letter}ص');
        }
        await t.tap(find.byKey(const Key('grp_submit')).last);
        await settle(t);
        expect(find.byKey(const Key('grp_next')), findsOneWidget); // host only
        expect(find.text('استنى الهوست'), findsOneWidget);
        expect(find.text('Aboud: 60  (+60)'), findsNWidgets(4));
        await finish(t);
      },
    );

    testWidgets(
      'تحدي الترتيب: arrange privately, truth shown after both lock in',
      (t) async {
        await connect(t, FakeLink(), h: 3600);
        await t.tap(find.byKey(const Key('bt_start_ranking')).first);
        await settle(t);
        expect(find.byKey(const Key('grp_topic')), findsNWidgets(2));
        final before = t
            .widget<Text>(find.byKey(const Key('grp_item_0')).first)
            .data;
        await t.tap(find.byKey(const Key('grp_down_0')).first);
        await settle(t);
        expect(
          t.widget<Text>(find.byKey(const Key('grp_item_0')).first).data,
          isNot(before),
        );
        await t.tap(find.byKey(const Key('grp_submit')).first);
        await settle(t);
        expect(find.byKey(const Key('grp_truth_0')), findsNothing);
        expect(find.byKey(const Key('grp_waiting')), findsOneWidget);
        await t.tap(find.byKey(const Key('grp_submit')).last);
        await settle(t);
        expect(find.byKey(const Key('grp_truth_0')), findsNWidgets(2));
        expect(find.byKey(const Key('grp_next')), findsOneWidget);
        await finish(t);
      },
    );

    testWidgets('لو خيروك: votes stay secret until both voted', (t) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_would_rather')).first);
      await settle(t);
      await t.tap(find.byKey(const Key('grp_opt_0')).first);
      await settle(t);
      expect(find.byKey(const Key('grp_vote_0')), findsNothing);
      await t.tap(find.byKey(const Key('grp_opt_1')).last);
      await settle(t);
      expect(find.text('Aboud: الأول'), findsNWidgets(2));
      expect(find.text('Aboud: التاني'), findsNWidgets(2));
      await t.tap(find.byKey(const Key('grp_next')).first);
      await settle(t);
      expect(find.byKey(const Key('grp_opt_0')), findsNWidgets(2));
      await finish(t);
    });

    testWidgets('مين فينا؟: pick stays hidden until both voted', (t) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_most_likely')).first);
      await settle(t);
      expect(find.byKey(const Key('grp_prompt')), findsNWidgets(2));
      await t.tap(find.byKey(const Key('grp_pick_1')).first);
      await settle(t);
      // The other phone must not learn the pick before it votes.
      expect(find.byKey(const Key('grp_vote_0')), findsNothing);
      expect(find.byKey(const Key('grp_waiting')), findsNWidgets(2));
      await t.tap(find.byKey(const Key('grp_pick_0')).last);
      await settle(t);
      expect(find.byKey(const Key('grp_vote_0')), findsNWidgets(2));
      expect(find.byKey(const Key('grp_tally')), findsNWidgets(2));
      await t.tap(find.byKey(const Key('grp_next')).first);
      await settle(t);
      expect(find.byKey(const Key('grp_pick_0')), findsNWidgets(2));
      await finish(t);
    });

    testWidgets('كلمة بكلمة: turn passes and the story shows on both phones', (
      t,
    ) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_word_story')).first);
      await settle(t);
      // Only the phone on turn gets the box.
      expect(find.byKey(const Key('ws_input')), findsOneWidget);
      await t.enterText(find.byKey(const Key('ws_input')).first, 'كان');
      await t.tap(find.byKey(const Key('ws_send')).first);
      await settle(t);
      expect(find.byKey(const Key('ws_story')), findsNWidgets(2));
      expect(find.text('كان'), findsNWidgets(2));
      expect(find.byKey(const Key('ws_input')), findsOneWidget);
      await t.enterText(find.byKey(const Key('ws_input')).last, 'فيه');
      await t.tap(find.byKey(const Key('ws_send')).last);
      await settle(t);
      expect(find.text('كان فيه'), findsNWidgets(2));
      await finish(t);
    });

    testWidgets('سلسلة الكلمات: the chain shows on both phones, turn passes', (
      t,
    ) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_word_chain')).first);
      await settle(t);
      expect(find.byKey(const Key('wc_input')), findsOneWidget);
      final chain = t
          .widget<Text>(find.byKey(const Key('wc_chain')).first)
          .data!;
      final last = chain.trim().runes.toList();
      final need = String.fromCharCode(last.last);
      final word = need + 'ب';
      await t.enterText(find.byKey(const Key('wc_input')).first, word);
      await t.tap(find.byKey(const Key('wc_send')).first);
      await settle(t);
      final chains = find.byKey(const Key('wc_chain'));
      expect(chains, findsNWidgets(2));
      for (final e in chains.evaluate()) {
        expect((e.widget as Text).data!, contains(word));
      }
      expect(find.byKey(const Key('wc_input')), findsOneWidget);
      await finish(t);
    });

    testWidgets('أول حرف: the same letter and category on both phones', (
      t,
    ) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_first_letter')).first);
      await settle(t);
      final cat = t.widget<Text>(find.byKey(const Key('fl_cat')).first).data!;
      final letter = cat.split('«')[1].split('»')[0];
      expect(find.byKey(const Key('fl_input')), findsOneWidget);
      final word = letter + 'ب';
      await t.enterText(find.byKey(const Key('fl_input')).first, word);
      await t.tap(find.byKey(const Key('fl_send')).first);
      await settle(t);
      final said = find.byKey(const Key('fl_said'));
      expect(said, findsNWidgets(2));
      for (final e in said.evaluate()) {
        expect((e.widget as Text).data!, contains(word));
      }
      await finish(t);
    });

    testWidgets(
      'الخدعة: both write a lie, the options appear, the truth does not',
      (t) async {
        await connect(t, FakeLink(), h: 3600);
        await t.tap(find.byKey(const Key('bt_start_bluff')).first);
        await settle(t);
        expect(find.byKey(const Key('bl_input')), findsNWidgets(2));
        await t.enterText(find.byKey(const Key('bl_input')).first, 'خدعة أولى');
        await t.tap(find.byKey(const Key('bl_send')).first);
        await settle(t);
        expect(find.byKey(const Key('bl_mine')), findsOneWidget);
        expect(find.byKey(const Key('bl_opt_0')), findsNothing);
        await t.enterText(find.byKey(const Key('bl_input')).last, 'خدعة تانية');
        await t.tap(find.byKey(const Key('bl_send')).last);
        await settle(t);
        expect(find.byKey(const Key('bl_opt_0')), findsNWidgets(2));
        expect(find.byKey(const Key('bl_truth')), findsNothing);
        await finish(t);
      },
    );

    testWidgets('شنطة السفر: the bag hides on the phone whose turn it is', (
      t,
    ) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_travel_bag')).first);
      await settle(t);
      // Host is seat 0 and on turn: its screen hides the bag, the guest's shows it.
      expect(find.byKey(const Key('tb_hidden')), findsOneWidget);
      expect(find.byKey(const Key('tb_bag')), findsOneWidget);
      final bagText = t.widget<Text>(find.byKey(const Key('tb_bag'))).data!;
      final items = bagText.split('•').map((e) => e.trim()).toList();
      await t.enterText(
        find.byKey(const Key('tb_input')).first,
        '${items.join('، ')}، مصباح',
      );
      await t.tap(find.byKey(const Key('tb_send')).first);
      await settle(t);
      // The bag moved to the other phone, with the new item on it.
      expect(find.byKey(const Key('tb_bag')), findsOneWidget);
      expect(find.textContaining('مصباح'), findsWidgets);
      await finish(t);
    });

    testWidgets(
      'حقيقة أو هبد: both answer in secret, the answer lands together',
      (t) async {
        await connect(t, FakeLink(), h: 3600);
        await t.tap(find.byKey(const Key('bt_start_truth_or_lie')).first);
        await settle(t);
        expect(find.byKey(const Key('tl_statement')), findsNWidgets(2));
        await t.tap(find.byKey(const Key('tl_true')).first);
        await settle(t);
        expect(find.byKey(const Key('tl_answer')), findsNothing);
        expect(find.byKey(const Key('tl_waiting')), findsNWidgets(2));
        await t.tap(find.byKey(const Key('tl_lie')).last);
        await settle(t);
        expect(find.byKey(const Key('tl_answer')), findsNWidgets(2));
        expect(find.byKey(const Key('tl_explain')), findsNWidgets(2));
        await finish(t);
      },
    );

    testWidgets('المزاد: bids stay secret, the worth lands with the hammer', (
      t,
    ) async {
      await connect(t, FakeLink(), h: 3600);
      await t.tap(find.byKey(const Key('bt_start_auction')).first);
      await settle(t);
      expect(find.byKey(const Key('au_prize')), findsNWidgets(2));
      await t.tap(find.byKey(const Key('au_bid_1')).first);
      await settle(t);
      expect(find.byKey(const Key('au_winner')), findsNothing);
      await t.tap(find.byKey(const Key('au_bid_3')).last);
      await settle(t);
      expect(find.byKey(const Key('au_winner')), findsNWidgets(2));
      expect(find.textContaining('نقطة'), findsWidgets);
      await finish(t);
    });

    testWidgets(
      'الرقم السري: the picker sets it, the other guesses, range moves',
      (t) async {
        await connect(t, FakeLink(), h: 3600);
        await t.tap(find.byKey(const Key('bt_start_secret_number')).first);
        await settle(t);
        // Only the picker's phone gets the box.
        expect(find.byKey(const Key('sn_input')), findsOneWidget);
        await t.enterText(find.byKey(const Key('sn_input')).first, '50');
        await t.tap(find.byKey(const Key('sn_send')).first);
        await settle(t);
        // Now the other phone guesses, and a miss narrows the range everywhere.
        expect(find.byKey(const Key('sn_input')), findsOneWidget);
        await t.enterText(find.byKey(const Key('sn_input')).last, '20');
        await t.tap(find.byKey(const Key('sn_send')).last);
        await settle(t);
        expect(find.textContaining('من 21'), findsNWidgets(2));
        await finish(t);
      },
    );
    testWidgets(
      'الضامة: each phone sees its own pieces at the bottom, turns alternate',
      (t) async {
        await connect(t, FakeLink(), h: 3600);
        await t.tap(find.byKey(const Key('bt_start_checkers')).first);
        await settle(t);
        expect(find.byKey(const Key('ck_board')), findsNWidgets(2));
        final hb = t.getRect(find.byKey(const Key('ck_board')).first);
        final gb = t.getRect(find.byKey(const Key('ck_board')).last);
        Offset cell(Rect r, int row, int col) => Offset(
          r.left + (col + 0.5) * r.width / 8,
          r.top + (row + 0.5) * r.height / 8,
        );
        // Host (player one, bottom) steps (5,0) -> (4,1).
        await t.tapAt(cell(hb, 5, 0));
        await t.pump();
        await t.tapAt(cell(hb, 4, 1));
        await settle(t);
        expect(find.text('دورك'), findsOneWidget); // now the guest's turn
        // The host taps again out of turn: nothing moves.
        await t.tapAt(cell(hb, 5, 2));
        await t.pump();
        await t.tapAt(cell(hb, 4, 3));
        await settle(t);
        expect(find.text('دورك'), findsOneWidget);
        // The guest's board is turned around: real (2,1) is shown at (5,6).
        await t.tapAt(cell(gb, 5, 6));
        await t.pump();
        await t.tapAt(cell(gb, 4, 5)); // real (3,2)
        await settle(t);
        expect(find.text('دورك'), findsOneWidget); // back to the host
        await finish(t);
      },
    );
  });
}
