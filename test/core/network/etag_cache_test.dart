import 'dart:io';

import 'package:englizia/core/network/etag_cache.dart';
import 'package:englizia/core/storage/hashed_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('etags');
    addTearDown(() async {
      if (root.existsSync()) await root.delete(recursive: true);
    });
  });

  Directory folder() => Directory('${root.path}/answers');

  File fileOf(String key) => File('${folder().path}/${hashedName(key)}');

  test('an answer kept is read back by its own key alone', () async {
    final cache = FileEtagCache(folder());

    await cache.write('u1 /map?', (
      etag: 'W/"1"',
      body: {
        'data': {
          'units': [1],
        },
      },
    ));
    final kept = await cache.read('u1 /map?');

    expect(kept?.etag, 'W/"1"');
    expect(kept?.body, {
      'data': {
        'units': [1],
      },
    });
    expect(await cache.read('u2 /map?'), isNull);
    // The folder says nothing of what it holds.
    expect(folder().listSync().single.path, isNot(contains('map')));
  });

  test('a file it can’t read is a miss, not a failure', () async {
    final cache = FileEtagCache(folder());
    await cache.write('k', (etag: 'e', body: 1));

    fileOf('k').writeAsStringSync('not json');

    expect(await cache.read('k'), isNull);
  });

  test('a full folder lets go of the answer used longest ago', () async {
    final cache = FileEtagCache(folder(), limit: 2);
    final before = DateTime.now().subtract(const Duration(days: 2));
    await cache.write('a', (etag: 'a', body: null));
    fileOf('a').setLastModifiedSync(before);
    await cache.write('b', (etag: 'b', body: null));
    fileOf('b').setLastModifiedSync(before.add(const Duration(hours: 1)));

    // Asked for again, «a» is the one used last.
    await cache.read('a');
    await cache.write('c', (etag: 'c', body: null));

    expect(fileOf('a').existsSync(), isTrue);
    expect(fileOf('b').existsSync(), isFalse);
    expect(fileOf('c').existsSync(), isTrue);
  });

  test('clearing leaves nothing, and keeping starts again after', () async {
    final cache = FileEtagCache(folder());
    await cache.write('k', (etag: 'e', body: 1));

    await cache.clear();

    expect(await cache.read('k'), isNull);
    expect(folder().existsSync(), isFalse);
    await cache.write('k', (etag: 'f', body: 2));
    expect((await cache.read('k'))?.etag, 'f');
  });

  test('keeping nothing, where the phone gives no folder', () async {
    const cache = NoEtagCache();

    await cache.write('k', (etag: 'e', body: 1));

    expect(await cache.read('k'), isNull);
  });
}
