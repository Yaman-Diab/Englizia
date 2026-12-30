import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/widgets/blank_sentence.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:englizia/core/design_system/widgets/fading_scroll.dart';
import 'package:englizia/core/design_system/widgets/fill_column.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:englizia/core/design_system/widgets/question_title.dart';
import 'package:englizia/features/placement/domain/entities/placement_test.dart';
import 'package:englizia/features/placement/presentation/test/cubit/placement_test_cubit.dart';
import 'package:englizia/features/placement/presentation/test/widgets/listening_block.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const _english = Locale('en');

/// The kinds asked in a scene; a text to read keeps its own card.
bool questionHasScene(PlacementQuestionKind kind) => switch (kind) {
  PlacementQuestionKind.reading => false,
  _ => true,
};

/// One question: its instruction in the app's language, then its content and
/// options in English, left to right, whatever the app's language.
class QuestionContent extends StatelessWidget {
  const QuestionContent({required this.state, super.key});

  final PlacementTestState state;

  @override
  Widget build(BuildContext context) {
    final question = state.question!;
    final cubit = context.read<PlacementTestCubit>();
    final colors = context.colors;
    // The panel's own words where it has them, in Arabic; the app's otherwise.
    final instruction =
        question.instruction.isNotEmpty && context.locale.languageCode == 'ar'
        ? question.instruction
        : switch (question.kind) {
            PlacementQuestionKind.vocabulary => 'placement_q_vocabulary'.tr(),
            PlacementQuestionKind.grammar => 'placement_q_grammar'.tr(),
            PlacementQuestionKind.reading => 'placement_q_reading'.tr(),
            PlacementQuestionKind.listening => 'placement_q_listening'.tr(),
          };
    final heading = 'placement_question_of'.tr(
      namedArgs: {
        'n': '${state.index + 1}',
        'total': '${state.stageSize}',
        'instruction': instruction,
      },
    );
    final options = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final option in question.options) ...[
          _Option(
            text: option.text,
            selected: state.optionId == option.id,
            onTap: () => cubit.choose(option.id),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const SizedBox(height: AppSpacing.xxs),
        _DontKnow(selected: state.dontKnow, onTap: cubit.chooseDontKnow),
      ],
    );
    // What it asks, big in a scene; a text to read keeps its own card.
    final scene = switch (question.kind) {
      PlacementQuestionKind.vocabulary ||
      PlacementQuestionKind.grammar => BlankSentence(
        before: question.before,
        after: question.after,
        blankColor: colors.textPrimary,
        textAlign: TextAlign.center,
        style: QuestionScene.sentence(
          context,
          '${question.before}${question.after}',
        ),
      ),
      PlacementQuestionKind.listening => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListeningBlock(
            audio: state.audio,
            playsLeft: state.playsLeft,
            maxPlays: question.maxPlays,
            clipLength: state.clipLength,
            playCount: state.playCount,
            onToggle: cubit.togglePlay,
          ),
          const SizedBox(height: AppSpacing.md),
          _Ask(question.ask, center: true),
        ],
      ),
      PlacementQuestionKind.reading => null,
    };
    return QuestionScroll(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      fills: scene != null,
      head: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
        child: QuestionTitle(instruction, semanticLabel: heading),
      ),
      child: scene != null
          ? FillColumn(
              over: QuestionScene(
                face: question.kind == PlacementQuestionKind.listening
                    ? MascotExpression.listen
                    : MascotExpression.focused,
                child: scene,
              ),
              under: options,
              fills: FillPart.over,
              gap: QuestionScene.gap,
              maxFill: QuestionScene.maxHeight,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PassageCard(
                  key: ValueKey(question.id),
                  text: question.passage,
                ),
                const SizedBox(height: AppSpacing.lg),
                _Ask(question.ask),
                const SizedBox(height: AppSpacing.lg),
                options,
              ],
            ),
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask(this.text, {this.center = false});

  final String text;
  final bool center;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Text(
      text,
      locale: _english,
      textAlign: center ? TextAlign.center : null,
      style: context.texts.bodyStrong.copyWith(
        color: context.colors.textPrimary,
      ),
    ),
  );
}

/// The reading text, in a card of limited height.
class _PassageCard extends StatelessWidget {
  const _PassageCard({required this.text, super.key});

  final String text;

  static const _maxHeight = 200.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      label: 'placement_passage'.tr(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Container(
          constraints: const BoxConstraints(maxHeight: _maxHeight),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: colors.border, width: AppSizes.outline),
          ),
          child: FadingScroll(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Text(
              text,
              locale: _english,
              style: context.texts.body.copyWith(color: colors.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  static const _minHeight = 56.0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: PressDown(
      edge: ChoiceSurface.borderOf(context, selected: selected),
      radius: AppRadius.lg,
      child: ChoiceSurface(
        selected: selected,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _minHeight),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                ChoiceRadio(selected: selected),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    text,
                    locale: _english,
                    style: context.texts
                        .sized(context.texts.body, size: 18, line: 28)
                        .copyWith(color: context.colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// «لا أعرف»: a choice like the others, dashed until chosen.
class _DontKnow extends StatelessWidget {
  const _DontKnow({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  static const _height = 48.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return ChoiceSurface(
      selected: selected,
      dashed: !selected,
      onTap: onTap,
      child: SizedBox(
        height: _height,
        child: Center(
          child: Text(
            'placement_dont_know'.tr(),
            style: selected
                ? texts.bodyStrong.copyWith(color: colors.textPrimary)
                : texts.body.copyWith(color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}
