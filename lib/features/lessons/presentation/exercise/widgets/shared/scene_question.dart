import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/clip_failed_view.dart';
import 'package:englizia/core/design_system/widgets/fill_column.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/clip_button.dart';
import 'package:flutter/widgets.dart';

/// A template's question, big in its scene, and under it what the learner
/// answers with. The scene takes the height the answers leave.
class SceneQuestion extends StatelessWidget {
  const SceneQuestion({
    required this.scene,
    this.answers,
    this.face = MascotExpression.focused,
    this.markedInScene = false,
    super.key,
  });

  final Widget scene;

  /// None where the answer is given in the scene itself.
  final Widget? answers;

  /// The guide's in the scene.
  final MascotExpression face;

  /// Checking marks what is in the scene, not under it.
  final bool markedInScene;

  @override
  Widget build(BuildContext context) {
    final answers = this.answers;
    final inScene = markedInScene || answers == null;
    final question = QuestionScene(face: face, child: scene);
    final card = inScene ? MarkedAnswer(child: question) : question;
    return answers == null
        ? FillColumn(
            under: card,
            fills: FillPart.under,
            maxFill: QuestionScene.maxHeight,
          )
        : FillColumn(
            over: card,
            under: inScene ? answers : MarkedAnswer(child: answers),
            fills: FillPart.over,
            gap: QuestionScene.gap,
            maxFill: QuestionScene.maxHeight,
          );
  }
}

/// The clip of a question that is all listening: a big button with its ring
/// and waves, and «أبطأ» under it, or beside it on a short screen. A failure
/// offers a retry, and never stops the answer.
class SceneClip extends StatelessWidget {
  const SceneClip({required this.clip, super.key});

  final BodyClip clip;

  static const _ring = 120.0;
  static const _button = 104.0;
  static const _icon = 48.0;
  static const _smallRing = 84.0;
  static const _smallButton = 72.0;
  static const _smallIcon = 34.0;
  static const _failed = 72.0;
  static const _failedIcon = 34.0;

  /// A screen under this has no room for the big one over its answers.
  static const _tall = 720.0;

  @override
  Widget build(BuildContext context) {
    if (clip.status == ClipStatus.failed) {
      return ClipFailedView(
        circle: _failed,
        iconSize: _failedIcon,
        gap: AppSpacing.sm,
        onRetry: clip.onToggle,
      );
    }
    final tall = MediaQuery.sizeOf(context).height >= _tall;
    final slow = SlowButton(on: clip.playingSlow, onTap: clip.onSlow);
    return tall
        ? Column(
            children: [
              ClipButton(
                clip: clip,
                box: _ring,
                button: _button,
                icon: _icon,
                waves: true,
              ),
              const SizedBox(height: AppSpacing.sm),
              slow,
            ],
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipButton(
                clip: clip,
                box: _smallRing,
                button: _smallButton,
                icon: _smallIcon,
                waves: true,
              ),
              const SizedBox(width: AppSpacing.md),
              Flexible(child: slow),
            ],
          );
  }
}

/// The clip of a question that is there to read too, under its words.
class SceneClipRow extends StatelessWidget {
  const SceneClipRow({required this.clip, this.label, super.key});

  final BodyClip clip;

  /// Says what the button plays, in place of «استمع».
  final String? label;

  static const _box = 64.0;
  static const _button = 56.0;
  static const _icon = 28.0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ClipButton(
        clip: clip,
        box: _box,
        button: _button,
        icon: _icon,
        label: label,
      ),
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: SlowButton(on: clip.playingSlow, onTap: clip.onSlow),
      ),
    ],
  );
}
