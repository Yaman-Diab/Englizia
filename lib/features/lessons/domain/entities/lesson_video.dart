import 'package:equatable/equatable.dart';

enum VideoQuality { auto, low, medium, high }

/// One way to get the video. The server's sizes are only a guide for the learner.
final class VideoSource extends Equatable {
  const VideoSource({required this.quality, required this.url, this.sizeMb});

  final VideoQuality quality;
  final String url;
  final int? sizeMb;

  @override
  List<Object?> get props => [quality, url, sizeMb];
}

/// A quality of a video played by an address asked for: the picture's height
/// there, by which that address names it.
final class VideoRendition extends Equatable {
  const VideoRendition({
    required this.quality,
    required this.height,
    this.sizeMb,
  });

  final VideoQuality quality;
  final int height;
  final int? sizeMb;

  @override
  List<Object?> get props => [quality, height, sizeMb];
}

/// A line of the Arabic captions, in seconds' worth of milliseconds.
final class VideoCaption extends Equatable {
  const VideoCaption({
    required this.from,
    required this.to,
    required this.text,
  });

  final Duration from;
  final Duration to;
  final String text;

  @override
  List<Object?> get props => [from, to, text];
}

final class LessonVideo extends Equatable {
  const LessonVideo({
    required this.id,
    required this.duration,
    required this.sources,
    this.coverUrl,
    this.captions = const [],
    this.renditions = const [],
  });

  /// Changes when the video is replaced: the learner starts it over (S §8.1).
  final String id;
  final Duration duration;

  /// Its addresses by quality; none when the address is asked for as it
  /// plays, and [renditions] are its qualities.
  final List<VideoSource> sources;
  final String? coverUrl;
  final List<VideoCaption> captions;

  /// The qualities of a video with no [sources]: none when its one stream
  /// offers nothing to choose between.
  final List<VideoRendition> renditions;

  /// What the learner may choose between, each with its size where known:
  /// the sources' qualities, or the stream's own choice and its renditions.
  List<({VideoQuality quality, int? sizeMb})> get choices => [
    for (final source in sources)
      (quality: source.quality, sizeMb: source.sizeMb),
    if (sources.isEmpty && renditions.isNotEmpty) ...[
      (quality: VideoQuality.auto, sizeMb: null),
      for (final rendition in renditions)
        (quality: rendition.quality, sizeMb: rendition.sizeMb),
    ],
  ];

  /// The height [quality] plays at in the address asked for; null for the
  /// stream's own choice.
  int? heightFor(VideoQuality quality) =>
      renditions.where((r) => r.quality == quality).firstOrNull?.height;

  /// The source for [quality], or the first there is.
  String urlFor(VideoQuality quality) => sources
      .firstWhere((s) => s.quality == quality, orElse: () => sources.first)
      .url;

  String? captionAt(Duration position) {
    for (final caption in captions) {
      if (position >= caption.from && position < caption.to) {
        return caption.text;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => [
    id,
    duration,
    sources,
    coverUrl,
    captions,
    renditions,
  ];
}

/// How much of a video was really watched, and where it stopped.
final class WatchState extends Equatable {
  const WatchState({
    required this.videoId,
    required this.positionSeconds,
    required this.ranges,
  });

  final String videoId;
  final int positionSeconds;

  /// Seconds watched, as `[from, to)` pairs.
  final List<(int, int)> ranges;

  @override
  List<Object?> get props => [videoId, positionSeconds, ranges];
}
