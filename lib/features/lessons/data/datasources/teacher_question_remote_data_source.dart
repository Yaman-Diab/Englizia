import 'dart:convert';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/models/teacher_question_model.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:flutter/services.dart';

abstract interface class TeacherQuestionRemoteDataSource {
  Future<LessonQuestions> list(String lessonId);

  /// [request] comes from `outgoingMessageToJson`, as in [followUp].
  Future<TeacherQuestion> ask(String lessonId, Map<String, Object?> request);

  Future<TeacherQuestion> followUp(
    String questionId,
    Map<String, Object?> request,
  );

  Future<void> seen(String lessonId);

  Future<AskedQuestions> mine({required int page});
}

final class TeacherQuestionRemoteDataSourceImpl
    implements TeacherQuestionRemoteDataSource {
  const TeacherQuestionRemoteDataSourceImpl(this._client);

  /// What the app asks for at a time, the server's own page.
  static const pageSize = 20;

  final ApiClient _client;

  @override
  Future<LessonQuestions> list(String lessonId) async =>
      lessonQuestionsFromJson(
        await _client.get(ApiEndpoints.lessonQuestions(lessonId)),
      );

  @override
  Future<TeacherQuestion> ask(
    String lessonId,
    Map<String, Object?> request,
  ) async => teacherQuestionFromJson(
    await _client.post(ApiEndpoints.lessonQuestions(lessonId), data: request),
  );

  @override
  Future<TeacherQuestion> followUp(
    String questionId,
    Map<String, Object?> request,
  ) async => teacherQuestionFromJson(
    await _client.post(
      ApiEndpoints.questionMessages(questionId),
      data: request,
    ),
  );

  @override
  Future<void> seen(String lessonId) =>
      _client.post(ApiEndpoints.lessonQuestionsSeen(lessonId));

  @override
  Future<AskedQuestions> mine({required int page}) async =>
      askedQuestionsFromJson(
        await _client.get(
          ApiEndpoints.studentQuestions,
          query: {'page': page, 'pageSize': pageSize},
        ),
      );
}

/// Mock mode (`env/mock.json`): the bundled questions, the same under every
/// grammar lesson, and those asked since (D-005).
final class TeacherQuestionFakeDataSource
    implements TeacherQuestionRemoteDataSource {
  TeacherQuestionFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 500),
  });

  static const asset = 'assets/mock/lessons/questions.json';

  final AssetBundle _bundle;
  final Duration latency;
  Map<String, Object?>? _data;

  Future<Map<String, Object?>> _read() async {
    await Future<void>.delayed(latency);
    return _data ??= asJsonMap(
      ApiClient.unwrap(jsonDecode(await _bundle.loadString(asset))),
    );
  }

  List<Map<String, Object?>> _items(Map<String, Object?> data) => [
    for (final item in data.readList('items') ?? const <Object?>[])
      asJsonMap(item),
  ];

  void _keep(Map<String, Object?> data, List<Map<String, Object?>> items) =>
      _data = {
        ...data,
        'items': items,
        'unreadCount': items.where((item) => item['unread'] == true).length,
      };

  Map<String, Object?> _said(Object? text) => {
    'id': SettingsStorageService.randomId(),
    'from': 'student',
    'authorName': null,
    'text': text,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
  };

  @override
  Future<LessonQuestions> list(String lessonId) async =>
      lessonQuestionsFromJson(await _read());

  @override
  Future<TeacherQuestion> ask(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    final data = await _read();
    final message = _said(request['text']);
    final question = {
      'id': request['clientQuestionId'],
      'lessonId': lessonId,
      'status': 'waiting',
      'positionSeconds': request['positionSeconds'],
      'createdAt': message['createdAt'],
      'unread': false,
      'canFollowUp': false,
      'messages': [message],
    };
    _keep(data, [question, ..._items(data)]);
    return teacherQuestionFromJson(question);
  }

  @override
  Future<TeacherQuestion> followUp(
    String questionId,
    Map<String, Object?> request,
  ) async {
    final data = await _read();
    final items = _items(data);
    final at = items.indexWhere((item) => item['id'] == questionId);
    items[at] = {
      ...items[at],
      'status': 'waiting',
      'unread': false,
      'canFollowUp': false,
      'messages': [
        ...items[at].readList('messages') ?? const <Object?>[],
        _said(request['text']),
      ],
    };
    _keep(data, items);
    return teacherQuestionFromJson(items[at]);
  }

  @override
  Future<void> seen(String lessonId) async {
    final data = await _read();
    _keep(data, [
      for (final item in _items(data)) {...item, 'unread': false},
    ]);
  }

  @override
  Future<AskedQuestions> mine({required int page}) async {
    final data = await _read();
    return askedQuestionsFromJson({
      'unreadCount': data['unreadCount'],
      'currentPage': 1,
      'totalPages': 1,
      'items': [
        for (final item in _items(data))
          {
            ...item,
            'lessonTitleAr': data['lessonTitleAr'],
            'text': asJsonMap(item.readList('messages')!.first)['text'],
            'lastMessageAt': asJsonMap(
              item.readList('messages')!.last,
            )['createdAt'],
          },
      ],
    });
  }
}
