import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';

/// An answer judged right or wrong, which the guide has a word for: nothing
/// waiting, skipped, or a sentence to say again.
bool isVerdict(Evaluation evaluation) => switch (evaluation) {
  ReviewPending() ||
  ReviewLater() ||
  SpokenOffTopic() ||
  ReviewQuotaOut() ||
  ReviewUnavailable() ||
  SpeechEvaluation(correct: false) => false,
  _ => true,
};

/// What the guide says of an answer. By the question's [turn], so two in a row
/// never sound the same.
String verdictLine(int turn, {required bool correct}) => correct
    ? switch (turn % 6) {
        0 => 'lesson_say_right_1'.tr(),
        1 => 'lesson_say_right_2'.tr(),
        2 => 'lesson_say_right_3'.tr(),
        3 => 'lesson_say_right_4'.tr(),
        4 => 'lesson_say_right_5'.tr(),
        _ => 'lesson_say_right_6'.tr(),
      }
    : switch (turn % 6) {
        0 => 'lesson_say_wrong_1'.tr(),
        1 => 'lesson_say_wrong_2'.tr(),
        2 => 'lesson_say_wrong_3'.tr(),
        3 => 'lesson_say_wrong_4'.tr(),
        4 => 'lesson_say_wrong_5'.tr(),
        _ => 'lesson_say_wrong_6'.tr(),
      };

/// To a learner who has gone still: at first that there is time, and then
/// what can help, the [hint] still unopened before the sound.
String stillLine(
  int turn, {
  required int time,
  required bool hint,
  required bool sound,
}) => switch (time) {
  0 => switch (turn % 3) {
    0 => 'lesson_still_1'.tr(),
    1 => 'lesson_still_2'.tr(),
    _ => 'lesson_still_3'.tr(),
  },
  _ when hint => 'lesson_still_hint'.tr(),
  _ when sound => 'lesson_still_listen'.tr(),
  _ => 'lesson_still_try'.tr(),
};
