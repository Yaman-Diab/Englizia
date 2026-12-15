import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/presentation/grammar/cubit/teacher_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/grammar/widgets/question_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Sending again is worth a press unless the server closed asking for good or
/// for days; past the day's limit, one that had arrived is still found.
ValueChanged<OutgoingMessage>? _resend(
  BuildContext context,
  TeacherQuestionsState state,
) => switch (state.block) {
  null || AskBlock.dailyLimit => context.read<TeacherQuestionsCubit>().resend,
  _ => null,
};

/// The learner's own questions on the lesson, under the video. The design had the
/// class's questions here; the owner made them private (ADR 14), so the title and
/// the words say whose they are, and there are no other learners to report or block.
class TeacherQuestionsSection extends StatelessWidget {
  const TeacherQuestionsSection({
    required this.videoPosition,
    this.onCreateAccount,
    super.key,
  });

  /// Where the video is now, saved with a question asked from here.
  final Duration Function() videoPosition;

  /// A guest's way to an account that may ask. None for an account that can't
  /// get one, which isn't told of what it can't have.
  final VoidCallback? onCreateAccount;

  static const _preview = 2;
  static const _countHeight = 22.0;

  bool _hidden(TeacherQuestionsState state) {
    if (state.questions == null) return state.load != LoadStatus.failure;
    if (state.count > 0) return false;
    return switch (state.block) {
      AskBlock.unavailable => true,
      AskBlock.account => onCreateAccount == null,
      _ => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return BlocBuilder<TeacherQuestionsCubit, TeacherQuestionsState>(
      builder: (context, state) {
        if (_hidden(state)) return const SizedBox.shrink();
        final questions = state.questions;
        final block = state.block;
        final count = state.count;
        final onResend = _resend(context, state);
        final cards = [
          for (final message in state.newQuestions)
            OutgoingQuestionCard(message: message, onResend: onResend),
          for (final question in state.items)
            QuestionCard(
              question: question,
              pending: state.followUpsOf(question.id),
              brief: true,
              onResend: onResend,
            ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'lesson_q_title'.tr(),
                    style: texts.bodyStrong.copyWith(color: colors.textPrimary),
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    height: _countHeight,
                    constraints: const BoxConstraints(minWidth: _countHeight),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(_countHeight / 2),
                      border: Border.all(color: context.scheme.outline),
                    ),
                    child: Text(
                      '$count',
                      style: texts.captionStrong.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'lesson_q_private'.tr(),
              style: texts.caption.copyWith(color: colors.textSecondary),
            ),
            ...cards.take(_preview),
            if (questions == null)
              _Line(
                text: 'lesson_q_load_failed'.tr(),
                action: 'common_retry'.tr(),
                onPressed: context.read<TeacherQuestionsCubit>().load,
              )
            else if (count == 0 && block != null)
              _Line(
                text: askBlockText(context, block, questions.bannedUntil),
                action: 'me_create_account'.tr(),
                onPressed: block == AskBlock.account ? onCreateAccount : null,
              )
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => showTeacherQuestions(
                    context,
                    videoPosition: videoPosition,
                  ),
                  child: Text(
                    count == 0 ? 'lesson_q_ask'.tr() : 'lesson_q_all'.tr(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A line in place of the questions or of the field, and what to do about it.
class _Line extends StatelessWidget {
  const _Line({required this.text, this.action, this.onPressed});

  final String text;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: AppSizes.iconSm,
              color: context.colors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: context.texts.caption.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        if (onPressed case final onPressed?)
          TextButton(onPressed: onPressed, child: Text(action ?? '')),
      ],
    ),
  );
}

/// All the learner's questions, on the whole screen, with the field to ask more.
Future<void> showTeacherQuestions(
  BuildContext context, {
  required Duration Function() videoPosition,
}) async {
  final cubit = context.read<TeacherQuestionsCubit>();
  unawaited(cubit.openAll());
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(),
    backgroundColor: context.colors.background,
    sheetAnimationStyle: sheetAnimation(context),
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _QuestionsSheet(videoPosition: videoPosition),
    ),
  );
  cubit.closeAll();
}

class _QuestionsSheet extends StatefulWidget {
  const _QuestionsSheet({required this.videoPosition});

  final Duration Function() videoPosition;

  @override
  State<_QuestionsSheet> createState() => _QuestionsSheetState();
}

class _QuestionsSheetState extends State<_QuestionsSheet> {
  static const _guide = 120.0;

  final _draft = TextEditingController();
  final _field = FocusNode();

  /// The question the field writes on; none for a new one.
  String? _followed;

  @override
  void dispose() {
    _draft.dispose();
    _field.dispose();
    super.dispose();
  }

  void _follow(TeacherQuestion? question) {
    setState(() => _followed = question?.id);
    if (question != null) _field.requestFocus();
  }

  void _send(TeacherQuestion? followed) {
    final cubit = context.read<TeacherQuestionsCubit>();
    final text = _draft.text;
    _draft.clear();
    setState(() => _followed = null);
    if (followed != null) {
      unawaited(cubit.followUp(followed, text));
      return;
    }
    final position = widget.videoPosition();
    unawaited(
      cubit.ask(
        text,
        videoPosition: position > Duration.zero ? position : null,
      ),
    );
  }

  /// The server takes one more message on [question] now.
  bool _open(TeacherQuestionsState state, TeacherQuestion question) =>
      question.canFollowUp &&
      (state.block == null || state.block == AskBlock.dailyLimit) &&
      state.followUpsOf(question.id).isEmpty;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height,
    child: Padding(
      padding: EdgeInsetsDirectional.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: BlocBuilder<TeacherQuestionsCubit, TeacherQuestionsState>(
        builder: (context, state) {
          final questions = state.questions;
          final followed = state.items
              .where((q) => q.id == _followed && _open(state, q))
              .firstOrNull;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context, state),
              Expanded(
                child: questions != null
                    ? _list(context, state)
                    : state.load == LoadStatus.failure
                    ? AppStateView.error(
                        message: state.failure?.localizedMessage ?? '',
                        onRetry: context.read<TeacherQuestionsCubit>().load,
                      )
                    : const AppStateView.loading(),
              ),
              if (questions != null) _footer(context, questions, followed),
            ],
          );
        },
      ),
    ),
  );

  Widget _header(BuildContext context, TeacherQuestionsState state) {
    final colors = context.colors;
    final texts = context.texts;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: AppSpacing.md,
          end: AppSpacing.xl,
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'common_close'.tr(),
              color: colors.textSecondary,
              icon: const Icon(Icons.close_rounded),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'lesson_q_title'.tr(),
                  style: texts.bodyStrong.copyWith(color: colors.textPrimary),
                ),
              ),
            ),
            if (state.count > 0)
              Text(
                'lesson_q_count'.plural(state.count),
                style: texts.caption.copyWith(color: colors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, TeacherQuestionsState state) {
    final colors = context.colors;
    final texts = context.texts;
    final hint = texts.caption.copyWith(color: colors.textSecondary);
    if (state.count == 0) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Mascot(expression: MascotExpression.curious, size: _guide),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'lesson_q_empty_title'.tr(),
                style: texts.bodyStrong.copyWith(color: colors.textPrimary),
              ),
              if (state.block == null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'lesson_q_empty_body'.tr(),
                  textAlign: TextAlign.center,
                  style: hint,
                ),
              ],
            ],
          ),
        ),
      );
    }
    final onResend = _resend(context, state);
    return ListView(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.xl),
      children: [
        const SizedBox(height: AppSpacing.md),
        Text('lesson_q_private'.tr(), style: hint),
        Text('lesson_q_newest'.tr(), style: hint),
        for (final message in state.newQuestions)
          OutgoingQuestionCard(message: message, onResend: onResend),
        for (final question in state.items)
          QuestionCard(
            question: question,
            pending: state.followUpsOf(question.id),
            onFollowUp: _open(state, question) ? () => _follow(question) : null,
            onResend: onResend,
          ),
      ],
    );
  }

  Widget _footer(
    BuildContext context,
    LessonQuestions questions,
    TeacherQuestion? followed,
  ) {
    final colors = context.colors;
    final block = questions.block;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          // Following up a question doesn't count against the day.
          child: block != null && followed == null
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.md,
                  ),
                  child: _Line(
                    text: askBlockText(context, block, questions.bannedUntil),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (followed != null)
                      _Following(
                        question: followed,
                        onCancel: () => _follow(null),
                      ),
                    _Field(
                      controller: _draft,
                      focus: _field,
                      hint: followed == null
                          ? 'lesson_q_field'.tr()
                          : 'lesson_q_follow_field'.tr(),
                      maxLength: questions.maxLength,
                      onChanged: () => setState(() {}),
                      onSend: () => _send(followed),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Which question the field writes on, and the way back to a new one.
class _Following extends StatelessWidget {
  const _Following({required this.question, required this.onCancel});

  final TeacherQuestion question;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(
          Icons.reply_rounded,
          size: AppSizes.iconSm,
          color: colors.textSecondary,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'lesson_q_following'.tr(namedArgs: {'text': question.text}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.texts.caption.copyWith(color: colors.textSecondary),
          ),
        ),
        IconButton(
          onPressed: onCancel,
          tooltip: 'common_cancel'.tr(),
          color: colors.textSecondary,
          icon: const Icon(Icons.close_rounded, size: AppSizes.iconSm),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.focus,
    required this.hint,
    required this.maxLength,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String hint;
  final int maxLength;
  final VoidCallback onChanged;
  final VoidCallback onSend;

  /// The room left is told once this share of it is used.
  static const _nearFull = .8;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    // As the server counts: trimmed, in UTF-16 units.
    final length = controller.text.trim().length;
    final tooLong = length > maxLength;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSizes.minTapTarget / 2),
      borderSide: BorderSide(color: color, width: width),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focus,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                onChanged: (_) => onChanged(),
                style: texts.body.copyWith(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: hint,
                  filled: true,
                  fillColor: colors.background,
                  enabledBorder: border(context.scheme.outline, 1),
                  focusedBorder: border(colors.primaryStrong, 2),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              onPressed: length > 0 && !tooLong ? onSend : null,
              tooltip: 'lesson_q_send'.tr(),
              style: IconButton.styleFrom(
                backgroundColor: colors.primaryStrong,
                foregroundColor: colors.onPrimaryStrong,
                disabledBackgroundColor: context.scheme.outline,
                disabledForegroundColor: colors.onPrimaryStrong,
                fixedSize: const Size.square(AppSizes.minTapTarget),
              ),
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
        if (length >= maxLength * _nearFull)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.lg,
              top: AppSpacing.xs,
            ),
            child: Text(
              'lesson_q_length'.tr(
                namedArgs: {'used': '$length', 'max': '$maxLength'},
              ),
              style: texts.caption.copyWith(
                color: tooLong ? colors.error.text : colors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}
