import 'dart:async';
import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/fill_column.dart';
import 'package:flutter/material.dart';

/// A question's scroll view: from the top on a phone, and in the middle of
/// the room on a tablet, where the top alone would leave half the screen
/// empty under it. With [middle], a phone too has the answers in the middle
/// of what [head] leaves. With [fills], [child] is asked for all the height
/// [head] leaves, which its scene takes (`SceneQuestion`).
class QuestionScroll extends StatefulWidget {
  const QuestionScroll({
    required this.padding,
    required this.child,
    this.head,
    this.middle = false,
    this.fills = false,
    this.answered = false,
    super.key,
  });

  final EdgeInsetsDirectional padding;

  /// What the question asks, over [child].
  final Widget? head;
  final Widget child;
  final bool middle;
  final bool fills;

  /// The answer is in, and its sheet is taking room: once it has, the marked
  /// answer ([MarkedAnswer]) is brought into what is left.
  final bool answered;

  /// The height the question of [context] has with nothing under it, its
  /// [head] included; null outside of one, or where it isn't [middle].
  static double? roomOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Room>()?.height;

  @override
  State<QuestionScroll> createState() => _QuestionScrollState();
}

class _QuestionScrollState extends State<QuestionScroll> {
  Size? _window;

  /// The most room this question has had. The answer's sheet and the keyboard
  /// take from it, and the question must not move under them.
  double _room = 0;

  final _marked = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final padding = context.contentPadding(widget.padding);
    final tablet = window.width > AppSizes.contentMaxWidth;
    if (widget.fills) return _filled(context, padding);
    if (!tablet && !widget.middle) {
      return SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [?widget.head, widget.child],
        ),
      );
    }
    if (window != _window) {
      _window = window;
      _room = 0;
    }
    return LayoutBuilder(
      builder: (context, box) {
        _room = math.max(_room, box.maxHeight);
        final height = math.max(0, _room - widget.padding.vertical).toDouble();
        final question = SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Column(
              mainAxisAlignment: tablet
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?widget.head,
                widget.child,
                // As much room under the answers as over them.
                if (!tablet && widget.head != null) const SizedBox.shrink(),
              ],
            ),
          ),
        );
        return widget.middle
            ? _Room(height: height, child: question)
            : question;
      },
    );
  }

  /// The scene gives way to what comes up under the question, so the answers
  /// stay over it: it follows the room there is, not the most there was.
  Widget _filled(BuildContext context, EdgeInsetsGeometry padding) =>
      LayoutBuilder(
        builder: (context, box) => TweenAnimationBuilder(
          tween: Tween<double>(
            end: math.max(0, box.maxHeight - widget.padding.vertical),
          ),
          duration: AppMotion.resolve(context, AppMotion.fast),
          curve: AppMotion.out,
          onEnd: _showMarked,
          builder: (context, height, child) => SingleChildScrollView(
            padding: padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: child,
            ),
          ),
          child: _Marked(
            spot: _marked,
            child: FillColumn(
              over: widget.head,
              under: widget.child,
              fills: FillPart.under,
            ),
          ),
        ),
      );

  void _showMarked() {
    if (!widget.answered) return;
    final marked = _marked.currentContext;
    if (marked == null || !mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        marked,
        duration: AppMotion.resolve(context, AppMotion.fast),
        curve: AppMotion.out,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ),
    );
  }
}

class _Room extends InheritedWidget {
  const _Room({required this.height, required super.child});

  final double height;

  @override
  bool updateShouldNotify(_Room old) => height != old.height;
}

class _Marked extends InheritedWidget {
  const _Marked({required this.spot, required super.child});

  final GlobalKey spot;

  @override
  bool updateShouldNotify(_Marked old) => spot != old.spot;
}

/// The part of a question that checking marks: a [QuestionScroll] keeps it in
/// sight when the answer's sheet comes up. One in each question.
class MarkedAnswer extends StatelessWidget {
  const MarkedAnswer({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: context.dependOnInheritedWidgetOfExactType<_Marked>()?.spot,
    child: child,
  );
}
