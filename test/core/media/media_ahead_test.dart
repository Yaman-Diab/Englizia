import 'dart:io';
import 'dart:typed_data';

import 'package:englizia/core/media/media_ahead.dart';
import 'package:englizia/core/network/media_client.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Client implements MediaClient {
  final asked = <String>[];
  int size = 10;
  bool offline = false;

  @override
  Future<Uint8List> fetch(
    Uri uri, {
    void Function(int received)? onReceived,
  }) async {
    asked.add('$uri');
    if (offline) throw const SocketException('offline');
    return Uint8List(size);
  }
}

void main() {
  late Directory root;
  late _Client client;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ahead');
    client = _Client();
  });

  tearDown(() => root.deleteSync(recursive: true));

  String url(int i) => 'https://cdn.example.com/$i.mp3';

  test('a file fetched ahead is there, once, and after a restart', () async {
    final ahead = MediaAhead(client, root);
    expect(ahead.fileOf(url(1)), isNull);

    await ahead.load([url(1), url(1)]);
    await ahead.load([url(1)]);

    expect(client.asked, [url(1)]);
    expect(ahead.fileOf(url(1))!.path, endsWith('.mp3'));
    expect(MediaAhead(client, root).fileOf(url(1)), isNotNull);
  });

  test('one that did not come is asked for again later', () async {
    final ahead = MediaAhead(client, root);
    client.offline = true;
    await ahead.load([url(1)]);
    expect(ahead.fileOf(url(1)), isNull);

    client.offline = false;
    await ahead.load([url(1)]);
    expect(ahead.fileOf(url(1)), isNotNull);
  });

  test('the oldest go once it is full', () async {
    final ahead = MediaAhead(client, root, limit: 25);
    for (var i = 0; i < 3; i++) {
      await ahead.load([url(i)]);
      ahead.fileOf(url(i))!.setLastModifiedSync(DateTime(2026, 1, 1, 0, i));
    }

    expect(ahead.fileOf(url(0)), isNull);
    expect(ahead.fileOf(url(1)), isNotNull);
    expect(ahead.fileOf(url(2)), isNotNull);
  });

  test('one lesson takes half of it at most', () async {
    final ahead = MediaAhead(client, root, limit: 40);
    await ahead.load([for (var i = 0; i < 6; i++) url(i)]);

    expect(client.asked, hasLength(2));
  });

  test('a file too big is left, and not fetched twice', () async {
    final ahead = MediaAhead(client, root, largest: 5);
    await ahead.load([url(1)]);
    await ahead.load([url(1)]);

    expect(ahead.fileOf(url(1)), isNull);
    expect(client.asked, hasLength(1));
  });

  test('what the system emptied is only fetched again', () async {
    final ahead = MediaAhead(client, root);
    await ahead.load([url(1)]);
    ahead.fileOf(url(1))!.deleteSync();

    expect(ahead.fileOf(url(1)), isNull);
    await ahead.load([url(1)]);
    expect(ahead.fileOf(url(1)), isNotNull);
  });
}
