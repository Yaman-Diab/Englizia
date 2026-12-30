import 'dart:async';
import 'dart:math';

import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/clip_player.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/progress/stop_places.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/text/plain_words.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:englizia/features/talk/domain/repositories/talk_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum TalkStage { loading, failed, intro, chat, summary }

enum TalkPhase {
  /// The character's voice plays.
  speaking,

  /// The learner's turn: speak, type, try a suggestion, or in a written
  /// conversation repeat the sentence or choose a reply.
  turn,

  /// What the learner said, to send or say again.
  draft,

  /// «ردّد»: the words heard show for a moment, then the sentence goes.
  heard,

  /// A written conversation's line is sent, and the character answers next.
  sent,

  /// The character thinks.
  thinking,

  /// «لم يصل الرد»: the turn didn't count, and can be sent again.
  failed,

  /// Every task is done, or the turns ran out.
  ended,
}

/// A bubble: the character's line, or what the learner said and how.
final class TalkMessage extends Equatable {
  const TalkMessage.character(this.line) : via = null, closing = false;

  TalkMessage.mine(String text, SaidVia this.via)
    : line = TalkLine(english: text),
      closing = false;

  /// The character's leave, in the app's own words, when the assistant can't
  /// go on (the design's 11.03): its line is the page's to say.
  const TalkMessage.closing()
    : line = const TalkLine(english: ''),
      via = null,
      closing = true;

  final TalkLine line;
  final SaidVia? via;
  final bool closing;

  bool get mine => via != null;

  @override
  List<Object?> get props => [line, via, closing];
}

final class ConversationState extends Equatable {
  const ConversationState({
    this.stage = TalkStage.loading,
    this.failure,
    this.scenario,
    this.starting = false,
    this.startFailure,
    this.messages = const [],
    this.phase = TalkPhase.speaking,
    this.draft = '',
    this.tasksDone = const {},
    this.turnsLeft = 0,
    this.suggestions = const [],
    this.hint,
    this.hintShown = false,
    this.translated = const {},
    this.speaking = false,
    this.turn = 0,
    this.heard,
    this.notes,
    this.resumes = false,
  });

  final TalkStage stage;
  final Failure? failure;
  final Scenario? scenario;

  /// «ابدأ المحادثة» waits for the server.
  final bool starting;

  /// Why the conversation couldn't start, shown once.
  final Failure? startFailure;
  final List<TalkMessage> messages;
  final TalkPhase phase;
  final String draft;
  final Set<String> tasksDone;
  final int turnsLeft;
  final List<TalkLine> suggestions;

  /// «ساعدني» for this turn, when the server gave one.
  final TalkHint? hint;

  /// The learner asked for it this turn.
  final bool hintShown;

  /// The character's bubbles shown with their Arabic, by index.
  final Set<int> translated;

  /// The character's voice plays, so its ring pulses.
  final bool speaking;

  /// The learner's lines answered so far, which is also a written
  /// conversation's turn.
  final int turn;

  /// «ردّد»: which of the sentence's words were heard.
  final List<bool>? heard;

  /// An AI conversation's notes for the summary; null when there are none to
  /// wait for.
  final TalkNotes? notes;

  /// A written conversation left half done carries on: «تابع المحادثة».
  final bool resumes;

  bool get written => scenario?.kind == TalkKind.written;

  bool get allDone =>
      scenario != null && tasksDone.length >= scenario!.tasks.length;

  /// A written conversation's turn now, while there is one.
  ScriptTurn? get scriptTurn {
    final script = scenario?.script ?? const [];
    return written && turn < script.length ? script[turn] : null;
  }

  ConversationState copyWith({
    TalkStage? stage,
    Failure? Function()? failure,
    Scenario? scenario,
    bool? starting,
    Failure? Function()? startFailure,
    List<TalkMessage>? messages,
    TalkPhase? phase,
    String? draft,
    Set<String>? tasksDone,
    int? turnsLeft,
    List<TalkLine>? suggestions,
    TalkHint? Function()? hint,
    bool? hintShown,
    Set<int>? translated,
    bool? speaking,
    int? turn,
    List<bool>? Function()? heard,
    TalkNotes? Function()? notes,
    bool? resumes,
  }) => ConversationState(
    stage: stage ?? this.stage,
    failure: failure != null ? failure() : this.failure,
    scenario: scenario ?? this.scenario,
    starting: starting ?? this.starting,
    startFailure: startFailure != null ? startFailure() : this.startFailure,
    messages: messages ?? this.messages,
    phase: phase ?? this.phase,
    draft: draft ?? this.draft,
    tasksDone: tasksDone ?? this.tasksDone,
    turnsLeft: turnsLeft ?? this.turnsLeft,
    suggestions: suggestions ?? this.suggestions,
    hint: hint != null ? hint() : this.hint,
    hintShown: hintShown ?? this.hintShown,
    translated: translated ?? this.translated,
    speaking: speaking ?? this.speaking,
    turn: turn ?? this.turn,
    heard: heard != null ? heard() : this.heard,
    notes: notes != null ? notes() : this.notes,
    resumes: resumes ?? this.resumes,
  );

  @override
  List<Object?> get props => [
    stage,
    failure,
    scenario,
    starting,
    startFailure,
    messages,
    phase,
    draft,
    tasksDone,
    turnsLeft,
    suggestions,
    hint,
    hintShown,
    translated,
    speaking,
    turn,
    heard,
    notes,
    resumes,
  ];
}

/// A conversation with a character (requirements v3.0 §8.6, designs "Talk" and
/// "Talk Summary"): its intro, then turns until the tasks are done, the turns
/// run out or the learner ends it, then its summary. An AI conversation asks
/// the server for each answer; a written one follows its script on the phone,
/// which keeps its run for the server. Nothing is corrected on the way: the
/// notes come with the conversation's end.
class ConversationCubit extends Cubit<ConversationState> {
  ConversationCubit(
    this._talk,
    ClipPlayer player, {
    required this.scenarioId,
    this.introDelay = const Duration(milliseconds: 400),
    this.heardHold = const Duration(milliseconds: 1600),
    this.replyDelay = const Duration(milliseconds: 700),
    this.notesRetry = const Duration(seconds: 3),
    this.notesTries = 5,
    Random? random,
    StopPlaces? places,
  }) : _places = places,
       _playback = ClipPlayback(player),
       _random = random ?? Random(),
       super(const ConversationState());

  /// What was said in a written conversation left half done.
  final StopPlaces? _places;
  final TalkRepository _talk;
  final ClipPlayback _playback;
  final Random _random;
  final String scenarioId;

  /// The intro plays by itself once the screen is up.
  final Duration introDelay;

  /// ASSUMPTION(design): how long «ردّد»'s words heard stay before the
  /// sentence goes, and the wait before a written conversation's answer.
  final Duration heardHold;
  final Duration replyDelay;

  /// Notes that couldn't be reached are asked for again this often, up to
  /// [notesTries] times; then they come «later».
  final Duration notesRetry;
  final int notesTries;

  String? _conversationId;

  /// The open AI conversation; null in a written one.
  String? get conversationId => _conversationId;

  /// What the learner said in a written conversation, each after its way.
  var _said = <String>[];
  Timer? _introTimer;
  Timer? _scriptTimer;
  Timer? _notesTimer;

  /// What happens when the line playing ends, or is cut short.
  void Function()? _afterLine;

  /// The character's lines after the one playing.
  var _unsaid = const <TalkLine>[];

  /// The server ended the conversation, whatever is left of it.
  var _over = false;

  /// The assistant couldn't go on: the end goes as `ai_unavailable`.
  var _unavailable = false;

  Future<void> start() async {
    emit(state.copyWith(stage: TalkStage.loading, failure: () => null));
    final result = await _talk.getScenario(scenarioId);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(
          state.copyWith(
            stage: TalkStage.intro,
            scenario: value,
            resumes: _resumed(value) != null,
          ),
        );
        _introTimer = Timer(introDelay, playIntro);
      case Err(:final failure):
        emit(state.copyWith(stage: TalkStage.failed, failure: () => failure));
    }
  }

  void playIntro() {
    if (state.stage != TalkStage.intro) return;
    unawaited(_play(state.scenario!.intro.audioUrl));
  }

  /// «ابدأ المحادثة»: an AI conversation counts against today's, then the
  /// character opens with its fixed line. A written one starts on the phone.
  Future<void> begin() async {
    if (state.starting) return;
    _introTimer?.cancel();
    _stopLine();
    final scenario = state.scenario!;
    if (scenario.kind == TalkKind.written) {
      final shuffled = scenario.shuffled(_random);
      _said = [];
      if (_resumed(shuffled) case final resumed?) {
        _said = [...?_kept(scenario)?.lines];
        emit(resumed);
        return;
      }
      return _open(shuffled, scenario.script.length);
    }
    emit(state.copyWith(starting: true, startFailure: () => null));
    final result = await _talk.start(scenario);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        _conversationId = value;
        await _open(scenario, scenario.maxTurns);
      case Err(:final failure):
        emit(state.copyWith(starting: false, startFailure: () => failure));
    }
  }

  static String _placeOf(Scenario scenario) => 'talk/${scenario.id}';

  StopPlace? _kept(Scenario scenario) =>
      _places?.of(_placeOf(scenario), version: scenario.versionId);

  /// A written conversation as it was left, with all that was said; null when
  /// nothing was, or its script no longer has it.
  ConversationState? _resumed(Scenario scenario) {
    final lines = _kept(scenario)?.lines ?? const [];
    if (scenario.kind != TalkKind.written || lines.isEmpty) return null;
    final messages = [
      for (final line in scenario.opening) TalkMessage.character(line),
    ];
    final tasks = <String>{};
    var turn = 0;
    for (final line in lines) {
      final cut = line.indexOf(':');
      final via = cut < 0
          ? null
          : SaidVia.values.asNameMap()[line.substring(0, cut)];
      if (via == null || turn >= scenario.script.length) return null;
      final text = line.substring(cut + 1);
      final asked = messages.where((message) => !message.mine).lastOrNull;
      final List<TalkLine> replies;
      switch (scenario.script[turn]) {
        case RepeatTurn(:final sentence, replies: final next, :final taskId):
          if (sentence.english != text) return null;
          replies = next;
          if (via == SaidVia.mic && taskId != null) tasks.add(taskId);
          turn++;
        case ChooseTurn(:final options):
          final option = options
              .where((option) => option.said.english == text)
              .firstOrNull;
          if (option == null) return null;
          replies = [
            ...option.replies,
            if (!option.suitable && asked != null) asked.line,
          ];
          if (option.taskId case final taskId?) tasks.add(taskId);
          if (option.suitable) turn++;
      }
      messages
        ..add(TalkMessage.mine(text, via))
        ..addAll(replies.map(TalkMessage.character));
    }
    final resumed = ConversationState(
      stage: TalkStage.chat,
      scenario: scenario,
      messages: messages,
      tasksDone: tasks,
      turn: turn,
      turnsLeft: scenario.script.length - turn,
      suggestions: scenario.suggestions,
    );
    return resumed.copyWith(
      phase: resumed.allDone || resumed.turnsLeft <= 0
          ? TalkPhase.ended
          : TalkPhase.turn,
    );
  }

  Future<void> _open(Scenario scenario, int turns) {
    _over = false;
    _unavailable = false;
    emit(
      ConversationState(
        stage: TalkStage.chat,
        scenario: scenario,
        turnsLeft: turns,
        suggestions: scenario.suggestions,
      ),
    );
    return _say(scenario.opening);
  }

  /// What the microphone understood: a draft to read before sending, or in a
  /// written conversation the sentence's words heard.
  void heard(String text) {
    if (state.phase != TalkPhase.turn || text.trim().isEmpty) return;
    if (state.scriptTurn case RepeatTurn(
      :final sentence,
      :final replies,
      :final taskId,
    )) {
      emit(
        state.copyWith(
          phase: TalkPhase.heard,
          heard: () => heardWords(sentence.english.split(' '), text),
        ),
      );
      _scriptTimer = Timer(
        heardHold,
        () => _sendScripted(sentence.english, SaidVia.mic, replies, taskId),
      );
      return;
    }
    emit(state.copyWith(phase: TalkPhase.draft, draft: text.trim()));
  }

  /// «تخطَّ الجملة», where the learner can't be heard: the sentence goes as
  /// their line, its task not done, and the conversation goes on (B-42a).
  void skipRepeat() {
    if (state.phase != TalkPhase.turn) return;
    if (state.scriptTurn case RepeatTurn(:final sentence, :final replies)) {
      _sendScripted(sentence.english, SaidVia.choice, replies, null);
    }
  }

  /// «أعد»: the draft goes, and the learner speaks again.
  void redo() {
    if (state.phase != TalkPhase.draft) return;
    emit(state.copyWith(phase: TalkPhase.turn, draft: ''));
  }

  Future<void> sendDraft() async {
    if (state.phase != TalkPhase.draft) return;
    await _send(state.draft, SaidVia.mic);
  }

  /// Sends what the learner typed; false when it isn't their turn.
  bool sendTyped(String text) {
    if (state.phase != TalkPhase.turn || text.trim().isEmpty || state.written) {
      return false;
    }
    unawaited(_send(text.trim(), SaidVia.keyboard));
    return true;
  }

  /// «اختر ردك»: the reply goes, and the character answers it its way. One
  /// that doesn't fit the scene is answered, then the character says its line
  /// again and the learner chooses again (S §8.6).
  void choose(int index) {
    if (state.phase != TalkPhase.turn) return;
    if (state.scriptTurn case ChooseTurn(:final options)) {
      final option = options[index];
      final asked = state.messages.where((message) => !message.mine).lastOrNull;
      _sendScripted(
        option.said.english,
        SaidVia.choice,
        option.suitable
            ? option.replies
            : [...option.replies, if (asked != null) asked.line],
        option.taskId,
        again: !option.suitable,
      );
    }
  }

  void _sendScripted(
    String text,
    SaidVia via,
    List<TalkLine> replies,
    String? taskId, {
    bool again = false,
  }) {
    if (isClosed) return;
    final scenario = state.scenario!;
    _said.add('${via.name}:$text');
    unawaited(
      _places?.keep(
        _placeOf(scenario),
        StopPlace(lines: _said),
        version: scenario.versionId,
      ),
    );
    emit(
      state.copyWith(
        messages: [...state.messages, TalkMessage.mine(text, via)],
        phase: TalkPhase.sent,
        heard: () => null,
      ),
    );
    _scriptTimer = Timer(replyDelay, () {
      if (isClosed) return;
      final turn = state.turn + (again ? 0 : 1);
      emit(
        state.copyWith(
          tasksDone: {...state.tasksDone, ?taskId},
          turn: turn,
          turnsLeft: state.scenario!.script.length - turn,
          phase: TalkPhase.speaking,
        ),
      );
      unawaited(_say(replies));
    });
  }

  Future<void> _send(String text, SaidVia via) async {
    emit(
      state.copyWith(
        messages: [...state.messages, TalkMessage.mine(text, via)],
        phase: TalkPhase.thinking,
        draft: '',
      ),
    );
    await _ask();
  }

  /// «أعد الإرسال»: the same line again, with the same turn, so nothing is
  /// counted twice.
  Future<void> retry() async {
    if (state.phase != TalkPhase.failed) return;
    emit(state.copyWith(phase: TalkPhase.thinking));
    await _ask();
  }

  /// A line that got no reply waits for «أعد الإرسال», however often it fails;
  /// «إنهاء المحادثة» keeps what was done. Only the assistant stopped ends it,
  /// with the character's leave.
  Future<void> _ask() async {
    final mine = state.messages.lastWhere((message) => message.mine);
    final result = await _talk.say(
      _conversationId!,
      turn: state.turn,
      text: mine.line.english,
      via: mine.via!,
    );
    if (isClosed) return;
    switch (result) {
      case Ok(:final value?):
        _over = value.over;
        emit(
          state.copyWith(
            tasksDone: value.tasksDone,
            turnsLeft: value.turnsLeft,
            suggestions: value.suggestions,
            hint: () => value.hint,
            hintShown: false,
            turn: state.turn + 1,
            phase: TalkPhase.speaking,
          ),
        );
        await _say([value.line]);
      // It can't go on: what was done so far stays.
      case Ok() when _talk.assistantStopped(_conversationId!):
        _takeLeave();
      case Ok():
        emit(state.copyWith(phase: TalkPhase.ended));
      case Err():
        emit(state.copyWith(phase: TalkPhase.failed));
    }
  }

  void _takeLeave() {
    _unavailable = true;
    emit(
      state.copyWith(
        messages: [...state.messages, const TalkMessage.closing()],
        phase: TalkPhase.ended,
      ),
    );
  }

  /// «ساعدني» opens the nudge, and folds it again.
  void toggleHint() {
    if (state.hint == null) return;
    emit(state.copyWith(hintShown: !state.hintShown));
  }

  void toggleTranslation(int index) {
    final translated = {...state.translated};
    if (!translated.remove(index)) translated.add(index);
    emit(state.copyWith(translated: translated));
  }

  /// A character's line again, cutting short whatever plays.
  Future<void> replay(int index) =>
      _play(state.messages[index].line.audioUrl, character: true);

  /// A suggestion, a written reply or a sentence to repeat: only heard.
  Future<void> playLine(TalkLine line) => _play(line.audioUrl);

  /// Nothing sounds while the microphone is open: it would be heard as the
  /// learner's.
  void quiet() => _stopLine();

  /// The better way to say a line.
  Future<void> playBetter(BetterSaying better) => _play(better.audioUrl);

  /// «أنهِ الآن», or «الملخص» once it has ended: a written conversation's run
  /// is kept for the server, and an AI one ends there, which brings its notes.
  void finish() {
    if (state.stage != TalkStage.chat) return;
    _scriptTimer?.cancel();
    _stopLine();
    final said = state.messages.any((message) => message.mine);
    if (state.written) unawaited(_places?.forget(_placeOf(state.scenario!)));
    if (state.written && said) {
      unawaited(_talk.addRun(state.scenario!, tasksDone: state.tasksDone));
    }
    final waitForNotes = !state.written && said;
    emit(
      state.copyWith(
        stage: TalkStage.summary,
        notes: () =>
            waitForNotes ? const TalkNotes(status: NotesStatus.pending) : null,
      ),
    );
    if (_conversationId case final id?) unawaited(_end(id, 1));
  }

  /// Nothing said leaves no notes to show, and no reason to try again.
  Future<void> _end(String conversationId, int attempt) async {
    final result = await _talk.finish(
      conversationId,
      unavailable: _unavailable,
    );
    if (isClosed || state.notes == null || conversationId != _conversationId) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(notes: () => value));
      case Err() when attempt < notesTries:
        _notesTimer = Timer(
          notesRetry,
          () => _end(conversationId, attempt + 1),
        );
      case Err():
        emit(
          state.copyWith(
            notes: () => const TalkNotes(status: NotesStatus.failed),
          ),
        );
    }
  }

  /// «أعد المحاولة»: an AI conversation goes back to its intro, as it counts
  /// against the day's; a written one starts again at once.
  Future<void> restart() async {
    _notesTimer?.cancel();
    _stopLine();
    _conversationId = null;
    final scenario = state.scenario!;
    emit(ConversationState(stage: TalkStage.intro, scenario: scenario));
    if (scenario.kind == TalkKind.written) await begin();
  }

  /// The character's [lines], each after the one before it, then the
  /// learner's turn.
  Future<void> _say(List<TalkLine> lines) async {
    if (lines.isEmpty) return _afterCharacter();
    emit(
      state.copyWith(
        messages: [...state.messages, TalkMessage.character(lines.first)],
      ),
    );
    _unsaid = lines.sublist(1);
    await _play(lines.first.audioUrl, character: true, after: _afterCharacter);
  }

  /// Cut short, what the character had left to say shows at once.
  void _afterCharacter() {
    final unsaid = _unsaid;
    _unsaid = const [];
    if (isClosed || state.phase != TalkPhase.speaking) return;
    final over = _over || state.allDone || state.turnsLeft <= 0;
    emit(
      state.copyWith(
        messages: [
          ...state.messages,
          for (final line in unsaid) TalkMessage.character(line),
        ],
        phase: over ? TalkPhase.ended : TalkPhase.turn,
      ),
    );
  }

  /// One line at a time: a new one cuts the last short, and what was to follow
  /// that one happens at once. A voice that fails leaves the text alone.
  Future<void> _play(
    String? url, {
    bool character = false,
    void Function()? after,
  }) async {
    _stopLine();
    _afterLine = after;
    if (url == null) return _lineEnded();
    if (character) emit(state.copyWith(speaking: true));
    final outcome = await _playback.start(url, onEnd: _lineEnded);
    if (outcome is ClipUnavailable) _lineEnded();
  }

  void _lineEnded() {
    if (_unsaid.isEmpty) return _stopLine();
    _afterLine = null;
    unawaited(_say(_unsaid));
  }

  void _stopLine() {
    _playback.stop();
    if (!isClosed && state.speaking) emit(state.copyWith(speaking: false));
    final after = _afterLine;
    _afterLine = null;
    after?.call();
  }

  @override
  Future<void> close() {
    _introTimer?.cancel();
    _scriptTimer?.cancel();
    _notesTimer?.cancel();
    _afterLine = null;
    _playback.stop();
    return super.close();
  }
}
