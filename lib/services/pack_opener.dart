import 'package:flutter/material.dart';

import '../data/pack_model.dart';
import '../data/premium_packs.dart';
import '../screens/store_screen.dart';
import '../services/game_registry.dart';
import 'settings_service.dart';
import 'unlock_service.dart';

/// فتح باك من أي مكان: بيحفظه كاختيار اللعبة، وبيودّي المتجر لو مقفول.
/// نفس المسار من صفحة الباكات ومن قايمة الألعاب، عشان السلوك يبقى واحد.
Future<void> openContentPack(BuildContext context, ContentPack pack) async {
  if (isPremiumPack(pack.id) && !UnlockService.unlocked.value) {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StoreScreen()),
    );
    return;
  }
  await SettingsService.setLastPackId(pack.id);
  await SettingsService.setSelectedPackFor(pack.gameId, pack.id);
  if (pack.gameId == 'quiz_game') {
    final bareId = pack.id.startsWith('quiz_')
        ? pack.id.substring('quiz_'.length)
        : pack.id;
    await SettingsService.setSelectedQuizPacks([bareId]);
  }
  if (!context.mounted) return;
  for (final game in GameRegistry.games) {
    if (game.title == pack.gameTitle) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => game.screen),
      );
      return;
    }
  }
}
