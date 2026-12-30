import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The phone's own status icons over what a screen starts with: white with
/// [onDark], dark otherwise.
class StatusBarInk extends StatelessWidget {
  const StatusBarInk({required this.onDark, required this.child, super.key});

  final bool onDark;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle(
      statusBarIconBrightness: onDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: onDark ? Brightness.dark : Brightness.light,
    ),
    child: child,
  );
}

/// A coloured [head] with the round top of the page's sheet over its foot. A
/// page whose list alone scrolls stands it over the list.
class SheetShoulders extends StatelessWidget {
  const SheetShoulders({required this.head, super.key});

  final Widget head;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      SizedBox(width: double.infinity, child: head),
      PositionedDirectional(
        start: 0,
        end: 0,
        // A hair lower, so no line of the head shows between the two.
        bottom: -1,
        height: SheetPage.overlap + 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.background,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheet),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The redesign's screen (ADR 33): a coloured [head] up behind the status bar,
/// and the page as a sheet with round shoulders over its foot. Both scroll.
///
/// [head] paints its own ground, under the status bar too, and keeps [overlap]
/// free at its bottom, where the sheet lies over it.
///
/// A [bar] stays at the top while the page scrolls: over the head at first,
/// then on the page's own ground, so no words pass behind its buttons.
class SheetPage extends StatelessWidget {
  const SheetPage({
    required this.head,
    required this.sky,
    required this.children,
    this.onDark = false,
    this.padding = const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.xl,
    ),
    this.maxWidth = AppSizes.overviewMaxWidth,
    this.controller,
    this.bar,
    this.headHeight,
    super.key,
  }) : assert(
         (bar == null) == (headHeight == null),
         'A bar needs the height of the head it stands over.',
       );

  final Widget head;
  final Widget? bar;

  /// How high [head] is, the status bar included.
  final double? headHeight;

  /// What shows over the head when the page is pulled past its top.
  final Color sky;
  final List<Widget> children;

  /// The head is dark, so the status bar's icons are white.
  final bool onDark;
  final EdgeInsetsGeometry padding;
  final double maxWidth;
  final ScrollController? controller;

  static const double overlap = AppRadius.sheet;

  @override
  Widget build(BuildContext context) {
    final page = context.colors.background;
    return StatusBarInk(
      onDark: onDark || Theme.of(context).brightness == Brightness.dark,
      child: ColoredBox(
        color: sky,
        child: CustomScrollView(
          controller: controller,
          slivers: [
            if ((bar, headHeight) case (final bar?, final height?))
              SliverPersistentHeader(
                pinned: true,
                delegate: _BarredHead(
                  head: head,
                  height: height,
                  bar: bar,
                  statusBar: MediaQuery.paddingOf(context).top,
                ),
              )
            else
              SliverToBoxAdapter(child: SheetShoulders(head: head)),
            DecoratedSliver(
              decoration: BoxDecoration(color: page),
              // One ground down to the screen's foot: two would leave a hair
              // of the sky between them.
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverPadding(
                    padding: context.contentPadding(
                      padding,
                      maxWidth: maxWidth,
                    ),
                    sliver: SliverList.list(children: children),
                  ),
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: SizedBox.shrink(),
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

/// The head scrolling away under its bar, which stays.
class _BarredHead extends SliverPersistentHeaderDelegate {
  const _BarredHead({
    required this.head,
    required this.height,
    required this.bar,
    required this.statusBar,
  });

  final Widget head;
  final double height;
  final Widget bar;
  final double statusBar;

  static const _bar = AppSizes.minTapTarget + AppSpacing.sm * 2;

  @override
  double get minExtent => statusBar + _bar;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final colors = context.colors;
    // The bar takes the page's ground as the sheet's shoulders reach it.
    final ground =
        ((shrinkOffset - (maxExtent - minExtent - SheetPage.overlap)) /
                SheetPage.overlap)
            .clamp(0.0, 1.0);
    return ClipRect(
      child: Stack(
        children: [
          PositionedDirectional(
            top: -shrinkOffset,
            start: 0,
            end: 0,
            height: height,
            child: SheetShoulders(head: head),
          ),
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            height: minExtent,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.background.withValues(alpha: ground),
                border: Border(
                  bottom: BorderSide(
                    color: colors.border.withValues(
                      alpha: overlaps ? ground : 0,
                    ),
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  statusBar + AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: bar,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_BarredHead old) =>
      old.head != head ||
      old.height != height ||
      old.bar != bar ||
      old.statusBar != statusBar;
}
