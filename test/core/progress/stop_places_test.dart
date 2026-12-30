import 'package:englizia/core/progress/stop_places.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SettingsStorageService settings;
  late StopPlaces places;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStorageService(await SharedPreferences.getInstance());
    places = StopPlaces(settings);
  });

  test('a place comes back as it was left, in its version alone', () async {
    const place = StopPlace(
      step: 3,
      right: 2,
      won: 2,
      seconds: 40,
      lines: ['mic:Hi: there'],
    );
    await places.keep('a', place, version: '1');

    expect(places.of('a', version: '1'), place);
    expect(places.of('a', version: '2'), isNull);
    expect(places.of('b', version: '1'), isNull);

    await places.forget('a');
    expect(places.of('a', version: '1'), isNull);
  });

  test('the oldest are forgotten, and all of them with the account', () async {
    for (var i = 0; i < 45; i++) {
      await places.keep('$i', const StopPlace(step: 1), version: '1');
    }
    expect(places.of('0', version: '1'), isNull);
    expect(places.of('44', version: '1'), isNotNull);

    await settings.clearAccountData();
    expect(places.of('44', version: '1'), isNull);
  });

  test('what can’t be read is no place', () async {
    await settings.setStopPlaces('{');
    expect(places.of('a', version: '1'), isNull);
  });
}
