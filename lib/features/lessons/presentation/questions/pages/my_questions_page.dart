import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/app_spinner.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/content_app_bar.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/presentation/grammar/widgets/question_card.dart';
import 'package:englizia/features/lessons/presentation/questions/cubit/my_questions_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «أسئلتي للمدرس»: every question the learner asked, in the server's order. A
/// press opens the question's lesson with its thread.
// ASSUMPTION(design): no design yet; the question card's parts in a plain list
// (docs/STATUS.md D-149).
class MyQuestionsPage extends StatelessWidget {
  const MyQuestionsPage({
    required this.onBack,
    required this.onOpen,
    super.key,
  });

  final VoidCallback onBack;

  /// Done when the learner comes back from the lesson.
  final Future<void> Function(AskedQuestion question) onOpen;

  /// How near the end the next page is asked for.
  static const _ahead = 240.0;

  Future<void> _open(BuildContext context, AskedQuestion question) async {
    final cubit = context.read<MyQuestionsCubit>();
    await onOpen(question);
    if (!cubit.isClosed) await cubit.load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.background,
    appBar: ContentAppBar(title: 'my_questions_title'.tr(), onBack: onBack),
    body: BlocBuilder<MyQuestionsCubit, MyQuestionsState>(
      builder: (context, state) {
        final cubit = context.read<MyQuestionsCubit>();
        final questions = state.questions;
        return switch (state.load) {
          LoadStatus.loading => const AppStateView.loading(),
          LoadStatus.failure => AppStateView.error(
            message: state.failure?.localizedMessage ?? '',
            onRetry: cubit.load,
          ),
          LoadStatus.ready when questions.items.isEmpty => AppStateView.empty(
            message: 'my_questions_empty'.tr(),
            icon: Icons.question_answer_outlined,
          ),
          LoadStatus.ready => NotificationListener<ScrollNotification>(
            onNotification: (scroll) {
              if (scroll.metrics.extentAfter < _ahead &&
                  state.more == LoadStatus.ready) {
                unawaited(cubit.loadMore());
              }
              return false;
            },
            child: ListView.builder(
              itemCount: questions.items.length + (questions.hasMore ? 1 : 0),
              itemBuilder: (context, index) => index < questions.items.length
                  ? _Row(
                      question: questions.items[index],
                      onPressed: () =>
                          unawaited(_open(context, questions.items[index])),
                    )
                  : _More(
                      failed: state.more == LoadStatus.failure,
                      onRetry: cubit.loadMore,
                    ),
            ),
          ),
        };
      },
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.question, required this.onPressed});

  final AskedQuestion question;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final quiet = texts.caption.copyWith(color: colors.textSecondary);
    return InkWell(
      onTap: onPressed,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.border, width: AppSizes.outline),
          ),
        ),
        child: Padding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.lg,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xxs,
                  children: [
                    if (question.lessonTitle.isNotEmpty)
                      Text(contentText(question.lessonTitle), style: quiet),
                    Text(
                      question.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: texts.body.copyWith(color: colors.textPrimary),
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          [
                            switch (question.status) {
                              QuestionStatus.waiting => 'lesson_q_waiting'.tr(),
                              QuestionStatus.answered =>
                                'my_questions_answered'.tr(),
                              QuestionStatus.hidden =>
                                'my_questions_hidden'.tr(),
                            },
                            questionAge(question.lastMessageAt),
                          ].join(' · '),
                          style: quiet,
                        ),
                        if (question.unread) const NewReplyBadge(),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// The end of the list while more is on its way, or wouldn't come.
class _More extends StatelessWidget {
  const _More({required this.failed, required this.onRetry});

  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
    child: Center(
      child: failed
          ? TextButton(onPressed: onRetry, child: Text('common_retry'.tr()))
          : AppSpinner(
              size: AppSizes.iconMd,
              color: context.colors.textSecondary,
              semanticLabel: 'common_loading'.tr(),
            ),
    ),
  );
}
