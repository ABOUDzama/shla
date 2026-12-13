import 'package:flutter/material.dart';
import '../theme/flat_theme.dart';

/// What a broken screen shows instead of a grey box.
///
/// Flutter's release build replaces a widget that threw with an anonymous grey
/// rectangle, which tells nobody anything: on a phone the user sees a dead
/// screen and the log lives on a machine they do not have. This draws the
/// message on the screen instead, small and readable, so a screenshot of the
/// phone is enough to name the fault.
class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.message, this.context});

  final String message;
  final String? context;

  @override
  Widget build(BuildContext buildContext) {
    final text = message.length > 900 ? '${message.substring(0, 900)}…' : message;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: const Color(0xFFF6F1E7),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'حصل خطأ في الشاشة دي',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2B2B3A),
                  ),
                ),
                if (context != null && context!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    context!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6B6B7B),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: FlatColors.tileWhite,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE0D8C8)),
                  ),
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      fontFamily: 'monospace',
                      color: Color(0xFF3A3A4A),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
