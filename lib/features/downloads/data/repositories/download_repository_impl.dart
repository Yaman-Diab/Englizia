import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/error/failure_mapper.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/media/device_storage.dart';
import 'package:englizia/core/media/hls_playlist.dart';
import 'package:englizia/core/media/kept_lesson.dart';
import 'package:englizia/core/media/media_vault.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/media_client.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/downloads/data/datasources/download_remote_data_source.dart';
import 'package:englizia/features/downloads/data/models/lesson_files_model.dart';
import 'package:englizia/features/downloads/domain/entities/lesson_download.dart';
import 'package:englizia/features/downloads/domain/repositories/download_repository.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';

/// Keeps lessons in the vault, one at a time and a file at a time, so a cut
/// connection loses one file at most and the next try carries on from it.
/// What is kept and how far is written in the vault too (`downloads/index`).
final class DownloadRepositoryImpl implements DownloadRepository {
  DownloadRepositoryImpl(
    this._remote, {
    required MediaClient client,
    required MediaVault vault,
    required SettingsStorageService settings,
    required ConnectivityService connectivity,
    required DeviceStorage storage,
    required Future<Duration?> Function() validFor,
    int spareBytes = 200 * 1024 * 1024,
    this.canKeep = true,
    DateTime Function()? now,
  }) : _client = client,
       _vault = vault,
       _settings = settings,
       _connectivity = connectivity,
       _storage = storage,
       _validFor = validFor,
       _spareBytes = spareBytes,
       _now = now ?? DateTime.now;

  static const _indexName = 'downloads/index';

  /// What is kept is asked about again this often: a lesson changed or no
  /// longer the learner's is known, and the days it opens start over.
  static const _askedEvery = Duration(days: 1);

  /// How much must arrive before the screen is told again.
  static const _tick = 64 * 1024;

  final DownloadRemoteDataSource _remote;
  final MediaClient _client;
  final MediaVault _vault;
  final SettingsStorageService _settings;
  final ConnectivityService _connectivity;
  final DeviceStorage _storage;

  /// How long a download opens before the server must be asked again, the
  /// panel's; null while it can't be read.
  final Future<Duration?> Function() _validFor;

  /// The room a download leaves on the phone, so it never fills it: the
  /// app's own, as the server sets none.
  final int _spareBytes;
  final DateTime Function() _now;

  /// False on a phone that gave the vault no folder.
  final bool canKeep;

  final _changes = StreamController<List<LessonDownload>>.broadcast();
  Map<String, _Record>? _records;
  Future<void>? _running;
  Future<void> _saving = Future.value();

  Future<Map<String, _Record>> _load() async {
    if (_records case final records?) return records;
    final saved = await _vault.readJson(_indexName);
    final records = <String, _Record>{};
    for (final item in saved?.readList('lessons') ?? const <Object?>[]) {
      final record = _Record.fromJson(item);
      if (record != null) records[record.lessonId] = record;
    }
    return _records = records;
  }

  /// One write at a time, in the order asked for.
  Future<void> _save() => _saving = _saving.then((_) => _writeIndex());

  Future<void> _writeIndex() async {
    try {
      await _vault.putJson(_indexName, {
        'lessons': [
          for (final record in (_records ?? const {}).values) record.toJson(),
        ],
      });
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The downloads could not be saved');
    }
  }

  void _emit() {
    if (!_changes.isClosed) _changes.add(downloads);
  }

  /// Everything a record still names stays; the rest goes.
  Future<void> _sweep() async {
    final records = (_records ?? const <String, _Record>{}).values;
    await _vault.keepOnly(
      {for (final record in records) ...record.files},
      {
        if (records.isNotEmpty) _indexName,
        for (final record in records) KeptLesson.nameOf(record.lessonId),
      },
    );
  }

  @override
  Future<bool> available() async =>
      canKeep &&
      // With no connection yet, what is already kept still shows.
      ((await _load()).isNotEmpty || await _validFor() != null);

  @override
  List<LessonDownload> get downloads => [
    for (final record in (_records ?? const <String, _Record>{}).values)
      record.entity,
  ];

  @override
  Stream<List<LessonDownload>> get changes => _changes.stream;

  @override
  bool get wifiOnly => _settings.downloadsWifiOnly;

  @override
  Future<void> setWifiOnly({required bool on}) async {
    await _settings.setDownloadsWifiOnly(on: on);
    // Off: what waited for Wi-Fi may go now.
    if (!on) unawaited(_run());
  }

  @override
  VideoQuality get quality =>
      VideoQuality.values.asNameMap()[_settings.downloadsQuality] ??
      VideoQuality.low;

  @override
  Future<void> setQuality(VideoQuality quality) =>
      _settings.setDownloadsQuality(quality.name);

  @override
  Future<Result<DownloadUsage>> usage() => guard(_usage);

  Future<DownloadUsage> _usage() async {
    final records = await _load();
    return DownloadUsage(
      usedBytes: await _vault.usedBytes(),
      lessons: records.values
          .where((record) => record.status == DownloadStatus.done)
          .length,
      freeBytes: await _storage.freeBytes(),
    );
  }

  /// Whether [more] bytes leave the phone its room; a phone that doesn't say
  /// how much it has is taken to fit them.
  bool _fits(DownloadUsage usage, int more) {
    final free = usage.freeBytes;
    return free == null || free - more >= _spareBytes;
  }

  int _missing(LessonFilesModel lesson) => lesson.files
      .where((file) => !_vault.has(file.address))
      .fold(0, (sum, file) => sum + file.bytes);

  @override
  Future<Result<DownloadEstimate>> estimate(List<DownloadRequest> lessons) =>
      guard(() async {
        final records = await _load();
        final wanted = [
          for (final lesson in lessons)
            if (records[lesson.lessonId]?.waits ?? true) lesson,
        ];
        var bytes = 0;
        var count = 0;
        for (final lesson in wanted) {
          try {
            bytes += _missing(
              await _remote.getLesson(
                lesson.lessonId,
                records[lesson.lessonId]?.quality ?? quality,
              ),
            );
            count++;
          } catch (error, stackTrace) {
            // A lesson the server doesn't offer is left out of the offer.
            final failure = FailureMapper.fromError(error, stackTrace);
            if (failure is! ForbiddenFailure && failure is! NotFoundFailure) {
              rethrow;
            }
          }
        }
        final usage = await _usage();
        return DownloadEstimate(
          lessons: count,
          bytes: bytes,
          usage: usage,
          problem: _fits(usage, bytes) ? null : DownloadProblem.noRoom,
        );
      });

  @override
  Future<void> start(List<DownloadRequest> lessons) async {
    final records = await _load();
    for (final lesson in lessons) {
      final kept = records[lesson.lessonId];
      if (kept != null && !kept.waits) continue;
      records[lesson.lessonId] = _Record(
        lessonId: lesson.lessonId,
        title: lesson.title,
        unitTitle: lesson.unitTitle,
        files: kept?.files ?? const [],
        bytes: kept?.bytes ?? 0,
        received: kept?.received ?? 0,
        // The rest of a video comes as its start did.
        quality: kept?.quality ?? quality,
      );
    }
    await _save();
    _emit();
    unawaited(_run());
  }

  @override
  Future<void> pause(String lessonId) async {
    final record = (await _load())[lessonId];
    if (record == null || !record.active) return;
    // One being fetched stops at its next file.
    record
      ..status = DownloadStatus.paused
      ..problem = null;
    await _save();
    _emit();
  }

  @override
  Future<void> remove(String lessonId) async {
    final records = await _load();
    final record = records.remove(lessonId);
    if (record == null) return;
    await _save();
    _emit();
    // Its fetch, if any, sweeps once it has stopped, so no file lands
    // afterwards.
    if (!identical(record, _fetching)) await _sweep();
  }

  @override
  Future<void> removeAll() async {
    final records = await _load();
    records.clear();
    await _save();
    _emit();
    await _sweep();
  }

  @override
  Future<void> tidy() async {
    final records = await _load();
    final now = _now();
    var online = await _connectivity.isOnline();
    for (final record in [...records.values]) {
      switch (record.status) {
        // The app closed mid-fetch, or the connection dropped: carry on.
        case DownloadStatus.downloading when _running == null:
          record.status = DownloadStatus.queued;
        case DownloadStatus.failed
            when record.problem == DownloadProblem.network:
          record
            ..status = DownloadStatus.queued
            ..problem = null;
        case DownloadStatus.done:
          final askedAt = record.askedAt ?? record.savedAt ?? record.expiresAt;
          final due = askedAt == null || now.difference(askedAt) >= _askedEvery;
          if (online && due) online = await _renew(record);
        default:
      }
    }
    await _save();
    _emit();
    await _sweep();
    unawaited(_run());
  }

  /// A download asked about again: with its files still the lesson's it opens
  /// for another while, with others they are fetched, and a lesson that is no
  /// longer the learner's is removed. False when the server didn't answer.
  Future<bool> _renew(_Record record) async {
    try {
      final lesson = await _remote.getLesson(record.lessonId, record.quality);
      if (_missing(lesson) > 0) {
        record.status = DownloadStatus.queued;
        return true;
      }
      record.files = [for (final file in lesson.files) file.address];
      await _keepLesson(record, lesson);
    } catch (error, stackTrace) {
      final failure = FailureMapper.fromError(error, stackTrace);
      if (failure is ForbiddenFailure || failure is NotFoundFailure) {
        _records?.remove(record.lessonId);
        return true;
      }
      // Anything else: it stays as it is until the server answers.
      return false;
    }
    return true;
  }

  /// The lesson itself, for a while from now: with it the lesson opens
  /// offline.
  Future<void> _keepLesson(_Record record, LessonFilesModel lesson) async {
    final validFor = await _validFor();
    if (validFor == null) throw const NetworkException('no settings');
    final marking = await _remote.marking(video: lesson.hasVideo);
    final expiresAt = _now().add(validFor);
    await _vault.putJson(
      KeptLesson.nameOf(record.lessonId),
      KeptLesson.wrap({...lesson.lesson, ...marking}, expiresAt: expiresAt),
    );
    record
      ..expiresAt = expiresAt
      ..askedAt = _now();
  }

  /// Fetches what is queued, one lesson after another. A second call while
  /// it runs joins the first.
  Future<void> _run() => _running ??= () async {
    try {
      final waited = <String>{};
      while (true) {
        final next = (await _load()).values
            .where(
              (record) =>
                  record.status == DownloadStatus.queued &&
                  !waited.contains(record.lessonId),
            )
            .firstOrNull;
        if (next == null) break;
        if (wifiOnly && !await _connectivity.isOnWifi()) {
          next.problem = DownloadProblem.waitingForWifi;
          waited.add(next.lessonId);
          _emit();
          continue;
        }
        await _download(next);
      }
    } finally {
      _running = null;
    }
  }();

  /// The record being fetched, which may be paused, removed or asked for
  /// again meanwhile.
  _Record? _fetching;

  Future<void> _download(_Record record) async {
    _fetching = record;
    record
      ..status = DownloadStatus.downloading
      ..problem = null
      ..received = 0;
    _emit();
    final problem = await _try(record);
    _fetching = null;
    if (_gone(record)) {
      await _sweep();
      return;
    }
    if (problem == null) {
      record
        ..status = DownloadStatus.done
        ..received = record.bytes
        ..savedAt = _now();
    } else {
      record
        ..status = DownloadStatus.failed
        ..problem = problem;
    }
    await _save();
    _emit();
  }

  /// The one place a download's error becomes what the learner is told.
  Future<DownloadProblem?> _try(_Record record) async {
    try {
      await _fetch(record);
      return null;
    } on _NoRoom {
      return DownloadProblem.noRoom;
    } on FormatException catch (error) {
      AppLogger.debug('A lesson could not be kept: $error');
      return DownloadProblem.unsupported;
    } on FileSystemException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'A download could not be written');
      return DownloadProblem.noRoom;
    } catch (error, stackTrace) {
      return switch (FailureMapper.fromError(error, stackTrace)) {
        ForbiddenFailure() || NotFoundFailure() => DownloadProblem.refused,
        _ => DownloadProblem.network,
      };
    }
  }

  bool _gone(_Record record) =>
      record.status == DownloadStatus.paused ||
      !identical(_records?[record.lessonId], record);

  Future<void> _fetch(_Record record) async {
    final lesson = await _remote.getLesson(record.lessonId, record.quality);
    if (_gone(record)) return;
    record
      ..bytes = lesson.bytes
      ..files = [for (final file in lesson.files) file.address];
    if (!_fits(await _usage(), _missing(lesson))) throw const _NoRoom();
    // Its files are named before the first arrives, so a tidy-up after a
    // cut keeps what is half done.
    await _save();

    for (final file in lesson.files) {
      if (_gone(record)) return;
      final before = record.received;
      if (!_vault.has(file.address)) {
        if (file.isVideo) {
          await _keepVideo(record, file);
        } else {
          await _vault.put(
            file.address,
            await _client.fetch(
              Uri.parse(file.address),
              onReceived: (received) => _progress(record, before + received),
            ),
            contentType: file.contentType,
          );
        }
      }
      if (_gone(record)) return;
      record.received = before + file.bytes;
      _emit();
    }
    // Last, so a lesson kept has every file of its own.
    await _keepLesson(record, lesson);
  }

  /// The video's address runs out after a while (`403`): the rest goes on
  /// with a new one, as long as each brings something.
  Future<void> _keepVideo(_Record record, LessonFile file) async {
    final before = record.received;
    while (true) {
      var arrived = false;
      try {
        await _keepParts(
          record,
          file,
          await _remote.videoAddress(record.lessonId),
          onPart: (share) {
            arrived = true;
            _progress(record, before + (file.bytes * share).round());
          },
        );
        return;
      } on ApiException catch (error) {
        if (error.statusCode != ApiStatusCodes.forbidden || !arrived) rethrow;
      }
    }
  }

  /// The record's quality at [address], a part at a time; parts kept by an
  /// earlier try aren't fetched again. [onPart] is told how much of it is
  /// here, 0 to 1, after each part that comes.
  Future<void> _keepParts(
    _Record record,
    LessonFile file,
    Uri address, {
    required void Function(double share) onPart,
  }) async {
    var playlist = address;
    var text = utf8.decode(await _client.fetch(playlist));
    if (HlsPlaylist.isMaster(text)) {
      playlist = HlsPlaylist.rendition(
        text,
        playlist,
        height: record.quality == VideoQuality.low ? null : file.height,
      );
      text = utf8.decode(await _client.fetch(playlist));
    }
    final media = HlsPlaylist.media(
      text,
      playlist,
      ivPrefix: await _vault.videoIvPrefix(file.address),
    );
    for (final (index, part) in media.parts.indexed) {
      if (_gone(record)) return;
      if (_vault.hasVideoPart(file.address, part.name)) continue;
      await _vault.putVideoPart(
        file.address,
        part,
        await _client.fetch(part.source),
      );
      onPart((index + 1) / media.parts.length);
    }
    await _vault.finishVideo(file.address, media.lines);
  }

  void _progress(_Record record, int received) {
    if (_gone(record)) return;
    final capped = record.bytes > 0 && received > record.bytes
        ? record.bytes
        : received;
    if (capped - record.received < _tick && capped < record.bytes) return;
    record.received = capped;
    _emit();
  }
}

/// The phone has too little room for a download.
final class _NoRoom implements Exception {
  const _NoRoom();
}

/// A download as the index keeps it.
final class _Record {
  _Record({
    required this.lessonId,
    required this.title,
    this.unitTitle = '',
    this.status = DownloadStatus.queued,
    this.bytes = 0,
    this.received = 0,
    this.files = const [],
    this.problem,
    this.savedAt,
    this.expiresAt,
    this.askedAt,
    this.quality = VideoQuality.low,
  });

  final String lessonId;
  final String title;
  final String unitTitle;
  final VideoQuality quality;
  DownloadStatus status;
  int bytes;
  int received;

  /// The addresses of its files, which keep them from being swept.
  List<String> files;
  DownloadProblem? problem;
  DateTime? savedAt;
  DateTime? expiresAt;

  /// When the server last said the lesson is still so.
  DateTime? askedAt;

  /// It waits for the learner to ask for it again.
  bool get waits =>
      status == DownloadStatus.failed || status == DownloadStatus.paused;

  bool get active =>
      status == DownloadStatus.queued || status == DownloadStatus.downloading;

  LessonDownload get entity => LessonDownload(
    lessonId: lessonId,
    title: title,
    unitTitle: unitTitle,
    status: status,
    bytes: bytes,
    received: received,
    problem: problem,
    savedAt: savedAt,
    expiresAt: expiresAt,
  );

  Map<String, Object?> toJson() => {
    'lessonId': lessonId,
    'title': title,
    'unitTitle': unitTitle,
    'status': status.name,
    'bytes': bytes,
    'received': received,
    'files': files,
    'problem': problem?.name,
    'savedAt': savedAt?.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'askedAt': askedAt?.toIso8601String(),
    'quality': quality.name,
  };

  /// A record that can't be read is dropped; its files are swept with it.
  static _Record? fromJson(Object? item) {
    if (item is! Map) return null;
    final json = item.cast<String, Object?>();
    final lessonId = json.readString('lessonId');
    final status = DownloadStatus.values.asNameMap()[json['status']];
    if (lessonId == null || status == null) return null;
    DateTime? time(String key) => DateTime.tryParse('${json[key]}');
    return _Record(
      lessonId: lessonId,
      title: json.readString('title') ?? '',
      unitTitle: json.readString('unitTitle') ?? '',
      status: status,
      bytes: json.readInt('bytes') ?? 0,
      received: json.readInt('received') ?? 0,
      files: [...?json.readList('files')?.whereType<String>()],
      problem: DownloadProblem.values.asNameMap()[json['problem']],
      savedAt: time('savedAt'),
      expiresAt: time('expiresAt'),
      askedAt: time('askedAt'),
      quality:
          VideoQuality.values.asNameMap()[json['quality']] ?? VideoQuality.low,
    );
  }
}
