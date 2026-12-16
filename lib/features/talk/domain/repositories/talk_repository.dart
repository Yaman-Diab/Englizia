import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';

abstract interface class TalkRepository {
  /// «تحدّث» as last received, so the tab shows offline.
  TalkHome? get keptHome;

  Future<Result<TalkHome>> getHome();

  /// The scenario of the lesson [id], as it can start now.
  Future<Result<Scenario>> getScenario(String id);

  /// Starts an AI conversation, which counts against today's. Returns its id.
  /// Asking again after a failure is safe: it is the same conversation.
  Future<Result<String>> start(Scenario scenario);

  /// Sends the learner's [turn]-th line. Sending the same turn again after a
  /// failure is safe: it goes with the same id. Null when the conversation
  /// can't go on: the assistant was turned off, or it had ended already.
  Future<Result<TalkReply?>> say(
    String conversationId, {
    required int turn,
    required String text,
    required SaidVia via,
  });

  /// The assistant stopped on the way in [conversationId] (turned off, or out
  /// of its day or month): it can't go on, though nothing had ended it.
  bool assistantStopped(String conversationId);

  /// Ends an AI conversation, or reads one that has ended, with its notes for
  /// the summary; [unavailable] when the assistant couldn't go on. Asking
  /// again after a failure is safe.
  Future<Result<TalkNotes>> finish(
    String conversationId, {
    bool unavailable = false,
  });

  /// Keeps a written conversation's run, with the tasks done in it, until the
  /// server has it.
  Future<void> addRun(Scenario scenario, {required Set<String> tasksDone});

  /// Sends the runs the phone kept. Never fails.
  Future<void> sendPending();
}
