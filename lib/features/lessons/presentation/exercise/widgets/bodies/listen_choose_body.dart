import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/answer_card.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/scene_question.dart';
import 'package:flutter/widgets.dart';

/// A clip that plays once by itself and repeats at will, and the sentences it
/// might have said.
class ListenChooseBody extends StatelessWidget {
  const ListenChooseBody({
    required this.exercise,
    required this.answer,
    required this.clip,
    super.key,
  });

  final ListenChooseExercise exercise;
  final BodyAnswer answer;
  final BodyClip clip;

  @override
  Widget build(BuildContext context) => SceneQuestion(
    face: MascotExpression.listen,
    scene: SceneClip(clip: clip),
    answers: TextAnswers(options: exercise.options, answer: answer),
  );
}
