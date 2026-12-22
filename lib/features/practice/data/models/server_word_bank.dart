import 'package:englizia/core/network/json_reader.dart';

/// The server's word bank (`GET /api/v1/app/word-bank`, docs/api/practice.md)
/// put in the shape the app's reader takes, which the mock's bank and the
/// copy kept on the phone have too.

/// Whether [json] is a bank as the server sends it.
bool isServerBank(Map<String, Object?> json) =>
    json['counts'] is Map && json['words'] is List;

/// A span's kinds, by the names the app's reader knows. A vocabulary word's
/// `pos` already has them.
const _spanKinds = {
  'word': 'word',
  'phrasal_verb': 'phrasalVerb',
  'expression': 'idiom',
};

/// The bank's words. Its `counts` and `today` aren't taken: the phone counts
/// its own words, by its own day, so they hold with no connection too.
Map<String, Object?> bankFromServer(Map<String, Object?> json) => {
  'words': [
    for (final word in json.readList('words') ?? const <Object?>[])
      if (word is Map) wordFromServer(word.cast()),
  ],
};

/// One card: the one a star answers with, and each of the bank's.
Map<String, Object?> wordFromServer(Map<String, Object?> json) {
  final source = json.readMap('source');
  final sentence = json.readMap('sentence');
  return {
    'id': json.readString('id'),
    'base': json.readString('text'),
    'kind':
        ?(_spanKinds[json.readString('spanKind')] ?? json.readString('pos')),
    // A span may come with no meaning written.
    'ar': json.readString('textAr') ?? '',
    // A span's note, shown on the card's back and in the word's details.
    'note': ?json.readString('noteAr'),
    if (sentence != null)
      'sentence': {
        'id': ?sentence.readString('id'),
        'en': sentence.readString('textEn') ?? '',
        'ar': sentence.readString('textAr') ?? '',
        'highlight': sentence.readList('highlight') ?? const <Object?>[],
        'audio': ?sentence.readString('audioUrl'),
        // A span's sentence is a stretch of its lesson's one sound.
        'startMs': ?sentence.readInt('startMs'),
        'endMs': ?sentence.readInt('endMs'),
      },
    'image': ?json.readString('imageUrl'),
    'audio': ?json.readString('audioUrl'),
    'source': {
      'title': ?source?.readString('lessonTitleAr'),
      'lessonId': ?source?.readString('lessonId'),
      'itemId': ?source?.readString('itemId'),
      'versionId': ?source?.readString('lessonVersionId'),
    },
    'box': json.readInt('box'),
    // The learner's day it is due on, a date with no time.
    'dueAt': json.readString('dueOn'),
  };
}

/// What the server did with one answer of a review
/// (`POST /api/v1/app/word-bank/reviews`).
final class ReviewResultModel {
  const ReviewResultModel({
    required this.reviewId,
    required this.status,
    this.wordId,
    this.box,
    this.dueOn,
    this.errorCode,
  });

  factory ReviewResultModel.fromJson(Map<String, Object?> json) {
    final word = json.readMap('word');
    final due = word?.readString('dueOn');
    return ReviewResultModel(
      reviewId: json.readString('reviewId') ?? '',
      status: json.readString('status') ?? '',
      wordId: word?.readString('wordId'),
      box: word?.readInt('box'),
      dueOn: due == null ? null : DateTime.tryParse(due),
      errorCode: json.readMap('error')?.readString('code'),
    );
  }

  final String reviewId;

  /// `accepted`, `duplicate` (kept before) or `rejected`.
  final String status;

  /// Where the card now stands; none for an answer refused, or a card
  /// deleted since.
  final String? wordId;
  final int? box;
  final DateTime? dueOn;
  final String? errorCode;
}
