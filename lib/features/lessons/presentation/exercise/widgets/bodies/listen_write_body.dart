import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/answer_text_field.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/scene_question.dart';
import 'package:flutter/material.dart';

/// A clip, and a field to write what it says.
class ListenWriteBody extends StatefulWidget {
  const ListenWriteBody({
    required this.exercise,
    required this.answer,
    required this.clip,
    super.key,
  });

  final ListenWriteExercise exercise;
  final BodyAnswer answer;
  final BodyClip clip;

  @override
  State<ListenWriteBody> createState() => _ListenWriteBodyState();
}

class _ListenWriteBodyState extends State<ListenWriteBody> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void didUpdateWidget(ListenWriteBody oldWidget) {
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
    face: MascotExpression.listen,
    scene: SceneClip(clip: widget.clip),
    answers: AnswerTextField(
      controller: _controller,
      focusNode: _focus,
      correct: widget.answer.evaluation?.correct,
      onChanged: (text) => widget.answer.onDraft(TextDraft(text)),
    ),
  );
}
