/// The demo conversation lesson of the dev server's general track.
const demoTrack = '01a1f24f-ea3e-7693-b3a7-a60061ac9a53';
const demoLesson = '01a25fd7-564a-76a9-b3c5-abcb1fb711b9';
const demoVersion = '01a25fd7-5c70-78b7-a5f1-2565088a2a8f';

/// An AI conversation's answer to a turn (`ConversationTurnResultDto`).
///
/// ASSUMPTION(api): built from docs/api/openapi.json, as the next: the dev
/// server has the assistant off, so no real one was seen.
Map<String, Object?> turnAnswer({bool canContinue = true}) => {
  'turn': {
    'no': 1,
    'text': 'My name is Rami.',
    'spoken': true,
    'reply': 'Nice to meet you, Rami!',
    'replyAr': 'سُررت بلقائك يا رامي!',
    'missionsDone': ['m1'],
  },
  'missions': [
    {'id': 'm1', 'done': true},
    {'id': 'm2', 'done': false},
  ],
  'turnsLeft': 7,
  'canContinue': canContinue,
  'endReason': canContinue ? null : 'character',
  'aiQuota': {'used': 1, 'limit': 3, 'left': 2},
  'summary': null,
};

/// A conversation that has ended (`ConversationSessionDto`).
Map<String, Object?> sessionAnswer({
  List<Map<String, Object?>> corrections = const [],
}) => {
  'id': 's1',
  'clientSessionId': 'c1',
  'lessonId': demoLesson,
  'lessonVersionId': demoVersion,
  'status': 'finished',
  'endReason': 'learner',
  'maxTurns': 8,
  'turnsUsed': 2,
  'turnsLeft': 6,
  'turns': [
    {'no': 1, 'text': 'Hello!', 'spoken': true, 'reply': 'Hi!'},
    {
      'no': 2,
      'text': 'My name Rami. I from Aleppo.',
      'spoken': false,
      'reply': 'Nice!',
    },
  ],
  'summary': {
    'missionsDone': 1,
    'missionCount': 2,
    'corrections': corrections,
    'best': null,
    'xp': 10,
    'today': {
      'localDate': '2026-12-14',
      'learningSeconds': 60,
      'goalMinutes': 10,
      'goalMet': false,
      'xp': 10,
    },
    'streak': {'current': 1, 'longest': 1},
  },
};
