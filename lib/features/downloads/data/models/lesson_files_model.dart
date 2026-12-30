import 'package:englizia/core/media/kept_lesson.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';

/// One file of a lesson to keep.
final class LessonFile {
  const LessonFile({
    required this.address,
    required this.bytes,
    this.isVideo = false,
    this.height,
  });

  /// What the vault knows the file by: the address the lesson names and it
  /// is fetched from, or a video's [KeptLesson.videoOf], as its own address
  /// is asked for and runs out.
  final String address;

  /// Its size as the server gives it; a video's is that of the
  /// quality asked for.
  final int bytes;
  final bool isVideo;

  /// How tall a video's picture is in that quality, when the server says.
  final int? height;

  /// What the phone's player is told a kept clip is, by its address's end.
  String? get contentType =>
      switch (Uri.parse(address).path.split('.').last.toLowerCase()) {
        'mp3' => 'audio/mpeg',
        'm4a' || 'aac' => 'audio/mp4',
        _ => null,
      };
}

/// A lesson and the files it names, all it needs to open with no connection
/// (docs/api/downloads.md).
final class LessonFilesModel {
  const LessonFilesModel({required this.lesson, required this.files});

  /// From the lesson as `GET /api/v1/app/lessons/{id}` gives it: its `media`
  /// names every file with its size, and its video by its id alone.
  factory LessonFilesModel.fromLesson(
    Map<String, Object?> lesson, {
    VideoQuality quality = VideoQuality.low,
  }) {
    final video = serverVideoId(lesson);
    final media = lesson.readMap('media') ?? const <String, Object?>{};
    return LessonFilesModel(
      lesson: lesson,
      files: [
        for (final id in media.keys)
          if (media.readMap(id) case final entry?)
            if (id == video)
              _video(id, entry, quality)
            else if (entry.readString('url') case final url?
                when Uri.tryParse(url) != null)
              LessonFile(address: url, bytes: _size(entry)),
      ],
    );
  }

  final Map<String, Object?> lesson;
  final List<LessonFile> files;

  int get bytes => files.fold(0, (sum, file) => sum + file.bytes);

  bool get hasVideo => files.any((file) => file.isVideo);

  static int _size(Map<String, Object?> entry) {
    final bytes = entry.readInt('sizeBytes') ?? 0;
    return bytes < 0 ? 0 : bytes;
  }

  /// `video.qualities` by height, chosen from as the player does (lessons.md):
  /// the lowest, the highest, or the middle one of three or more; the entry's
  /// own size with none.
  static LessonFile _video(
    String id,
    Map<String, Object?> entry,
    VideoQuality quality,
  ) {
    final all = [
      for (final one
          in entry.readMap('video')?.readList('qualities') ?? const <Object?>[])
        if (one is Map) one.cast<String, Object?>(),
    ]..sort((a, b) => (a.readInt('height') ?? 0) - (b.readInt('height') ?? 0));
    final chosen = switch (quality) {
      _ when all.isEmpty => null,
      VideoQuality.high => all.last,
      VideoQuality.medium when all.length > 2 => all[all.length ~/ 2],
      _ => all.first,
    };
    return LessonFile(
      address: KeptLesson.videoOf(id),
      bytes: _size(chosen ?? entry),
      height: chosen?.readInt('height'),
      isVideo: true,
    );
  }
}
