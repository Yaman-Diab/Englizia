import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:flutter/material.dart';

/// While a preview is open, its bar fixed over every screen the app shows
/// ([child]), which then starts under it. [child] keeps its place in the
/// tree whether or not one is open, so nothing under it starts over.
class LessonPreviewFrame extends StatelessWidget {
  const LessonPreviewFrame({
    required this.previews,
    required this.child,
    super.key,
  });

  final LessonPreviewRepository previews;
  final Widget child;

  @override
  Widget build(BuildContext context) => StreamBuilder<LessonPreview?>(
    stream: previews.changes,
    initialData: previews.current,
    builder: (context, snapshot) {
      final open = snapshot.data;
      return Column(
        children: [
          if (open == null)
            const SizedBox.shrink()
          else
            LessonPreviewBar(preview: open),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: open != null,
              child: child,
            ),
          ),
        ],
      );
    },
  );
}

/// «معاينة: مسودة، لا تُحفظ إجاباتك», when it was last saved, and each
/// question left out as unfinished (N-8).
// ASSUMPTION(design): the design lists the unfinished questions before the
// first question; here they are in the bar, which every screen shows.
class LessonPreviewBar extends StatelessWidget {
  const LessonPreviewBar({required this.preview, this.now, super.key});

  final LessonPreview preview;

  /// Today's date and time; the phone's when null.
  final DateTime? now;

  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final note = texts.caption.copyWith(color: colors.textPrimary);
    return Material(
      color: colors.info.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenGutter,
              vertical: AppSpacing.sm,
            ),
          ),
          child: Semantics(
            container: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIconView(
                  AppIcon.eye,
                  size: _iconSize,
                  color: colors.info.fill,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'lesson_preview_bar'.tr(),
                        style: texts.captionStrong.copyWith(
                          color: colors.info.text,
                        ),
                      ),
                      Text(_saved(context), style: note),
                      if (preview.noneFinished)
                        Text('lesson_preview_none_finished'.tr(), style: note)
                      else
                        for (final number in preview.skipped)
                          Text(
                            'lesson_preview_skipped'.tr(args: ['$number']),
                            style: note,
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// «آخر نسخة محفوظة: اليوم 4:43 م», or with its date on another day.
  String _saved(BuildContext context) {
    final saved = preview.savedAt;
    final today = now ?? DateTime.now();
    final time = formatClock(saved.hour, saved.minute);
    return DateUtils.isSameDay(saved, today)
        ? 'lesson_preview_saved_today'.tr(args: [time])
        : 'lesson_preview_saved_on'.tr(
            args: [formatDay(saved, context.locale.languageCode), time],
          );
  }
}
