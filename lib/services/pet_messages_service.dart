import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pet_house_service.dart';
import 'pet_notify_service.dart';

/// رسالة واحدة من فرفوش جوه التطبيق.
class PetMessage {
  PetMessage({
    required this.id,
    required this.text,
    required this.room,
    required this.at,
    this.read = false,
  });

  final int id;
  final String text;

  /// الأوضة اللي الرسالة بتفتحها: living / kitchen / bathroom / bedroom.
  final String room;
  final DateTime at;
  bool read;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'text': text,
        'room': room,
        'at': at.toIso8601String(),
        'read': read,
      };

  static PetMessage fromJson(Map<String, dynamic> j) => PetMessage(
        id: (j['id'] as num).toInt(),
        text: j['text'] as String? ?? '',
        room: j['room'] as String? ?? 'living',
        at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
        read: j['read'] as bool? ?? false,
      );
}

/// فيد رسايل فرفوش: بيتخزن على الجهاز، وبيولّد رسالة لما حاجة تحتاج انتباه،
/// وبيبعت إشعار موبايل بنفس الرسالة.
class PetMessagesService {
  static const String _key = 'pet_messages_v1';

  static final ValueNotifier<List<PetMessage>> messages =
      ValueNotifier<List<PetMessage>>(<PetMessage>[]);

  static SharedPreferences? _prefs;
  static bool _loaded = false;

  /// آخر وقت كل حاجة نبّهت فيه، عشان مايبعتش نفس الرسالة كل دقيقة.
  static final Map<String, DateTime> _lastNudge = <String, DateTime>{};

  /// مدة الهدوء بين رسالتين لنفس الحاجة.
  static const Duration cooldown = Duration(minutes: 25);

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _prefs = await SharedPreferences.getInstance();
    final String? raw = _prefs?.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
        messages.value = list
            .map((dynamic e) => PetMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        messages.value = <PetMessage>[];
      }
    }
    _loaded = true;
  }

  static Future<void> _save() async {
    final String raw =
        jsonEncode(messages.value.map((PetMessage m) => m.toJson()).toList());
    await _prefs?.setString(_key, raw);
  }

  static int get unread =>
      messages.value.where((PetMessage m) => !m.read).length;

  static Future<void> markRead([int? id]) async {
    for (final PetMessage m in messages.value) {
      if (id == null || m.id == id) m.read = true;
    }
    messages.value = List<PetMessage>.of(messages.value);
    await _save();
  }

  static String _roomFor(PetNeed need) {
    switch (need) {
      case PetNeed.hunger:
        return 'kitchen';
      case PetNeed.hygiene:
        return 'bathroom';
      case PetNeed.energy:
        return 'bedroom';
      case PetNeed.joy:
        return 'living';
    }
  }

  static String _lineFor(PetNeed need, int percent) {
    switch (need) {
      case PetNeed.hunger:
        return percent <= 10 ? 'أنا جعان خالص… افتح التلاجة 😢' : 'جعان، في حاجة ناكلها؟';
      case PetNeed.hygiene:
        return percent <= 10 ? 'ريشي بقاله كتير مدهون… محتاج دش 🚿' : 'محتاج أستحمى شوية';
      case PetNeed.energy:
        return percent <= 10 ? 'مش قادر أقف… عايز أنام 😴' : 'بدأت أتعب، نفسي أنام';
      case PetNeed.joy:
        return percent <= 10 ? 'محدش بيلعب معايا… زهقت 😞' : 'تعالى نلعب شوية؟';
    }
  }

  /// بيتنادى كل دقيقة من شاشة البيت: لو حاجة نزلت تحت ٣٠٪ بيبعت رسالة وإشعار.
  static Future<void> tick(PetNeeds needs, {bool notify = true}) async {
    await ensureLoaded();
    final Map<PetNeed, int> values = <PetNeed, int>{
      PetNeed.hunger: needs.hunger.round(),
      PetNeed.energy: needs.energy.round(),
      PetNeed.joy: needs.joy.round(),
      PetNeed.hygiene: needs.hygiene.round(),
    };
    PetNeed? worst;
    int lowest = 100;
    values.forEach((PetNeed need, int v) {
      if (v < lowest) {
        lowest = v;
        worst = need;
      }
    });
    if (worst == null || lowest >= 30) return;

    final String key = worst!.name;
    final DateTime now = DateTime.now();
    final DateTime? last = _lastNudge[key];
    if (last != null && now.difference(last) < cooldown) return;
    _lastNudge[key] = now;

    await add(
      _lineFor(worst!, lowest),
      room: _roomFor(worst!),
      notify: notify,
    );
  }

  static Future<void> add(
    String text, {
    required String room,
    bool notify = true,
  }) async {
    await ensureLoaded();
    final int id = messages.value.isEmpty
        ? 1
        : messages.value.map((PetMessage m) => m.id).reduce(max) + 1;
    final PetMessage msg = PetMessage(
      id: id,
      text: text,
      room: room,
      at: DateTime.now(),
    );
    messages.value = <PetMessage>[msg, ...messages.value].take(60).toList();
    await _save();
    if (notify) {
      await PetNotifyService.show(
        id: id,
        title: 'فرفوش',
        body: text,
        payload: 'room:$room',
      );
    }
  }
}
