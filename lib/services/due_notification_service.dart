import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models.dart';

class DueNotificationService {
  DueNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _reminderLeadDays = 1;

  static const _channelId = 'shihua_due_reminders';
  static const _channelName = '拾花借记 · 到期提醒';

  void setReminderLeadDays(int days) {
    if (days >= 0) _reminderLeadDays = days;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: darwinSettings,
      macOS: darwinSettings,
    );
    try {
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {
      // Notifications are optional; the in-app ledger remains fully usable.
    }
  }

  Future<bool> requestPermission() async {
    await initialize();
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasPermission() async {
    await initialize();
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.areNotificationsEnabled() ??
            false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final options = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.checkPermissions();
        return options?.isEnabled ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final options = await _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >()
            ?.checkPermissions();
        return options?.isEnabled ?? false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncRecord(BorrowRecord record) async {
    await initialize();
    try {
      if (!record.isOpen ||
          (record.dueAt == null &&
              record.tone != StatusTone.due &&
              record.tone != StatusTone.today)) {
        await _plugin.cancel(id: _notificationId(record));
        return;
      }
      final now = DateTime.now();
      final dueDate = record.dueAt;
      DateTime scheduledAt;
      if (dueDate == null) {
        scheduledAt = _nextNineAm(now);
      } else {
        final dueMorning = DateTime(
          dueDate.year,
          dueDate.month,
          dueDate.day,
          9,
        );
        scheduledAt = dueMorning.subtract(Duration(days: _reminderLeadDays));
        if (!scheduledAt.isAfter(now)) {
          final next = _nextNineAm(now);
          scheduledAt = next.isBefore(dueMorning) ? next : dueMorning;
        }
        if (!scheduledAt.isAfter(now)) return;
      }
      final title = record.kind == AssetKind.item
          ? '${record.who}的${record.title}该还啦'
          : '${record.who}的借款今天到期';
      final body = record.kind == AssetKind.item
          ? '约定今天归还，记得体面提醒一下。'
          : '待还 ${record.amount}，方便的时候提醒一下。';
      await _plugin.zonedSchedule(
        id: _notificationId(record),
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: '物品借还与金钱往来的到期提醒',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
          macOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: record.id,
      );
    } catch (_) {
      // Permission may be denied or the platform may not support scheduling.
    }
  }

  Future<void> syncAll(List<BorrowRecord> records) async {
    await initialize();
    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (_) {
      return;
    }
    for (final record in records.where((record) => record.isOpen)) {
      await syncRecord(record);
    }
  }

  Future<void> cancelFor(BorrowRecord record) async {
    await initialize();
    try {
      await _plugin.cancel(id: _notificationId(record));
    } catch (_) {
      // The settled record is still reflected in local app state.
    }
  }

  Future<void> cancelAll() async {
    await initialize();
    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (_) {
      // The setting is still reflected in local app state.
    }
  }

  int _notificationId(BorrowRecord record) {
    final id =
        (record.id.isEmpty ? record.title : record.id).hashCode & 0x7fffffff;
    return id == 0 ? 1 : id;
  }

  DateTime _nextNineAm(DateTime now) {
    final todayAtNine = DateTime(now.year, now.month, now.day, 9);
    return now.isBefore(todayAtNine)
        ? todayAtNine
        : DateTime(now.year, now.month, now.day + 1, 9);
  }
}
