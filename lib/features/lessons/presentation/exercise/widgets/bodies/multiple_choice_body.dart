import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/blank_sentence.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/answer_card.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/scene_question.dart';
import 'package:flutter/widgets.dart';

/// A sentence with its blank, where the word chosen shows before checking; or
/// a question with none, as written.
class MultipleChoiceBody extends StatelessWidget {
  const MultipleChoiceBody({
    required this.exercise,
    required this.answer,
    super.key,
  });

  final MultipleChoiceExercise exercise;
  final BodyAnswer answer;

  String? get _word {
    if (answer.draft case ChoiceDraft(:final optionId)) {
      for (final option in exercise.options) {
        if (option.id == optionId) return option.text;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => SceneQuestion(
    face: MascotExpression.curious,
    scene: BlankSentence(
      before: exercise.before,
      after: exercise.after,
      word: _word,
      blankColor: context.colors.primaryStrong,
      textAlign: TextAlign.center,
      style: QuestionScene.sentence(
        context,
        '${exercise.before}${exercise.after ?? ''}',
      ),
    ),
    answers: TextAnswers(options: exercise.options, answer: answer),
  );
}
