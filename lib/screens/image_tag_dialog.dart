import 'dart:io';

import 'package:flutter/material.dart';

import '../data/image_packs.dart';
import '../theme/flat_theme.dart';

/// تصنيف صور الباك: المستخدم بيقول لكل صورة لوحدها حقيقية ولا مولّدة،
/// فصوره متبقاش كلها محسوبة "حقيقي" في حقيقي ولا خدعة / حقيقي ولا AI.
///
/// بترجّع لستة [PickedImage] بنفس الترتيب، أو null لو اتلغت.
class ImageTagDialog extends StatefulWidget {
  const ImageTagDialog({super.key, required this.paths});

  final List<String> paths;

  @override
  State<ImageTagDialog> createState() => _ImageTagDialogState();
}

class _ImageTagDialogState extends State<ImageTagDialog> {
  late List<bool> _real = List<bool>.filled(widget.paths.length, true);

  void _setAll(bool value) =>
      setState(() => _real = List<bool>.filled(_real.length, value));

  @override
  Widget build(BuildContext context) {
    final realCount = _real.where((e) => e).length;
    return AlertDialog(
      backgroundColor: FlatColors.tileWhite,
      title: Text(
        'الصور دي حقيقية ولا مولّدة؟',
        style: flatCairo(fontSize: 16, fontWeight: FontWeight.w900, color: FlatColors.ink),
      ),
      content: SizedBox(
        width: 330,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'كل صورة ليها تصنيف لوحدها. الأصل إنها حقيقية، دوس على الصورة اللي متولدة بالـAI.',
              style: flatCairo(fontSize: 12, color: FlatColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 4),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 2,
              children: [
                TextButton(
                  onPressed: () => _setAll(true),
                  child: Text('الكل حقيقي',
                      style: flatCairo(fontSize: 12, fontWeight: FontWeight.w700, color: FlatColors.ink)),
                ),
                TextButton(
                  onPressed: () => _setAll(false),
                  child: Text('الكل AI',
                      style: flatCairo(fontSize: 12, fontWeight: FontWeight.w700, color: FlatColors.ink)),
                ),
                Text(
                  '$realCount حقيقي / ${_real.length - realCount} AI',
                  style: flatCairo(fontSize: 11, color: FlatColors.ink.withValues(alpha: 0.55)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < widget.paths.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _row(i),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('إلغاء', style: flatCairo(fontSize: 13, color: FlatColors.ink.withValues(alpha: 0.6))),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, <PickedImage>[
            for (var i = 0; i < widget.paths.length; i++)
              PickedImage(widget.paths[i], isReal: _real[i]),
          ]),
          child: Text('احفظ الباك',
              style: flatCairo(fontSize: 13, fontWeight: FontWeight.w900, color: FlatColors.ink)),
        ),
      ],
    );
  }

  Widget _row(int i) {
    final real = _real[i];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: FlatColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FlatColors.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 52,
              height: 52,
              child: Image.file(
                File(widget.paths[i]),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: FlatColors.border,
                  alignment: Alignment.center,
                  child: Text('صورة',
                      style: flatCairo(
                          fontSize: 10, color: FlatColors.ink.withValues(alpha: 0.5))),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'صورة ${i + 1}',
              style: flatCairo(fontSize: 12, fontWeight: FontWeight.w700, color: FlatColors.ink),
            ),
          ),
          _chip('حقيقي', selected: real, onTap: () => setState(() => _real[i] = true)),
          const SizedBox(width: 6),
          _chip('AI', selected: !real, onTap: () => setState(() => _real[i] = false)),
        ],
      ),
    );
  }

  Widget _chip(String label, {required bool selected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? FlatColors.ink : FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? FlatColors.ink : FlatColors.border),
        ),
        child: Text(
          label,
          style: flatCairo(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: selected ? FlatColors.tileWhite : FlatColors.ink,
          ),
        ),
      ),
    );
  }
}
