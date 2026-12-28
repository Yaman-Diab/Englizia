import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The two parts of a [FillColumn].
enum FillPart { over, under }

/// Two parts, one under the other, sharing the height they are asked to fill
/// (the least the parent allows): one is as tall as what it holds, and the
/// other ([fills]) takes the rest, never less than what it holds and up to
/// [maxFill]. What is still left is shared over and under both.
class FillColumn
    extends SlottedMultiChildRenderObjectWidget<FillPart, RenderBox> {
  const FillColumn({
    required this.under,
    required this.fills,
    this.over,
    this.gap = 0,
    this.maxFill = double.infinity,
    super.key,
  });

  final Widget? over;
  final Widget under;
  final FillPart fills;

  /// Between them, when both are there.
  final double gap;
  final double maxFill;

  @override
  Iterable<FillPart> get slots => FillPart.values;

  @override
  Widget? childForSlot(FillPart slot) => switch (slot) {
    FillPart.over => over,
    FillPart.under => under,
  };

  @override
  SlottedContainerRenderObjectMixin<FillPart, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderFillColumn(fills: fills, gap: gap, maxFill: maxFill);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant SlottedContainerRenderObjectMixin<FillPart, RenderBox>
    renderObject,
  ) {
    if (renderObject case final _RenderFillColumn column) {
      column
        ..fills = fills
        ..gap = gap
        ..maxFill = maxFill;
    }
  }
}

class _RenderFillColumn extends RenderBox
    with SlottedContainerRenderObjectMixin<FillPart, RenderBox> {
  _RenderFillColumn({
    required FillPart fills,
    required double gap,
    required double maxFill,
  }) : _fills = fills,
       _gap = gap,
       _maxFill = maxFill;

  FillPart _fills;
  set fills(FillPart value) {
    if (value == _fills) return;
    _fills = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _maxFill;
  set maxFill(double value) {
    if (value == _maxFill) return;
    _maxFill = value;
    markNeedsLayout();
  }

  RenderBox? get _over => childForSlot(FillPart.over);
  RenderBox? get _under => childForSlot(FillPart.under);

  @override
  Iterable<RenderBox> get children => [?_over, ?_under];

  double get _between => _over != null && _under != null ? _gap : 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  double computeMinIntrinsicWidth(double height) => children.fold(
    0,
    (widest, child) => math.max(widest, child.getMinIntrinsicWidth(height)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => children.fold(
    0,
    (widest, child) => math.max(widest, child.getMaxIntrinsicWidth(height)),
  );

  @override
  double computeMinIntrinsicHeight(double width) => children.fold(
    _between,
    (sum, child) => sum + child.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => children.fold(
    _between,
    (sum, child) => sum + child.getMaxIntrinsicHeight(width),
  );

  /// The heights of both parts, [measure] giving a child's.
  ({double over, double under}) _heights(
    BoxConstraints constraints,
    double Function(RenderBox child, BoxConstraints constraints) measure,
  ) {
    final own = BoxConstraints.tightFor(width: constraints.maxWidth);
    final (still, filler) = _fills == FillPart.over
        ? (_under, _over)
        : (_over, _under);
    final stillHeight = still == null ? 0.0 : measure(still, own);
    final rest = (constraints.minHeight - stillHeight - _between).clamp(
      0.0,
      _maxFill,
    );
    final fillerHeight = filler == null
        ? 0.0
        : measure(filler, own.copyWith(minHeight: rest));
    return _fills == FillPart.over
        ? (over: fillerHeight, under: stillHeight)
        : (over: stillHeight, under: fillerHeight);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final heights = _heights(
      constraints,
      (child, constraints) => child.getDryLayout(constraints).height,
    );
    return constraints.constrain(
      Size(constraints.maxWidth, heights.over + _between + heights.under),
    );
  }

  @override
  void performLayout() {
    final heights = _heights(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size.height;
    });
    final content = heights.over + _between + heights.under;
    size = constraints.constrain(Size(constraints.maxWidth, content));
    final top = math.max(0, (size.height - content) / 2).toDouble();
    if (_over case final over?) {
      (over.parentData! as BoxParentData).offset = Offset(0, top);
    }
    if (_under case final under?) {
      (under.parentData! as BoxParentData).offset = Offset(
        0,
        top + heights.over + _between,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, position) =>
            child.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return false;
  }
}
