import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Schedules and cancels local notifications for Cook Mode timers so alerts fire
/// reliably even when ChefLab is backgrounded or the device screen is locked.
class TimerNotificationService {
  TimerNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'cheflab_cook_timers';
  static const String channelName = 'Cook Mode Timers';
  static const String channelDescription =
      'Alerts when a kitchen countdown timer finishes in Cook Mode.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _timezonesInitialized = false;

  void _ensureTimezones() {
    if (_timezonesInitialized) return;
    tzdata.initializeTimeZones();
    _timezonesInitialized = true;
  }

  /// Lazily initializes local notifications and requests Android 13+ notification permission.
  Future<void> initialize() async {
    if (_initialized) return;
    _ensureTimezones();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: false,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings: settings);
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      // Safe no-op in headless widget/unit test environments or unsupported platforms.
    }
  }

  /// Schedules a local notification at [scheduledEndTime] for timer [id].
  Future<void> scheduleTimerNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledEndTime,
  }) async {
    if (!scheduledEndTime.isAfter(DateTime.now().subtract(const Duration(seconds: 1)))) {
      return;
    }
    await initialize();
    if (!_initialized) return;

    final tzScheduled = tz.TZDateTime.from(scheduledEndTime.toUtc(), tz.UTC);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.alarm,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzScheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on PlatformException {
      // Android 13+/14+ without exact alarm permission: fall back cleanly to inexact alarm.
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tzScheduled,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (_) {
        // Ignore platform restrictions or headless test errors gracefully.
      }
    } catch (_) {
      // Ignore in headless tests or unsupported platforms.
    }
  }

  /// Cancels any pending or delivered notification associated with timer [id].
  Future<void> cancelTimerNotification(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (_) {
      // Safe no-op in headless tests or unsupported platforms.
    }
  }
}

/// Shared default singleton used when CookModeScreen is launched without an explicit override.
final defaultTimerNotificationService = TimerNotificationService();

final timerNotificationServiceProvider = Provider<TimerNotificationService>(
  (ref) => defaultTimerNotificationService,
);
