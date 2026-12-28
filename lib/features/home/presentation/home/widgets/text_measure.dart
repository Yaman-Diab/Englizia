import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Lays text out as a [Text] in the same place would.
final class TextMeasure {
  TextMeasure(BuildContext context)
    : _direction = Directionality.of(context),
      _scaler = MediaQuery.textScalerOf(context),
      _locale = Localizations.maybeLocaleOf(context),
      _base = DefaultTextStyle.of(context).style,
      _heights = DefaultTextHeightBehavior.maybeOf(context);

  final TextDirection _direction;
  final TextScaler _scaler;
  final Locale? _locale;
  final TextStyle _base;
  final TextHeightBehavior? _heights;

  TextPainter _lay(
    String text,
    TextStyle style,
    double width,
    int? lines, {
    bool ltr = false,
  }) => TextPainter(
    text: TextSpan(text: text, style: _base.merge(style)),
    textDirection: ltr ? TextDirection.ltr : _direction,
    textScaler: _scaler,
    maxLines: lines,
    ellipsis: lines == null ? null : '…',
    locale: _locale,
    textHeightBehavior: _heights,
  )..layout(maxWidth: math.max(0, width));

  double height(
    String text,
    TextStyle style,
    double width,
    int lines, {
    bool ltr = false,
  }) {
    final painter = _lay(text, style, width, lines, ltr: ltr);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  double width(String text, TextStyle style) {
    final painter = _lay(text, style, double.infinity, 1);
    final width = painter.width;
    painter.dispose();
    return width;
  }
}
