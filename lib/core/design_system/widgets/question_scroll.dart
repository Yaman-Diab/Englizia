import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:flutter/material.dart';

/// A question's scroll view: from the top on a phone, and in the middle of
/// the room on a tablet, where the top alone would leave half the screen
/// empty under it.
class QuestionScroll extends StatefulWidget {
  const QuestionScroll({required this.padding, required this.child, super.key});

  final EdgeInsetsDirectional padding;
  final Widget child;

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
    if (window.width <= AppSizes.contentMaxWidth) {
      return SingleChildScrollView(padding: padding, child: widget.child);
    }
    if (window != _window) {
      _window = window;
      _room = 0;
    }
    return LayoutBuilder(
      builder: (context, box) {
        _room = math.max(_room, box.maxHeight);
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, _room - widget.padding.vertical),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [widget.child],
            ),
          ),
        );
      },
    );
  }
}
