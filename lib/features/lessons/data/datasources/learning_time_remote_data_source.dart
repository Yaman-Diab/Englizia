import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';

abstract interface class LearningTimeRemoteDataSource {
  /// Stretches of learning time, through the sync with no answers
  /// (`activity`). How many of them the server answered for: each answer is
  /// final, taken, a repeat or refused.
  Future<int> sendActivity(
    List<Map<String, Object?>> entries, {
    required DateTime sentAt,
  });
}

final class LearningTimeRemoteDataSourceImpl
    implements LearningTimeRemoteDataSource {
  const LearningTimeRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  /// The server wants `attempts` there, even with none.
  @override
  Future<int> sendActivity(
    List<Map<String, Object?>> entries, {
    required DateTime sentAt,
  }) async {
    final answer = asJsonMap(
      await _client.post(
        ApiEndpoints.sync,
        data: {
          'sentAt': syncTime(sentAt),
          'attempts': const <Object?>[],
          'activity': entries,
        },
      ),
    );
    return answer.readList('activity')?.length ?? 0;
  }
}

/// Mock mode (`env/mock.json`): takes them all.
final class LearningTimeFakeDataSource implements LearningTimeRemoteDataSource {
  const LearningTimeFakeDataSource();

  @override
  Future<int> sendActivity(
    List<Map<String, Object?>> entries, {
    required DateTime sentAt,
  }) async => entries.length;
}
