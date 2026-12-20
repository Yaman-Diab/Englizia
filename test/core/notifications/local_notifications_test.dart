import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// What reaches the plugin on Android.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late List<Map<String, Object?>> pending;
  Object? launch;

  Iterable<Map<Object?, Object?>> sent(String method) => calls
      .where((call) => call.method == method)
      .map((call) => call.arguments as Map<Object?, Object?>);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = [];
    pending = [];
    launch = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'pendingNotificationRequests' => pending,
        'getNotificationAppLaunchDetails' => launch,
        _ => null,
      };
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  PlannedReminder goal(int day) => PlannedReminder(
    kind: PushKind.dailyGoal,
    at: DateTime(2030, 1, day, 20),
    title: 'title',
    body: 'body',
  );

  test('a kind\'s reminders take the place of its own alone', () async {
    final phone = PlatformLocalNotifications();
    await phone.start();
    await phone.nameChannels({PushKind.dailyGoal: 'Goal'});
    Map<String, Object?> waiting(int id) => {
      'id': id,
      'title': null,
      'body': null,
      'payload': null,
    };
    // Two of the goal's, one of the streak's.
    pending = [waiting(1000), waiting(1001), waiting(2000)];

    await phone.replace({PushKind.dailyGoal}, [goal(1), goal(2)]);

    expect(sent('cancel').map((call) => call['id']), [1000, 1001]);
    final scheduled = sent('zonedSchedule').toList();
    expect(scheduled.map((call) => call['id']), [1000, 1001]);
    expect(scheduled.first['payload'], 'daily_goal');
    expect(scheduled.first['timeZoneName'], 'Etc/UTC');
    expect(
      DateTime.parse('${scheduled.first['scheduledDateTime']}Z').toLocal(),
      DateTime(2030, 1, 1, 20),
    );
    final android =
        scheduled.first['platformSpecifics']! as Map<Object?, Object?>;
    expect(android['channelId'], 'daily_goal');
    expect(android['channelName'], 'Goal');
    expect(android['scheduleMode'], 'inexactAllowWhileIdle');
  });

  test('a channel is made for each kind, by its type', () async {
    final phone = PlatformLocalNotifications();
    await phone.start();
    await phone.nameChannels({
      for (final kind in PushKind.values) kind: kind.type,
    });
    expect(sent('createNotificationChannel').map((call) => call['id']), [
      'teacher_reply',
      'daily_goal',
      'streak',
      'report_fixed',
    ]);
  });

  test('the reminder that opened the app is read by its kind', () async {
    launch = {
      'notificationLaunchedApp': true,
      'notificationResponse': {
        'notificationId': 2000,
        'notificationResponseType': 0,
        'payload': 'streak',
      },
    };
    final phone = PlatformLocalNotifications();
    await phone.start();
    expect(await phone.launchedBy(), const PushMessage(kind: PushKind.streak));
  });

  test('before it starts, nothing is asked of the phone', () async {
    final phone = PlatformLocalNotifications();
    await phone.nameChannels({PushKind.streak: 'Streak'});
    await phone.replace({PushKind.dailyGoal}, [goal(1)]);
    expect(await phone.launchedBy(), isNull);
    expect(calls, isEmpty);
  });
}
