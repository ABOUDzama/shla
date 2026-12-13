import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:home_widget/home_widget.dart';

import '../data/game_art.dart';
import 'avatar_service.dart';
import 'cup_service.dart';
import 'game_registry.dart';
import 'results_service.dart';
import 'settings_service.dart';
import 'streak_service.dart';

/// Pushes the data the Android home-screen widgets show into the shared
/// HomeWidget store and asks each provider to re-render.
///
/// Widgets (all in `android/.../com/example/flutter_application_2/`):
///  - StreakWidgetProvider  (wide): time-of-day scene, streak, today's rounds
///  - PlayNowWidgetProvider (square): featured game of the day
///  - BoardWidgetProvider    (square): all-time top 3
///  - CupWidgetProvider      (square): cup progress + leader
///  - DiceWidgetProvider     (square): opens a random game (shla://random)
///
/// Widget taps reach Dart as URIs on HomeWidget.widgetClicked; main.dart
/// turns shla://random and shla://play?game=N into navigation.
class HomeWidgets {
  HomeWidgets._();

  static const providers = [
    'StreakWidgetProvider',
    'PlayNowWidgetProvider',
    'BoardWidgetProvider',
    'CupWidgetProvider',
    'DiceWidgetProvider',
  ];

  /// Name → avatar asset path, from the user's profile and the شلتي roster.
  static Map<String, String> _avatarByName() {
    final map = <String, String>{};
    final me = SettingsService.userName.trim();
    final myAvatar = SettingsService.userAvatar;
    if (me.isNotEmpty && myAvatar != null && myAvatar.isNotEmpty) {
      map[me] = myAvatar;
    }
    for (final p in SettingsService.getSavedPlayersProfiles()) {
      final n = (p['name'] ?? '').trim();
      final a = p['avatar'] ?? '';
      if (n.isNotEmpty && a.isNotEmpty) map[n] = a;
    }
    return map;
  }

  /// Drawable key for a stored avatar value: 'assets/avatars/card_blue.webp'
  /// → 'card_blue'. Base64 (custom photo) avatars return '' (widget shows
  /// a medal only).
  static String _avatarKey(String? avatar) {
    if (avatar == null) return '';
    if (!AvatarService.isBuiltIn(avatar)) return '';
    final base = avatar.split('/').last;
    final dot = base.lastIndexOf('.');
    return dot > 0 ? base.substring(0, dot) : base;
  }

  /// Recompute everything and refresh all five widgets. Fire-and-forget
  /// safe: any failure leaves the widgets showing their previous data.
  static Future<void> sync() async {
    try {
      final streak = StreakService.instance;
      await streak.load();
      final results = await ResultsService.instance.load();
      final cup = CupService.instance;
      await cup.restore();
      await cup.ingestResults(results);

      await HomeWidget.saveWidgetData('streak_count', streak.streak);
      await HomeWidget.saveWidgetData('today_count', streak.todayCount);
      await HomeWidget.saveWidgetData('today_goal', StreakService.dailyGoal);
      await HomeWidget.saveWidgetData('today_done', streak.todayDone);

      // Featured game of the day for the play-now widget: stable per day.
      final dayOfYear = DateTime.now()
          .difference(DateTime(DateTime.now().year))
          .inDays;
      final featuredIndex = dayOfYear % GameRegistry.games.length;
      await HomeWidget.saveWidgetData('playnow_index', featuredIndex);
      await HomeWidget.saveWidgetData(
        'playnow_title',
        GameRegistry.games[featuredIndex].title,
      );
      // The widget's cover follows the featured game instead of being pinned to
      // one fixed image. Drawables live in res/drawable-nodpi as gt_<slug>.jpg.
      final art = kGameArtAll[GameRegistry.games[featuredIndex].title];
      final slug = art == null
          ? ''
          : art.split('/').last.split('.').first.toLowerCase();
      await HomeWidget.saveWidgetData(
        'playnow_art',
        slug.isEmpty ? '' : 'gt_$slug',
      );

      final standings = ResultsService.standings(results);
      final avatars = _avatarByName();
      for (var i = 0; i < 3; i++) {
        if (i < standings.length) {
          final e = standings[i];
          await HomeWidget.saveWidgetData('board_name_$i', e.key);
          await HomeWidget.saveWidgetData('board_pts_$i', e.value);
          await HomeWidget.saveWidgetData(
            'board_avatar_$i',
            _avatarKey(avatars[e.key]),
          );
        } else {
          await HomeWidget.saveWidgetData('board_name_$i', '');
          await HomeWidget.saveWidgetData('board_pts_$i', 0);
          await HomeWidget.saveWidgetData('board_avatar_$i', '');
        }
      }

      final cupOn = cup.active && !cup.finished;
      await HomeWidget.saveWidgetData('cup_active', cupOn);
      if (cupOn) {
        await HomeWidget.saveWidgetData('cup_round', cup.roundNumber);
        await HomeWidget.saveWidgetData('cup_rounds', cup.rounds);
        final board = cup.standings;
        await HomeWidget.saveWidgetData(
          'cup_leader',
          board.isNotEmpty ? board[0].key : '',
        );
        await HomeWidget.saveWidgetData(
          'cup_leader_pts',
          board.isNotEmpty ? board[0].value : 0,
        );
        await HomeWidget.saveWidgetData(
          'cup_second',
          board.length > 1 ? board[1].key : '',
        );
        await HomeWidget.saveWidgetData(
          'cup_second_pts',
          board.length > 1 ? board[1].value : 0,
        );
      }

      for (final p in providers) {
        await HomeWidget.updateWidget(androidName: p);
      }
    } catch (e, st) {
      // Widget sync is best-effort and must never break a game flow, but a
      // silent failure is what made the widgets look dead with no trail.
      debugPrint('HomeWidgets.sync failed: $e\n$st');
    }
  }
}
