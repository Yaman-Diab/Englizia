import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/media/hls_playlist.dart';
import 'package:englizia/core/media/kept_lesson.dart';
import 'package:englizia/core/media/media_vault.dart';
import 'package:englizia/core/media/vault_cipher.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/downloads/data/datasources/download_remote_data_source.dart';
import 'package:englizia/features/downloads/data/models/lesson_files_model.dart';
import 'package:englizia/features/downloads/data/repositories/download_repository_impl.dart';
import 'package:englizia/features/downloads/domain/entities/lesson_download.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_downloads.dart';
import '../../../helpers/fakes.dart';

const _cdn = 'https://cdn.example.com';
const _picture = '$_cdn/p1.webp';
const _clip = '$_cdn/c1.mp3';
const _video = 'video:v1';
const _stream = '$_cdn/v1/master.m3u8';
const _light = '$_cdn/v1/240/index.m3u8';

const _master = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=900000,RESOLUTION=854x480
480/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=300000,RESOLUTION=426x240
240/index.m3u8
''';

const _playlist = '''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:6
#EXT-X-KEY:METHOD=AES-128,URI="../key.bin",IV=0x00000000000000000000000000000000
#EXTINF:6.0,
s0.ts
#EXTINF:6.0,
s1.ts
#EXT-X-ENDLIST
''';

const _month = Duration(days: 30);

/// A lesson as the server gives it: its files in `media`, its video by its
/// id alone.
Map<String, Object?> _lesson(String lessonId, {Map<String, Object?>? media}) =>
    {
      'id': lessonId,
      'versionId': 'ver-$lessonId',
      'content': {
        'type': 'grammar_video',
        'video': {'mediaId': 'v1'},
      },
      'questions': <Object?>[],
      'media':
          media ??
          {
            'p1': {'kind': 'image', 'url': _picture, 'sizeBytes': 100},
            'c1': {'kind': 'audio', 'url': _clip, 'sizeBytes': 200},
            'v1': {
              'kind': 'video',
              'url': null,
              'sizeBytes': 5000,
              'video': {
                'durationMs': 12000,
                'qualities': [
                  {'height': 480, 'sizeBytes': 5000},
                  {'height': 240, 'sizeBytes': 600},
                ],
              },
            },
          },
    };

Map<String, Object?> _image(String url, int bytes) => {
  'kind': 'image',
  'url': url,
  'sizeBytes': bytes,
};

class _Remote implements DownloadRemoteDataSource {
  final lessons = <String, Map<String, Object?>>{};
  final refused = <String, int>{};
  final asked = <String>[];
  var links = 0;

  @override
  Future<LessonFilesModel> getLesson(
    String lessonId,
    VideoQuality quality,
  ) async {
    asked.add(lessonId);
    if (refused[lessonId] case final status?) {
      throw ApiException(statusCode: status);
    }
    return LessonFilesModel.fromLesson(lessons[lessonId]!, quality: quality);
  }

  @override
  Future<Map<String, Object?>> marking({required bool video}) async => {
    if (video) ServerLessonExtras.watchPercent: 90,
  };

  @override
  Future<Uri> videoAddress(String lessonId) async {
    links++;
    return Uri.parse(_stream);
  }
}

/// The server's lesson calls, answered from its own saved answers.
class _Lessons implements LessonRemoteDataSource {
  @override
  Future<LessonModel> getLesson(String lessonId) async => LessonModel(
    asJsonMap(asJsonMap(apiFixture('app_lesson_grammar_video'))['data']),
  );

  @override
  Future<Map<String, Object?>> config() async => {
    'videoWatchPercent': 90,
    'typoMinLetters': 4,
  };

  @override
  Future<VideoLink> videoLink(String lessonId) async =>
      (url: '$_stream?for=$lessonId', expiresAt: null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The vault, telling when it has first swept: what a repository does,
/// unseen, once a fetch of a removed lesson has stopped.
final class _Watched implements MediaVault {
  _Watched(this._vault);

  final MediaVault _vault;
  final swept = Completer<void>();

  @override
  Future<void> keepOnly(Set<String> urls, Set<String> jsonNames) async {
    await _vault.keepOnly(urls, jsonNames);
    if (!swept.isCompleted) swept.complete();
  }

  @override
  bool has(String url) => _vault.has(url);

  @override
  Future<Uint8List?> read(String url) => _vault.read(url);

  @override
  Future<Uri?> playable(String url) => _vault.playable(url);

  @override
  bool hasJson(String name) => _vault.hasJson(name);

  @override
  Future<Map<String, Object?>?> readJson(String name) => _vault.readJson(name);

  @override
  Future<int> put(String url, List<int> bytes, {String? contentType}) =>
      _vault.put(url, bytes, contentType: contentType);

  @override
  Future<int> putJson(String name, Map<String, Object?> json) =>
      _vault.putJson(name, json);

  @override
  Future<Uint8List> videoIvPrefix(String url) => _vault.videoIvPrefix(url);

  @override
  bool hasVideoPart(String url, String name) => _vault.hasVideoPart(url, name);

  @override
  Future<int> putVideoPart(String url, HlsPart part, List<int> bytes) =>
      _vault.putVideoPart(url, part, bytes);

  @override
  Future<int> finishVideo(String url, List<String> lines) =>
      _vault.finishVideo(url, lines);

  @override
  Future<void> clear() => _vault.clear();

  @override
  Future<int> usedBytes() => _vault.usedBytes();
}

void main() {
  late Directory root;
  late FileMediaVault vault;
  late FakeMediaFiles files;
  late _Remote remote;
  late FakeConnectivityService connectivity;
  late FakeDeviceStorage storage;
  late SettingsStorageService settings;
  late DateTime now;

  const first = DownloadRequest(lessonId: 'l1', title: 'Hello', unitTitle: 'U');
  const second = DownloadRequest(lessonId: 'l2', title: 'Colors');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStorageService(await SharedPreferences.getInstance());
    root = Directory.systemTemp.createTempSync('downloads_test_');
    vault = FileMediaVault(root: root, cipher: VaultCipher(MemoryKeyStore()));
    files = FakeMediaFiles({
      _picture: List.filled(100, 1),
      _clip: List.filled(200, 2),
      _stream: utf8.encode(_master),
      _light: utf8.encode(_playlist),
      '$_cdn/v1/key.bin': List.filled(16, 9),
      '$_cdn/v1/240/s0.ts': List.filled(300, 3),
      '$_cdn/v1/240/s1.ts': List.filled(300, 4),
      '$_cdn/v1/480/index.m3u8': utf8.encode(_playlist),
      '$_cdn/v1/480/s0.ts': List.filled(2500, 3),
      '$_cdn/v1/480/s1.ts': List.filled(2500, 4),
      '$_cdn/p2.webp': List.filled(50, 5),
    });
    remote = _Remote()
      ..lessons['l1'] = _lesson('l1')
      ..lessons['l2'] = _lesson(
        'l2',
        media: {'p1': _image(_picture, 100), 'p2': _image('$_cdn/p2.webp', 50)},
      );
    connectivity = FakeConnectivityService();
    storage = FakeDeviceStorage(1000000);
    now = DateTime.utc(2026, 11, 18, 10);
  });

  tearDown(() async {
    await vault.clear();
    await connectivity.dispose();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  DownloadRepositoryImpl repository({
    Duration? period = _month,
    MediaVault? kept,
  }) => DownloadRepositoryImpl(
    remote,
    client: files,
    vault: kept ?? vault,
    settings: settings,
    connectivity: connectivity,
    storage: storage,
    validFor: () async => period,
    spareBytes: 1000,
    now: () => now,
  );

  /// Runs [act] and waits until nothing is on its way any more.
  Future<void> settle(
    DownloadRepositoryImpl subject,
    Future<void> Function() act,
  ) async {
    final idle = subject.changes.firstWhere(
      (all) => all.every(
        (download) =>
            !download.active ||
            download.problem == DownloadProblem.waitingForWifi,
      ),
    );
    await act();
    await idle.timeout(const Duration(seconds: 10));
  }

  LessonDownload of(DownloadRepositoryImpl subject, String lessonId) =>
      subject.downloads.firstWhere((d) => d.lessonId == lessonId);

  group('a lesson\'s files', () {
    test('the server\'s own: every file of its media, the video by its id and '
        'its lightest quality', () async {
      final subject = DownloadRemoteDataSourceImpl(_Lessons());
      final lesson = await subject.getLesson('l1', VideoQuality.low);

      final media = asJsonMap(lesson.lesson['media']);
      expect(lesson.files, hasLength(media.length));
      final video = lesson.files.singleWhere((file) => file.isVideo);
      final id = serverVideoId(lesson.lesson)!;
      expect(video.address, KeptLesson.videoOf(id));
      final qualities =
          asJsonMap(asJsonMap(media[id])['video'])['qualities']!
              as List<Object?>;
      expect(video.bytes, asJsonMap(qualities.first)['sizeBytes']);
      expect(lesson.hasVideo, isTrue);

      expect(await subject.marking(video: true), {
        ServerLessonExtras.watchPercent: 90,
        ServerLessonExtras.typoMinLetters: 4,
      });
      expect(await subject.videoAddress('l1'), Uri.parse('$_stream?for=l1'));
    });

    test('a file with no address is left out, a size below none is none', () {
      final odd = LessonFilesModel.fromLesson(
        _lesson(
          'l',
          media: {
            'a': {'kind': 'image', 'url': null, 'sizeBytes': 1},
            'b': {'kind': 'audio', 'url': _clip, 'sizeBytes': -5},
            'c': 'nope',
          },
        ),
      );
      expect(odd.files.single.address, _clip);
      expect(odd.bytes, 0);
      expect(odd.files.single.contentType, 'audio/mpeg');
      expect(const LessonFile(address: _picture, bytes: 1).contentType, isNull);
    });

    test('mock mode makes files up for any lesson', () async {
      final subject = DownloadFakeDataSource(_Lessons());
      final lesson = await subject.getLesson('any', VideoQuality.low);
      expect(lesson.hasVideo, isTrue);
      expect(await subject.marking(video: true), isEmpty);
      expect((await subject.videoAddress('any')).path, endsWith('.m3u8'));
    });
  });

  group('keeping a lesson', () {
    test('its files sealed, the lesson last, then it opens offline', () async {
      final subject = repository();
      final seen = <double?>[];
      final listening = subject.changes.listen(
        (all) => seen.add(all.firstOrNull?.progress),
      );
      await settle(subject, () => subject.start([first]));
      await listening.cancel();

      final download = of(subject, 'l1');
      expect(download.status, DownloadStatus.done);
      expect(download.title, 'Hello');
      expect((download.bytes, download.received), (900, 900));
      expect(download.savedAt, now);
      expect(download.expiresAt, now.add(const Duration(days: 30)));
      expect(seen.last, 1);
      expect(seen.whereType<double>().any((p) => p > 0 && p < 1), isTrue);

      expect(vault.has(_picture), isTrue);
      expect(await vault.read(_clip), List.filled(200, 2));
      expect(await vault.playable(_video), isNotNull);
      final lesson = KeptLesson.lessonOf(
        await vault.readJson(KeptLesson.nameOf('l1')),
        now,
      );
      expect(lesson?['id'], 'l1');
      // With what it is marked by, which the server gives apart.
      expect(lesson?[ServerLessonExtras.watchPercent], 90);
      expect(files.fetched, isNot(contains('$_cdn/v1/480/index.m3u8')));
    });

    test('the video\'s address runs out on the way: the rest comes with a '
        'new one', () async {
      files.expired['$_cdn/v1/240/s1.ts'] = 1;
      final subject = repository();
      await settle(subject, () => subject.start([first]));

      expect(of(subject, 'l1').status, DownloadStatus.done);
      expect(remote.links, 2);
      expect(
        files.fetched.where((address) => address == '$_cdn/v1/240/s0.ts'),
        hasLength(1),
      );
    });

    test('an address that brings nothing isn\'t asked for for ever', () async {
      files.expired[_stream] = 100;
      final subject = repository();
      await settle(subject, () => subject.start([first]));

      expect(of(subject, 'l1').status, DownloadStatus.failed);
      expect(remote.links, 1);
    });

    test('how long it opens isn\'t known: it waits for it', () async {
      final subject = repository(period: null);
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').problem, DownloadProblem.network);
      expect(vault.hasJson(KeptLesson.nameOf('l1')), isFalse);
    });

    test('a cut connection keeps what arrived; the next try fetches the '
        'rest only', () async {
      final subject = repository();
      files.broken.add('$_cdn/v1/240/s1.ts');
      await settle(subject, () => subject.start([first]));

      final cut = of(subject, 'l1');
      expect(
        (cut.status, cut.problem),
        (DownloadStatus.failed, DownloadProblem.network),
      );
      expect(vault.has(_picture), isTrue);
      expect(vault.has(_video), isFalse);
      expect(vault.hasVideoPart(_video, 's0'), isTrue);
      expect(vault.hasJson(KeptLesson.nameOf('l1')), isFalse);

      files.broken.clear();
      files.fetched.clear();
      await settle(subject, () => subject.start([first]));

      expect(of(subject, 'l1').status, DownloadStatus.done);
      expect(files.fetched, [_stream, _light, '$_cdn/v1/240/s1.ts']);
    });

    test('a file two lessons share is fetched once and stays while either '
        'needs it', () async {
      final subject = repository();
      await settle(subject, () => subject.start([first, second]));

      expect(files.fetched.where((a) => a == _picture), hasLength(1));
      expect(subject.downloads.map((d) => d.status), [
        DownloadStatus.done,
        DownloadStatus.done,
      ]);

      await subject.remove('l1');
      expect(vault.has(_picture), isTrue);
      expect(vault.has(_clip), isFalse);
      expect(vault.has(_video), isFalse);
      expect(vault.hasJson(KeptLesson.nameOf('l1')), isFalse);

      await subject.remove('l2');
      expect(vault.has(_picture), isFalse);
      expect(await vault.usedBytes(), 0);
    });

    test('a lesson the server does not offer', () async {
      remote.refused['l1'] = 403;
      final subject = repository();
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').problem, DownloadProblem.refused);
    });

    test('a video the phone cannot keep', () async {
      files.files[_light] = utf8.encode(
        _playlist.replaceFirst('#EXT-X-ENDLIST', ''),
      );
      final subject = repository();
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').problem, DownloadProblem.unsupported);
    });

    test('the index is the vault\'s: another start reads it', () async {
      final subject = repository();
      await settle(subject, () => subject.start([first]));

      final again = repository();
      await again.tidy();
      expect(of(again, 'l1').status, DownloadStatus.done);
      expect(of(again, 'l1').title, 'Hello');
    });
  });

  group('the room', () {
    test('the phone\'s own room', () async {
      storage.free = 1500;
      final subject = repository();
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').problem, DownloadProblem.noRoom);
    });

    test('a phone that doesn\'t say its room is taken to have it', () async {
      storage.free = null;
      final subject = repository();
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').status, DownloadStatus.done);
    });

    test('offered once the panel\'s days are known; what is kept shows '
        'without them', () async {
      expect(await repository(period: null).available(), isFalse);
      final subject = repository();
      expect(await subject.available(), isTrue);
      await settle(subject, () => subject.start([first]));
      expect(await repository(period: null).available(), isTrue);
    });

    test('an estimate: what is missing, without what is refused', () async {
      remote
        ..lessons['l3'] = _lesson('l3')
        ..refused['l3'] = 404;
      final subject = repository();
      final estimate =
          (await subject.estimate([
                    first,
                    second,
                    const DownloadRequest(lessonId: 'l3', title: 'x'),
                  ])
                  as Ok<DownloadEstimate>)
              .value;

      expect(estimate.lessons, 2);
      // The shared picture is counted for both until one has it.
      expect(estimate.bytes, 900 + 150);
      expect(estimate.problem, isNull);
      expect(estimate.usage.freeBytes, 1000000);

      storage.free = 100;
      final tight = (await subject.estimate([first]) as Ok).value;
      expect((tight as DownloadEstimate).problem, DownloadProblem.noRoom);
    });
  });

  group('Wi-Fi only', () {
    test('on mobile data a lesson waits; turned off, it goes', () async {
      connectivity.wifi = false;
      final subject = repository();
      expect(subject.wifiOnly, isTrue);

      await settle(subject, () => subject.start([first]));
      final waiting = of(subject, 'l1');
      expect(
        (waiting.status, waiting.problem),
        (DownloadStatus.queued, DownloadProblem.waitingForWifi),
      );
      expect(files.fetched, isEmpty);

      await settle(subject, () => subject.setWifiOnly(on: false));
      expect(of(subject, 'l1').status, DownloadStatus.done);
      expect(settings.downloadsWifiOnly, isFalse);
    });
  });

  group('removing', () {
    test('everything', () async {
      final subject = repository();
      await settle(subject, () => subject.start([first, second]));
      await subject.removeAll();

      expect(subject.downloads, isEmpty);
      expect(await vault.usedBytes(), 0);
      final usage = (await subject.usage() as Ok<DownloadUsage>).value;
      expect((usage.usedBytes, usage.lessons), (0, 0));
    });

    test('while it is being fetched: it stops and leaves nothing', () async {
      final watched = _Watched(vault);
      final subject = repository(kept: watched);
      files.hold = Completer();
      await subject.start([first]);
      await subject.changes.firstWhere(
        (all) => all.firstOrNull?.status == DownloadStatus.downloading,
      );

      await subject.remove('l1');
      expect(subject.downloads, isEmpty);
      files.hold!.complete();
      // The stopped fetch sweeps last: after it, nothing lands.
      await watched.swept.future.timeout(const Duration(seconds: 10));

      expect(await vault.usedBytes(), 0);
      expect(subject.downloads, isEmpty);
    });
  });

  group('paused', () {
    test('it stops where it is, and goes on from there', () async {
      final watched = _Watched(vault);
      final subject = repository(kept: watched);
      files.hold = Completer();
      await subject.start([first]);
      await files.held.future;

      await subject.pause('l1');
      expect(of(subject, 'l1').status, DownloadStatus.paused);
      files.hold!.complete();
      files.hold = null;
      await watched.swept.future.timeout(const Duration(seconds: 10));
      expect(of(subject, 'l1').status, DownloadStatus.paused);
      final arrived = files.fetched.length;
      expect(arrived, 1);

      // It waits for the learner, not for the next start.
      await subject.tidy();
      expect(of(subject, 'l1').status, DownloadStatus.paused);

      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').status, DownloadStatus.done);
      expect(files.fetched.where((file) => file == _picture), hasLength(1));
    });

    test('paused and asked for again at once, it still ends', () async {
      final subject = repository();
      files.hold = Completer();
      await subject.start([first]);
      await files.held.future;
      await subject.pause('l1');
      await settle(subject, () async {
        await subject.start([first]);
        files.hold!.complete();
      });
      expect(of(subject, 'l1').status, DownloadStatus.done);
    });

    test('an estimate counts what waits to go on', () async {
      final watched = _Watched(vault);
      final subject = repository(kept: watched);
      files.hold = Completer();
      await subject.start([first]);
      await files.held.future;
      await subject.pause('l1');
      files.hold!.complete();
      await watched.swept.future.timeout(const Duration(seconds: 10));
      final estimate =
          (await subject.estimate([first]) as Ok<DownloadEstimate>).value;
      expect(estimate.lessons, 1);
    });
  });

  group('the quality', () {
    test('the lightest until chosen; the next videos come in it', () async {
      final subject = repository();
      expect(subject.quality, VideoQuality.low);
      await subject.setQuality(VideoQuality.high);
      expect(repository().quality, VideoQuality.high);

      final estimate =
          (await subject.estimate([first]) as Ok<DownloadEstimate>).value;
      expect(estimate.bytes, 5300);
      await settle(subject, () => subject.start([first]));
      expect(files.fetched, contains('$_cdn/v1/480/s1.ts'));
      expect(files.fetched, isNot(contains('$_cdn/v1/240/s1.ts')));
    });

    test('a video cut on the way goes on as it started', () async {
      final subject = repository();
      files.broken.add('$_cdn/v1/240/s1.ts');
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').status, DownloadStatus.failed);

      files.broken.clear();
      await subject.setQuality(VideoQuality.high);
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').status, DownloadStatus.done);
      expect(files.fetched, isNot(contains('$_cdn/v1/480/s1.ts')));
    });
  });

  group('tidying up', () {
    Future<DownloadRepositoryImpl> kept() async {
      final subject = repository();
      await settle(subject, () => subject.start([first]));
      return subject;
    }

    test('run out, unchanged: it opens for another while', () async {
      final subject = await kept();
      now = now.add(const Duration(days: 31));
      expect(of(subject, 'l1').expiredAt(now), isTrue);
      expect(
        KeptLesson.lessonOf(await vault.readJson(KeptLesson.nameOf('l1')), now),
        isNull,
      );

      files.fetched.clear();
      await subject.tidy();

      expect(of(subject, 'l1').expiresAt, now.add(const Duration(days: 30)));
      expect(files.fetched, isEmpty);
      expect(
        KeptLesson.lessonOf(await vault.readJson(KeptLesson.nameOf('l1')), now),
        isNotNull,
      );
    });

    test('asked about once a day: its days start over', () async {
      final subject = await kept();
      remote.asked.clear();
      now = now.add(const Duration(hours: 5));
      await subject.tidy();
      expect(remote.asked, isEmpty);

      now = now.add(const Duration(hours: 20));
      await subject.tidy();
      expect(remote.asked, ['l1']);
      expect(of(subject, 'l1').expiresAt, now.add(_month));
    });

    test('run out, with no connection: it waits as it is', () async {
      final subject = await kept();
      now = now.add(const Duration(days: 31));
      connectivity.online = false;
      remote.asked.clear();

      await subject.tidy();

      expect(remote.asked, isEmpty);
      expect(of(subject, 'l1').expiredAt(now), isTrue);
      expect(vault.has(_picture), isTrue);
    });

    test('run out, other files: they are fetched', () async {
      final subject = await kept();
      now = now.add(const Duration(days: 31));
      remote.lessons['l1'] = _lesson(
        'l1',
        media: {'p2': _image('$_cdn/p2.webp', 50)},
      );

      await settle(subject, subject.tidy);

      expect(of(subject, 'l1').status, DownloadStatus.done);
      final document = await vault.readJson(KeptLesson.nameOf('l1'));
      expect(asJsonMap(asJsonMap(document?['lesson'])['media']).keys, ['p2']);
      // The old version's files went with it.
      await subject.tidy();
      expect(vault.has(_clip), isFalse);
      expect(vault.has('$_cdn/p2.webp'), isTrue);
    });

    test('run out, no longer offered: it is removed', () async {
      final subject = await kept();
      now = now.add(const Duration(days: 31));
      remote.refused['l1'] = 404;

      await subject.tidy();

      expect(subject.downloads, isEmpty);
      expect(await vault.usedBytes(), 0);
    });

    test('a fetch the app closed on carries on at the next start', () async {
      final closed = repository();
      files.hold = Completer();
      await closed.start([first]);
      // Its files are named in the index before the first is fetched.
      await files.held.future.timeout(const Duration(seconds: 10));

      final reopened = repository();
      final hold = files.hold!;
      files.hold = null;
      await settle(reopened, reopened.tidy);
      expect(of(reopened, 'l1').status, DownloadStatus.done);

      // The closed one, still alive here as it never is on a phone, ends
      // its fetch before the folder goes: none of its files stays open.
      final ended = closed.changes.firstWhere(
        (all) => all.every((download) => !download.active),
      );
      hold.complete();
      await ended.timeout(const Duration(seconds: 10));
    });

    test('a cut download is tried again', () async {
      final subject = repository();
      files.broken.add(_clip);
      await settle(subject, () => subject.start([first]));
      expect(of(subject, 'l1').status, DownloadStatus.failed);

      files.broken.clear();
      await settle(subject, subject.tidy);
      expect(of(subject, 'l1').status, DownloadStatus.done);
    });
  });
}
