import 'dart:ui' show TextDirection;

import 'package:flutter/foundation.dart' show Unicode;

final _arabic = RegExp('[\u0600-\u06FF]');
final _latin = RegExp('[A-Za-z]');

/// Content in the course's own words (a lesson's title, a concept's name), as
/// it is shown in either interface. One that mixes Arabic and English
/// («الفعل to be: am وis وare») is an Arabic line, and reads as one wherever it
/// stands: isolated, its words keep their order in an English page or sentence.
/// Any other text comes back as it is.
String contentText(String text) =>
    _arabic.hasMatch(text) && _latin.hasMatch(text)
    ? '${Unicode.RLI}$text${Unicode.PDI}'
    : text;

/// The direction [text] is read in, whatever the interface's: Arabic with
/// English words in it is still Arabic.
TextDirection contentDirection(String text) =>
    _arabic.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
