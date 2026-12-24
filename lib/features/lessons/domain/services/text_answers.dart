/// How a typed answer is compared with a question's accepted ones: the
/// server's rule (the backend's grading document, B-20), written again here so
/// the phone marks at once with no connection and the two agree. The contract
/// between them is the cases file, `test/fixtures/grading/
/// text-answers.cases.json`, which a test runs whole.
library;

import 'dart:math' as math;

/// The word the learner misspelled, and what it should have been, both as
/// compared (lower case).
typedef TypoNote = ({String written, String expected});

/// What an answer came to: the accepted answer it matched, counted from 0,
/// and the one slip forgiven on the way.
typedef TextMatch = ({bool correct, int? matchedIndex, TypoNote? typo});

const TextMatch _wrong = (correct: false, matchedIndex: null, typo: null);

/// The marks a keyboard writes for an apostrophe.
final _apostrophes = RegExp('[’‘ʼʻ`´′]');
final _letterOrDigit = RegExp(r'[\p{L}\p{Nd}]', unicode: true);
final _spaces = RegExp(' +');

/// The few letters a keyboard may write in another form of the same letter:
/// full-width ones, and joined pairs. The server normalizes by Unicode's NFKC,
/// which Dart doesn't have; these are the forms of English letters among it
/// (docs/STATUS.md).
const _joined = {
  0xFB00: 'ff',
  0xFB01: 'fi',
  0xFB02: 'fl',
  0xFB03: 'ffi',
  0xFB04: 'ffl',
  0xFB05: 'st',
  0xFB06: 'st',
};

String _sameLetters(String text) {
  final out = StringBuffer();
  for (final unit in text.codeUnits) {
    if (unit >= 0xFF01 && unit <= 0xFF5E) {
      out.writeCharCode(unit - 0xFEE0);
    } else if (unit == 0x3000 || unit == 0x00A0) {
      out.write(' ');
    } else {
      out.write(_joined[unit] ?? String.fromCharCode(unit));
    }
  }
  return out.toString();
}

/// [text] as it is compared: lower case, an apostrophe only between two
/// letters, and everything that is neither a letter nor a digit a space.
/// A character outside the basic plane (an emoji) is a space too, as the
/// server reads the text a unit at a time.
String normalizeAnswer(String? text) {
  if (text == null) return '';
  final units = _sameLetters(
    text.replaceAll(_apostrophes, "'"),
  ).toLowerCase().codeUnits;
  bool letter(int at) =>
      at >= 0 &&
      at < units.length &&
      !_surrogate(units[at]) &&
      _letterOrDigit.hasMatch(String.fromCharCode(units[at]));
  final out = StringBuffer();
  for (var i = 0; i < units.length; i++) {
    final keeps =
        letter(i) || (units[i] == 0x27 && letter(i - 1) && letter(i + 1));
    out.write(keeps ? String.fromCharCode(units[i]) : ' ');
  }
  return out.toString().replaceAll(_spaces, ' ').trim();
}

bool _surrogate(int unit) => unit >= 0xD800 && unit <= 0xDFFF;

/// Each short form's readings, in the order they are tried, and whether it is
/// also taken without its apostrophe: not when that is a word of its own
/// (`its`, `were`, `well`, `wont`…).
const _shortForms = <String, (List<String>, bool)>{
  "don't": (['do not'], true),
  "doesn't": (['does not'], true),
  "didn't": (['did not'], true),
  "isn't": (['is not'], true),
  "aren't": (['are not'], true),
  "wasn't": (['was not'], true),
  "weren't": (['were not'], true),
  "haven't": (['have not'], true),
  "hasn't": (['has not'], true),
  "hadn't": (['had not'], true),
  "won't": (['will not'], false),
  "wouldn't": (['would not'], true),
  "shan't": (['shall not'], true),
  "shouldn't": (['should not'], true),
  "can't": (['can not'], true),
  'cannot': (['can not'], false),
  "couldn't": (['could not'], true),
  "mustn't": (['must not'], true),
  "needn't": (['need not'], true),
  "i'm": (['i am'], true),
  "you're": (['you are'], true),
  "we're": (['we are'], false),
  "they're": (['they are'], true),
  "i've": (['i have'], true),
  "you've": (['you have'], true),
  "we've": (['we have'], true),
  "they've": (['they have'], true),
  "i'll": (['i will'], false),
  "you'll": (['you will'], true),
  "he'll": (['he will'], false),
  "she'll": (['she will'], false),
  "it'll": (['it will'], true),
  "we'll": (['we will'], false),
  "they'll": (['they will'], true),
  "i'd": (['i would', 'i had'], false),
  "you'd": (['you would', 'you had'], true),
  "he'd": (['he would', 'he had'], false),
  "she'd": (['she would', 'she had'], false),
  "we'd": (['we would', 'we had'], false),
  "they'd": (['they would', 'they had'], true),
  "he's": (['he is', 'he has'], true),
  "she's": (['she is', 'she has'], true),
  "it's": (['it is', 'it has'], false),
  "that's": (['that is', 'that has'], true),
  "there's": (['there is', 'there has'], true),
  "what's": (['what is', 'what has'], true),
  "where's": (['where is', 'where has'], true),
  "who's": (['who is', 'who has'], true),
  "let's": (['let us'], false),
};

/// Every form a short form is written in, with its readings.
final Map<String, List<String>> _readings = {
  for (final MapEntry(key: form, value: (readings, bare))
      in _shortForms.entries) ...{
    form: readings,
    if (bare) form.replaceAll("'", ''): readings,
  },
};

/// The most ways one text is read.
const _maxReadings = 32;

/// The ways [normalized] reads: itself first, then each way of writing its
/// short forms out, the first short form's readings changing slowest.
List<String> readingsOf(String normalized) {
  if (normalized.isEmpty) return const [];
  final words = normalized.split(' ');
  if (!words.any(_readings.containsKey)) return [normalized];
  var built = <String>[''];
  for (final word in words) {
    final ways = _readings[word] ?? [word];
    built = [
      for (final start in built)
        for (final way in ways) start.isEmpty ? way : '$start $way',
    ].take(_maxReadings - 1).toList();
  }
  final all = <String>[normalized];
  for (final reading in built) {
    if (all.length >= _maxReadings) break;
    if (!all.contains(reading)) all.add(reading);
  }
  return all;
}

/// How many letters [word] has: an apostrophe isn't one.
int _letters(String word) => word.replaceAll("'", '').length;

/// One letter added, dropped or changed, or two neighbours changed over.
bool _oneSlip(String written, String expected) {
  final a = written;
  final b = expected;
  if (a == b || (a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  if (a.length != b.length) {
    return a.length > b.length
        ? a.substring(i + 1) == b.substring(i)
        : a.substring(i) == b.substring(i + 1);
  }
  if (a.substring(i + 1) == b.substring(i + 1)) return true;
  return i + 1 < a.length &&
      a[i] == b[i + 1] &&
      a[i + 1] == b[i] &&
      a.substring(i + 2) == b.substring(i + 2);
}

/// The one slip between two readings: the same number of words, one of them
/// different, and that one a slip in a word of [minLetters] letters or more.
TypoNote? _oneTypo(String given, String accepted, int minLetters) {
  final written = given.split(' ');
  final expected = accepted.split(' ');
  if (written.length != expected.length) return null;
  int? at;
  for (var i = 0; i < written.length; i++) {
    if (written[i] == expected[i]) continue;
    if (at != null) return null;
    at = i;
  }
  if (at == null ||
      _letters(expected[at]) < minLetters ||
      !_oneSlip(written[at], expected[at])) {
    return null;
  }
  return (written: written[at], expected: expected[at]);
}

/// Marks [given] against [accepted], in their order. An answer that matches
/// one exactly wins over a slip in an earlier one. [minLetters] is null where
/// no slip is forgiven: the question's switch is off, or a unit's test.
TextMatch gradeText(String? given, List<String> accepted, int? minLetters) {
  final readings = readingsOf(normalizeAnswer(given));
  if (readings.isEmpty) return _wrong;
  final forms = [
    for (final answer in accepted) readingsOf(normalizeAnswer(answer)),
  ];
  for (final (i, form) in forms.indexed) {
    if (form.any(readings.contains)) {
      return (correct: true, matchedIndex: i, typo: null);
    }
  }
  if (minLetters == null) return _wrong;
  for (final (i, form) in forms.indexed) {
    for (final answer in form) {
      for (final reading in readings) {
        final typo = _oneTypo(reading, answer, minLetters);
        if (typo != null) return (correct: true, matchedIndex: i, typo: typo);
      }
    }
  }
  return _wrong;
}

/// The length of the longest answer [gradeText] marks right: any accepted
/// one, as written or with its short forms written out ("didn't go" is also
/// "did not go"), and a letter more where a slip is forgiven. Null with no
/// answer to go by, as in a unit's test.
int? longestRightAnswer(List<String> accepted, int? minLetters) {
  int? longest;
  for (final answer in accepted) {
    final forms = readingsOf(normalizeAnswer(answer));
    if (forms.isEmpty) continue;
    longest = math.max(
      longest ?? 0,
      // As written, with the marks the comparison drops.
      answer.trim().replaceAll(_spaces, ' ').length,
    );
    for (final form in forms) {
      final slip =
          minLetters != null &&
          form.split(' ').any((word) => _letters(word) >= minLetters);
      longest = math.max(longest!, form.length + (slip ? 1 : 0));
    }
  }
  return longest;
}
