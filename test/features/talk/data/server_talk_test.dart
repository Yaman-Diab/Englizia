import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/talk/data/models/server_talk.dart';
import 'package:englizia/features/talk/data/models/talk_model.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import 'talk_answers.dart';

Map<String, Object?> _data(String name) =>
    asJsonMap(ApiClient.unwrap(apiFixture(name)));

/// The demo track's list, with its one scenario as given.
Map<String, Object?> _listWith({
  Map<String, Object?>? quota,
  Map<String, Object?> start = const {'mode': 'ai', 'reason': null},
}) {
  final list = _data('app_conversations');
  final unit = asJsonMap(list.readList('units')!.first);
  return {
    'aiQuota': quota,
    'units': [
      {
        ...unit,
        'scenarios': [
          {...asJsonMap(unit.readList('scenarios')!.first), 'start': start},
        ],
      },
    ],
  };
}

void main() {
  group('the tab, as the dev server sends it', () {
    TalkHome home(Map<String, Object?> list) =>
        TalkHomeModel(homeFromServer(list)).toEntity();

    test('a scenario whose written dialogue stands in for the assistant: '
        'a written one, with no count for the day', () {
      final read = home(_data('app_conversations'));

      expect(read.quotaLeft, isNull);
      expect(read.units.single.number, 1);
      expect(read.units.single.title, 'التعريف بالنفس');
      final card = read.units.single.scenarios.single;
      expect(card.id, demoLesson);
      expect(card.title, 'حوار: أول يوم في الصف');
      expect(card.character.name, 'Omar');
      expect(card.character.avatarUrl, startsWith('https://'));
      expect(card.kind, TalkKind.written);
      expect(card.taskCount, 2);
      expect(card.bestDone, 2);
      expect(card.locked, isFalse);
    });

    test('a locked unit\'s scenario says which unit opens it', () {
      final read = home(_data('app_conversations_kids'));

      expect(read.units.single.scenarios.single.unlockUnit, 2);
    });

    test('with the assistant on: an AI one, and the day\'s count', () {
      final read = home(
        _listWith(quota: const {'used': 1, 'limit': 3, 'left': 2}),
      );

      expect(read.quotaLeft, 2);
      expect(read.quotaTotal, 3);
      expect(read.units.single.scenarios.single.kind, TalkKind.ai);
    });

    test('one that can\'t start is hidden, and its unit with it, unless it '
        'waits for tomorrow', () {
      Map<String, Object?> refused(String reason) => _listWith(
        quota: const {'used': 3, 'limit': 3, 'left': 0},
        start: {'mode': null, 'reason': reason},
      );

      for (final reason in [
        'ai_off',
        'account_not_allowed',
        'kids_mode',
        'monthly_budget',
      ]) {
        expect(home(refused(reason)).units, isEmpty, reason: reason);
      }
      final waiting = home(refused('daily_limit'));
      expect(waiting.units.single.scenarios.single.kind, TalkKind.ai);
      expect(waiting.quotaLeft, 0);
    });

    test('one that can\'t be read is left out, and the rest show', () {
      final list = _data('app_conversations');
      final unit = asJsonMap(list.readList('units')!.first);
      final scenario = asJsonMap(unit.readList('scenarios')!.first);

      final read = home({
        'units': [
          {
            ...unit,
            'scenarios': [
              {...scenario}..remove('titleAr'),
              scenario,
            ],
          },
        ],
      });

      expect(read.units.single.scenarios, hasLength(1));
    });
  });

  group('a conversation lesson, as the dev server sends it', () {
    Scenario scenario(String name, {Map<String, Object?>? start}) =>
        ScenarioModel(scenarioFromServer(_data(name), start: start)).toEntity();

    test('with the assistant: its role, tasks, opening and suggestions', () {
      final read = scenario(
        'app_lesson_conversation_ai',
        start: const {'mode': 'ai', 'reason': null},
      );

      expect(read.id, demoLesson);
      expect(read.versionId, demoVersion);
      expect(read.title, 'حوار: أول يوم في الصف');
      expect(read.kind, TalkKind.ai);
      expect(read.canStart, isTrue);
      expect(read.character.name, 'Omar');
      expect(read.character.description, isNotEmpty);
      expect(read.character.avatarUrl, endsWith('.webp'));
      expect(read.intro.audioUrl, endsWith('.mp3'));
      expect(read.role, startsWith('أنت طالب جديد'));
      expect(read.tasks.map((task) => task.id), ['m1', 'm2']);
      expect(read.maxTurns, 8);
      expect(read.opening.single.english, 'Hi! I am Omar. What is your name?');
      expect(read.opening.single.audioUrl, isNotNull);
      expect(read.suggestions, hasLength(2));
      expect(read.script, isEmpty);
    });

    test('its written dialogue stands in: the script\'s lines become turns, '
        'and the opening is said once', () {
      final read = scenario(
        'app_lesson_conversation_ai',
        start: const {'mode': 'fallback', 'reason': 'ai_off'},
      );

      expect(read.kind, TalkKind.written);
      expect(read.standIn, isTrue);
      expect(read.suggestions, isEmpty);
      expect(read.opening.single.english, 'Hi! I am Omar. What is your name?');
      expect(read.script, hasLength(2));
      final repeat = read.script.first as RepeatTurn;
      expect(repeat.sentence.english, 'My name is Rami.');
      expect(repeat.sentence.audioUrl, isNotNull);
      expect(repeat.taskId, 'm1');
      expect(repeat.replies.single.english, 'Nice to meet you, Rami.');
      final choose = read.script[1] as ChooseTurn;
      final [suitable, unsuitable, ...] = choose.options;
      expect(suitable.suitable, isTrue);
      expect(suitable.taskId, 'm2');
      expect(suitable.replies.single.english, startsWith('I am from Aleppo.'));
      expect(unsuitable.suitable, isFalse);
      expect(unsuitable.taskId, isNull);
      expect(unsuitable.replies.single.english, startsWith('There is no cat'));
    });

    test('a written scenario: its script opens it, as it has no opening '
        'line', () {
      final read = scenario('app_lesson_conversation_scripted');

      expect(read.kind, TalkKind.written);
      expect(read.standIn, isFalse);
      expect(read.opening.single.english, 'Hello! I am Sara.');
      expect(read.script, isNotEmpty);
    });

    test('nothing can start it now', () {
      final read = scenario(
        'app_lesson_conversation_ai',
        start: const {'mode': null, 'reason': 'daily_limit'},
      );

      expect(read.canStart, isFalse);
      expect(read.kind, TalkKind.ai);
    });

    test('lines that follow each other are all said, and a script may end '
        'with the learner', () {
      final lesson = _data('app_lesson_conversation_scripted');
      Map<String, Object?> line(String speaker, String text) => {
        'speaker': speaker,
        'kind': speaker == 'learner' ? 'repeat' : null,
        'textEn': text,
      };
      final read = ScenarioModel(
        scenarioFromServer({
          ...lesson,
          'content': {
            ...lesson.readMap('content')!,
            'script': [
              line('character', 'One'),
              line('character', 'Two'),
              line('learner', 'Three'),
              line('character', 'Four'),
              line('character', 'Five'),
              line('learner', 'Six'),
            ],
          },
        }),
      ).toEntity();

      expect(read.opening.map((line) => line.english), ['One', 'Two']);
      final [first, last] = read.script.cast<RepeatTurn>();
      expect(first.replies.map((line) => line.english), ['Four', 'Five']);
      expect(last.replies, isEmpty);
    });
  });

  group('the server\'s voices of a scenario (N-39)', () {
    String voice(String lesson, String version, String line) => 'v:$line';

    test('the assistant\'s: what has no sound of its own is said by its '
        'line', () {
      final lesson = _data('app_lesson_conversation_ai');
      final content = lesson.readMap('content')!;
      Map<String, Object?> unrecorded(Object? line) => {
        ...asJsonMap(line),
        'audioMediaId': null,
      };
      final read = ScenarioModel(
        scenarioFromServer(
          {
            ...lesson,
            'content': {
              ...content,
              'openingLine': unrecorded(content['openingLine']),
              'suggestions': [
                for (final line in content.readList('suggestions')!)
                  unrecorded(line),
              ],
            },
          },
          start: const {'mode': 'ai', 'reason': null},
          voiceLine: voice,
        ),
      ).toEntity();

      expect(read.aiVoice, isTrue);
      expect(read.opening.single.audioUrl, 'v:opening');
      expect(read.suggestions.map((line) => line.audioUrl), ['v:s1', 'v:s2']);
      // The team recorded the intro: its own sound plays.
      expect(read.intro.audioUrl, startsWith('http'));
    });

    test('a written one: each line by its id, a choice by its letter, its '
        'answer with -reply; a recorded sound stays', () {
      final lesson = _data('app_lesson_conversation_scripted');
      Map<String, Object?> line(String id, String speaker, String text) => {
        'id': id,
        'speaker': speaker,
        'kind': speaker == 'learner' ? 'repeat' : null,
        'textEn': text,
      };
      final read = ScenarioModel(
        scenarioFromServer({
          ...lesson,
          'content': {
            ...lesson.readMap('content')!,
            'script': [
              line('l1', 'character', 'Hello!'),
              line('l2', 'learner', 'Hi!'),
              line('l3', 'character', 'Fruit?'),
              {
                'id': 'l4',
                'speaker': 'learner',
                'kind': 'choose',
                'choices': [
                  {'textEn': 'A banana.', 'suitable': true},
                  {
                    'textEn': 'A dog.',
                    'suitable': false,
                    'reply': {'textEn': 'No dogs here!'},
                  },
                ],
              },
            ],
          },
        }, voiceLine: voice),
      ).toEntity();

      expect(read.opening.single.audioUrl, 'v:l1');
      final [repeat as RepeatTurn, choose as ChooseTurn] = read.script;
      expect(repeat.sentence.audioUrl, 'v:l2');
      expect(repeat.replies.single.audioUrl, 'v:l3');
      expect(choose.options.map((option) => option.said.audioUrl), [
        'v:l4-a',
        'v:l4-b',
      ]);
      expect(choose.options.last.replies.single.audioUrl, 'v:l4-b-reply');
      // The intro was recorded by the team.
      expect(read.intro.audioUrl, isNot(startsWith('v:')));
    });

    test('without the server\'s voices, nothing changes', () {
      final read = ScenarioModel(
        scenarioFromServer(_data('app_lesson_conversation_ai')),
      ).toEntity();

      expect(read.aiVoice, isFalse);
      expect(
        [read.intro, ...read.opening, ...read.suggestions]
            .map((line) => line.audioUrl)
            .whereType<String>()
            .where((url) => url.startsWith('v:')),
        isEmpty,
      );
    });
  });

  group('an AI conversation, as the dev server answers', () {
    test('a reply: the line, every task done so far, and what is left', () {
      final reply = TalkReplyModel(replyFromServer(turnAnswer())).toEntity();

      expect(reply.line.english, 'Nice to meet you, Rami! Where are you from?');
      expect(reply.line.arabic, 'سعيد بلقائك يا رامي! من أين أنت؟');
      expect(reply.line.audioUrl, isNull);
      expect(reply.tasksDone, {'m1'});
      expect(reply.turnsLeft, 7);
      expect(reply.suggestions, isNull);
      expect(reply.over, isFalse);
      expect(
        TalkReplyModel(
          replyFromServer(turnAnswer(canContinue: false)),
        ).toEntity().over,
        isTrue,
      );
    });

    test('a reply with its voice and its own suggestions (N-39)', () {
      final reply = TalkReplyModel(
        replyFromServer(
          _data('app_conversation_turn_voices'),
          host: (path) => 'https://api.test$path',
        ),
      ).toEntity();

      const turn =
          'https://api.test/api/v1/app/conversations/$demoSession/turns/1';
      expect(reply.line.audioUrl, '$turn/voice');
      expect(reply.suggestions!.map((line) => line.english), [
        'I am from Damascus.',
        'I am from Damascus. And you?',
        'I come from Damascus, but I live here now.',
      ]);
      expect(reply.suggestions!.first.arabic, 'أنا من دمشق.');
      expect(reply.suggestions!.map((line) => line.audioUrl), [
        '$turn/suggestions/1/voice',
        '$turn/suggestions/2/voice',
        null,
      ]);
    });

    test('«ساعدني» comes with the reply; none, or one with no Arabic, is no '
        'hint', () {
      TalkHint? read(Map<String, Object?>? hint) {
        final answer = _data('app_conversation_turn_voices');
        return TalkReplyModel(
          replyFromServer({
            ...answer,
            'turn': {...answer.readMap('turn')!, 'hint': hint},
          }),
        ).toEntity().hint;
      }

      expect(
        TalkReplyModel(
          replyFromServer(_data('app_conversation_turn_voices')),
        ).toEntity().hint,
        const TalkHint(arabic: 'قل من أين أنت.', starter: 'I am from'),
      );
      expect(
        read({'textAr': 'اسأله عن اسمه.', 'starterEn': null}),
        const TalkHint(arabic: 'اسأله عن اسمه.'),
      );
      expect(read({'textAr': ' ', 'starterEn': 'I am'}), isNull);
      expect(read(null), isNull);
      expect(
        TalkReplyModel(replyFromServer(turnAnswer())).toEntity().hint,
        isNull,
      );
    });

    test('the dev server\'s own answer: its hint, and a sentence said', () {
      final reply = TalkReplyModel(
        replyFromServer(_data('app_conversation_turn_hint')),
      ).toEntity();
      expect(
        reply.hint,
        const TalkHint(arabic: 'أخبره من أي مدينة أنت.', starter: 'I’m from'),
      );
      expect(reply.suggestions, hasLength(3));
    });

    test('an empty list of suggestions shows none; no list keeps the '
        'scenario\'s', () {
      final answer = _data('app_conversation_turn_voices');
      final empty = TalkReplyModel(
        replyFromServer({
          ...answer,
          'turn': {...answer.readMap('turn')!, 'suggestions': <Object?>[]},
        }),
      ).toEntity();

      expect(empty.suggestions, isEmpty);
      expect(
        TalkReplyModel(replyFromServer(turnAnswer())).toEntity().suggestions,
        isNull,
      );
    });

    test('the summary\'s corrections, each on the line it came from', () {
      final notes = TalkNotesModel(notesFromServer(sessionAnswer())).toEntity();

      expect(notes.status, NotesStatus.ready);
      final [first, second] = notes.notes;
      expect(first.turn, 0);
      expect(first.said, 'My name Rami');
      expect(first.before, 'My name ');
      expect(first.fix, 'is');
      expect(first.after, ' Rami.');
      expect(first.sentence, 'My name is Rami.');
      expect(first.concept, 'الفعل to be: am وis وare');
      expect(second.turn, 1);
      expect(second.fix, 'are you');
    });

    test('a correction found in no line, with no concept', () {
      final notes = TalkNotesModel(
        notesFromServer(
          sessionAnswer(
            corrections: const [
              {
                'original': 'Not said.',
                'corrected': 'Not quite said.',
                'concept': null,
              },
            ],
          ),
        ),
      ).toEntity();

      expect(notes.notes.single.turn, isNull);
      expect(notes.notes.single.concept, isNull);
    });

    test('no more than three, and none without a summary', () {
      const note = {'original': 'a b', 'corrected': 'a c', 'concept': null};
      final many = TalkNotesModel(
        notesFromServer(
          sessionAnswer(corrections: const [note, note, note, note]),
        ),
      ).toEntity();
      final none = TalkNotesModel(
        notesFromServer({...sessionAnswer(), 'summary': null}),
      ).toEntity();

      expect(many.notes, hasLength(3));
      expect(none.status, NotesStatus.failed);
    });

    test('the corrected part, whatever changed', () {
      (String, String, String) parts(String original, String corrected) {
        final parts = betterParts(original, corrected);
        return (parts['before']!, parts['fix']!, parts['after']!);
      }

      expect(parts('He go home', 'He goes home'), ('He ', 'goes', ' home'));
      // A full stop the learner didn't say isn't underlined.
      expect(parts('My name Rami', 'My name is Rami.'), (
        'My name ',
        'is',
        ' Rami.',
      ));
      expect(parts('go home', 'I go home'), ('', 'I', ' go home'));
      // Words only taken away: the one after them, or the last one.
      expect(parts('I am go home', 'I go home'), ('I ', 'go', ' home'));
      expect(parts('I go home now', 'I go home'), ('I go ', 'home', ''));
      expect(parts('Yes', 'Yes'), ('', 'Yes', ''));
      expect(parts('no no', 'No, thanks.'), ('', 'No, thanks.', ''));
    });
  });
}
