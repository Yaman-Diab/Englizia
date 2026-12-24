import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Keeps [child] a column of at most [maxWidth] in the middle of the room it
/// is given, so a phone's layout isn't stretched over a tablet. In a room no
/// wider than that it changes nothing.
///
/// Goes inside what must still reach the window's edges: a bar's background,
/// a scroll view (the margins scroll too).
class ContentWidth extends SingleChildRenderObjectWidget {
  const ContentWidth({
    required Widget super.child,
    this.maxWidth = AppSizes.contentMaxWidth,
    super.key,
  });

  /// For a screen of cards: [AppSizes.overviewMaxWidth].
  const ContentWidth.overview({required Widget super.child, super.key})
    : maxWidth = AppSizes.overviewMaxWidth;

  final double maxWidth;

  /// The margin on each side of such a column in a room [width] wide.
  static double marginIn(
    double width, {
    double maxWidth = AppSizes.contentMaxWidth,
  }) => math.max(0, (width - maxWidth) / 2);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderContentWidth(maxWidth);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderContentWidth).widest = maxWidth;
}

/// [ContentWidth] as padding, for a scroll view as wide as the window that
/// builds its own children.
extension ContentPadding on BuildContext {
  EdgeInsetsGeometry contentPadding(
    EdgeInsetsGeometry padding, {
    double maxWidth = AppSizes.contentMaxWidth,
  }) => padding.add(
    EdgeInsetsDirectional.symmetric(
      horizontal: ContentWidth.marginIn(
        MediaQuery.sizeOf(this).width,
        maxWidth: maxWidth,
      ),
    ),
  );
}

class _RenderContentWidth extends RenderShiftedBox {
  _RenderContentWidth(this._widest) : super(null);

  double _widest;
  set widest(double value) {
    if (value == _widest) return;
    _widest = value;
    markNeedsLayout();
  }

  bool _fits(BoxConstraints constraints) =>
      !constraints.hasBoundedWidth || constraints.maxWidth <= _widest;

  BoxConstraints _inner(BoxConstraints constraints) => _fits(constraints)
      ? constraints
      : constraints.copyWith(
          minWidth: math.min(constraints.minWidth, _widest),
          maxWidth: _widest,
        );

  Size _sizeFor(BoxConstraints constraints, Size child) => _fits(constraints)
      ? child
      : constraints.constrain(Size(constraints.maxWidth, child.height));

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.min(super.computeMinIntrinsicWidth(height), _widest);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.min(super.computeMaxIntrinsicWidth(height), _widest);

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(math.min(width, _widest));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(math.min(width, _widest));

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeFor(
    constraints,
    child?.getDryLayout(_inner(constraints)) ?? Size.zero,
  );

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(_inner(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    size = _sizeFor(constraints, child.size);
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - child.size.width) / 2,
      0,
    );
  }
}
