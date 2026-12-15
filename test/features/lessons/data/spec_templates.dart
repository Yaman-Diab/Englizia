/// A lesson of the five templates of the app's 0.5.0, written from the
/// server's document (`docs/api/openapi.json`, 2026-12-14). The dev server's
/// own are `test/fixtures/api/app_lesson_templates_050.json` and
/// `app_lesson_speak_answer.json`.
const translationId = '00000000-0000-7000-8000-000000000001';
const correctionId = '00000000-0000-7000-8000-000000000002';
const dialogueId = '00000000-0000-7000-8000-000000000003';
const readingId = '00000000-0000-7000-8000-000000000004';
const speakId = '00000000-0000-7000-8000-000000000005';

Map<String, Object?> _question(
  String id,
  String template,
  Map<String, Object?> body,
  Map<String, Object?> key, {
  String? hint,
  String? explanation,
}) => {
  'versionId': id,
  'externalId': template,
  'template': template,
  'instructionAr': 'أجب عن السؤال',
  'instructionIsDefault': true,
  'instructionAudioMediaId': null,
  'body': body,
  'answerKey': key,
  'hintAr': hint,
  'explanationAr': explanation,
};

Map<String, Object?> specLesson() => {
  'id': 'les',
  'versionId': '00000000-0000-7000-8000-0000000000aa',
  'versionNo': 2,
  'type': 'grammar_video',
  'titleAr': 'المضارع البسيط',
  'content': null,
  'questions': [
    _question(
      translationId,
      'translation',
      {'sentenceAr': 'أذهب إلى العمل كل يوم.'},
      {
        'answers': ['I go to work every day.', 'Every day I go to work.'],
        'typoTolerance': true,
      },
      hint: 'ابدأ بالفاعل',
    ),
    _question(
      correctionId,
      'error_correction',
      {
        'words': ['She', "don't", 'like', 'coffee.'],
        'options': [
          {'id': 'o1', 'text': "isn't"},
          {'id': 'o2', 'text': "doesn't"},
          {'id': 'o3', 'text': 'not'},
        ],
      },
      {'wordIndex': 1, 'optionId': 'o2'},
    ),
    _question(
      dialogueId,
      'dialogue_completion',
      {
        'character': {'name': 'Lina', 'imageMediaId': 'pic'},
        'lines': [
          {'speaker': 'learner', 'text': 'Hi Lina!'},
          {'speaker': 'character', 'text': 'Are you free on Saturday?'},
          {'speaker': 'learner', 'text': null},
        ],
        'options': [
          {'id': 'a', 'text': 'Yes, I am. Why?'},
          {'id': 'b', 'text': "No, I'm not hungry."},
        ],
      },
      {'optionId': 'a'},
    ),
    _question(
      readingId,
      'reading_comprehension',
      {
        'passage': {
          'titleEn': null,
          'textEn': 'They leave early because the road is long.',
          'audioMediaId': 'sound',
        },
        'items': [
          {
            'prompt': 'When do they leave?',
            'options': [
              {'id': 'r1', 'text': 'Early.'},
              {'id': 'r2', 'text': 'Late.'},
            ],
            'explanationAr': 'يقول النص: early.',
          },
          {
            'prompt': 'Why?',
            'options': [
              {'id': 'r1', 'text': 'The road is short.'},
              {'id': 'r2', 'text': 'The road is long.'},
            ],
            'explanationAr': null,
          },
        ],
      },
      {
        'choices': ['r1', 'r2'],
      },
      explanation: 'راجع النص',
    ),
    _question(
      speakId,
      'speak_answer',
      {
        'promptEn': 'What do you do on Fridays?',
        'promptAudioMediaId': 'sound',
        'allowTyping': false,
      },
      {'modelAnswerEn': 'On Fridays I visit my grandparents.'},
    ),
  ],
  'media': {
    'pic': {'kind': 'image', 'url': 'https://m.example/lina.webp'},
    'sound': {'kind': 'audio', 'url': 'https://m.example/sound.mp3'},
  },
};

/// `SpeakEvaluationDto`.
Map<String, Object?> evaluation(
  String state, {
  String? reason,
  String? note,
  String? better,
}) => {
  'state': state,
  'reason': reason,
  'noteAr': note,
  'betterEn': better,
  'concepts': <Object?>[],
  'gradedAt': null,
};

/// The sync's envelope, and `speak-answers`' too: one shape for both.
Map<String, Object?> syncReply({
  List<Map<String, Object?>> attempts = const [],
  List<Map<String, Object?>> graded = const [],
  String serverTime = '2026-12-14T10:00:00.000Z',
}) => {
  'statusCode': 200,
  'message': null,
  'data': {
    'attempts': attempts,
    'lessons': <Object?>[],
    'units': <Object?>[],
    'levels': <Object?>[],
    'shadowing': <Object?>[],
    'shadowingBests': <Object?>[],
    'positions': <Object?>[],
    'reviews': <Object?>[],
    'concepts': <Object?>[],
    'activity': <Object?>[],
    'conversations': <Object?>[],
    'graded': graded,
    'today': null,
    'streak': null,
    'serverTime': serverTime,
  },
  'error': null,
};

/// `AttemptResultDto`.
Map<String, Object?> attemptResult(
  Object? clientAttemptId, {
  String status = 'accepted',
  bool? correct = true,
  int? xp,
  Map<String, Object?>? evaluation,
  String? error,
}) => {
  'clientAttemptId': clientAttemptId,
  'status': status,
  'attemptId': '00000000-0000-7000-8000-0000000000bb',
  'isCorrect': correct,
  'typo': null,
  'xp': xp,
  'error': error == null ? null : {'code': error, 'message': error},
  'evaluation': evaluation,
};
