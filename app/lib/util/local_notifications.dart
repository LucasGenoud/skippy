/// Thin wrapper over `flutter_local_notifications` for device-scheduled
/// reminders. All the decision-making lives in [reminder_schedule.dart]; this
/// file is the platform boundary: permissions, the timezone database, and
/// handing a [ReminderScheduleDiff] to the OS.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';
import 'reminder_action_handler.dart';
import 'reminder_actions.dart';
import 'reminder_schedule.dart';

/// Android notification channel for reminders. Created on first use by the
/// plugin; the id must stay stable or Android treats it as a new channel and
/// drops the user's sound/importance choices.
const String _channelId = 'reminders';

/// The iOS and macOS category that puts the buttons on a reminder.
const String _categoryId = 'reminder';

/// Schedules note reminders with this device's OS alarm scheduler.
///
/// Device-local by design: reminders fire without the server and without a
/// network, but only for notes this device has already synced. See the
/// disclaimer in Settings → Notifications.
class LocalNotifications {
  LocalNotifications({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  bool _initialized = false;

  /// The language the buttons were last registered in.
  String? _buttonLanguage;

  /// The note id of the reminder the user last tapped, whether that tap
  /// foregrounded a running app, resumed a backgrounded one, or launched the
  /// app fresh from a terminated state. Null once consumed; callers should
  /// reset it back to null after navigating so the same tap doesn't replay.
  final ValueNotifier<String?> tappedNoteId = ValueNotifier<String?>(null);

  /// Whether Android will let us schedule *exact* alarms. When false we still
  /// schedule, but the OS may slide delivery by several minutes; see
  /// [_scheduleMode].
  bool _exactAlarms = true;
  bool get exactAlarmsAllowed => _exactAlarms;

  /// Scheduling is native-only: the web implementation of `zonedSchedule`
  /// throws, and a browser tab can't hold an alarm while closed anyway.
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Load the timezone database and initialize the plugin. Safe to call
  /// repeatedly. Returns false when this platform can't schedule at all.
  ///
  /// Reminders are scheduled in the device's own zone rather than as a fixed
  /// UTC offset, so one set for "09:00 next month" still fires at 09:00 after a
  /// DST change.
  Future<bool> ensureInitialized() async {
    if (!supported) return false;
    if (_initialized) return true;
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Unknown zone name: `timezone` falls back to UTC, which still fires at
      // the right instant; only a DST shift near the boundary could nudge it.
    }
    await _initializePlugin();
    _initialized = true;
    // A tap that launched the app fresh from a terminated state never fires
    // onDidReceiveNotificationResponse above, since nothing was listening yet;
    // this is the only way to recover that tap. Bounded: this runs on every
    // app start (not just for people using reminders), so a slow or wedged
    // platform call here must never hold up the rest of startup.
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails().timeout(
        const Duration(seconds: 2),
      );
      final response = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
        _onResponse(response);
      }
    } catch (e) {
      debugPrint('getNotificationAppLaunchDetails failed: $e');
    }
    return true;
  }

  Future<void> _initializePlugin() async {
    _buttonLanguage = L10n.current.localeName;
    // Permission prompts are deferred to [requestPermission] so nothing is
    // asked of the user until they turn the feature on.
    final darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          _categoryId,
          actions: [
            for (final action in ReminderAction.values)
              DarwinNotificationAction.plain(action.name, action.label),
          ],
        ),
      ],
    );
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
        macOS: darwin,
      ),
      onDidReceiveNotificationResponse: _onResponse,
      onDidReceiveBackgroundNotificationResponse: onReminderAction,
    );
  }

  void _onResponse(NotificationResponse response) {
    // macOS answers a button here; phones answer it in the background.
    if (response.actionId case final action? when action.isNotEmpty) {
      onReminderAction(response);
      return;
    }
    final noteId = ScheduledReminder.targetFromPayload(
      response.payload,
    )?.noteId;
    if (noteId != null) tappedNoteId.value = noteId;
  }

  /// Ask for the permissions a reminder needs, returning whether notifications
  /// may now be posted.
  ///
  /// Two separate grants on Android 13+: posting notifications, and scheduling
  /// *exact* alarms. Only the first is required: without the second, reminders
  /// still arrive, just not to the minute, so a refused exact-alarm grant
  /// downgrades rather than fails.
  Future<bool> requestPermission() async {
    if (!await ensureInitialized()) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return false;
      final granted = await android.requestNotificationsPermission() ?? false;
      await _refreshExactAlarms(android, request: true);
      return granted;
    }
    final darwin = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await darwin?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// Re-read whether exact alarms are allowed, optionally prompting for them.
  /// The user can revoke the grant in system settings at any time, so this runs
  /// before every reconcile as well as at permission time.
  Future<void> _refreshExactAlarms(
    AndroidFlutterLocalNotificationsPlugin android, {
    bool request = false,
  }) async {
    var allowed = await android.canScheduleExactNotifications() ?? true;
    if (!allowed && request) {
      await android.requestExactAlarmsPermission();
      allowed = await android.canScheduleExactNotifications() ?? false;
    }
    _exactAlarms = allowed;
  }

  /// The reminders the OS currently has armed.
  Future<List<PendingReminder>> pending() async {
    if (!await ensureInitialized()) return const [];
    final requests = await _plugin.pendingNotificationRequests();
    return [
      for (final r in requests)
        (id: r.id, title: r.title, body: r.body, payload: r.payload),
    ];
  }

  /// `exactAllowWhileIdle` is what makes a reminder land on time on modern
  /// Android: plain `exact` is still subject to Doze, which can hold a
  /// notification until the device is next used. Falls back to the inexact
  /// variant when the exact-alarm grant is missing, because scheduling with
  /// `exact*` without it throws.
  AndroidScheduleMode get _scheduleMode => _exactAlarms
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  // Built on each use, so the channel's name follows the app's language.
  static NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      L10n.current.settingsReminders,
      channelDescription: L10n.current.remindersChannelHint,
      importance: Importance.max,
      priority: Priority.high,
      actions: [
        for (final action in ReminderAction.values)
          AndroidNotificationAction(action.name, action.label),
      ],
    ),
    iOS: const DarwinNotificationDetails(categoryIdentifier: _categoryId),
    macOS: const DarwinNotificationDetails(categoryIdentifier: _categoryId),
  );

  /// Apply a reconcile plan. Each step is independent: one alarm the OS
  /// refuses must not abort the rest, so failures are swallowed per reminder
  /// and retried by the next pass.
  Future<void> apply(ReminderScheduleDiff diff) async {
    if (diff.isEmpty || !await ensureInitialized()) return;
    if (_buttonLanguage != L10n.current.localeName) {
      await _initializePlugin();
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) await _refreshExactAlarms(android);
    }
    for (final id in diff.cancel) {
      try {
        await _plugin.cancel(id: id);
      } catch (e) {
        // Already gone, or the platform rejected it; nothing to undo.
        debugPrint('reminder cancel $id failed: $e');
      }
    }
    for (final reminder in diff.schedule) {
      try {
        await _plugin.zonedSchedule(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          payload: reminder.payload,
          scheduledDate: tz.TZDateTime.from(reminder.dueUtc, tz.local),
          notificationDetails: _details,
          androidScheduleMode: _scheduleMode,
        );
      } catch (e) {
        // Left out of the OS's pending set, so the next reconcile retries it.
        // Never silent: this is the path that has to be dependable.
        debugPrint('reminder schedule ${reminder.noteId} failed: $e');
      }
    }
  }

  /// Drop every armed reminder. Used on sign-out and when the feature is turned
  /// off: a notification for someone else's notes would be a privacy leak.
  Future<void> cancelAll() async {
    if (!await ensureInitialized()) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // Best effort.
    }
  }
}
