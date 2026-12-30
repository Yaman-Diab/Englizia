import 'package:equatable/equatable.dart';

/// What a spoken try is of, as the server's speech to text needs it
/// (`POST speech/transcriptions`, N-24): a `shadowing` or `repeat_sentence`
/// question of a lesson's version, or a sentence of a shadowing practice.
/// Or an open AI conversation (N-39), whose words also come while they are
/// said. Only these go to the cloud; anything else is heard on the phone.
final class SpeechTarget extends Equatable {
  const SpeechTarget.question({
    required this.lessonVersionId,
    required String this.questionVersionId,
    this.kids = false,
  }) : itemId = null,
       conversationId = null;

  const SpeechTarget.sentence({
    required this.lessonVersionId,
    required String this.itemId,
    this.kids = false,
  }) : questionVersionId = null,
       conversationId = null;

  /// A grown learner's only: a child has no AI conversation.
  const SpeechTarget.conversation(String this.conversationId)
    : lessonVersionId = null,
      questionVersionId = null,
      itemId = null,
      kids = false;

  final String? lessonVersionId;
  final String? questionVersionId;
  final String? itemId;
  final String? conversationId;

  /// A child's lesson: their voice never leaves the phone (NFR-05).
  final bool kids;

  @override
  List<Object?> get props => [
    lessonVersionId,
    questionVersionId,
    itemId,
    conversationId,
    kids,
  ];
}
