import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/lesson_picture.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';
import 'package:englizia/features/practice/domain/services/saved_sentences.dart';
import 'package:englizia/features/practice/presentation/practice/cubit/practice_cubit.dart';
import 'package:englizia/features/practice/presentation/practice/widgets/word_garden.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «تدرّب» (requirements v3.0 §10.1, design "Practice"): the word bank as the
/// biggest part, then concepts to strengthen and saved sentences to say. A
/// review or the list changes the bank, so the page reads it again on return.
class PracticePage extends StatelessWidget {
  const PracticePage({
    required this.onReview,
    required this.onWords,
    required this.onConcepts,
    required this.onSentences,
    super.key,
  });

  final Future<void> Function() onReview;
  final Future<void> Function() onWords;
  final Future<void> Function() onConcepts;
  final ValueChanged<ReaderContent> onSentences;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PracticeCubit>();
    Future<void> thenRefresh(Future<void> Function() open) async {
      await open();
      await cubit.refresh();
    }

    return BlocBuilder<PracticeCubit, PracticeState>(
      builder: (context, state) => switch (state.load) {
        LoadStatus.loading => const AppStateView.loading(),
        LoadStatus.failure => AppStateView.error(
          message: state.failure.messageOrUnknown,
          onRetry: cubit.start,
        ),
        LoadStatus.ready => _ready(
          context,
          state,
          onReview: () => thenRefresh(onReview),
          onWords: () => thenRefresh(onWords),
          onConcepts: () => thenRefresh(onConcepts),
        ),
      },
    );
  }

  Widget _ready(
    BuildContext context,
    PracticeState state, {
    required VoidCallback onReview,
    required VoidCallback onWords,
    required VoidCallback onConcepts,
  }) {
    final bank = state.bank!;
    final empty = bank.words.isEmpty;
    return SheetPage(
      sky: LandPalette.of(context).skyTop,
      head: WordGarden(counts: empty ? null : boxCounts(bank)),
      children: [
        Text(
          empty ? 'practice_new'.tr() : 'practice_strength_hint'.tr(),
          textAlign: TextAlign.center,
          style: empty
              ? context.texts.bodyStrong
              : context.texts.caption.copyWith(
                  color: context.colors.textSecondary,
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!empty)
          _BankCard(
            bank: bank,
            due: state.due,
            onReview: onReview,
            onWords: onWords,
          ),
        _More(
          conceptsDue: bank.conceptsDue,
          sentences: savedSentences(bank.words),
          onConcepts: onConcepts,
          onSentences: onSentences,
        ),
      ],
    );
  }
}

/// The bank, in blue: what is due today beside the cards it is reviewed on;
/// with nothing due, the guide asleep and when the next review comes.
class _BankCard extends StatelessWidget {
  const _BankCard({
    required this.bank,
    required this.due,
    required this.onReview,
    required this.onWords,
  });

  final WordBank bank;
  final int due;
  final VoidCallback onReview;
  final VoidCallback onWords;

  static const _guide = 104.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final ink = colors.onPrimaryStrong;
    final picture = bank.words
        .map((word) => word.imageUrl)
        .nonNulls
        .firstOrNull;
    return RaisedCard(
      gradient: heroGradient(colors.primary),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg + AppSpacing.xxs,
        AppSpacing.lg + AppSpacing.xxs,
        AppSpacing.lg + AppSpacing.xxs,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'practice_bank'.tr(),
                            style: texts.bodyStrong.copyWith(color: ink),
                          ),
                        ),
                        Text(
                          'practice_words_count'.plural(bank.words.length),
                          style: texts.caption.copyWith(color: ink),
                        ),
                      ],
                    ),
                    if (due > 0)
                      Semantics(
                        container: true,
                        label: 'practice_due'.plural(due),
                        excludeSemantics: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$due',
                              style: texts.kidsWord.copyWith(
                                color: ink,
                                height: 1.3,
                              ),
                            ),
                            Text(
                              'practice_due_words'.plural(due),
                              style: texts.bodyStrong.copyWith(color: ink),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(_nextReview, style: texts.body.copyWith(color: ink)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (due > 0)
                _FlashCards(picture: picture)
              else
                // ASSUMPTION(design): 9.01 draws no empty state; the backend
                // keeps this button and is asking the designer for one.
                const Mascot(
                  expression: MascotExpression.sleep,
                  size: _guide,
                  animate: false,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: due > 0
                ? 'practice_review'.tr()
                : 'practice_review_anyway'.tr(),
            tone: AppButtonTone.light,
            size: AppButtonSize.large,
            onPressed: onReview,
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: TextButton(
              onPressed: onWords,
              style: TextButton.styleFrom(foregroundColor: ink),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('practice_all_words'.tr()),
                  const SizedBox(width: AppSpacing.xxs),
                  const _Chevron(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _nextReview {
    final next = bank.words
        .map((word) => word.dueAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final now = DateTime.now();
    final days = DateTime(
      next.year,
      next.month,
      next.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    return days <= 1
        ? 'practice_none_due'.tr()
        : 'practice_none_due_in'.plural(days);
  }
}

/// Three cards fanned out, the learner's own word on the first.
class _FlashCards extends StatelessWidget {
  const _FlashCards({required this.picture});

  final String? picture;

  static const _width = 66.0;
  static const _height = 88.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final white = colors.onPrimaryStrong;
    final blue = colors.primary.fill;
    final cards = [
      (-14.0, 0.0, Color.lerp(blue, white, .5)!),
      (-4.0, 10.0, Color.lerp(blue, white, .76)!),
      (7.0, 22.0, white),
    ];
    return ExcludeSemantics(
      child: SizedBox(
        width: _width + 36,
        height: _height + AppSpacing.lg,
        child: Stack(
          children: [
            for (final (i, (turn, left, color)) in cards.indexed)
              Positioned.directional(
                textDirection: TextDirection.ltr,
                start: left + AppSpacing.xs,
                top: i * 2.0 + AppSpacing.xs,
                child: Transform.rotate(
                  angle: turn * math.pi / 180,
                  child: Container(
                    width: _width,
                    height: _height,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(AppSpacing.xs + 1),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: i < cards.length - 1
                        ? null
                        : switch (picture) {
                            final picture? => AspectRatio(
                              aspectRatio: 1,
                              child: LessonPicture(
                                url: picture,
                                radius: AppRadius.sm,
                              ),
                            ),
                            null => const DrawingView(
                              Drawing.plant1,
                              height: _height * .8,
                            ),
                          },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => Icon(
    Directionality.of(context) == TextDirection.rtl
        ? Icons.chevron_left_rounded
        : Icons.chevron_right_rounded,
    size: AppSizes.iconMd,
  );
}

/// Concepts to strengthen, while the panel has them on, and the saved
/// sentences, once there are some to say: a tile each, side by side.
class _More extends StatelessWidget {
  const _More({
    required this.conceptsDue,
    required this.sentences,
    required this.onConcepts,
    required this.onSentences,
  });

  final int? conceptsDue;
  final ReaderContent sentences;
  final VoidCallback onConcepts;
  final ValueChanged<ReaderContent> onSentences;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final concepts = conceptsDue;
    final count = sentences.sentences.length;
    final tiles = [
      if (concepts != null)
        _Tile(
          tone: colors.success,
          icon: AppIcon.brain,
          guide: MascotExpression.understand,
          title: 'practice_concepts'.plural(concepts),
          onTap: onConcepts,
        ),
      if (count > 0)
        _Tile(
          tone: colors.speech,
          icon: AppIcon.mic,
          guide: MascotExpression.talk,
          title: 'practice_sentences_title'.tr(),
          detail: 'practice_sentences'.plural(count),
          onTap: () => onSentences(sentences),
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [for (final tile in tiles) Expanded(child: tile)],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.tone,
    required this.icon,
    required this.guide,
    required this.title,
    required this.onTap,
    this.detail,
  });

  final ToneColors tone;
  final AppIcon icon;
  final MascotExpression guide;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  static const _box = 44.0;
  static const _guide = 108.0;

  /// What the tile shows of the guide; the rest is under its foot.
  static const _shown = 92.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return RaisedCard(
      color: tone.surface,
      edge: Color.lerp(tone.surface, tone.fill, .4),
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -AppSpacing.xxs,
              bottom: _shown - _guide,
              child: Mascot(expression: guide, size: _guide, animate: false),
            ),
            PositionedDirectional(
              start: AppSpacing.md,
              bottom: AppSpacing.md,
              child: Container(
                width: _box,
                height: _box,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                ),
                child: AppIconView(icon, color: tone.text),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md + AppSpacing.xxs,
                AppSpacing.md + AppSpacing.xxs,
                AppSpacing.md,
                _shown + AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: texts.bodyStrong.copyWith(color: colors.textPrimary),
                  ),
                  if (detail case final detail?)
                    Text(
                      detail,
                      style: texts.caption.copyWith(color: colors.textPrimary),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
