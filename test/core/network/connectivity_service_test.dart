import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeConnectivity implements Connectivity {
  _FakeConnectivity(this.current);

  List<ConnectivityResult> current;
  late final changes = StreamController<List<ConnectivityResult>>.broadcast(
    onListen: () => listens++,
  );

  /// How often the phone was asked, and its changes listened to.
  var asks = 0;
  var listens = 0;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async {
    asks++;
    return current;
  }

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;

  /// The phone's connection changes, and it says so.
  Future<void> becomes(List<ConnectivityResult> results) async {
    current = results;
    changes.add(results);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> close() => changes.close();
}

void main() {
  late _FakeConnectivity fake;
  late PlusConnectivityService service;

  setUp(() {
    fake = _FakeConnectivity([ConnectivityResult.mobile]);
    addTearDown(fake.close);
    service = PlusConnectivityService(fake);
    addTearDown(service.dispose);
  });

  test('any interface but none counts as online', () async {
    expect(await service.isOnline(), isTrue);

    await fake.becomes([ConnectivityResult.none]);
    expect(await service.isOnline(), isFalse);

    await fake.becomes([ConnectivityResult.wifi, ConnectivityResult.vpn]);
    expect(await service.isOnline(), isTrue);
  });

  test('the phone is asked once, however many screens ask', () async {
    await service.isOnline();
    await service.isOnline();
    await service.isOnWifi();
    final first = service.onlineChanges.listen((_) {});
    final second = service.onlineChanges.listen((_) {});

    expect(fake.asks, 1);
    expect(fake.listens, 1, reason: 'one listener of the phone for the app');
    await first.cancel();
    await second.cancel();
  });

  test('screens that ask together share the one answer', () async {
    final answers = await Future.wait([
      service.isOnline(),
      service.isOnline(),
      service.isOnline(),
    ]);

    expect(answers, [true, true, true]);
    expect(fake.asks, 1);
  });

  test('Wi-Fi follows the phone’s changes with no new ask', () async {
    expect(await service.isOnWifi(), isFalse);

    await fake.becomes([ConnectivityResult.wifi]);

    expect(await service.isOnWifi(), isTrue);
    expect(fake.asks, 1);
  });

  test('changes are reported once per switch, to every listener', () async {
    final first = <bool>[];
    final second = <bool>[];
    final a = service.onlineChanges.listen(first.add);
    final b = service.onlineChanges.listen(second.add);
    await service.isOnline();

    await fake.becomes([ConnectivityResult.mobile]);
    await fake.becomes([ConnectivityResult.wifi]);
    await fake.becomes([ConnectivityResult.none]);
    await fake.becomes([ConnectivityResult.none]);
    await fake.becomes([ConnectivityResult.wifi]);

    expect(first, [false, true]);
    expect(second, first);
    await a.cancel();
    await b.cancel();
  });

  test('what the phone says first is no change: a screen that opens '
      'doesn’t hear the connection "return"', () async {
    final events = <bool>[];
    final sub = service.onlineChanges.listen(events.add);

    // The phone tells a new listener what it is now.
    await fake.becomes([ConnectivityResult.wifi]);

    expect(events, isEmpty);
    expect(await service.isOnline(), isTrue);
    expect(fake.asks, 0, reason: 'it was already told');
    await sub.cancel();
  });

  test('while offline the phone is asked again, in case a change was '
      'never told', () async {
    fake.current = [ConnectivityResult.none];
    expect(await service.isOnline(), isFalse);

    // The connection is back, and nothing said so.
    fake.current = [ConnectivityResult.wifi];
    final events = <bool>[];
    final sub = service.onlineChanges.listen(events.add);

    expect(await service.isOnline(), isTrue);
    await Future<void>.delayed(Duration.zero);

    expect(fake.asks, 2);
    expect(events, [true], reason: 'the listeners are told too');
    await sub.cancel();
  });
}
