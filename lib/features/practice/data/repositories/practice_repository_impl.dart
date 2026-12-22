import 'dart:async';
import 'dart:convert';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/send_queue.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/practice/data/datasources/practice_remote_data_source.dart';
import 'package:englizia/features/practice/data/models/server_word_bank.dart';
import 'package:englizia/features/practice/data/models/word_bank_model.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/repositories/practice_repository.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';

final class PracticeRepositoryImpl implements PracticeRepository {
  PracticeRepositoryImpl(
    this._remote,
    this._settings, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _queue = SendQueue(
      read: () => _settings.wordBankOutbox,
      write: _settings.setWordBankOutbox,
      sendRun: _sendRun,
    );
  }

  static const _reviewKind = 'review';
  static const _removeKind = 'remove';

  /// The most answers one request carries (docs/api/practice.md).
  static const _reviewsLimit = 200;

  final PracticeRemoteDataSource _remote;
  final SettingsStorageService _settings;
  final DateTime Function() _now;
  late final SendQueue _queue;

  @override
  WordBank? keptBank({bool kids = false}) => switch (_kept) {
    final bank? when bank.kids == kids => bank,
    _ => null,
  };

  /// The one bank the phone keeps, whichever of the two it is.
  WordBank? get _kept {
    final kept = _settings.wordBank;
    if (kept == null) return null;
    try {
      return WordBankModel(asJsonMap(jsonDecode(kept))).toEntity();
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The kept word bank is unreadable');
      return null;
    }
  }

  Future<void> _keep(WordBank bank) async {
    try {
      await _settings.setWordBank(jsonEncode(WordBankModel.fromEntity(bank)));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the word bank failed');
    }
  }

  /// What is still waiting is laid over the server's bank, which hasn't seen it.
  @override
  Future<Result<WordBank>> getBank({bool kids = false}) async {
    await sendPending();
    final result = await guard(
      () async =>
          (await _remote.getBank(kids: kids)).toEntity().copyWith(kids: kids),
    );
    switch (result) {
      case Ok(:final value):
        final bank = _withPending(value);
        await _keep(bank);
        await _keepSources(bank);
        return Ok(bank);
      case Err(:final failure):
        if (failure is NetworkFailure) {
          if (keptBank(kids: kids) case final kept?) return Ok(kept);
        }
        return result;
    }
  }

  /// The whole bank has none of a lesson's words until they are saved.
  @override
  Future<void> lessonsCompleted() async {
    if (keptBank(kids: true) == null) return;
    await getBank(kids: true);
  }

  WordBank _withPending(WordBank bank) {
    final waiting = _queue.entries;
    if (waiting.isEmpty) return bank;
    final kept = {
      for (final word in _kept?.words ?? const <BankWord>[]) word.id: word,
    };
    final removed = {
      for (final entry in waiting)
        if (entry.readString('kind') == _removeKind) entry.readString('wordId'),
    };
    final answered = {
      for (final entry in waiting)
        if (entry.readString('kind') == _reviewKind) entry.readString('wordId'),
    };
    return bank.copyWith(
      words: [
        for (final word in bank.words)
          if (!removed.contains(word.id))
            answered.contains(word.id) ? kept[word.id] ?? word : word,
      ],
    );
  }

  /// Where each of the bank's words was saved from, for the lessons' stars. A
  /// child's lessons have none, and their bank isn't the whole one.
  Future<void> _keepSources(WordBank bank) async {
    if (bank.kids) return;
    final sources = <String, List<String>>{};
    for (final word in bank.words) {
      final lesson = word.sourceLessonId;
      final item = word.sourceItemId;
      if (lesson != null && item != null) (sources[lesson] ??= []).add(item);
    }
    try {
      await _settings.setWordBankSources(jsonEncode(sources));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the words\' sources failed');
    }
  }

  /// A word that isn't due stays where it is, and nothing is sent for it:
  /// the server counts an answer only on a card's day («راجع على أي حال» is
  /// practice alone).
  @override
  Future<BankWord> answer(BankWord word, {required bool known}) async {
    final now = _now();
    if (!isDue(word, now)) return word;
    final moved = answered(word, known: known, now: now);
    final bank = _kept;
    if (bank != null) {
      await _keep(
        bank.copyWith(
          words: [for (final w in bank.words) w.id == word.id ? moved : w],
        ),
      );
    }
    await _enqueue({
      'kind': _reviewKind,
      'wordId': word.id,
      'request': reviewToJson(
        reviewId: SettingsStorageService.randomId(),
        wordId: word.id,
        known: known,
        at: now,
      ),
    });
    return moved;
  }

  @override
  Future<void> remove(BankWord word) async {
    final bank = _kept;
    if (bank != null) {
      await _keep(
        bank.copyWith(words: [...bank.words.where((w) => w.id != word.id)]),
      );
      // Its lesson's star goes with it.
      await _keepSources(_kept ?? bank);
    }
    await _enqueue({'kind': _removeKind, 'wordId': word.id});
  }

  Future<void> _enqueue(Map<String, Object?> entry) => _queue.add(entry);

  @override
  Future<void> sendPending() => _queue.flush();

  /// A deletion goes alone; the answers waiting at the front go together.
  Future<int> _sendRun(List<Map<String, Object?>> waiting) async {
    final first = waiting.first;
    if (first.readString('kind') != _reviewKind) {
      await _remote.removeWord(first.readString('wordId')!);
      return 1;
    }
    return _sendReviews([
      ...waiting
          .takeWhile((entry) => entry.readString('kind') == _reviewKind)
          .take(_reviewsLimit),
    ]);
  }

  /// Sends [run], and says how many of them the server answered for. Each
  /// result is final: a card it moved is put where it says, and an answer it
  /// refused (a card not due that day, or deleted since) isn't sent again.
  Future<int> _sendReviews(List<Map<String, Object?>> run) async {
    final List<ReviewResultModel> results;
    try {
      results = await _remote.sendReviews([
        for (final entry in run) asJsonMap(entry['request']),
      ], sentAt: _now());
    } on ApiException catch (error) {
      // More than the server takes at once: half of them, then the rest.
      if (error.code == ApiErrorCodes.wordBankBatchTooLarge && run.length > 1) {
        return _sendReviews(run.sublist(0, run.length ~/ 2));
      }
      rethrow;
    }
    if (results.isEmpty) {
      throw const FormatException('Reviews: no result for the answers sent');
    }
    await _take(results);
    return results.length < run.length ? results.length : run.length;
  }

  Future<void> _take(List<ReviewResultModel> results) async {
    final moved = <String, ReviewResultModel>{};
    for (final result in results) {
      final id = result.wordId;
      if (id != null && result.box != null && result.dueOn != null) {
        moved[id] = result;
      } else if (result.errorCode case final code?) {
        AppLogger.warning('A review refused: $code');
      }
    }
    final bank = _kept;
    if (moved.isEmpty || bank == null) return;
    await _keep(
      bank.copyWith(
        words: [
          for (final word in bank.words)
            switch (moved[word.id]) {
              final result? => word.copyWith(
                box: result.box!.clamp(1, boxCount),
                dueAt: result.dueOn,
              ),
              null => word,
            },
        ],
      ),
    );
  }
}
