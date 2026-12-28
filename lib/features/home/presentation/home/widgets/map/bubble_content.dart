import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/lessons/presentation/complete/widgets/kind_icon.dart';

/// What the bubble says.
enum BubbleMode { next, first, resume, suggested, extra, reviewFirst, kids }

/// The bubble's mode for [state], first match: kids, the review first (back
/// after a while), the first day, a lesson left half done, a suggested one
/// (a track whose lessons are all open), today's goal already reached, and
/// otherwise the next lesson.
BubbleMode bubbleModeOf(HomeState state) {
  final home = state.home;
  if (home == null) return BubbleMode.next;
  if (home.kids) return BubbleMode.kids;
  if (HomeRules.reviewFirst(home)) return BubbleMode.reviewFirst;
  if (home.learner.lessonsDone == 0) return BubbleMode.first;
  if (_currentLesson(home)?.resume != null) return BubbleMode.resume;
  if (!home.enrollment.ordered) return BubbleMode.suggested;
  if (!home.v01 && state.status.kind == HomeStatusKind.goalReached) {
    return BubbleMode.extra;
  }
  return BubbleMode.next;
}

HomeLesson? _currentLesson(HomeSnapshot home) {
  final unit = home.currentUnit;
  if (unit == null) return null;
  final index = unit.currentLesson;
  return index < unit.lessons.length ? unit.lessons[index] : null;
}

/// The bubble's words and marks for one mode.
final class BubbleContent {
  const BubbleContent({
    required this.kids,
    required this.label,
    required this.title,
    required this.meta,
    required this.unitLine,
    required this.cta,
    required this.semantics,
    required this.icon,
    this.ai = false,
    this.question,
    this.share = 0,
    this.partial = false,
    this.picture = '',
    this.lesson,
  });

  static BubbleContent? of({
    required BubbleMode mode,
    required HomeLesson? lesson,
    required HomeSnapshot home,
  }) {
    if (mode == BubbleMode.kids) {
      if (lesson == null) return null;
      return BubbleContent(
        kids: true,
        label: 'home_bubble_next'.tr(),
        title: shownTitle(lesson.title, lesson.kind),
        meta: '',
        unitLine: '',
        cta: '',
        semantics: 'home_kid_bubble_semantics'.tr(
          args: [shownTitle(lesson.title, lesson.kind)],
        ),
        icon: null,
        picture: lesson.base.imageUrl ?? '',
        lesson: lesson,
      );
    }
    final unit = home.currentUnit;
    final unitLine = unit == null
        ? ''
        : 'home_bubble_unit'.tr(
            namedArgs: {
              'number': '${unit.number}',
              'name': contentText(unit.title),
            },
          );
    if (mode == BubbleMode.reviewFirst) {
      final review = home.review;
      if (review == null) return null;
      final label = 'home_bubble_review'.tr();
      final title = 'home_review_title'.tr();
      final meta = reviewLine(review);
      final cta = 'home_review_action'.tr();
      return BubbleContent(
        kids: false,
        label: label,
        title: title,
        meta: meta,
        unitLine: unitLine,
        cta: cta,
        semantics: 'home_bubble_semantics'.tr(
          namedArgs: {
            'label': label,
            'title': title,
            'meta': meta,
            'action': cta,
          },
        ),
        icon: AppIcon.reviewCycle,
      );
    }
    if (lesson == null) return null;
    final label = switch (mode) {
      BubbleMode.first => 'home_bubble_first'.tr(),
      BubbleMode.resume => 'home_bubble_resume'.tr(),
      BubbleMode.suggested => 'home_bubble_suggested'.tr(),
      BubbleMode.extra => 'home_bubble_extra'.tr(),
      _ => 'home_bubble_next'.tr(),
    };
    final cta = mode == BubbleMode.first
        ? 'unit_start'.tr()
        : 'unit_continue'.tr();
    final meta = lessonMeta(lesson);
    final page = lesson.page;
    final resume = lesson.resume;
    final questions = lesson.questions;
    return BubbleContent(
      kids: false,
      label: label,
      title: shownTitle(lesson.title, lesson.kind),
      meta: meta,
      unitLine: unit != null && page != null
          ? 'home_bubble_unit_page'.tr(
              namedArgs: {
                'number': '${unit.number}',
                'name': contentText(unit.title),
                'page': '$page',
              },
            )
          : unitLine,
      cta: cta,
      semantics: page != null
          ? 'home_bubble_semantics_page'.tr(
              namedArgs: {
                'label': label,
                'title': shownTitle(lesson.title, lesson.kind),
                'meta': meta,
                'page': '$page',
                'action': cta,
              },
            )
          : 'home_bubble_semantics'.tr(
              namedArgs: {
                'label': label,
                'title': shownTitle(lesson.title, lesson.kind),
                'meta': meta,
                'action': cta,
              },
            ),
      icon: null,
      ai: lesson.ai,
      partial: resume != null,
      question: resume != null && questions != null
          ? 'home_question_of'.tr(
              namedArgs: {'q': '${resume.question}', 'n': '$questions'},
            )
          : null,
      share: resume == null
          ? 0
          : questions != null && questions > 0
          ? resume.question / questions
          : resume.share,
      lesson: lesson,
    );
  }

  final bool kids;
  final String label;
  final String title;
  final String meta;
  final String unitLine;
  final String cta;
  final String semantics;

  /// The disk's icon when it isn't the lesson's kind (the review).
  final AppIcon? icon;
  final bool ai;

  /// «السؤال 3 من 6», when the lesson's questions are known.
  final String? question;

  /// How much of a lesson left half done is behind, for the thin bar.
  final double share;
  final bool partial;

  /// Kids: the lesson's picture.
  final String picture;

  /// The lesson whose kind the disk shows.
  final HomeLesson? lesson;
}
