part of 'kid_lesson_cubit.dart';

/// The kids' media screens (requirements v3.0 §13.3, design "Kid Media"): a
/// picture story told page by page, a song on its video's clock, a written
/// dialogue answered with pictures and repeated, and «كرّر بعدي». Each ends
/// with a star flying to the bar, as a right answer does.
extension KidMediaSteps on KidLessonCubit {
  /// ASSUMPTION(design): how long a page takes to turn, the wait before the
  /// next page turns by itself, before the character answers a pick, and the
  /// wait after a story's last word.
  static const pageTurn = Duration(milliseconds: 400);
  static const autoTurn = Duration(milliseconds: 800);
  static const replyWait = Duration(milliseconds: 700);
  static const toldTail = Duration(milliseconds: 300);

  KidStoryStep? get _story => switch (state.current) {
    final KidStoryStep step => step,
    _ => null,
  };

  void _setStory(KidStoryView story) => _set(state.copyWith(story: story));

  void _setSong(KidSongView song) => _set(state.copyWith(song: song));

  void _setDialogue(KidDialogueView dialogue) =>
      _set(state.copyWith(dialogue: dialogue));

  /// [url], or its [stretch], then [then], whether it plays or not.
  Future<void> _hear(
    String? url, {
    void Function()? then,
    KidStretch stretch = (from: null, to: null),
  }) async {
    _voice.stop();
    if (url == null) {
      then?.call();
      return;
    }
    final outcome = await _voice.start(
      url,
      onEnd: () => then?.call(),
      from: stretch.from,
      to: stretch.to,
    );
    if (outcome is ClipUnavailable) then?.call();
  }

  /// The page told aloud, each word marked from its timing in the sound. It
  /// is told once both its sound and its last word are over.
  Future<void> narrate() async {
    final story = _story;
    if (story == null || isClosed) return;
    final index = state.story.page;
    final page = story.pages[index];
    var waiting = 2;
    void told() {
      if (isClosed || state.story.page != index || --waiting > 0) return;
      _setStory(state.story.copyWith(word: -1));
      if (state.story.auto) _later(autoTurn, () => turnPage(1));
    }

    void markWords() {
      for (final (i, word) in page.words.indexed) {
        _later(word.start, () {
          if (state.story.page == index) {
            _setStory(state.story.copyWith(word: i));
          }
        });
      }
      final last = page.words.isEmpty ? Duration.zero : page.words.last.start;
      _later(last + toldTail, told);
    }

    final url = page.audioUrl;
    if (url == null) {
      waiting = 1;
      return markWords();
    }
    final outcome = await _voice.start(
      url,
      onEnd: told,
      from: page.stretch.from,
      to: page.stretch.to,
    );
    switch (outcome) {
      case ClipPlaying():
        markWords();
      case ClipUnavailable():
        waiting = 1;
        markWords();
      case ClipCancelled():
        break;
    }
  }

  /// The next page, or the one before; past the last, the story is done.
  void turnPage(int by) {
    final story = _story;
    if (story == null || state.story.turnedFrom != null) return;
    final next = state.story.page + by;
    if (next < 0) return;
    if (next >= story.pages.length) return _win(KidLessonCubit.storyCard);
    _hush();
    _setStory(
      state.story.copyWith(
        page: next,
        word: -1,
        opened: () => null,
        turnedFrom: () => state.story.page,
        forward: by > 0,
      ),
    );
    _later(pageTurn, () {
      _setStory(state.story.copyWith(turnedFrom: () => null));
      unawaited(narrate());
    });
  }

  /// «اقلب الصفحات وحدها».
  void toggleAutoTurn() =>
      _setStory(state.story.copyWith(auto: !state.story.auto));

  /// A marked word, pressed: its card, and its voice.
  void openMarked(KidWord word) {
    _hush();
    _setStory(state.story.copyWith(opened: () => word, word: -1));
    unawaited(_hear(word.audioUrl, stretch: word.stretch));
  }

  void closeMarked() => _setStory(state.story.copyWith(opened: () => null));

  /// The song from its start, at its speed. A song of the server's asks for
  /// its video's address now; one that can't be had ends the song, so the
  /// child goes on.
  Future<void> playSong() async {
    final step = state.current;
    if (step is! KidSongStep) return;
    _hush();
    _setSong(
      state.song.copyWith(
        status: KidVideoStatus.playing,
        line: -1,
        word: -1,
        progress: 0,
      ),
    );
    final url = step.videoUrl ?? await _serverVideo();
    if (isClosed || state.current != step) return;
    if (url == null) {
      _setSong(state.song.copyWith(status: KidVideoStatus.done, progress: 1));
      return;
    }
    final video = state.lesson!.reader?.video;
    if (video != null) {
      _watch ??= WatchKeeper(
        _lessons,
        lessonId: lessonId,
        lessonVersion: state.lesson!.version,
        video: video.video,
        fromServer: video.savedWatch,
      );
    }
    _reported = Duration.zero;
    await _videoChanges?.cancel();
    _videoChanges = _video.changes.listen((shot) => _onSong(shot, step));
    await _video.open(url, speed: state.song.speed);
  }

  /// The lesson's own video, asked of the server in the quality chosen.
  Future<String?> _serverVideo() async {
    final video = state.lesson?.reader?.video?.video;
    if (video == null) return null;
    return _lessons.videoUrl(lessonId, video, _lessons.videoQuality);
  }

  void _onSong(VideoSnapshot shot, KidSongStep step) {
    if (isClosed || state.song.status != KidVideoStatus.playing) return;
    final position = shot.position;
    if (shot.ready && shot.playing && !shot.buffering) {
      _watch?.played(_reported, position, speed: state.song.speed);
    }
    _reported = position;
    var line = -1;
    var word = -1;
    for (final (l, words) in step.lines.indexed) {
      for (final (w, timed) in words.indexed) {
        if (timed.start <= position) {
          line = l;
          word = w;
        }
      }
    }
    final length = shot.duration > Duration.zero
        ? shot.duration
        : step.videoLength;
    final share = length == null || length == Duration.zero
        ? 0.0
        : (position.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0);
    final ended = shot.ended || shot.failed || share >= 1;
    _setSong(
      state.song.copyWith(
        status: ended ? KidVideoStatus.done : KidVideoStatus.playing,
        line: ended ? -1 : line,
        word: ended ? -1 : word,
        progress: ended ? 1 : share,
      ),
    );
    if (ended) {
      unawaited(_watch?.keep(position, send: true));
      unawaited(_stopVideo());
    }
  }

  /// 0.75 or normal speed, at once if it plays.
  Future<void> toggleSongSpeed() async {
    final speed = state.song.speed == KidSongStep.slow
        ? KidSongStep.normal
        : KidSongStep.slow;
    _setSong(state.song.copyWith(speed: speed));
    if (state.song.status == KidVideoStatus.playing) {
      await _video.setSpeed(speed);
    }
  }

  /// The song is over: on to the next screen.
  void songDone() => _win(KidLessonCubit.songNext);

  void _characterSays(KidLine line, {void Function()? then}) {
    _setDialogue(
      state.dialogue.copyWith(
        line: line.text,
        lineAudioUrl: line.audioUrl,
        lines: state.dialogue.lines + 1,
      ),
    );
    unawaited(_hear(line.audioUrl, then: then));
  }

  /// The character's line, heard again.
  Future<void> replayCharacter() => _hear(state.dialogue.lineAudioUrl);

  /// The character's lines in a row, then its [KidDialogueStep.opening];
  /// then pictures to pick, or the line to repeat.
  void _openTalk(KidDialogueStep step, [int said = 0]) {
    if (said < step.before.length) {
      return _characterSays(
        step.before[said],
        then: () => _later(replyWait, () => _openTalk(step, said + 1)),
      );
    }
    _characterSays(
      step.opening,
      then: () {
        if (step.replies.isEmpty && step.echo != null) return _askEcho(step);
        _setDialogue(state.dialogue.copyWith(phase: KidTalkPhase.choose));
      },
    );
  }

  /// «ردّد»: the instruction, then the sentence to say.
  void _askEcho(KidDialogueStep step) {
    _setDialogue(state.dialogue.copyWith(phase: KidTalkPhase.echo));
    _set(state.copyWith(mood: KidMood.welcome));
    unawaited(
      _say(
        step.echoInstructionAudioUrl,
        then: () => unawaited(_hear(_echoOf(step)?.audioUrl)),
      ),
    );
  }

  /// What the child says: the picked reply's sentence, or the step's own.
  KidLine? _echoOf(KidDialogueStep step) => switch (state.dialogue.picked) {
    final picked? => step.replies[picked].echo,
    null => step.echo,
  };

  /// A reply, picked by its picture.
  void pickReply(int index) {
    final step = state.current;
    if (step is! KidDialogueStep ||
        state.dialogue.phase != KidTalkPhase.choose ||
        state.dialogue.refused.contains(index)) {
      return;
    }
    _hush();
    final reply = step.replies[index];
    if (!reply.suitable) {
      // The character says why, and the child picks again.
      unawaited(_sounds.play(AppSound.incorrect));
      _setDialogue(
        state.dialogue.copyWith(
          phase: KidTalkPhase.reply,
          refused: {...state.dialogue.refused, index},
        ),
      );
      _set(state.copyWith(mood: KidMood.encourage));
      void again() {
        _setDialogue(state.dialogue.copyWith(phase: KidTalkPhase.choose));
        _set(state.copyWith(mood: KidMood.welcome));
      }

      final answer = reply.answer;
      if (answer == null) return _later(replyWait, again);
      return _later(replyWait, () => _characterSays(answer, then: again));
    }
    unawaited(_sounds.play(AppSound.correct));
    _setDialogue(
      state.dialogue.copyWith(phase: KidTalkPhase.reply, picked: index),
    );
    _later(replyWait, () {
      _set(state.copyWith(mood: KidMood.happy));
      final answer = reply.answer;
      if (answer == null) return _askEcho(step);
      _characterSays(answer, then: () => _askEcho(step));
    });
  }

  /// The sentence to repeat, heard again.
  Future<void> playEcho() async {
    final step = state.current;
    if (step is! KidDialogueStep) return;
    await _hear(_echoOf(step)?.audioUrl);
  }

  /// The rule's examples, one after the other, each marked as it is said.
  void _sayRule(KidRuleStep step, int line) {
    if (line >= step.lines.length) {
      _set(state.copyWith(ruleLine: -1));
      return;
    }
    _set(state.copyWith(ruleLine: line));
    unawaited(
      _hear(
        step.lines[line].audioUrl,
        then: () => _later(replyWait, () {
          if (state.current == step) _sayRule(step, line + 1);
        }),
      ),
    );
  }

  /// A rule's example, pressed: heard again.
  Future<void> sayRuleLine(int line) async {
    final step = state.current;
    if (step is! KidRuleStep || line >= step.lines.length) return;
    _hush();
    _set(state.copyWith(ruleLine: line));
    await _hear(
      step.lines[line].audioUrl,
      then: () {
        if (state.current == step) _set(state.copyWith(ruleLine: -1));
      },
    );
  }

  /// The model word, heard.
  Future<void> playModel() => switch (state.current) {
    KidSpeakStep(:final word) => _play(
      word.audioUrl,
      stretch: word.stretch,
      question: true,
    ),
    _ => _play(null, question: true),
  };

  /// The child is speaking: the guide listens.
  void listening() {
    _hush();
    switch (state.current) {
      case KidDialogueStep() when state.dialogue.phase == KidTalkPhase.echo:
        _setDialogue(state.dialogue.copyWith(phase: KidTalkPhase.recording));
      case KidSpeakStep() when state.speak == KidSpeakPhase.idle:
        _set(state.copyWith(speak: KidSpeakPhase.recording));
      default:
        return;
    }
    _set(state.copyWith(mood: KidMood.listening));
  }

  /// The child spoke, whatever was heard: the try itself earns the star.
  /// What the phone heard ([transcript]) is only weighed for a question's
  /// sentence, and only its words leave the phone.
  void tried({String transcript = ''}) {
    switch (state.current) {
      case final KidDialogueStep step
          when state.dialogue.phase == KidTalkPhase.recording ||
              state.dialogue.phase == KidTalkPhase.echo:
        unawaited(_sounds.play(AppSound.kidsStar));
        _setDialogue(state.dialogue.copyWith(phase: KidTalkPhase.echoed));
        _set(state.copyWith(mood: KidMood.happy));
        final closing = step.closing;
        if (closing == null) {
          _later(replyWait, () => _win(KidLessonCubit.echoCard));
          return;
        }
        _later(
          replyWait,
          () => _characterSays(
            closing,
            then: () => _win(KidLessonCubit.echoCard),
          ),
        );
      case final KidSpeakStep step when state.speak != KidSpeakPhase.done:
        _set(state.copyWith(speak: KidSpeakPhase.done));
        _keepSaid(step, transcript);
        _win(KidLessonCubit.micButton);
      default:
        break;
    }
  }

  /// A question's sentence, said: once its last one is, heard well enough it
  /// counts for the child; else for nothing, as a phone hears children
  /// poorly and what they say is no one's to judge.
  void _keepSaid(KidSpeakStep step, String transcript) {
    final id = step.questionId;
    final question = state.lesson?.exercises
        .where((exercise) => exercise.id == id)
        .firstOrNull;
    if (id == null || question == null) return;
    final heard = _heard.putIfAbsent(id, () => <int, List<bool>>{});
    heard[step.part] = heardWords(step.word.word.split(' '), transcript);
    if (step.part < step.parts - 1) return;
    final draft = switch (question) {
      RepeatSentenceExercise() => SpeechDraft(heard[step.part]!),
      ShadowingExercise() => ShadowingDraft([
        for (var part = 0; part < step.parts; part++) heard[part] ?? const [],
      ]),
      _ => null,
    };
    _send(
      question,
      draft != null && evaluate(question, draft).correct
          ? draft
          : const SkippedDraft(),
    );
  }
}
