import 'package:englizia/features/lessons/domain/entities/explanation.dart';

/// The questions «اشرح لي» can be asked about. The server names a question and
/// its answer its own way, which only what opened the question can tell: a
/// lesson's are in its repository, a concept's in the mistake bank's.
abstract interface class ExplainSubjects {
  /// [request] as `explainRequestToJson` writes it; null when its question is
  /// gone, or its answer is one the server doesn't mark.
  Map<String, Object?>? explainRequestOf(ExplainRequest request);
}
