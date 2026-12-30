import 'package:englizia/core/media/kept_lesson.dart';
import 'package:englizia/features/downloads/data/models/lesson_files_model.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';

abstract interface class DownloadRemoteDataSource {
  /// The lesson and its files, its video in [quality]; one that is no longer the learner's is the
  /// server's 404.
  Future<LessonFilesModel> getLesson(String lessonId, VideoQuality quality);

  /// What a lesson is marked by, which it doesn't carry itself; kept with it.
  Future<Map<String, Object?>> marking({required bool video});

  /// The address of the lesson's video, good for a while.
  Future<Uri> videoAddress(String lessonId);
}

/// The server has no call of its own for downloads: a lesson, its numbers
/// and its video's address are the same a lesson opens with online. The
/// lesson is asked for with the `ETag` kept, so one unchanged costs a `304`.
final class DownloadRemoteDataSourceImpl implements DownloadRemoteDataSource {
  const DownloadRemoteDataSourceImpl(this._lessons);

  final LessonRemoteDataSource _lessons;

  @override
  Future<LessonFilesModel> getLesson(
    String lessonId,
    VideoQuality quality,
  ) async => LessonFilesModel.fromLesson(
    (await _lessons.getLesson(lessonId)).json,
    quality: quality,
  );

  @override
  Future<Map<String, Object?>> marking({required bool video}) async =>
      lessonMarking(await _lessons.config(), video: video);

  @override
  Future<Uri> videoAddress(String lessonId) async =>
      Uri.parse((await _lessons.videoLink(lessonId)).url);
}

/// Mock mode (`env/mock.json`): the mock's lesson, whose files are made up
/// (`FakeMediaClient` serves them). Deleted with the mock's lessons.
final class DownloadFakeDataSource implements DownloadRemoteDataSource {
  const DownloadFakeDataSource(this._lessons);

  final LessonRemoteDataSource _lessons;

  @override
  Future<LessonFilesModel> getLesson(
    String lessonId,
    VideoQuality quality,
  ) async => LessonFilesModel(
    lesson: (await _lessons.getLesson(lessonId)).json,
    files: [
      const LessonFile(
        address: 'https://cdn.example.com/mock/lessons/farm.webp',
        bytes: 40000,
      ),
      const LessonFile(
        address: 'https://cdn.example.com/mock/lessons/farm.mp3',
        bytes: 60000,
      ),
      LessonFile(
        address: KeptLesson.videoOf(lessonId),
        bytes: 800000,
        isVideo: true,
      ),
    ],
  );

  @override
  Future<Map<String, Object?>> marking({required bool video}) async => const {};

  @override
  Future<Uri> videoAddress(String lessonId) async =>
      Uri.parse('https://cdn.example.com/mock/lessons/farm/index.m3u8');
}
