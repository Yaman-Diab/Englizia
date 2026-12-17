import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';

import '../../../helpers/api_fixtures.dart';

/// The demo conversation lesson of the dev server's general track.
const demoTrack = '01a1f24f-ea3e-7693-b3a7-a60061ac9a53';
const demoLesson = '01a25fd7-564a-76a9-b3c5-abcb1fb711b9';
const demoVersion = '01a25fd7-5c70-78b7-a5f1-2565088a2a8f';

/// The AI conversation held on the dev server with a full test account.
const demoSession = '01a28307-72ab-7645-bfd6-bc7f37bbe63a';

Map<String, Object?> _data(String name) =>
    asJsonMap(ApiClient.unwrap(apiFixture(name)));

/// The dev server's answer to that conversation's first turn
/// (`ConversationTurnResultDto`); with [canContinue] false, as when the
/// server ends it.
Map<String, Object?> turnAnswer({bool canContinue = true}) => {
  ..._data('app_conversation_turn'),
  if (!canContinue) 'canContinue': false,
};

/// The same conversation ended by the learner (`ConversationSessionDto`),
/// with [corrections] in place of its own when given.
Map<String, Object?> sessionAnswer({List<Map<String, Object?>>? corrections}) {
  final session = _data('app_conversation_finish');
  if (corrections == null) return session;
  return {
    ...session,
    'summary': {...session.readMap('summary')!, 'corrections': corrections},
  };
}
