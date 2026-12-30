import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/slide_swap.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:englizia/core/design_system/widgets/question_title.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/design_system/widgets/xp_amount.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/unit_test.dart';
import 'package:englizia/features/lessons/presentation/complete/widgets/today_card.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/exercise_body.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/exercise_top_bar.dart';
import 'package:englizia/features/lessons/presentation/unit_test/cubit/unit_test_cubit.dart';
import 'package:englizia/features/lessons/presentation/unit_test/widgets/mistakes_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A unit's test (the backend's note B-33b): what it takes, its questions one
/// at a time with no hint or mark, then the server's result.
// ASSUMPTION(design): no design for the test; its questions take the
// exercise screen's container and bodies, with «التالي» in «تحقق»'s place,
// and its start and result are this page's own (docs/STATUS.md).
class UnitTestPage extends StatelessWidget {
  const UnitTestPage({
    required this.onDone,
    required this.onLessons,
    required this.onNextUnit,
    super.key,
  });

  /// Back to where the test was opened from.
  final VoidCallback onDone;

  /// «راجع دروس الوحدة»: the unit's page, by its id.
  final ValueChanged<String> onLessons;

  /// «الوحدة التالية», which this pass opened.
  final VoidCallback onNextUnit;

  static const _topBarHeight = 56.0;
  static const _guide = 96.0;

  Future<void> _askToLeave(BuildContext context) async {
    final cubit = context.read<UnitTestCubit>();
    if (cubit.state.phase != UnitTestPhase.answering) return onDone();
    await cubit.stopAudio();
    if (!context.mounted) return;
    final choice = await showActionSheet(
      context,
      guide: MascotExpression.hopeful,
      primaryStays: true,
      title: 'unit_test_exit_title'.tr(),
      body: 'unit_test_exit_body'.tr(),
      primaryLabel: 'unit_test_exit_stay'.tr(),
      secondaryLabel: 'unit_test_exit_leave'.tr(),
      outlinedSecondary: true,
    );
    if (choice == SheetAction.secondary) onDone();
  }

  Widget _result(UnitTestViewState state) => _Result(
    state: state,
    onDone: onDone,
    onLessons: () => onLessons(state.test!.unitId),
    onNextUnit: onNextUnit,
  );

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<UnitTestCubit, UnitTestViewState>(
        builder: (context, state) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _askToLeave(context);
          },
          child: Scaffold(
            body: SceneBackdrop(
              on: switch ((state.phase, state.question)) {
                (UnitTestPhase.answering || UnitTestPhase.sending, final it?) =>
                  exerciseFills(it),
                (UnitTestPhase.intro || UnitTestPhase.result, _) => true,
                _ => false,
              },
              child: SafeArea(
                child: switch (state.phase) {
                  UnitTestPhase.loading => const AppStateView.loading(),
                  UnitTestPhase.failure => AppStateView.error(
                    message: state.failure is NetworkFailure
                        ? 'unit_test_needs_connection'.tr()
                        : state.failure.messageOrUnknown,
                    onRetry: context.read<UnitTestCubit>().start,
                  ),
                  UnitTestPhase.intro => _Intro(
                    state: state,
                    onExit: () => _askToLeave(context),
                  ),
                  UnitTestPhase.answering ||
                  UnitTestPhase.sending => _Questions(
                    state: state,
                    onExit: () => _askToLeave(context),
                  ),
                  // A pass is heard as it shows; a fail is left quiet.
                  UnitTestPhase.result when state.result?.passed ?? false =>
                    SoundOnShow(
                      sound: AppSound.lessonComplete,
                      child: _result(state),
                    ),
                  UnitTestPhase.result => _result(state),
                },
              ),
            ),
          ),
        ),
      );
}

/// «05:42»: what is left of a wait.
String _clock(Duration left) {
  final minutes = left.inMinutes;
  final seconds = left.inSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}

class _Close extends StatelessWidget {
  const _Close({required this.onExit});

  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: IconButton(
      tooltip: 'unit_test_close'.tr(),
      onPressed: onExit,
      icon: AppIconView(AppIcon.cross, color: context.colors.textPrimary),
    ),
  );
}

class _Intro extends StatelessWidget {
  const _Intro({required this.state, required this.onExit});

  final UnitTestViewState state;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final cubit = context.read<UnitTestCubit>();
    final status = state.test!.status;
    final wait = state.waitLeft;
    final note = switch (status.state) {
      UnitTestState.locked => 'unit_test_locked'.tr(),
      _ when wait != null => 'unit_test_wait'.tr(
        namedArgs: {'time': _clock(wait)},
      ),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: UnitTestPage._topBarHeight,
          child: _Close(onExit: onExit),
        ),
        Expanded(
          child: _Centred(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: Mascot(
                    expression: MascotExpression.focused,
                    size: UnitTestPage._guide,
                  ),
                ),
                RaisedCard(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'unit_test_title'.tr(),
                        textAlign: TextAlign.center,
                        style: texts.display.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'unit_test_what'.tr(
                          namedArgs: {
                            'questions': 'unit_test_questions'.plural(
                              status.questionCount,
                            ),
                            'percent': '${status.passPercent}',
                          },
                        ),
                        textAlign: TextAlign.center,
                        style: texts.body.copyWith(color: colors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'unit_test_how'.tr(),
                        textAlign: TextAlign.center,
                        style: texts.body.copyWith(color: colors.textSecondary),
                      ),
                      if (status.bestPercent case final best?) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'unit_test_best'.tr(namedArgs: {'percent': '$best'}),
                          textAlign: TextAlign.center,
                          style: texts.bodyStrong.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                      if (note != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Semantics(
                          liveRegion: wait == null,
                          child: Text(
                            note,
                            textAlign: TextAlign.center,
                            style: texts.bodyStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SceneFoot(
          child: AppButton(
            label: status.bestPercent != null
                ? 'unit_test_again'.tr()
                : 'unit_test_start'.tr(),
            size: AppButtonSize.large,
            onPressed: state.canStart ? cubit.begin : null,
          ),
        ),
      ],
    );
  }
}

class _Questions extends StatelessWidget {
  const _Questions({required this.state, required this.onExit});

  final UnitTestViewState state;
  final VoidCallback onExit;

  static const _padding = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final cubit = context.read<UnitTestCubit>();
    final question = state.question!;
    final sending = state.phase == UnitTestPhase.sending;
    final clip = BodyClip(
      status: state.audio,
      slow: state.slow,
      length: state.clipLength,
      playCount: state.playCount,
      onToggle: cubit.togglePlay,
      onSlow: cubit.playSlow,
      onStop: cubit.stopAudio,
    );
    // A text's questions come with the text over each of them.
    final pinned = exercisePinned(
      question,
      clip,
      screenHeight: MediaQuery.sizeOf(context).height,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: UnitTestPage._topBarHeight,
          child: ExerciseTopBar(
            position: state.index,
            total: state.test!.questions.length,
            hasHint: false,
            hintOpen: false,
            hintUsed: false,
            onExit: onExit,
            onHint: () {},
          ),
        ),
        Expanded(
          child: SlideSwap(
            child: KeyedSubtree(
              key: ValueKey(question.id),
              child: QuestionScroll(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  _padding,
                  _padding,
                  _padding,
                  AppSpacing.lg,
                ),
                middle: question is MatchingExercise,
                fills: exerciseFills(question),
                head: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (pinned != null) ...[
                      SizedBox(height: pinned.height, child: pinned.child),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    QuestionTitle(
                      question.instruction,
                      textDirection: TextDirection.rtl,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
                child: exerciseBody(
                  question,
                  BodyAnswer(
                    draft: state.draft,
                    evaluation: null,
                    onDraft: cubit.updateDraft,
                    onSubmit: () {},
                    blind: true,
                  ),
                  clip,
                  onSkipSpeech: () {},
                ),
              ),
            ),
          ),
        ),
        ColoredBox(
          color: colors.background,
          child: Padding(
            padding: context.contentPadding(
              const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.sendFailed) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'unit_test_send_failed'.tr(),
                      textAlign: TextAlign.center,
                      style: texts.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                AppButton(
                  label: state.isLast
                      ? 'unit_test_send'.tr()
                      : 'unit_test_next'.tr(),
                  size: AppButtonSize.large,
                  isLoading: sending,
                  onPressed: state.canGoOn && !sending ? cubit.next : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.state,
    required this.onDone,
    required this.onLessons,
    required this.onNextUnit,
  });

  final UnitTestViewState state;
  final VoidCallback onDone;
  final VoidCallback onLessons;
  final VoidCallback onNextUnit;

  static const _dot = 28.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final result = state.result!;
    final wait = state.waitLeft;
    final cubit = context.read<UnitTestCubit>();
    // While a level is suggested the next unit may not be the one to go to:
    // the way on is home, on the level chosen.
    final goesOn = result.nextUnitId != null && result.suggestion == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Centred(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Mascot(
                    expression: result.passed
                        ? MascotExpression.happy
                        : MascotExpression.encourage,
                    size: UnitTestPage._guide,
                  ),
                ),
                RaisedCard(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          result.passed
                              ? 'unit_test_passed'.tr()
                              : 'unit_test_failed'.tr(),
                          textAlign: TextAlign.center,
                          style: texts.title.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'unit_test_percent'.tr(
                          namedArgs: {'percent': '${result.percent}'},
                        ),
                        textAlign: TextAlign.center,
                        style: texts.display.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'unit_test_score'.tr(
                          namedArgs: {
                            'correct': '${result.correct}',
                            'total': '${result.questionCount}',
                          },
                        ),
                        textAlign: TextAlign.center,
                        style: texts.body.copyWith(color: colors.textSecondary),
                      ),
                      if (result.marks.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final (i, right) in result.marks.indexed)
                              Semantics(
                                label: right
                                    ? 'unit_test_mark_right'.tr(
                                        namedArgs: {'n': '${i + 1}'},
                                      )
                                    : 'unit_test_mark_wrong'.tr(
                                        namedArgs: {'n': '${i + 1}'},
                                      ),
                                child: Container(
                                  width: _dot,
                                  height: _dot,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: right
                                        ? colors.success.surface
                                        : colors.error.surface,
                                  ),
                                  child: AppIconView(
                                    right ? AppIcon.check : AppIcon.cross,
                                    size: AppSizes.iconSm,
                                    color: right
                                        ? colors.success.text
                                        : colors.error.text,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (!result.passed) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'unit_test_need'.tr(
                            namedArgs: {'percent': '${result.passPercent}'},
                          ),
                          textAlign: TextAlign.center,
                          style: texts.body.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        if (wait != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'unit_test_wait'.tr(
                              namedArgs: {'time': _clock(wait)},
                            ),
                            textAlign: TextAlign.center,
                            style: texts.bodyStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ],
                      if (result.xp case final xp?
                          when result.passed && xp > 0) ...[
                        const SizedBox(height: AppSpacing.lg),
                        _Points(xp: xp),
                      ],
                    ],
                  ),
                ),
                if (result.passed) ...[
                  if ((result.goal, result.streak) case (
                    final goal?,
                    final streak?,
                  )) ...[
                    const SizedBox(height: AppSpacing.lg),
                    TodayCard(goal: goal, streak: streak, lead: Duration.zero),
                  ],
                ] else if (result.mistakes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  MistakesCard(
                    mistakes: result.mistakes,
                    questions: state.test!.questions,
                    answers: state.answers,
                  ),
                ],
                if (result.suggestion case final suggestion?
                    when !state.chosen) ...[
                  const SizedBox(height: AppSpacing.xl),
                  LevelSuggestionCard(
                    suggestion: suggestion,
                    busy: state.choosing,
                    onChoose: (move) async {
                      final failure = await cubit.chooseLevel(move: move);
                      if (failure != null && context.mounted) {
                        showFailureSnackBar(context, failure);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        SceneFoot(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              if (result.passed) ...[
                if (goesOn)
                  AppButton(
                    label: 'lesson_done_next_unit'.tr(),
                    size: AppButtonSize.large,
                    onPressed: onNextUnit,
                  ),
              ] else ...[
                if (wait == null)
                  AppButton(
                    label: 'unit_test_again'.tr(),
                    size: AppButtonSize.large,
                    onPressed: cubit.start,
                  ),
                AppButton(
                  label: 'unit_test_lessons'.tr(),
                  variant: wait == null
                      ? AppButtonVariant.secondary
                      : AppButtonVariant.primary,
                  size: AppButtonSize.large,
                  onPressed: onLessons,
                ),
              ],
              AppButton(
                label: 'unit_test_done'.tr(),
                variant: result.passed && !goesOn
                    ? AppButtonVariant.primary
                    : AppButtonVariant.text,
                size: AppButtonSize.large,
                onPressed: onDone,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// In the middle of the room above the buttons; what is longer scrolls.
class _Centred extends StatelessWidget {
  const _Centred({required this.child});

  final Widget child;

  static const _padding = AppSpacing.lg;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: context.contentPadding(
        const EdgeInsetsDirectional.all(_padding),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(0, box.maxHeight - _padding * 2),
        ),
        child: Center(child: child),
      ),
    ),
  );
}

/// «12 نقاط», as a lesson's end counts them.
class _Points extends StatelessWidget {
  const _Points({required this.xp});

  final int xp;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return MergeSemantics(
      child: Column(
        spacing: AppSpacing.xxs,
        children: [
          XpAmount(xp: xp, style: texts.title, ticks: true),
          Text(
            'lesson_done_points'.tr(),
            style: texts.caption.copyWith(color: context.colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// The level the server suggests after the first unit's test: «انتقل» or
/// «ابقَ» (the backend's note B-33b, its M2), on the result and on home.
class LevelSuggestionCard extends StatelessWidget {
  const LevelSuggestionCard({
    required this.suggestion,
    required this.onChoose,
    this.busy = false,
    super.key,
  });

  final LevelSuggestion suggestion;

  /// True to move to the level suggested.
  final ValueChanged<bool> onChoose;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color: colors.primary.fill,
            width: AppSizes.outline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Text(
              'level_suggestion_score'.tr(
                namedArgs: {'percent': '${suggestion.percent}'},
              ),
              style: texts.body.copyWith(color: colors.textPrimary),
            ),
            Text(
              'level_suggestion_offer'.tr(
                namedArgs: {'level': suggestion.suggested.label},
              ),
              style: texts.bodyStrong.copyWith(color: colors.textPrimary),
            ),
            AppButton(
              label: 'level_suggestion_move'.tr(
                namedArgs: {'level': suggestion.suggested.label},
              ),
              isLoading: busy,
              onPressed: busy ? null : () => onChoose(true),
            ),
            AppButton(
              label: 'level_suggestion_stay'.tr(
                namedArgs: {'level': suggestion.level.label},
              ),
              variant: AppButtonVariant.secondary,
              onPressed: busy ? null : () => onChoose(false),
            ),
          ],
        ),
      ),
    );
  }
}
