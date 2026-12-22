import 'dart:convert';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/practice/data/models/server_word_bank.dart';
import 'package:englizia/features/practice/data/models/word_bank_model.dart';
import 'package:flutter/services.dart';

abstract interface class PracticeRemoteDataSource {
  /// The account's whole bank, or with [kids] the kids' tracks' words alone.
  Future<WordBankModel> getBank({bool kids = false});

  /// A review's answers together, the oldest first, 200 at most: one result
  /// for each, in their order. Each one's id makes repeating it harmless.
  Future<List<ReviewResultModel>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  });

  /// Harmless on a word already gone.
  Future<void> removeWord(String wordId);
}

final class PracticeRemoteDataSourceImpl implements PracticeRemoteDataSource {
  const PracticeRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<WordBankModel> getBank({bool kids = false}) async {
    final json = asJsonMap(
      await _client.get(
        ApiEndpoints.wordBank,
        query: {if (kids) 'kids': true},
        conditional: true,
      ),
    );
    return WordBankModel(isServerBank(json) ? bankFromServer(json) : json);
  }

  @override
  Future<List<ReviewResultModel>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  }) async {
    final answer = asJsonMap(
      await _client.post(
        ApiEndpoints.wordBankReviews,
        data: {'sentAt': sentAt.toUtc().toIso8601String(), 'reviews': reviews},
      ),
    );
    return [
      for (final result in answer.readList('results') ?? const <Object?>[])
        if (result is Map) ReviewResultModel.fromJson(result.cast()),
    ];
  }

  @override
  Future<void> removeWord(String wordId) =>
      _client.delete(ApiEndpoints.wordBankWord(wordId));
}

/// Mock mode (`env/mock.json`): a bank from the bundled asset the tests also
/// use, in the app's own shape, its days moved to today; and a child's bank,
/// with the units and the guide's lines the server's doesn't have.
final class PracticeFakeDataSource implements PracticeRemoteDataSource {
  PracticeFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 400),
    this.kids = false,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const asset = 'assets/mock/practice/word_bank.json';
  static const kidsAsset = 'assets/mock/practice/kid_word_bank.json';

  /// A child's bank (`env/mock_kids.json`): pictured words by unit.
  final bool kids;

  final AssetBundle _bundle;
  final Duration latency;
  final DateTime Function() _now;

  @override
  Future<WordBankModel> getBank({bool kids = false}) async {
    await Future<void>.delayed(latency);
    return WordBankModel(
      movedToToday(
        asJsonMap(
          ApiClient.unwrap(
            jsonDecode(await _bundle.loadString(this.kids ? kidsAsset : asset)),
          ),
        ),
        _now(),
      ),
    );
  }

  /// The asset's dates are written for its `mockToday`.
  static Map<String, Object?> movedToToday(
    Map<String, Object?> json,
    DateTime now,
  ) {
    final written = DateTime.parse(json.readString('mockToday')!);
    final shift = DateTime(now.year, now.month, now.day).difference(written);
    return {
      ...json,
      'words': [
        for (final word in json.readList('words') ?? const <Object?>[])
          {
            ...asJsonMap(word),
            'dueAt': DateTime.parse(
              asJsonMap(word).readString('dueAt')!,
            ).add(shift).toIso8601String(),
          },
      ],
    };
  }

  /// Takes each as it came: the phone's own move stands.
  @override
  Future<List<ReviewResultModel>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  }) async {
    await Future<void>.delayed(latency);
    return [
      for (final review in reviews)
        ReviewResultModel(
          reviewId: review.readString('reviewId') ?? '',
          status: 'accepted',
        ),
    ];
  }

  @override
  Future<void> removeWord(String wordId) => Future<void>.delayed(latency);
}
