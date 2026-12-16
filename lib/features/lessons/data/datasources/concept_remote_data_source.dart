import 'dart:convert';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/concept_model.dart';
import 'package:englizia/features/lessons/data/models/server_mistake_bank.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:flutter/services.dart';

abstract interface class ConceptRemoteDataSource {
  /// The bank, saying too whether «اشرح لي» is on (`explainEnabled`), which
  /// the server says in `system/config` alone.
  Future<ConceptBankModel> getBank();

  /// [reviews] from `conceptReviewToJson`, through the sync with no lesson's
  /// answers; one result for each, in their order.
  Future<List<ConceptReviewResult>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  });
}

final class ConceptRemoteDataSourceImpl implements ConceptRemoteDataSource {
  ConceptRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  /// Asked once a run: a change in the panel arrives at the next open.
  bool? _explains;

  @override
  Future<ConceptBankModel> getBank() async {
    final asked = _askExplains();
    final json = asJsonMap(
      await _client.get(ApiEndpoints.mistakeBank, conditional: true),
    );
    return ConceptBankModel({
      ...isServerMistakeBank(json) ? conceptBankFromServer(json) : json,
      'explainEnabled': await asked,
    });
  }

  /// Not known, it is off: the bank opens without it.
  Future<bool> _askExplains() async {
    if (_explains case final known?) return known;
    try {
      final config = asJsonMap(await _client.get(ApiEndpoints.systemConfig));
      return _explains =
          config.readMap('aiEnabled')?.readBool('explain') ?? false;
    } on Exception catch (error) {
      AppLogger.warning('The bank came without its switches: $error');
      return false;
    }
  }

  /// The server wants `attempts` there, even with none.
  @override
  Future<List<ConceptReviewResult>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  }) async {
    final answer = asJsonMap(
      await _client.post(
        ApiEndpoints.sync,
        data: {
          'sentAt': syncTime(sentAt),
          'attempts': const <Object?>[],
          'reviews': reviews,
        },
      ),
    );
    return [
      for (final result in answer.readList('reviews') ?? const <Object?>[])
        if (result is Map) ConceptReviewResult.fromJson(result.cast()),
    ];
  }
}

/// Mock mode (`env/mock.json`): a bank in the app's own shape from the
/// bundled asset the tests also use, for running with no backend (D-005).
final class ConceptFakeDataSource implements ConceptRemoteDataSource {
  const ConceptFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 400),
  });

  static const asset = 'assets/mock/practice/concepts.json';

  final AssetBundle _bundle;
  final Duration latency;

  @override
  Future<ConceptBankModel> getBank() async {
    await Future<void>.delayed(latency);
    return ConceptBankModel(
      asJsonMap(ApiClient.unwrap(jsonDecode(await _bundle.loadString(asset)))),
    );
  }

  @override
  Future<List<ConceptReviewResult>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  }) async {
    await Future<void>.delayed(latency);
    return [
      for (final _ in reviews) const ConceptReviewResult(status: 'accepted'),
    ];
  }
}
