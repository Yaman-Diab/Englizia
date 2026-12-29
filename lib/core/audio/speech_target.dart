import 'package:equatable/equatable.dart';

/// What a spoken try is of, as the server's speech to text needs it
/// (`POST speech/transcriptions`, N-24): a `shadowing` or `repeat_sentence`
/// question of a lesson's version, or a sentence of a shadowing practice.
/// Only these go to the cloud; anything else is heard on the phone.
final class SpeechTarget extends Equatable {
  const SpeechTarget.question({
    required this.lessonVersionId,
    required String this.questionVersionId,
    this.kids = false,
  }) : itemId = null;

  const SpeechTarget.sentence({
    required this.lessonVersionId,
    required String this.itemId,
    this.kids = false,
  }) : questionVersionId = null;

  final String lessonVersionId;
  final String? questionVersionId;
  final String? itemId;

  /// A child's lesson: their voice never leaves the phone (NFR-05).
  final bool kids;

  @override
  List<Object?> get props => [lessonVersionId, questionVersionId, itemId, kids];
}
