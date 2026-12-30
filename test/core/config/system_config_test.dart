import 'package:dio/dio.dart';
import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  late SettingsStorageService storage;
  late FakeHttpAdapter server;
  late DateTime now;
  var up = true;
  var days = 30;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = SettingsStorageService(await SharedPreferences.getInstance());
    now = DateTime(2026, 12, 30, 9);
    up = true;
    days = 30;
    server = FakeHttpAdapter(
      (_) => up
          ? FakeResponse(
              200,
              body: {
                'statusCode': 200,
                'data': {'videoDownloadDays': days},
              },
            )
          : const FakeResponse(500, body: {}),
    );
  });

  SystemConfig config() => SystemConfig(
    ApiClient(
      Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = server,
    ),
    storage: storage,
    now: () => now,
  );

  Future<Object?> daysOf(SystemConfig config, {bool fresh = false}) async =>
      (await config.read(fresh: fresh))['videoDownloadDays'];

  test('all who read it, at once or later, share one request', () async {
    final subject = config();
    await Future.wait([subject.read(), subject.read()]);
    await subject.read();
    expect(server.requests, hasLength(1));
  });

  test('once old, it is asked again behind the screens', () async {
    final subject = config();
    expect(await daysOf(subject), 30);

    days = 7;
    now = now.add(const Duration(minutes: 11));
    expect(await daysOf(subject), 30);
    await pumpEventQueue();
    expect(await daysOf(subject), 7);
    expect(server.requests, hasLength(2));
  });

  test('asked for fresh, the server is asked now', () async {
    final subject = config();
    await subject.read();
    days = 7;
    expect(await daysOf(subject, fresh: true), 7);
  });

  test(
    'with no server, the last this phone had; with none, it fails',
    () async {
      up = false;
      await expectLater(config().read(), throwsA(isA<ApiException>()));

      up = true;
      await config().read();
      up = false;
      expect(await daysOf(config()), 30);
      expect(await daysOf(config(), fresh: true), 30);
    },
  );
}
