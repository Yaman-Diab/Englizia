import 'dart:async';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/lesson_preview_model.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';

/// One preview at a time, held in memory only: nothing of it outlives the
/// app.
final class LessonPreviewRepositoryImpl implements LessonPreviewRepository {
  LessonPreviewRepositoryImpl(
    this._remote, {
    required SettingsStorageService settings,
  }) : _settings = settings;

  final LessonRemoteDataSource _remote;
  final SettingsStorageService _settings;
  final _changes = StreamController<LessonPreview?>.broadcast();
  LessonPreview? _current;

  @override
  LessonPreview? get current => _current;

  @override
  Stream<LessonPreview?> get changes => _changes.stream;

  @override
  Future<Result<LessonPreview>> open(String externalId) async {
    final seed = await _settings.installationId();
    final opened = await guard(() async {
      // Asked beside it; it never fails, so the preview's own refusal is
      // the one that comes back.
      final config = _config();
      final model = await _remote.getPreview(externalId);
      return lessonPreviewFromJson(
        model.json,
        seed: seed,
        config: await config,
      );
    });
    if (opened case Ok(:final value)) _set(value);
    return opened;
  }

  /// Without its numbers the preview still opens, marked as a lesson without
  /// them is.
  Future<Map<String, Object?>?> _config() async {
    try {
      return await _remote.config();
    } on Exception catch (error) {
      AppLogger.warning('A preview opened without its numbers: $error');
      return null;
    }
  }

  @override
  void close(LessonPreview preview) {
    if (_current == preview) _set(null);
  }

  void _set(LessonPreview? preview) {
    _current = preview;
    _changes.add(preview);
  }
}
