import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';

String _required(String? value) =>
    value ?? (throw const FormatException('Explanation: a field is missing'));

/// The request of `POST /app/explanations` (docs/api/explanations.md):
/// [questionId] is its version's id, and [answer] the learner's in the
/// server's terms (`serverAnswerOf`). A lesson's question names the lesson's
/// version, one of the mistake bank's the concept: never both.
Map<String, Object?> explainRequestToJson({
  required String questionId,
  required Map<String, Object?> answer,
  String? lessonVersionId,
  String? conceptId,
}) => {
  'questionVersionId': questionId,
  'lessonVersionId': ?lessonVersionId,
  'conceptId': ?conceptId,
  'answer': answer,
};

/// Its answer: the explanation and the day's count, or none left today.
final class ExplainModel {
  const ExplainModel(this.json);

  final Map<String, Object?> json;

  ExplainOutcome toEntity() {
    if (json.readString('status') == 'quota_out') {
      return const ExplainQuotaOut();
    }
    final explanation = json.readMap('explanation') ?? const {};
    final example = explanation.readMap('example') ?? const {};
    return ExplainReady(
      Explanation(
        id: _required(explanation.readString('id')),
        yours: _words(explanation.readList('yours'), 'wrong'),
        right: _words(explanation.readList('right'), 'fixed'),
        why: _required(explanation.readString('whyAr')),
        example: _required(example.readString('en')),
        exampleArabic: example.readString('ar') ?? '',
        // The design gives the example a voice; the server sends none (the
        // backend, 2026-12-17), and the button shows only with one.
        exampleAudioUrl: example.readString('audioUrl'),
        helpful: explanation.readBool('helpful'),
      ),
      left: json.readInt('left') ?? 0,
    );
  }

  static List<ExplainWord> _words(List<Object?>? json, String mark) => [
    for (final word in json ?? const <Object?>[])
      ExplainWord(
        _required(asJsonMap(word).readString('text')),
        marked: asJsonMap(word).readBool(mark) ?? false,
      ),
  ];
}
