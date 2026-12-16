import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// إشعارات فرفوش على الموبايل نفسه — زي توم المتكلم: رسالة من فرفوش تيجي
/// على شاشة الموبايل، ولما اللاعب يدوس عليها التطبيق يفتح على الأوضة اللي
/// هو عايزها.
class PetNotifyService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // v2: قناة جديدة عن قصد. أندرويد مابيسمحش بتغيير أهمية قناة موجودة، فلو
  // غيّرنا أهمية قناة قديمة الإعداد مش هيتطبق على الأجهزة اللي عندها القناة.
  // v3: اسم القناة بقى «شلة» (عبود سمّى التطبيق)، وصوت مخصص. أندرويد
  // مابيعدّلش قناة موجودة، فأي تغيير في الاسم أو الصوت لازم قناة جديدة.
  static const String _channelId = 'shla_notifications_v3';
  static const String _channelName = 'شلة';
  static const String _channelDesc = 'إشعارات شلة وتذكيراتها';
  static const AndroidNotificationSound _sound =
      RawResourceAndroidNotificationSound('shla_notify');

  /// إعدادات الإشعار الموحّدة: بانر فوق الشاشة + صوت + اهتزاز + نص كبير.
  static AndroidNotificationDetails _details(String? subText) =>
      AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: _sound,
        enableVibration: true,
        // السيلويت الأبيض في شريط الحالة + أيقونة التطبيق الملوّنة جوه الإشعار.
        icon: 'ic_stat_farfoush',
        largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        styleInformation: BigTextStyleInformation(''),
        groupKey: 'com.shla.farfoush',
        subText: subText,
      );

  static bool _ready = false;

  /// اللي بيعمل حاجة لما اللاعب يدوس على الإشعار. بيتربط في main.
  static void Function(String payload)? onTap;

  static Future<void> init() async {
    if (kIsWeb) return;
    // أيقونة الإشعار لازم تكون أبيض على شفاف، مش أيقونة التطبيق الملونة.
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('ic_stat_farfoush');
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
          description: _channelDesc,
          importance: Importance.high,
          playSound: true,
          sound: _sound,
          enableVibration: true,
          showBadge: true,
        ),
      );
      // المنطقة الزمنية: من غيرها tz.local بيفضل UTC والمواعيد بتتأخر ساعتين
      // في مصر وبتضيع خالص في مناطق تانية.
      await ensureLocalTimeZone();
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
    await ensureLocalTimeZone();
    final NotificationDetails details =
        NotificationDetails(android: _details('تذكير'));
    try {
      final when = tz.TZDateTime.from(at, tz.local);
      // دقيق لو النظام سامح، وإلا نكمل غير دقيق بدل ما الجدولة تفشل.
      var mode = AndroidScheduleMode.inexactAllowWhileIdle;
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      try {
        final bool canExact =
            (await android?.canScheduleExactNotifications()) ?? false;
        if (canExact) mode = AndroidScheduleMode.exactAllowWhileIdle;
      } catch (_) {}
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: mode,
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

  /// بيجهّز tz.local على منطقة الجهاز الحقيقية (بما فيها التوقيت الصيفي).
  /// بيتنده قبل أي جدولة، ومرة واحدة كفاية.
  static bool _tzReady = false;
  static Future<void> ensureLocalTimeZone() async {
    if (_tzReady || kIsWeb) return;
    tzdata.initializeTimeZones();
    try {
      final String name = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(name));
      _tzReady = true;
    } catch (e) {
      // لو فشل: أقصى حاجة إننا نكمل بإزاحة الجهاز الحالية بدل UTC.
      final int off = DateTime.now().timeZoneOffset.inHours;
      final String etc =
          off == 0 ? 'UTC' : 'Etc/GMT${off > 0 ? '-' : '+'}${off.abs()}';
      tz.setLocalLocation(tz.getLocation(etc));
      _tzReady = true;
      debugPrint('PetNotifyService tz fallback: $e');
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
    final NotificationDetails details =
        NotificationDetails(android: _details('فرفوش'));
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
