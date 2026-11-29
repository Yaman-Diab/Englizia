import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/storage/send_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? kept;
  Future<void> keep(String json) async => kept = json;

  setUp(() => kept = null);

  test('one by one, in order, and what is sent leaves', () async {
    final sent = <Object?>[];
    final queue = SendQueue(
      read: () => kept,
      write: keep,
      send: (entry) async => sent.add(entry['n']),
    );

    await queue.add({'n': 1});
    await queue.add({'n': 2});
    await queue.flush();

    expect(sent, [1, 2]);
    expect(queue.entries, isEmpty);
  });

  test('a run from the front goes together, by how many it says', () async {
    final runs = <List<Object?>>[];
    var offline = true;
    final queue = SendQueue(
      read: () => kept,
      write: keep,
      sendRun: (waiting) async {
        if (offline) throw const NetworkException('connectionError');
        // Twos go together; anything else goes alone.
        final run = waiting.first['n'] == 2
            ? waiting.takeWhile((entry) => entry['n'] == 2).toList()
            : [waiting.first];
        runs.add([for (final entry in run) entry['n']]);
        return run.length;
      },
    );
    for (final n in [2, 2, 2, 1, 2]) {
      await queue.add({'n': n});
    }
    await queue.flush();
    expect(queue.entries, hasLength(5), reason: 'nothing left the phone');

    offline = false;
    await queue.flush();

    expect(runs, [
      [2, 2, 2],
      [1],
      [2],
    ]);
    expect(queue.entries, isEmpty);
  });

  test('of a run refused for good the first goes, and the rest is tried '
      'again', () async {
    final tried = <int>[];
    final queue = SendQueue(
      read: () => kept,
      write: keep,
      sendRun: (waiting) async {
        tried.add(waiting.length);
        if (waiting.length == 3) throw const ApiException(statusCode: 400);
        return waiting.length;
      },
    );
    kept = '[{"n":1},{"n":2},{"n":3}]';

    await queue.flush();

    expect(tried, [3, 2]);
    expect(queue.entries, isEmpty);
  });

  test('any other failure leaves them all for the next time', () async {
    final queue = SendQueue(
      read: () => kept,
      write: keep,
      send: (_) async => throw const ApiException(statusCode: 500),
    );

    await queue.add({'n': 1});
    await queue.flush();

    expect(queue.entries, hasLength(1));
  });
}
