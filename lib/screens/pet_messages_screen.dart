import 'package:flutter/material.dart';

import '../services/pet_messages_service.dart';
import '../services/pet_house_service.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import 'pet_house_screen.dart';

/// فيد رسايل فرفوش جوه التطبيق. كل رسالة بتفتح الأوضة اللي هو عايزها.
class PetMessagesScreen extends StatelessWidget {
  const PetMessagesScreen({super.key});

  static PetRoom _room(String name) {
    switch (name) {
      case 'kitchen':
        return PetRoom.kitchen;
      case 'bathroom':
        return PetRoom.bathroom;
      case 'bedroom':
        return PetRoom.bedroom;
      default:
        return PetRoom.living;
    }
  }

  static String _roomLabel(String name) {
    switch (name) {
      case 'kitchen':
        return 'المطبخ';
      case 'bathroom':
        return 'الحمام';
      case 'bedroom':
        return 'أوضة النوم';
      default:
        return 'الصالة';
    }
  }

  static String _when(DateTime at) {
    final Duration d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return 'دلوقتي';
    if (d.inMinutes < 60) return 'من ${d.inMinutes} دقيقة';
    if (d.inHours < 24) return 'من ${d.inHours} ساعة';
    return 'من ${d.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      appBar: AppBar(
        backgroundColor: FlatColors.bg,
        foregroundColor: FlatColors.ink,
        elevation: 0,
        title: const Text(
          'رسايل فرفوش',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => PetMessagesService.markRead(),
            child: const Text('تحديد كمقروء'),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<PetMessage>>(
        valueListenable: PetMessagesService.messages,
        builder: (BuildContext context, List<PetMessage> list, _) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'مفيش رسايل لسه. فرفوش بيبعت لما يحتاج حاجة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: FlatColors.ink.withValues(alpha: 0.55)),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(Ds.gutter),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int i) {
              final PetMessage m = list[i];
              return Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(Ds.rMd),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Ds.rMd),
                  onTap: () {
                    PetMessagesService.markRead(m.id);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PetHouseScreen(initialRoom: _room(m.room)),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Ds.rMd),
                      border: Border.all(
                        color: m.read
                            ? FlatColors.border
                            : const Color(0xFFF2B705),
                        width: m.read ? 1 : 2,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3D6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('🐦', style: TextStyle(fontSize: 20)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                m.text,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.35,
                                  fontWeight:
                                      m.read ? FontWeight.w500 : FontWeight.w800,
                                  color: FlatColors.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEDF6EE),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _roomLabel(m.room),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF2E7D32),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _when(m.at),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: FlatColors.ink.withValues(alpha: 0.55),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
