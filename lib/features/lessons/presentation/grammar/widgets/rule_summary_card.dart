import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/design_system/widgets/say_button.dart';
import 'package:englizia/features/lessons/domain/entities/grammar_lesson.dart';
import 'package:flutter/material.dart';

/// The rule in short: Arabic words, an English table with the very letters marked,
/// and examples with their sound. It stays usable if the video fails.
class RuleSummaryCard extends StatelessWidget {
  const RuleSummaryCard({
    required this.summary,
    required this.saying,
    required this.onSay,
    this.bookPage,
    super.key,
  });

  final RuleSummary summary;
  final int? saying;
  final ValueChanged<int> onSay;

  /// A lesson with no video points at the book instead.
  final int? bookPage;

  static const _iconBox = 42.0;
  static const _chipHeight = 28.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final page = bookPage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: _iconBox,
              height: _iconBox,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primary.surface,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: AppIconView(AppIcon.lightbulb, color: colors.primary.fill),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'lesson_gv_summary'.tr(),
                  style: texts.title.copyWith(color: colors.textPrimary),
                ),
              ),
            ),
          ],
        ),
        if (page != null) ...[
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              height: _chipHeight,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_chipHeight / 2),
                border: Border.all(
                  color: context.colors.border,
                  width: AppSizes.outline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIconView(
                    AppIcon.book,
                    size: AppSizes.iconSm,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'lesson_gv_book_page'.tr(namedArgs: {'page': '$page'}),
                    style: texts.caption.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          summary.text,
          textDirection: TextDirection.rtl,
          style: texts.body.copyWith(color: colors.textPrimary),
        ),
        if (summary.rows.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _RuleTable(rows: summary.rows),
        ],
        if (summary.examples.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          RaisedCard(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md + 2,
              vertical: AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, example) in summary.examples.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: AppSizes.outline,
                      thickness: AppSizes.outline,
                      color: colors.border,
                    ),
                  _Example(
                    example: example,
                    saying: saying == i,
                    onSay: () => onSay(i),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Each case and what it says, as keys on a soft ground: the case pale, its
/// form blue with what the rule adds in green.
class _RuleTable extends StatelessWidget {
  const _RuleTable({required this.rows});

  final List<RuleRow> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md + 2),
        decoration: BoxDecoration(
          color: colors.soft,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            for (final row in rows)
              MergeSemantics(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _Brick(
                      ground: colors.primary.surface,
                      edge: colors.edge,
                      child: _Parts(parts: row.left),
                    ),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final (:parts, :marked) in _runs(row.right))
                          _Brick(
                            ground: marked
                                ? colors.success.strong
                                : colors.primary.strong,
                            edge: marked
                                ? colors.success.edge
                                : colors.primary.edge,
                            child: _Parts(
                              parts: parts,
                              strong: true,
                              color: colors.onPrimaryStrong,
                              plain: true,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// What stands together: the marked parts apart from what isn't.
  static List<({List<RulePart> parts, bool marked})> _runs(
    List<RulePart> parts,
  ) {
    final runs = <({List<RulePart> parts, bool marked})>[];
    for (final part in parts) {
      if (part.text.trim().isEmpty) continue;
      if (runs.isNotEmpty && runs.last.marked == part.marked) {
        runs.last.parts.add(part);
      } else {
        runs.add((parts: [part], marked: part.marked));
      }
    }
    return runs;
  }
}

class _Brick extends StatelessWidget {
  const _Brick({required this.ground, required this.edge, required this.child});

  final Color ground;
  final Color edge;
  final Widget child;

  static const _height = 42.0;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: edge,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.cardEdge),
      child: Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md + 2,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: ground,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: child),
      ),
    ),
  );
}

/// English with its strong and marked parts.
class _Parts extends StatelessWidget {
  const _Parts({
    required this.parts,
    this.strong = false,
    this.color,
    this.plain = false,
    this.strongColor,
  });

  final List<RulePart> parts;

  /// All of it heavier, not only its strong parts.
  final bool strong;

  /// Of what isn't marked; the text's own when null.
  final Color? color;

  /// Marks nothing: the ground under it does.
  final bool plain;

  /// Of its strong parts; the rest's when null.
  final Color? strongColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return Text.rich(
      locale: const Locale('en'),
      TextSpan(
        style: (strong ? texts.bodyStrong : texts.body).copyWith(
          color: color ?? colors.textPrimary,
        ),
        children: [
          for (final part in parts)
            TextSpan(
              text: part.text,
              style: plain
                  ? null
                  : part.marked
                  ? TextStyle(
                      fontFamily: texts.bodyStrong.fontFamily,
                      color: colors.success.text,
                    )
                  : part.strong
                  ? TextStyle(
                      fontFamily: texts.bodyStrong.fontFamily,
                      color: strongColor,
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}

class _Example extends StatelessWidget {
  const _Example({
    required this.example,
    required this.saying,
    required this.onSay,
  });

  final RuleExample example;
  final bool saying;
  final VoidCallback onSay;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          if (example.audioUrl != null) ...[
            SayButton(
              label: 'lesson_gv_listen_example'.tr(
                namedArgs: {'text': example.english},
              ),
              playing: saying,
              onTap: onSay,
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Parts(
                  parts: example.parts,
                  strongColor: context.colors.success.text,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  example.arabic,
                  textDirection: TextDirection.rtl,
                  style: context.texts.caption.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
