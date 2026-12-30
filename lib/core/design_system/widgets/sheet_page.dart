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

/// The redesign's screen (ADR 33): a coloured [head] up behind the status bar,
/// and the page as a sheet with round shoulders over its foot. Both scroll.
///
/// [head] paints its own ground, under the status bar too, and keeps [overlap]
/// free at its bottom, where the sheet lies over it.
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
    super.key,
  });

  final Widget head;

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
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  head,
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: overlap,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: page,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AppRadius.sheet),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            DecoratedSliver(
              decoration: BoxDecoration(color: page),
              sliver: SliverPadding(
                padding: context.contentPadding(padding, maxWidth: maxWidth),
                sliver: SliverList.list(children: children),
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: ColoredBox(color: page),
            ),
          ],
        ),
      ),
    );
  }
}
