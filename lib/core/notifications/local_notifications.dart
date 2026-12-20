import 'dart:async';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// A notification the phone shows by itself at [at], the phone's time.
final class PlannedReminder extends Equatable {
  const PlannedReminder({
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
  });

  final PushKind kind;
  final DateTime at;
  final String title;
  final String body;

  @override
  List<Object?> get props => [kind, at, title, body];
}

/// The notifications the app schedules on the phone, and the channels
/// Android sorts every notification into, the server's included (ADR 27).
abstract interface class LocalNotifications {
  /// Never throws: a phone or build without it simply gets no reminders.
  Future<void> start();

  /// Android's channels, one a kind, by their names in the app's language.
  /// The server's messages name theirs, so they exist before any comes.
  Future<void> nameChannels(Map<PushKind, String> names);

  /// Puts [reminders] in the place of every one of [kinds] scheduled.
  Future<void> replace(Set<PushKind> kinds, List<PlannedReminder> reminders);

  /// Reminders tapped while the app was running.
  Stream<PushMessage> get opened;

  /// The reminder whose tap opened the app from closed, once.
  Future<PushMessage?> launchedBy();
}

final class PlatformLocalNotifications implements LocalNotifications {
  PlatformLocalNotifications();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<PushMessage>.broadcast();
  var _ready = false;

  /// `res/drawable/ic_notification.xml`: Android draws its shape alone.
  static const _icon = 'ic_notification';

  /// A kind's ids are its place times this, then one for each of its days.
  static const _idsPerKind = 1000;

  static PushMessage? _read(String? payload) =>
      PushMessage.fromData({'type': payload});

  @override
  Future<void> start() async {
    if (_ready || kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    await _quietly('Local notifications setup', () async {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
          // The app asks the phone itself, once the learner has seen why.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          if (_read(response.payload) case final message?) {
            _opened.add(message);
          }
        },
      );
      _ready = true;
    });
  }

  @override
  Future<void> nameChannels(Map<PushKind, String> names) async {
    if (!_ready) return;
    await _quietly('Naming the channels', () async {
      final android = _android;
      if (android == null) return;
      for (final MapEntry(key: kind, value: name) in names.entries) {
        _names[kind] = name;
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            kind.type,
            name,
            importance: Importance.high,
          ),
        );
      }
    });
  }

  final _names = <PushKind, String>{};

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> replace(
    Set<PushKind> kinds,
    List<PlannedReminder> reminders,
  ) async {
    if (!_ready) return;
    await _quietly('Scheduling the reminders', () async {
      for (final waiting in await _plugin.pendingNotificationRequests()) {
        if (kinds.any((kind) => kind.index == waiting.id ~/ _idsPerKind)) {
          await _plugin.cancel(id: waiting.id);
        }
      }
      for (final kind in kinds) {
        final own = reminders.where((reminder) => reminder.kind == kind);
        for (final (i, reminder) in own.indexed) {
          await _plugin.zonedSchedule(
            id: kind.index * _idsPerKind + i,
            title: reminder.title,
            body: reminder.body,
            // Each is one moment, already the phone's own time for its day.
            scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                kind.type,
                _names[kind] ?? kind.type,
                importance: Importance.high,
                priority: Priority.high,
                // Its words are its day's: unread, it goes with the day.
                timeoutAfter: _restOfDay(reminder.at).inMilliseconds,
              ),
              iOS: DarwinNotificationDetails(threadIdentifier: kind.type),
            ),
            // A few minutes off is fine, and an exact alarm needs a
            // permission Google Play keeps for clocks and calendars.
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: kind.type,
          );
        }
      }
    });
  }

  static Duration _restOfDay(DateTime at) =>
      DateTime(at.year, at.month, at.day + 1).difference(at);

  @override
  Stream<PushMessage> get opened => _opened.stream;

  @override
  Future<PushMessage?> launchedBy() async {
    if (!_ready) return null;
    PushMessage? message;
    await _quietly('Reading the opening reminder', () async {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        message = _read(launch?.notificationResponse?.payload);
      }
    });
    return message;
  }

  Future<void> _quietly(String what, Future<void> Function() work) async {
    try {
      await work();
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, '$what failed');
    }
  }
}

/// Schedules nothing: mock mode, whose notifications come from the dev page.
class SilentLocalNotifications implements LocalNotifications {
  const SilentLocalNotifications();

  @override
  Future<void> start() async {}

  @override
  Future<void> nameChannels(Map<PushKind, String> names) async {}

  @override
  Future<void> replace(
    Set<PushKind> kinds,
    List<PlannedReminder> reminders,
  ) async {}

  @override
  Stream<PushMessage> get opened => const Stream.empty();

  @override
  Future<PushMessage?> launchedBy() async => null;
}
