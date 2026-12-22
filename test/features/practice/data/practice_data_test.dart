import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/practice/data/datasources/practice_remote_data_source.dart';
import 'package:englizia/features/practice/data/models/server_word_bank.dart';
import 'package:englizia/features/practice/data/models/word_bank_model.dart';
import 'package:englizia/features/practice/data/repositories/practice_repository_impl.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';
import 'package:englizia/features/practice/domain/services/saved_sentences.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/memory_etag_cache.dart';

const _fixture = 'test/fixtures/api/word_bank_ok.json';

Map<String, Object?> _body() =>
    asJsonMap(jsonDecode(File(_fixture).readAsStringSync()));

WordBank _bank() =>
    WordBankModel(asJsonMap(ApiClient.unwrap(_body()))).toEntity();

/// What the dev server answered (2026-11-29), by its file's name.
Map<String, Object?> _live(String name) => asJsonMap(
  ApiClient.unwrap(
    jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync()),
  ),
);

WordBank _liveBank() =>
    WordBankModel(bankFromServer(_live('app_word_bank'))).toEntity();

/// The bank once its cards name their lesson's version (2026-12-22).
WordBank _versionedBank() =>
    WordBankModel(bankFromServer(_live('app_word_bank_versions'))).toEntity();

class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

/// The server: what it holds, what it was sent, and whether it can be reached.
class _Remote implements PracticeRemoteDataSource {
  bool offline = false;
  int? refuses;
  final reviews = <Map<String, Object?>>[];
  final removed = <String>[];

  /// Each request's answers, as they went together.
  final batches = <List<Map<String, Object?>>>[];

  /// The most the server takes at once, where it is asked to refuse more.
  int? takes;

  /// The server's own bank; the app's example otherwise.
  Map<String, Object?>? bank;

  /// What the server says of each answer; taken as it came otherwise.
  ReviewResultModel Function(Map<String, Object?> review)? says;

  void _reach() {
    if (offline) throw const NetworkException('connectionError');
    if (refuses case final status?) {
      throw ApiException(statusCode: status);
    }
  }

  /// A child's words, when asked for them alone.
  Map<String, Object?>? kidsBank;

  /// Whether each ask was for a child's words.
  final asked = <bool>[];

  @override
  Future<WordBankModel> getBank({bool kids = false}) async {
    asked.add(kids);
    if (offline) throw const NetworkException('connectionError');
    return WordBankModel(
      (kids ? kidsBank : null) ?? bank ?? asJsonMap(ApiClient.unwrap(_body())),
    );
  }

  @override
  Future<List<ReviewResultModel>> sendReviews(
    List<Map<String, Object?>> sent, {
    required DateTime sentAt,
  }) async {
    _reach();
    if (takes case final most? when sent.length > most) {
      throw const ApiException(
        statusCode: 413,
        code: 'word_bank.batch_too_large',
      );
    }
    batches.add(sent);
    reviews.addAll(sent);
    return [
      for (final review in sent)
        says?.call(review) ??
            ReviewResultModel(
              reviewId: review['reviewId']! as String,
              status: 'accepted',
            ),
    ];
  }

  @override
  Future<void> removeWord(String wordId) async {
    _reach();
    removed.add(wordId);
  }
}

void main() {
  group('the saved sentences', () {
    test('those with a sound, each with its lesson, its version and its '
        'stretch', () {
      final content = savedSentences(_versionedBank().words);

      // «early»'s example has no sound on the server.
      expect(content.sentences.map((s) => s.english), [
        'She has breakfast with her family.',
        'Please turn it off before you leave.',
      ]);
      // Its tries are kept under the sentence's id, not the span's.
      const lesson = '01a2160b-d9a5-7a4c-a3a5-47829fa48bc0';
      expect(content.sentences.map((s) => s.id), ['$lesson/s2', '$lesson/s5']);
      final source = content.sources.first;
      expect(source.itemId, 'sp2');
      expect(source.lessonVersionId, '01a2160b-defc-7b9f-9d75-f94a3d45ec1b');
      expect(source.title, 'يوم في حياة سارة');
      expect(source.timed, isTrue);
      final sentence = content.sentences.first;
      expect(sentence.words, hasLength(6));
      expect(sentence.start, const Duration(milliseconds: 4300));
      expect(sentence.end, const Duration(milliseconds: 7916));
      expect(sentence.arabic, 'تتناول الفطور مع عائلتها.');
    });

    test('two words of one sentence give it once; a whole file is '
        'untimed', () {
      BankWord word(String id, String lesson) => BankWord(
        id: id,
        word: id,
        arabic: '',
        box: 1,
        dueAt: DateTime(2026, 12, 22),
        sentence: 'She gets up early.',
        sentenceAudioUrl: 'https://example.com/a.mp3',
        sourceLessonId: lesson,
        sourceItemId: id,
      );

      final content = savedSentences([
        word('get up', 'a'),
        word('early', 'a'),
        word('early', 'b'),
      ]);

      expect(content.sources.map((s) => s.lessonId), ['a', 'b']);
      expect(content.sources.first.timed, isFalse);
      expect(content.sentences.first.arabic, isNull);
    });

    test('the version stays with the bank kept on the phone', () {
      final bank = _versionedBank();

      expect(WordBankModel(WordBankModel.fromEntity(bank)).toEntity(), bank);
    });
  });

  group('the model', () {
    test('the example parses, with its kinds, marks, sources and moments', () {
      final bank = _bank();

      expect(bank.words, hasLength(12));
      expect(bank.sessionSize, 12);
      expect(bank.conceptsDue, 3);
      final pickOut = bank.words.firstWhere((w) => w.word == 'pick out');
      expect(pickOut.kind, WordKind.phrasalVerb);
      expect(pickOut.highlighted, {1, 2});
      expect(pickOut.lessonTitle, 'في السوق');
      expect(pickOut.moment?.start, const Duration(milliseconds: 30300));
      expect(pickOut.box, 2);
    });

    test('a word that can\'t be read is left out, and the rest stay', () {
      final json = asJsonMap(ApiClient.unwrap(_body()));
      final words = [...json.readList('words')!];
      words[0] = {...asJsonMap(words[0])}..remove('ar');
      words[1] = {...asJsonMap(words[1]), 'kind': 'interjection', 'box': 9};

      final bank = WordBankModel({...json, 'words': words}).toEntity();

      expect(bank.words, hasLength(11));
      expect(bank.words.first.kind, isNull);
      expect(bank.words.first.box, 5);
    });

    test('with the mistakes\' bank off, there is no concepts row', () {
      final json = {...asJsonMap(ApiClient.unwrap(_body()))}
        ..remove('conceptsDue');

      expect(WordBankModel(json).toEntity().conceptsDue, isNull);
    });

    test('kept on the phone, it reads back the same', () {
      final bank = _bank();

      expect(WordBankModel(WordBankModel.fromEntity(bank)).toEntity(), bank);
    });
  });

  group('the server’s bank (the dev server’s own answers)', () {
    test('a vocabulary word: its picture, its sounds, its whole sentence', () {
      final bank = _liveBank();
      final barn = bank.words.firstWhere((w) => w.word == 'barn');

      expect(bank.words, hasLength(6));
      expect(
        bank.sessionSize,
        isNull,
        reason: 'a review takes all that is due',
      );
      expect(bank.conceptsDue, isNull);
      expect(barn.kind, WordKind.noun);
      expect(barn.arabic, 'حظيرة');
      expect(barn.imageUrl, endsWith('.webp'));
      expect(barn.audioUrl, endsWith('.mp3'));
      expect(barn.sentence, 'The cows sleep in the barn.');
      expect(barn.highlighted, {5});
      expect(barn.sentenceAudioUrl, endsWith('.mp3'));
      expect(barn.sentenceFrom, isNull, reason: 'the file is the sentence');
      expect(barn.lessonTitle, 'كلمات المزرعة');
      expect(barn.sourceItemId, '01a21920-a662-7b27-8983-04c0a7eaf158');
      expect(barn.box, 1);
      expect(barn.dueAt, DateTime(2026, 11, 30), reason: 'the day, here');
    });

    test('a span: its kind, and its sentence as a stretch of the lesson', () {
      final words = _liveBank().words;
      final turnOff = words.firstWhere((w) => w.word == 'turn off');

      expect(turnOff.kind, WordKind.phrasalVerb);
      expect(turnOff.highlighted, {1, 3});
      expect(
        turnOff.audioUrl,
        isNull,
        reason: 'a span has no sound of its own',
      );
      expect(turnOff.sentenceFrom, const Duration(milliseconds: 18467));
      expect(turnOff.sentenceTo, const Duration(milliseconds: 22319));
      expect(turnOff.sourceLessonId, '01a2160b-d9a5-7a4c-a3a5-47829fa48bc0');
      expect(turnOff.sourceItemId, 'sp4');
      expect(turnOff.note, isNull, reason: 'most have none');
      expect(
        words.firstWhere((w) => w.note != null).note,
        'bigger صيغة المقارنة من big.',
      );
      expect(
        words.firstWhere((w) => w.word == 'have breakfast').kind,
        WordKind.idiom,
      );
      // A sentence with no translation written, and a word with no picture.
      final big = words.firstWhere((w) => w.word == 'big');
      expect(big.kind, WordKind.word);
      expect(big.sentenceArabic, isEmpty);
      expect(big.imageUrl, isNull);
      expect(
        words.firstWhere((w) => w.word == 'early').sentenceAudioUrl,
        isNull,
      );
    });

    test('kept on the phone, it reads back the same', () {
      final bank = _liveBank();

      expect(WordBankModel(WordBankModel.fromEntity(bank)).toEntity(), bank);
    });

    test('an empty bank, and the card a star answers with', () {
      final empty = _live('app_word_bank_empty');
      expect(isServerBank(empty), isTrue);
      expect(WordBankModel(bankFromServer(empty)).toEntity().words, isEmpty);
      expect(isServerBank(asJsonMap(ApiClient.unwrap(_body()))), isFalse);

      final saved = WordBankModel({
        'words': [
          wordFromServer(_live('app_word_saved')),
          wordFromServer(_live('app_word_saved_span')),
        ],
      }).toEntity().words;
      expect(saved.map((w) => w.word), ['barn', 'turn off']);
    });

    test('each answer’s result: where the card stands, or why not', () {
      List<ReviewResultModel> read(String name) => [
        for (final result in _live(name).readList('results')!)
          ReviewResultModel.fromJson(asJsonMap(result)),
      ];

      final refused = read('app_word_bank_reviews_rejected');
      expect(refused.map((r) => r.status).toSet(), {'rejected'});
      expect(refused.map((r) => r.errorCode), [
        'word_bank.not_due',
        'word_bank.word_not_found',
        'validation.failed',
      ]);
      expect(refused.first.wordId, isNull);

      // The backend's own example (note N-5): no card was due on the day
      // the dev server was tried.
      final taken = read('app_word_bank_reviews_note');
      expect(taken.map((r) => r.status), ['accepted', 'accepted', 'duplicate']);
      expect(taken.first.box, 2);
      expect(taken.first.dueOn, DateTime(2026, 12));
    });
  });

  group('the schedule', () {
    final now = DateTime(2026, 11, 2, 15);
    BankWord at(int box, DateTime due) =>
        _bank().words.first.copyWith(box: box, dueAt: due);

    test('«عرفتها» moves a box on, and the last comes back in 30 days', () {
      expect(
        answered(at(2, now), known: true, now: now).dueAt,
        DateTime(2026, 11, 9),
      );
      final last = answered(at(5, now), known: true, now: now);
      expect(last.box, 5);
      expect(last.dueAt, DateTime(2026, 12, 2));
    });

    test('«لم أعرفها» goes back to the first box, for tomorrow', () {
      final again = answered(at(4, now), known: false, now: now);
      expect(again.box, 1);
      expect(again.dueAt, DateTime(2026, 11, 3));
    });

    test('a review takes what is due, the longest waiting first', () {
      final bank = WordBank(
        sessionSize: 2,
        words: [
          at(1, DateTime(2026, 11, 2)),
          at(1, DateTime(2026, 10, 30)),
          at(1, DateTime(2026, 11, 1)),
          at(1, DateTime(2026, 11, 5)),
        ],
      );

      expect(sessionWords(bank, now).map((w) => w.dueAt), [
        DateTime(2026, 10, 30),
        DateTime(2026, 11, 1),
      ]);
    });

    test('with nothing due, those coming soonest', () {
      final bank = WordBank(
        words: [at(1, DateTime(2026, 11, 9)), at(1, DateTime(2026, 11, 4))],
      );

      expect(sessionWords(bank, now).first.dueAt, DateTime(2026, 11, 4));
    });

    test('with no size given, a review takes every card due', () {
      final bank = WordBank(
        words: [
          for (var day = 1; day <= 20; day++) at(1, DateTime(2026, 10, day)),
          at(1, DateTime(2026, 11, 5)),
        ],
      );

      expect(sessionWords(bank, now), hasLength(20));
    });

    test('a child\'s game takes ten at most, the longest waiting first', () {
      final bank = WordBank(
        kids: true,
        words: [
          for (var day = 12; day >= 1; day--) at(1, DateTime(2026, 10, day)),
        ],
      );

      final session = sessionWords(bank, now);
      expect(session, hasLength(kidsSessionSize));
      expect(session.first.dueAt, DateTime(2026, 10, 1));
      expect(session.last.dueAt, DateTime(2026, 10, 10));
    });

    test('a card that keeps its day says how far that is', () {
      expect(daysUntilDue(at(2, DateTime(2026, 11, 5)), now), 3);
      expect(daysUntilDue(at(2, DateTime(2026, 11, 3)), now), 1);
      expect(daysUntilDue(at(2, DateTime(2026, 11, 2)), now), 1);
    });

    test('boxes count their words; all but the fifth are still learning', () {
      final bank = WordBank(words: [at(1, now), at(2, now), at(5, now)]);

      expect(boxCounts(bank), [1, 1, 0, 0, 1]);
      expect(isLearning(at(1, now)), isTrue);
      expect(isLearning(at(4, now)), isTrue);
      expect(isLearning(at(5, now)), isFalse);
    });
  });

  group('the data source', () {
    test('GET, POST and DELETE where the contract says', () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeResponse(
          200,
          body: options.method == 'GET' ? _body() : {'statusCode': 200},
        ),
      );
      final remote = PracticeRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );

      final bank = (await remote.getBank()).toEntity();
      await remote.removeWord('bw_barn');

      expect(bank.words, hasLength(12));
      expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
        'GET /api/v1/app/word-bank',
        'DELETE /api/v1/app/word-bank/words/bw_barn',
      ]);
    });

    test('a child\'s words are asked for with kids=true', () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeResponse(200, body: apiFixture('app_word_bank_kids')),
      );
      final remote = PracticeRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );

      final bank = (await remote.getBank(kids: true)).toEntity();
      await remote.getBank();

      expect(
        [for (final request in adapter.requests) request.query],
        [
          {'kids': true},
          isEmpty,
        ],
      );
      // Pictures that say themselves, filtered by the lesson they came from.
      expect(bank.words.map((word) => word.word), contains('apple'));
      for (final word in bank.words) {
        expect(word.imageUrl, isNotNull);
        expect(word.audioUrl, isNotNull);
      }
      expect(bank.lessons, [
        BankLesson(
          id: '01a21920-a9fe-79c5-89bb-c636ff32adc6',
          title: 'الفواكه',
          imageUrl: bank.words.first.imageUrl,
        ),
      ]);
    });

    test('a child\'s words asked for again are answered with those kept, as '
        'the server says nothing changed', () async {
      final adapter = FakeHttpAdapter(
        (options) => options.headers['if-none-match'] == 'W/"k1"'
            ? const FakeResponse(
                304,
                headers: {
                  'etag': ['W/"k1"'],
                },
              )
            : FakeResponse(
                200,
                body: apiFixture('app_word_bank_kids'),
                headers: {
                  'etag': ['W/"k1"'],
                },
              ),
      );
      final remote = PracticeRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
          etags: MemoryEtagCache(),
          owner: () => 'u1',
        ),
      );

      final first = (await remote.getBank(kids: true)).toEntity();
      final again = (await remote.getBank(kids: true)).toEntity();

      expect(adapter.requests.last.headers['if-none-match'], 'W/"k1"');
      expect(again, first);
      expect(again.words, hasLength(6));
    });

    test('the server’s bank is read as it comes, and a review’s answers go '
        'together with when they were sent', () async {
      Object? file(String name) =>
          jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync());
      final adapter = FakeHttpAdapter(
        (options) => FakeResponse(
          200,
          body: file(
            options.method == 'GET'
                ? 'app_word_bank'
                : 'app_word_bank_reviews_note',
          ),
        ),
      );
      final remote = PracticeRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );

      final bank = (await remote.getBank()).toEntity();
      final results = await remote.sendReviews([
        {'reviewId': 'r1', 'wordId': 'w1', 'known': true},
      ], sentAt: DateTime.utc(2026, 11, 28, 8, 6, 50));

      expect(bank.words.map((w) => w.word), contains('turn off'));
      expect(results.map((r) => r.status), [
        'accepted',
        'accepted',
        'duplicate',
      ]);
      final sent = asJsonMap(adapter.requests.last.data);
      expect(sent['sentAt'], '2026-11-28T08:06:50.000Z');
      expect(sent.readList('reviews'), hasLength(1));
    });

    test('mock mode moves the example\'s days to today', () async {
      final today = DateTime(2026, 12, 1, 9);
      final bank = (await PracticeFakeDataSource(
        _DiskBundle(),
        latency: Duration.zero,
        now: () => today,
      ).getBank()).toEntity();

      expect(bank.words.where((w) => isDue(w, today)), hasLength(9));
    });
  });

  group('the repository', () {
    late _Remote remote;
    late SettingsStorageService settings;
    final now = DateTime(2026, 11, 2, 15);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStorageService(await SharedPreferences.getInstance());
      remote = _Remote();
    });

    PracticeRepositoryImpl repository() =>
        PracticeRepositoryImpl(remote, settings, now: () => now);

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('the server\'s bank is kept, and read offline', () async {
      final subject = repository();
      expect(await subject.getBank(), isA<Ok<WordBank>>());

      remote.offline = true;
      final offline = await repository().getBank();

      expect((offline as Ok<WordBank>).value.words, hasLength(12));
    });

    test('a child\'s bank and the whole one never stand for each '
        'other', () async {
      final subject = repository();
      final kid = bankFromServer(
        asJsonMap(ApiClient.unwrap(apiFixture('app_word_bank_kids'))),
      );
      remote.kidsBank = kid;
      final whole = (await subject.getBank() as Ok<WordBank>).value;
      final sources = settings.wordBankSources;
      expect(sources, isNotNull);
      expect(subject.keptBank(), whole);
      expect(subject.keptBank(kids: true), isNull);

      final child = (await subject.getBank(kids: true) as Ok<WordBank>).value;
      expect(child.words, hasLength(6));
      expect(subject.keptBank(kids: true), child);
      expect(subject.keptBank(), isNull);
      // The lessons' stars stay those of the whole bank.
      expect(settings.wordBankSources, sources);

      // With no connection, a child isn't shown the account's other words.
      remote.offline = true;
      expect(await subject.getBank(), isA<Err<WordBank>>());
      expect(await subject.getBank(kids: true), isA<Ok<WordBank>>());
    });

    test('as lessons are completed, a child\'s bank kept is read again, and '
        'the whole one isn\'t', () async {
      final subject = repository();
      final kid = bankFromServer(
        asJsonMap(ApiClient.unwrap(apiFixture('app_word_bank_kids'))),
      );
      await subject.lessonsCompleted();
      await subject.getBank();
      await subject.lessonsCompleted();
      expect(remote.asked, [false]);

      remote.kidsBank = {...kid, 'words': kid.readList('words')!.take(5)};
      await subject.getBank(kids: true);
      // The server adds a vocabulary lesson's words as it ends.
      remote.kidsBank = kid;
      await subject.lessonsCompleted();

      expect(remote.asked, [false, true, true]);
      expect(subject.keptBank(kids: true)?.words, hasLength(6));
    });

    test('offline with nothing kept, it says so', () async {
      remote.offline = true;

      final result = await repository().getBank();

      expect((result as Err<WordBank>).failure, isA<NetworkFailure>());
    });

    test('an answer moves the word at once and goes with its own id', () async {
      final subject = repository();
      await subject.getBank();
      final word = subject.keptBank()!.words.first;

      final moved = await subject.answer(word, known: true);
      await settle();

      expect(moved.box, word.box + 1);
      expect(subject.keptBank()!.words.first.box, word.box + 1);
      final sent = remote.reviews.single;
      expect(sent['wordId'], word.id);
      expect(sent['known'], isTrue);
      expect(sent['reviewId'], isNotEmpty);
    });

    test('offline, answers wait in order and the bank keeps them', () async {
      final subject = repository();
      await subject.getBank();
      final words = subject.keptBank()!.words;
      remote.offline = true;

      await subject.answer(words[0], known: false);
      await subject.answer(words[1], known: true);
      await subject.remove(words[2]);
      await settle();
      expect(remote.reviews, isEmpty);

      // The server hasn't heard yet, so what is waiting stays on top.
      final shown = await subject.getBank();
      final kept = (shown as Ok<WordBank>).value.words;
      expect(kept.firstWhere((w) => w.id == words[0].id).box, 1);
      expect(kept.any((w) => w.id == words[2].id), isFalse);

      remote.offline = false;
      await subject.sendPending();
      await settle();
      expect(remote.reviews.map((r) => r['wordId']), [
        words[0].id,
        words[1].id,
      ]);
      expect(remote.removed, [words[2].id]);
    });

    test('one refused for good is dropped, and the rest go', () async {
      final subject = repository();
      await subject.getBank();
      final words = subject.keptBank()!.words;
      remote.refuses = 404;
      await subject.remove(words[0]);
      await settle();
      expect(settings.wordBankOutbox, '[]');

      remote.refuses = 500;
      await subject.answer(words[1], known: true);
      await settle();
      expect(remote.reviews, isEmpty);
      expect(settings.wordBankOutbox, isNot('[]'));
    });

    test('signing out forgets the bank', () async {
      final subject = repository();
      await subject.getBank();

      await settings.clearAccountData();

      expect(subject.keptBank(), isNull);
      expect(settings.wordBankSources, isNull);
    });

    test('answers waiting go in one request, and the server’s word for '
        'each card stands', () async {
      final subject = repository();
      await subject.getBank();
      final words = subject.keptBank()!.words;
      remote
        ..offline = true
        ..says = (review) => review['wordId'] == words[0].id
            ? ReviewResultModel(
                reviewId: review['reviewId']! as String,
                status: 'accepted',
                wordId: words[0].id,
                box: 4,
                dueOn: DateTime(2026, 11, 16),
              )
            : ReviewResultModel(
                reviewId: review['reviewId']! as String,
                status: 'rejected',
                errorCode: 'word_bank.not_due',
              );
      await subject.answer(words[0], known: true);
      await subject.answer(words[1], known: true);
      await settle();
      final phones = subject.keptBank()!.words[1];

      remote.offline = false;
      await subject.sendPending();
      await settle();

      expect(remote.batches, hasLength(1));
      expect(remote.batches.single, hasLength(2));
      expect(settings.wordBankOutbox, '[]');
      final kept = subject.keptBank()!.words;
      expect(kept[0].box, 4);
      expect(kept[0].dueAt, DateTime(2026, 11, 16));
      expect(kept[1], phones, reason: 'one refused changes nothing here');
    });

    test('more than the server takes at once go by halves', () async {
      final subject = repository();
      await subject.getBank();
      final words = subject.keptBank()!.words;
      remote.offline = true;
      for (final word in words.take(4)) {
        await subject.answer(word, known: true);
      }
      await settle();
      remote
        ..offline = false
        ..takes = 2;

      await subject.sendPending();
      await settle();

      expect(remote.batches.map((batch) => batch.length), [2, 2]);
      expect(settings.wordBankOutbox, '[]');
    });

    test(
      'a card that isn’t due keeps its place, and nothing is sent',
      () async {
        final subject = repository();
        await subject.getBank();
        final later = subject.keptBank()!.words.firstWhere(
          (w) => !isDue(w, now),
        );

        final same = await subject.answer(later, known: true);
        await settle();

        expect(same, later);
        expect(remote.reviews, isEmpty);
        expect(settings.wordBankOutbox, isNull);
      },
    );

    test('where each word was saved from is kept for the lessons’ stars, '
        'and a word removed leaves it', () async {
      remote.bank = bankFromServer(_live('app_word_bank'));
      final subject = repository();
      await subject.getBank();
      const text = '01a2160b-d9a5-7a4c-a3a5-47829fa48bc0';

      final sources = asJsonMap(jsonDecode(settings.wordBankSources!));
      expect(sources.keys, hasLength(2));
      expect(sources[text], ['sp3', 'sp2', 'sp4']);

      await subject.remove(
        subject.keptBank()!.words.firstWhere((w) => w.sourceItemId == 'sp2'),
      );

      expect(asJsonMap(jsonDecode(settings.wordBankSources!))[text], [
        'sp3',
        'sp4',
      ]);
    });
  });
}
