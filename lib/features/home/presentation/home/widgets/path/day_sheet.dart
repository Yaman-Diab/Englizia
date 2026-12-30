import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/bubble_content.dart';
import 'package:flutter/material.dart';

/// Under the path: the lesson to do now by name, and what the day has to say
/// ([children]). No taller than [maxHeight]; the rest scrolls.
class DaySheet extends StatelessWidget {
  const DaySheet({
    required this.maxHeight,
    required this.lesson,
    required this.children,
    super.key,
  });

  final double maxHeight;
  final BubbleContent? lesson;
  final List<Widget> children;

  static const _shadow = .1;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final lesson = this.lesson;
    final parts = [
      if (lesson != null)
        // The stop itself says it to a screen reader.
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: texts.bodyStrong.copyWith(height: 1.5),
                ),
                Text(
                  lesson.meta,
                  style: texts.caption.copyWith(
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ...children,
    ];
    if (parts.isEmpty) return const SizedBox(width: double.infinity);
    const corners = BorderRadius.vertical(
      top: Radius.circular(AppRadius.sheet),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: context.scheme.shadow.withValues(alpha: _shadow),
            offset: const Offset(0, -AppSpacing.sm),
            blurRadius: AppSpacing.xl,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: SmoothSize(
          child: ConstrainedBox(
            // Large text on a small phone still leaves the path its room.
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: parts,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The day's tiles, side by side where their words have the room.
class DayTiles extends StatelessWidget {
  const DayTiles({required this.children, super.key});

  final List<Widget> children;

  static const _roomEach = 156.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final each = MediaQuery.textScalerOf(context).scale(_roomEach);
      final beside = box.maxWidth >= each * children.length;
      if (!beside || children.length == 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: children,
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm + AppSpacing.xxs,
          children: [for (final child in children) Expanded(child: child)],
        ),
      );
    },
  );
}
