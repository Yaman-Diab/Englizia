import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/app_spinner.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/presentation/video/lesson_player.dart';
import 'package:flutter/material.dart';

/// "When" in words, as the server's time is exact and the learner doesn't need it.
String questionAge(DateTime at) {
  final passed = DateTime.now().difference(at);
  if (passed.inMinutes < 1) return 'lesson_q_now'.tr();
  if (passed.inHours < 1) return 'lesson_q_minutes'.plural(passed.inMinutes);
  if (passed.inDays < 1) return 'lesson_q_hours'.plural(passed.inHours);
  return 'lesson_q_days'.plural(passed.inDays);
}

/// Why asking is closed, in place of the field (S §17).
String askBlockText(
  BuildContext context,
  AskBlock block,
  DateTime? bannedUntil,
) => switch (block) {
  AskBlock.account => 'lesson_q_account'.tr(),
  AskBlock.unavailable => 'lesson_q_unavailable'.tr(),
  AskBlock.dailyLimit => 'lesson_q_daily_limit'.tr(),
  AskBlock.banned when bannedUntil != null => 'lesson_q_banned_until'.tr(
    namedArgs: {'date': formatDay(bannedUntil, context.locale.languageCode)},
  ),
  AskBlock.banned => 'lesson_q_banned'.tr(),
};

/// How a question stands, in words: waiting, answered, or hidden by the team.
class QuestionStatusBadge extends StatelessWidget {
  const QuestionStatusBadge(this.status, {super.key});

  final QuestionStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (text, tone) = switch (status) {
      QuestionStatus.waiting => ('lesson_q_waiting'.tr(), colors.info),
      QuestionStatus.answered => ('my_questions_answered'.tr(), colors.success),
      QuestionStatus.hidden => ('my_questions_hidden'.tr(), colors.error),
    };
    return _Chip(text: text, color: tone.surface, ink: tone.text);
  }
}

/// «رد جديد», on a question whose reply wasn't opened yet.
class NewReplyBadge extends StatelessWidget {
  const NewReplyBadge({super.key});

  @override
  Widget build(BuildContext context) => _Chip(
    text: 'lesson_q_new_reply'.tr(),
    color: context.colors.info.surface,
    ink: context.colors.info.text,
  );
}

/// A question with the server, and what was said since. [brief] shows the
/// latest reply alone, under the video.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    required this.question,
    this.pending = const [],
    this.brief = false,
    this.onFollowUp,
    this.onResend,
    super.key,
  });

  final TeacherQuestion question;

  /// What the learner wrote on it since, and the server hasn't.
  final List<OutgoingMessage> pending;
  final bool brief;
  final VoidCallback? onFollowUp;

  /// None: sending again would be refused too.
  final ValueChanged<OutgoingMessage>? onResend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final replies = question.replies;
    final shown = brief && replies.length > 1 ? [replies.last] : replies;
    final note = switch (question.status) {
      QuestionStatus.hidden => 'lesson_q_hidden'.tr(),
      _ => null,
    };
    return _Question(
      text: question.text,
      askedAt: question.askedAt,
      videoPosition: question.videoPosition,
      badges: [
        QuestionStatusBadge(question.status),
        if (question.unread) const NewReplyBadge(),
      ],
      thread: [
        for (final reply in shown)
          _Message(from: reply.from, name: reply.authorName, text: reply.text),
        for (final message in pending)
          _Message(
            from: QuestionAuthor.student,
            text: message.text,
            below: _Delivery(message: message, onResend: onResend),
          ),
      ],
      footer: [
        if (note != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
            child: Text(
              note,
              style: texts.caption.copyWith(color: colors.textSecondary),
            ),
          ),
        if (onFollowUp case final onFollowUp?)
          TextButton(
            onPressed: onFollowUp,
            child: Text('lesson_q_follow_up'.tr()),
          ),
      ],
    );
  }
}

/// A new question on its way, or one that couldn't go.
class OutgoingQuestionCard extends StatelessWidget {
  const OutgoingQuestionCard({required this.message, this.onResend, super.key});

  final OutgoingMessage message;
  final ValueChanged<OutgoingMessage>? onResend;

  @override
  Widget build(BuildContext context) => _Question(
    text: message.text,
    askedAt: message.writtenAt,
    videoPosition: message.videoPosition,
    footer: [_Delivery(message: message, onResend: onResend)],
  );
}

class _Question extends StatelessWidget {
  const _Question({
    required this.text,
    required this.askedAt,
    required this.videoPosition,
    this.badges = const [],
    this.thread = const [],
    this.footer = const [],
  });

  final String text;
  final DateTime askedAt;
  final Duration? videoPosition;
  final List<Widget> badges;
  final List<Widget> thread;
  final List<Widget> footer;

  static const _avatar = 32.0;
  static const _indent = _avatar + AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final at = videoPosition;
    final meta = [
      questionAge(askedAt),
      if (at != null)
        'lesson_q_at_video'.tr(namedArgs: {'time': videoTime(at)}),
    ].join(' · ');
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.border, width: AppSizes.outline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Initial(
                  letter: 'lesson_q_you'.tr().characters.first,
                  size: _avatar,
                  color: colors.info.surface,
                  ink: colors.info.text,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'lesson_q_you'.tr(),
                            style: texts.captionStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          ...badges,
                        ],
                      ),
                      Text(
                        meta,
                        style: texts.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _Bubble(text: text, color: colors.primary.surface),
                    ],
                  ),
                ),
              ],
            ),
            for (final message in thread)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: _indent,
                  top: AppSpacing.md,
                ),
                child: message,
              ),
            if (footer.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: _avatar + AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: footer,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A reply, or the learner's own words after one.
class _Message extends StatelessWidget {
  const _Message({
    required this.from,
    required this.text,
    this.name,
    this.below,
  });

  final QuestionAuthor from;
  final String? name;
  final String text;
  final Widget? below;

  static const _avatar = 28.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final role = switch (from) {
      QuestionAuthor.student => 'lesson_q_you'.tr(),
      QuestionAuthor.teacher => 'lesson_q_role_teacher'.tr(),
      QuestionAuthor.admin => 'lesson_q_role_admin'.tr(),
    };
    final mine = from == QuestionAuthor.student;
    final called = mine ? role : name ?? role;
    final tone = mine ? colors.info : colors.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Initial(
          letter: called.characters.first,
          size: _avatar,
          color: tone.surface,
          ink: tone.text,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    called,
                    style: texts.captionStrong.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  if (called != role)
                    _Chip(text: role, color: tone.surface, ink: tone.text),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              _Bubble(
                text: text,
                color: mine ? colors.primary.surface : colors.soft,
              ),
              ?below,
            ],
          ),
        ),
      ],
    );
  }
}

/// What was written: blue for the learner's own words, pale for a reply. Its
/// corner by the name is the small one.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.color});

  final String text;
  final Color color;

  static const _tail = 6.0;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.md + 2,
      vertical: AppSpacing.sm + 2,
    ),
    decoration: BoxDecoration(
      color: color,
      borderRadius: const BorderRadiusDirectional.only(
        topStart: Radius.circular(_tail),
        topEnd: Radius.circular(AppRadius.lg),
        bottomStart: Radius.circular(AppRadius.lg),
        bottomEnd: Radius.circular(AppRadius.lg),
      ),
    ),
    child: Text(
      text,
      style: context.texts.body.copyWith(color: context.colors.textPrimary),
    ),
  );
}

/// How a message stands: on its way, or not sent.
class _Delivery extends StatelessWidget {
  const _Delivery({required this.message, required this.onResend});

  final OutgoingMessage message;
  final ValueChanged<OutgoingMessage>? onResend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (!message.failed) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
        child: AppSpinner(size: AppSizes.iconSm, color: colors.textSecondary),
      );
    }
    return Row(
      children: [
        Flexible(
          child: Text(
            'lesson_q_not_sent'.tr(),
            style: context.texts.caption.copyWith(color: colors.error.text),
          ),
        ),
        if (onResend case final onResend?)
          TextButton(
            onPressed: () => onResend(message),
            child: Text('lesson_q_resend'.tr()),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color, required this.ink});

  final String text;
  final Color color;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Text(
      text,
      style: context.texts.caption.copyWith(color: ink, height: 1),
    ),
  );
}

class _Initial extends StatelessWidget {
  const _Initial({
    required this.letter,
    required this.size,
    required this.color,
    required this.ink,
  });

  final String letter;
  final double size;
  final Color color;
  final Color ink;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        letter,
        style: context.texts.captionStrong.copyWith(color: ink),
      ),
    ),
  );
}
