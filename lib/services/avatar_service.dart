import 'dart:convert';
import 'package:flutter/material.dart';

import '../mascot/mascot_skin.dart';

/// Built-in avatar artwork for الشلة: original 2D character portraits derived
/// from Shla's own cover art (friend cutouts, alpha-cleaned, head-cropped onto
/// pastel circles). Stored as asset paths; a profile's `avatar` field holds
/// either `asset:<path>` for one of these or a base64 photo string.
class AvatarService {
  static const List<String> builtInAvatars = [
    'assets/avatars/avatar_girl.webp',
    'assets/avatars/avatar_boy_green.webp',
    'assets/avatars/avatar_boy_blue.webp',
    'assets/avatars/card_blue.webp',
    'assets/avatars/card_purple.webp',
    'assets/avatars/card_green.webp',
    'assets/avatars/card_hijab.webp',
    'assets/avatars/card_headband.webp',
    'assets/avatars/card_glasses.webp',
    'assets/avatars/card_red.webp',
    'assets/avatars/card_yellow.webp',
  ];

  /// Avatars offered in the picker: the first three legacy ones stay in
  /// [builtInAvatars] so saved `asset:` ids keep resolving, but are hidden.
  /// The four other birds the artist delivered on the same sheet as فرفوش.
  /// They have no rig, so they cannot be worn forms yet; as portraits they work
  /// today, which is why they are avatars and not characters.
  static const List<String> shlaBirdAvatars = [
    'assets/avatars/avatar_shla_blue.webp',
    'assets/avatars/avatar_shla_pigeon.webp',
    'assets/avatars/avatar_shla_crane.webp',
    'assets/avatars/avatar_shla_hen.webp',
    'assets/avatars/avatar_shla_plume.webp',
  ];

  static List<String> get pickerAvatars =>
      [...shlaBirdAvatars, ...builtInAvatars.sublist(3)];

  static const String assetPrefix = 'asset:';

  /// A saved profile can hold a path from before the artwork moved to WebP.
  /// Rewriting the extension on the way in keeps an old `asset:...png` value
  /// resolvable instead of throwing on a file that no longer exists.
  static String normalizeAsset(String path) =>
      path.endsWith('.png') ? '${path.substring(0, path.length - 4)}.webp' : path;

  /// The game's own characters, offered as profile pictures. One source: the
  /// skins the rig can draw, so a character added to the game shows up here
  /// without a second list to keep in step.
  static List<String> get skinAvatars => MascotSkin.available
      .map((s) => 'assets/mascot_skins/$s/rig/frames/fr_idle1.webp')
      .toList();

  static bool isBuiltIn(String avatar) => avatar.startsWith(assetPrefix);

  /// Resolves a stored avatar value to an [ImageProvider], or null when the
  /// value is empty (callers show their placeholder icon then).
  static ImageProvider? providerFor(String? avatar) {
    if (avatar == null || avatar.isEmpty) return null;
    if (isBuiltIn(avatar)) {
      return AssetImage(normalizeAsset(avatar.substring(assetPrefix.length)));
    }
    try {
      return MemoryImage(base64Decode(avatar));
    } catch (_) {
      return null;
    }
  }
}
