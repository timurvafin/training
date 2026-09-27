// N-REST: local "rest is over" notification (R-TMR-3, R-TMR-6, R-TMR-7; screens.md N-REST, decision 13).

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../app/controller.dart';

class LocalRestNotifier implements RestNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _init;
  bool _asked = false;

  static const _id = 1; // one notification per rest: rescheduling replaces it

  /// In the foreground no banner and no list entry, only the sound — it is the sound half of the
  /// in-app signal (R-TMR-3); in the background iOS shows it as usual.
  static const _details = NotificationDetails(
    iOS: DarwinNotificationDetails(
      presentAlert: false,
      presentBanner: false,
      presentList: false,
      presentBadge: false,
      presentSound: true,
      // Without the time-sensitive entitlement iOS delivers it as `active`.
      interruptionLevel: InterruptionLevel.timeSensitive,
    ),
  );

  // Permission is requested on the first timer start, not at launch (R-TMR-7).
  Future<void> _ready() => _init ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
      )
      .then((_) {});

  @override
  Future<void> schedule(DateTime at, String text) async {
    await _ready();
    if (!_asked) {
      _asked = true;
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true);
    }
    // Absolute moment in UTC: no tz database needed, survives locale/zone changes (R-TMR-4).
    await _plugin.zonedSchedule(
      id: _id,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      body: text,
    );
  }

  @override
  Future<void> cancel() async {
    await _ready();
    await _plugin.cancel(id: _id);
  }
}
