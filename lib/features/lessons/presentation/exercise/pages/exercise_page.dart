import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/slide_swap.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:englizia/core/design_system/widgets/question_title.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/exercise_body.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/exercise_top_bar.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/feedback_sheet.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/guide_lines.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/idle_watch.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/mistakes_offer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/session_notes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The container of a lesson's exercises (requirements v3.0 §7.1, design
/// "Exercise"): the top bar, the instruction, the hint and «تحقق» belong here;
/// each template brings only its question and answers (`exerciseBody`), and the
/// feedback takes «تحقق»'s place. No hearts, timer or points on the screen.
class ExercisePage extends StatefulWidget {
  const ExercisePage({
    required this.onExit,
    required this.onFinished,
    required this.onExplain,
    this.onShadowing,
    super.key,
  });

  final VoidCallback onExit;

  /// The last question is done.
  final ValueChanged<LessonSummary> onFinished;

  /// «اشرح لي».
  final ValueChanged<ExplainRequest> onExplain;

  /// Opens a shadowing question's sentences, and comes back with what was
  /// heard of each, with its skipping, or with nothing when it was left.
  final Future<ExerciseDraft?> Function(ShadowingExercise question)?
  onShadowing;

  static const _topBarHeight = 56.0;

  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage> {
  late final SceneGuide _guide;
  late final IdleWatch _idle;

  /// What the guide says under the bar, where the question has no scene for
  /// it to stand in.
  String? _note;

  /// It has just offered the hint.
  bool _hintCalls = false;

  @override
  void initState() {
    super.initState();
    _guide = SceneGuide();
    _idle = IdleWatch(onStill: _still);
  }

  @override
  void dispose() {
    _idle.stop();
    _guide.dispose();
    super.dispose();
  }

  /// Another question, or the offer to go over the mistakes.
  void _changed(ExerciseState state) {
    _hush();
    _guide.setAway(away: false);
    if (state.part == SittingPart.offer) {
      _guide.say('lesson_mistakes_say'.tr());
    }
    if (state.question == null || state.finished) {
      _idle.stop();
    } else {
      _idle.start();
    }
    if (state.last) AppHaptics.lightImpact();
  }

  void _judged(ExerciseState state) {
    final evaluation = state.evaluation;
    _feel(evaluation);
    // The sheet has the guide then, and one is enough.
    _guide.setAway(away: evaluation != null && isVerdict(evaluation));
    if (evaluation == null) {
      _idle.stir();
    } else {
      _hush();
      _idle.stop();
    }
  }

  /// The learner did something: whatever the guide said has been heard.
  void _stirred() {
    if (context.read<ExerciseCubit>().state.part == SittingPart.offer) return;
    _hush();
    _idle.stir();
  }

  void _hush() {
    _guide.quiet();
    if (_note != null || _hintCalls) {
      setState(() {
        _note = null;
        _hintCalls = false;
      });
    }
  }

  /// Nothing has moved for a while at a question.
  void _still(int time) {
    if (!mounted) return;
    final state = context.read<ExerciseCubit>().state;
    final question = state.question;
    if (question == null || state.checked) return;
    if (_occupied(state)) return _idle.stir();
    final hint = question.hint != null && !state.hintUsed;
    final line = stillLine(
      state.reviewing ? state.mistake : state.index,
      time: time,
      hint: hint,
      sound: question.clipUrl != null,
    );
    final inScene = exerciseFills(question) && _guide.shown;
    if (inScene) _guide.say(line);
    setState(() {
      _note = inScene ? null : line;
      _hintCalls = hint && time > 0;
    });
    _idle.said();
  }

  /// Still, but not stuck: listening, speaking, away from this screen, or
  /// with a screen reader that would be spoken over.
  bool _occupied(ExerciseState state) {
    final mic = context.read<MicCubit?>()?.state.phase;
    final app = WidgetsBinding.instance.lifecycleState;
    return state.audio == ClipStatus.playing ||
        state.audio == ClipStatus.loading ||
        mic == MicPhase.listening ||
        mic == MicPhase.thinking ||
        (app != null && app != AppLifecycleState.resumed) ||
        !(ModalRoute.of(context)?.isCurrent ?? true) ||
        MediaQuery.accessibleNavigationOf(context);
  }

  /// A light touch for right, a stronger one for wrong (S §7.2).
  void _feel(Evaluation? evaluation) {
    switch (evaluation) {
      case null ||
          ReviewPending() ||
          ReviewLater() ||
          SpokenOffTopic() ||
          ReviewQuotaOut() ||
          ReviewUnavailable():
        return;
      case _ when evaluation.correct:
        AppHaptics.lightImpact();
      default:
        AppHaptics.mediumImpact();
    }
  }

  Future<void> _askToLeave() async {
    final cubit = context.read<ExerciseCubit>();
    // The lesson is over: there is only its result to go to.
    if (cubit.state.part != SittingPart.questions) return cubit.finish();
    await cubit.stopAudio();
    if (!mounted) return;
    final choice = await showActionSheet(
      context,
      guide: MascotExpression.hopeful,
      primaryStays: true,
      title: 'lesson_exit_title'.tr(),
      body: 'lesson_exit_body'.tr(),
      primaryLabel: 'lesson_exit_stay'.tr(),
      secondaryLabel: 'lesson_exit_leave'.tr(),
      outlinedSecondary: true,
    );
    if (choice == SheetAction.secondary) widget.onExit();
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<ExerciseCubit, ExerciseState>(
        listenWhen: (before, now) => now.finished && !before.finished,
        listener: (context, _) =>
            widget.onFinished(context.read<ExerciseCubit>().summary),
      ),
      BlocListener<ExerciseCubit, ExerciseState>(
        listenWhen: (before, now) => before.evaluation != now.evaluation,
        listener: (_, state) => _judged(state),
      ),
      BlocListener<ExerciseCubit, ExerciseState>(
        listenWhen: (before, now) =>
            before.question?.id != now.question?.id ||
            before.part != now.part ||
            before.finished != now.finished,
        listener: (_, state) => _changed(state),
      ),
      BlocListener<ExerciseCubit, ExerciseState>(
        listenWhen: (before, now) =>
            before.draft != now.draft || before.audio != now.audio,
        listener: (_, state) => _stirred(),
      ),
    ],
    child: BlocBuilder<ExerciseCubit, ExerciseState>(
      builder: (context, state) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _askToLeave();
        },
        child: Listener(
          onPointerDown: (_) => _stirred(),
          child: SceneGuideScope(
            guide: _guide,
            child: Scaffold(
              body: SceneBackdrop(
                on: switch (state.question) {
                  final question? => exerciseFills(question),
                  null => state.part == SittingPart.offer,
                },
                child: SafeArea(
                  // The sheet's color reaches the phone's edge; each footer
                  // keeps its own distance from it.
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: ExercisePage._topBarHeight,
                        child: ExerciseTopBar(
                          position: state.position,
                          total: state.total,
                          last: state.last,
                          note: _note,
                          hintCalls: _hintCalls,
                          hasHint: state.question?.hint != null,
                          hintOpen: state.hintOpen,
                          hintUsed: state.hintUsed,
                          cheerRun: state.cheerRun,
                          checked: state.checked,
                          onExit: () => _askToLeave(),
                          onHint: context.read<ExerciseCubit>().toggleHint,
                        ),
                      ),
                      SmoothSize(
                        duration: AppMotion.fast,
                        curve: AppMotion.out,
                        alignment: AlignmentDirectional.topStart,
                        child: state.online
                            ? const SizedBox(width: double.infinity)
                            : const OfflineBand(),
                      ),
                      Expanded(child: _body(context, state)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context, ExerciseState state) {
    final cubit = context.read<ExerciseCubit>();
    final question = state.question;
    return switch (state.load) {
      LoadStatus.loading => const AppStateView.loading(),
      LoadStatus.failure => AppStateView.error(
        message: state.failure.messageOrUnknown,
        onRetry: cubit.start,
      ),
      LoadStatus.ready
          when question == null && state.part != SittingPart.offer =>
        const SizedBox.shrink(),
      LoadStatus.ready => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SlideSwap(
              child: question == null
                  ? MistakesOffer(
                      key: const ValueKey(SittingPart.offer),
                      count: state.mistakes.length,
                    )
                  : KeyedSubtree(
                      key: ValueKey((state.part, question.stayKey)),
                      child: _Question(
                        state: state,
                        question: question,
                        onShadowing: widget.onShadowing,
                      ),
                    ),
            ),
          ),
          ColoredBox(
            color: context.colors.background,
            child: _Footer(
              state: state,
              question: question,
              onExplain: widget.onExplain,
            ),
          ),
        ],
      ),
    };
  }
}

/// «تحقق», and then the feedback in its place: the button fades as the sheet
/// comes up. Matching checks itself, so it has nothing here until it ends.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.state,
    required this.question,
    required this.onExplain,
  });

  final ExerciseState state;

  /// None at the offer to go over the mistakes.
  final Exercise? question;
  final ValueChanged<ExplainRequest> onExplain;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ExerciseCubit>();
    final inset = MediaQuery.paddingOf(context).bottom;
    final evaluation = state.evaluation;
    final question = this.question;
    final Widget child;
    if (question == null) {
      child = MistakesOfferActions(
        key: const ValueKey('offer'),
        onReview: cubit.reviewMistakes,
        onLater: cubit.finish,
      );
    } else if (evaluation != null) {
      child = FeedbackSheet(
        key: ValueKey('feedback:${question.id}'),
        exercise: question,
        evaluation: evaluation,
        draft: state.draft,
        hinted: state.hintUsed,
        xp: state.earned,
        explainEnabled: state.explains,
        clip: FeedbackClip(
          playing: state.audio == ClipStatus.playing,
          onToggle: cubit.toggleAnswerClip,
        ),
        onNext: cubit.next,
        onExplain: () => onExplain(
          ExplainRequest(
            questionId: question.id,
            lessonId: cubit.lessonId,
            draft: state.draft!,
            lessonExplanation: question.explanation,
          ),
        ),
        onReport: state.reports ? cubit.report : null,
        reportsPerDay: cubit.reportsPerDay,
        onRetry: cubit.retrySpeech,
        onSkip: cubit.skipQuestion,
        turn: state.reviewing ? state.mistake : state.index,
      );
    } else if (!state.showsCheck) {
      child = SizedBox(key: const ValueKey('none'), height: inset);
    } else {
      child = Padding(
        key: const ValueKey('check'),
        padding: context.contentPadding(
          EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md + inset,
          ),
        ),
        child: AppButton(
          // With the context, as nothing else here follows the language.
          label: 'lesson_check'.tr(context: context),
          size: AppButtonSize.large,
          onPressed: state.canCheck ? cubit.check : null,
        ),
      );
    }
    return AnimatedSwitcher(
      duration: AppMotion.resolve(context, AppMotion.quick),
      switchInCurve: AppMotion.out,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      // Sized by what is arriving: what leaves only fades over it.
      layoutBuilder: (current, previous) => Stack(
        clipBehavior: Clip.none,
        alignment: AlignmentDirectional.bottomCenter,
        children: [
          for (final leaving in previous)
            PositionedDirectional(start: 0, end: 0, bottom: 0, child: leaving),
          ?current,
        ],
      ),
      child: child,
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.state,
    required this.question,
    required this.onShadowing,
  });

  final ExerciseState state;
  final Exercise question;
  final Future<ExerciseDraft?> Function(ShadowingExercise question)?
  onShadowing;

  static const _padding = AppSpacing.lg;
  static const _over = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ExerciseCubit>();
    final reference = question.bookReference;
    final clip = BodyClip(
      status: state.audio,
      slow: state.slow,
      length: state.clipLength,
      playCount: state.playCount,
      onToggle: cubit.togglePlay,
      onSlow: cubit.playSlow,
      onStop: cubit.stopAudio,
    );
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.reviewing)
          Text(
            'lesson_mistakes_label'.tr(),
            style: context.texts.captionStrong.copyWith(
              color: context.colors.primary.text,
            ),
          ),
        QuestionTitle(question.instruction, textDirection: TextDirection.rtl),
        if (reference != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BookBadge(reference: reference),
          ),
        ],
        if (question.hint case final hint?)
          HintCard(hint: hint, open: state.hintOpen),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
    final body = exerciseBody(
      question,
      BodyAnswer(
        draft: state.draft,
        evaluation: state.evaluation,
        onDraft: cubit.updateDraft,
        onSubmit: cubit.check,
      ),
      clip,
      onSkipSpeech: cubit.skipSpeech,
      speech: cubit.speechTarget(question),
      onShadowing: switch ((question, onShadowing)) {
        (final ShadowingExercise question, final open?) => () async {
          switch (await open(question)) {
            case final ShadowingDraft draft:
              await cubit.answerShadowing(draft);
            case SkippedDraft():
              await cubit.skipQuestion();
            default:
          }
        },
        _ => null,
      },
    );
    final pinned = exercisePinned(
      question,
      clip,
      screenHeight: MediaQuery.sizeOf(context).height,
    );
    if (pinned == null) {
      return QuestionScroll(
        padding: const EdgeInsetsDirectional.fromSTEB(
          _padding,
          _over,
          _padding,
          AppSpacing.lg,
        ),
        middle: question is MatchingExercise,
        fills: exerciseFills(question),
        answered: state.evaluation != null,
        head: head,
        child: body,
      );
    }
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.fromSTEB(_padding, _over, _padding, 0),
          ),
          sliver: SliverToBoxAdapter(child: head),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _PinnedPart(child: pinned.child, height: pinned.height),
        ),
        SliverPadding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.fromSTEB(
              _padding,
              AppSpacing.lg,
              _padding,
              AppSpacing.lg,
            ),
          ),
          sliver: SliverToBoxAdapter(child: body),
        ),
      ],
    );
  }
}

/// Stays at the top while the question scrolls under it, which its own
/// background hides.
class _PinnedPart extends SliverPersistentHeaderDelegate {
  const _PinnedPart({required this.child, required this.height});

  final Widget child;
  final double height;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      ColoredBox(
        color: context.colors.background,
        child: Padding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.symmetric(
              horizontal: _Question._padding,
            ),
          ),
          child: child,
        ),
      );

  @override
  bool shouldRebuild(_PinnedPart oldDelegate) =>
      oldDelegate.child != child || oldDelegate.height != height;
}
