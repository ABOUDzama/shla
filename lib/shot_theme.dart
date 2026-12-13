// A deliberately small entrypoint for theme captures: it pulls only the
// screens the theme proof needs, so a web build stays fast instead of
// compiling the whole game catalogue.
//
//   ?s=settings | intro | xo   ?theme=<theme id>
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'games/offline/xo_game.dart';
import 'screens/settings_screen.dart';
import 'theme/app_themes.dart';
import 'theme/flat_theme.dart';
import 'widgets/game_intro_widget.dart';
import 'widgets/offline_game_scaffold.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeParam = Uri.base.queryParameters['theme'] ?? '';
  if (themeParam.isNotEmpty) {
    await ThemeService.setTheme(themeParam, unlocked: true);
  }
  final which = Uri.base.queryParameters['s'] ?? 'settings';
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: FlatColors.bg,
        textTheme: GoogleFonts.cairoTextTheme(ThemeData.light().textTheme),
      ),
      home: switch (which) {
        'intro' => OfflineGameScaffold(
          title: 'إكس أو',
          backgroundColor: FlatColors.bg,
          body: GameIntroWidget(
            title: 'إكس أو',
            description: 'ثلاثة في صف واحد تفوز. العبوا على نفس الموبايل.',
            icon: 'xo',
            playersLabel: '٢ لاعبين',
            onStart: () {},
          ),
        ),
        'xo' => const TicTacToeGame(debugSkipIntro: true),
        _ => const SettingsScreen(),
      },
    ),
  );
}
