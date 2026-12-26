import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:flutter/material.dart';

/// A question's scroll view: from the top on a phone, and in the middle of
/// the room on a tablet, where the top alone would leave half the screen
/// empty under it. With [middle], a phone too has the answers in the middle
/// of what [head] leaves.
class QuestionScroll extends StatefulWidget {
  const QuestionScroll({
    required this.padding,
    required this.child,
    this.head,
    this.middle = false,
    super.key,
  });

  final EdgeInsetsDirectional padding;

  /// What the question asks, over [child].
  final Widget? head;
  final Widget child;
  final bool middle;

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

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final padding = context.contentPadding(widget.padding);
    final tablet = window.width > AppSizes.contentMaxWidth;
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
}

class _Room extends InheritedWidget {
  const _Room({required this.height, required super.child});

  final double height;

  @override
  bool updateShouldNotify(_Room old) => height != old.height;
}
