import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminders.dart';

/// Yerel bildirimler (cihazda planlanır; sunucu/Cloud Functions yok).
/// Aşı ve gebelik takvimi hatırlatmaları her cihazda ayrı kurulur:
/// anne ve baba kendi telefonlarında açarsa ikisi de bildirim alır.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bebek360_takvim',
      'Takvim hatırlatmaları',
      channelDescription: 'Aşı ve gebelik kontrolü hatırlatmaları',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    ),
  );

  Future<void> _init() => _ready ??= () async {
        // Zamanlar mutlak an olarak verilir (UTC'ye çevrilir), cihaz saat
        // dilimi ayrıca gerekmez.
        tzdata.initializeTimeZones();
        await _plugin.initialize(const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/launcher_icon'),
          // İzin yalnızca kullanıcı hatırlatmaları açınca istenir.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ));
      }();

  /// İzin ister; verildiyse true.
  Future<bool> requestPermission() async {
    await _init();
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  /// Bekleyen tüm bildirimleri [planned] ile değiştirir.
  Future<void> replaceAll(List<PlannedReminder> planned) async {
    await _init();
    await _plugin.cancelAll();
    for (final r in planned) {
      try {
        await _plugin.zonedSchedule(
          r.id,
          r.title,
          r.body,
          tz.TZDateTime.from(r.when, tz.UTC),
          _details,
          // Tam saat izni (SCHEDULE_EXACT_ALARM) gerektirmez.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (e) {
        debugPrint('Bildirim planlanamadı (${r.id}): $e');
      }
    }
  }

  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }

  Future<int> pendingCount() async {
    await _init();
    return (await _plugin.pendingNotificationRequests()).length;
  }
}
