import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    tz.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
  }

  static Future<void> scheduleDailyReminder({int hour = 21, int minute = 0}) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      1001,
      'تذكير من خزنتنا',
      'أخدت أو صرفت حاجة النهاردة؟ سجّلها في 5 ثواني أو اضغط "مفيش مصاريف".',
      scheduled,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'khaznetna_daily',
          'تذكير التسجيل اليومي',
          channelDescription: 'تنبيه يومي لتسجيل المصاريف أو السحب',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> showMissedDayAlert(String missedDateText) async {
    await _plugin.show(
      1002,
      'يوم ناقص لم يُسجّل!',
      'يوم $missedDateText متمش التسجيل في خزنتنا — أخدت أو صرفت حاجة؟',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'khaznetna_missed',
          'تنبيهات الأيام الناقصة',
          channelDescription: 'تنبيه عند مرور يوم بدون تسجيل',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
    );
  }
}
