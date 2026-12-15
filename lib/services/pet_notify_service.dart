import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// إشعارات فرفوش على الموبايل نفسه — زي توم المتكلم: رسالة من فرفوش تيجي
/// على شاشة الموبايل، ولما اللاعب يدوس عليها التطبيق يفتح على الأوضة اللي
/// هو عايزها.
class PetNotifyService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'farfoush_messages';
  static const String _channelName = 'رسايل فرفوش';

  static bool _ready = false;

  /// اللي بيعمل حاجة لما اللاعب يدوس على الإشعار. بيتربط في main.
  static void Function(String payload)? onTap;

  static Future<void> init() async {
    if (kIsWeb) return;
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings settings =
        InitializationSettings(android: android);
    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final String? payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            onTap?.call(payload);
          }
        },
      );
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'رسايل فرفوش لما يحتاج حاجة',
          importance: Importance.defaultImportance,
        ),
      );
      await androidPlugin?.requestNotificationsPermission();
      _ready = true;
    } catch (e) {
      debugPrint('PetNotifyService.init: $e');
    }
  }

  /// جدولة إشعار في وقت جاي (التذكير الذكي). بيستخدم نفس القناة.
  static Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required String payload,
  }) async {
    if (!_ready || kIsWeb) return false;
    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'رسايل فرفوش لما يحتاج حاجة',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    try {
      final when = tz.TZDateTime.from(at, tz.local);
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
      return true;
    } catch (e) {
      debugPrint('PetNotifyService.schedule: $e');
      return false;
    }
  }

  /// إلغاء إشعار مجدول بالرقم.
  static Future<void> cancel(int id) async {
    if (!_ready || kIsWeb) return;
    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('PetNotifyService.cancel: $e');
    }
  }

  /// إظهار إشعار واحد. الـpayload هو الأوضة اللي تتفتح: room:kitchen وهكذا.
  static Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_ready || kIsWeb) return;
    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'رسايل فرفوش لما يحتاج حاجة',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('PetNotifyService.show: $e');
    }
  }
}
