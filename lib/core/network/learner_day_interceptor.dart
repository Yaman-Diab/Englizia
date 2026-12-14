import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/progress/learner_day.dart';

/// Gives [LearnerDay] the `today` and `streak` of every answer that carries
/// them (docs/api/progress.md), whichever call it answers: a reply the
/// server adds them to later is read with no change here.
final class LearnerDayInterceptor extends Interceptor {
  LearnerDayInterceptor(this._day);

  static const _epochKey = 'day.epoch';

  final LearnerDay _day;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_epochKey] = _day.epoch;
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    // An answer to a request of the account before isn't this one's day.
    if (response.requestOptions.extra[_epochKey] == _day.epoch) {
      _read(ApiClient.unwrap(response.data));
    }
    handler.next(response);
  }

  /// An AI conversation's day comes in its `summary`.
  void _read(Object? body) {
    if (body is! Map) return;
    final answer = body.cast<String, Object?>();
    final json = answer.readMap('today') == null
        ? answer.readMap('summary') ?? answer
        : answer;
    final today = dayFromJson(json.readMap('today'));
    if (today == null) return;
    final streak = json.readMap('streak');
    _day.read(
      today,
      streak: streak?.readInt('current') != null ? streak : null,
    );
  }
}

/// `TodayDto`, or null for anything else.
ServerDay? dayFromJson(Map<String, Object?>? json) {
  final date = json?.readString('localDate');
  final seconds = json?.readInt('learningSeconds');
  final goal = json?.readInt('goalMinutes');
  if (json == null || date == null || seconds == null || goal == null) {
    return null;
  }
  return ServerDay(
    localDate: date,
    learningSeconds: seconds,
    goalMinutes: goal,
    goalMet: json.readBool('goalMet') ?? false,
    xp: json.readInt('xp') ?? 0,
  );
}
