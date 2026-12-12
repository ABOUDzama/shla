import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'pack_model.dart';
import 'user_packs.dart';

/// صورة اختارها المستخدم مع تصنيفها: حقيقية ولا مولّدة بالـAI.
class PickedImage {
  const PickedImage(this.path, {this.isReal = true});

  final String path;
  final bool isReal;

  PickedImage copyWith({bool? isReal}) =>
      PickedImage(path, isReal: isReal ?? this.isReal);
}

/// باكات صور: المستخدم يختار صور من الجهاز، وبننسخها جوه مخزن التطبيق
/// نفسه، فالباك يفضل شغال أوفلاين حتى لو الصورة الأصلية اتمسحت.
class ImagePacks {
  static const String _dirName = 'user_packs';

  /// ينسخ الصور جوه مخزن التطبيق ويرجّع (المسار الجديد، تصنيف الصورة) لكل
  /// صورة اتنسخت فعلًا، بنفس ترتيب الاختيار.
  static Future<List<(String, bool)>> _copyInto(
    String packId,
    List<PickedImage> images, {
    Directory? targetRoot,
  }) async {
    final root = targetRoot ?? await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/$_dirName/$packId');
    await dir.create(recursive: true);
    final out = <(String, bool)>[];
    for (var i = 0; i < images.length; i++) {
      final src = File(images[i].path);
      if (!src.existsSync()) continue;
      final ext = src.path.split('.').last.toLowerCase();
      final dest = File('${dir.path}/img_${i.toString().padLeft(2, '0')}.$ext');
      await src.copy(dest.path);
      out.add((dest.path, images[i].isReal));
    }
    return out;
  }

  /// باك صور لـ حقيقي ولا خدعة (bluff) أو حقيقي ولا AI (ai_real).
  /// التصنيف بيتحدد لكل صورة لوحدها، فالباك الواحد يقدر يخلط حقيقي ومولّد.
  static Future<ContentPack> addImagePack({
    required String gameId,
    required String gameTitle,
    required String name,
    required List<PickedImage> images,
    String icon = '🖼️',
    Directory? targetRoot,
  }) async {
    if (images.isEmpty) throw ArgumentError('مفيش صور');
    final id = 'user_${gameId}_${DateTime.now().millisecondsSinceEpoch}';
    final copied = await _copyInto(id, images, targetRoot: targetRoot);
    if (copied.isEmpty) throw ArgumentError('الصور مش موجودة');
    final items = <Map<String, dynamic>>[];
    for (final (path, real) in copied) {
      items.add(<String, dynamic>{
        'asset': path,
        'claim': name.trim().isEmpty ? 'صورة من عندك' : name.trim(),
        'isReal': real,
        'isAI': !real,
        'explain': real
            ? 'صورة حقيقية من صورك.'
            : 'صورة مولّدة بالـAI جبتها من عندك.',
      });
    }
    final pack = ContentPack(
      id: id,
      gameId: gameId,
      gameTitle: gameTitle,
      name: name.trim().isEmpty ? 'صور من عندك' : name.trim(),
      icon: icon,
      level: 'مختلط',
      items: items,
    );
    await UserPacks.save(pack);
    return pack;
  }

  /// صورة الباك: مسار مطلق = ملف على الجهاز، غير كده = أصل جوه التطبيق.
  static Widget image(
    String path, {
    BoxFit fit = BoxFit.cover,
    Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
  }) {
    if (path.startsWith('/')) {
      return Image.file(File(path), fit: fit, errorBuilder: errorBuilder);
    }
    return Image.asset(path, fit: fit, errorBuilder: errorBuilder);
  }
}
