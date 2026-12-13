// Small entrypoint for the mascot touch recording: the real home screen with
// the real drifting mascot layer, pinned to a known spot so the recording can
// aim at it. Kept separate from shot_harness.dart so the web build stays short.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'mascot/drifting_mascot.dart';
import 'mascot/farfoush_rig.dart';
import 'screens/home_screen.dart';
import 'services/audio_service.dart';
import 'services/settings_service.dart';
import 'theme/app_themes.dart';
import 'theme/flat_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SettingsService.init();
  await ThemeService.init();
  AudioService.mutedForTests = true;
  // البطريق عنده فريمات الخوف، فاللقطة تبان على شخصية كاملة الأرت.
  FarfoushRig.skin = 'penguin';
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: FlatColors.bg,
        textTheme: GoogleFonts.cairoTextTheme(ThemeData.light().textTheme),
      ),
      home: Builder(
        builder: (context) => DriftingMascotLayer(
          fixedPos: const Offset(150, 300),
          bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
          child: const HomeScreen(),
        ),
      ),
    ),
  );
}
