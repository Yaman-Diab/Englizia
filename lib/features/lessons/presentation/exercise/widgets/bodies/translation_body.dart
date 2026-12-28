import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/answer_text_field.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/scene_question.dart';
import 'package:flutter/material.dart';

/// An Arabic sentence in the scene, and the learner writes it in English,
/// against the saved translations, as there is more than one right way.
class TranslationBody extends StatefulWidget {
  const TranslationBody({
    required this.exercise,
    required this.answer,
    super.key,
  });

  final TranslationExercise exercise;
  final BodyAnswer answer;

  @override
  State<TranslationBody> createState() => _TranslationBodyState();
}

class _TranslationBodyState extends State<TranslationBody> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void didUpdateWidget(TranslationBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.answer.evaluation != null) _focus.unfocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SceneQuestion(
    face: MascotExpression.talk,
    scene: Text(
      widget.exercise.arabic,
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      style: QuestionScene.sentence(context, widget.exercise.arabic),
    ),
    answers: AnswerTextField(
      controller: _controller,
      focusNode: _focus,
      correct: widget.answer.evaluation?.correct,
      onChanged: (text) => widget.answer.onDraft(TextDraft(text)),
    ),
  );
}
