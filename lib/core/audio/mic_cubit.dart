import 'dart:async';

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/cloud_speech_consent.dart';
import 'package:englizia/core/audio/mic_permission.dart';
import 'package:englizia/core/audio/sound_player.dart';
import 'package:englizia/core/audio/speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum MicPhase {
  idle,
  listening,

  /// Stopped, and the engine is finishing what it heard.
  thinking,

  /// Heard nothing: not an attempt, and ready again at once (S §7.5).
  notHeard,

  /// The phone said no; the settings can change that.
  denied,

  /// Something was understood: `transcript`.
  heard,
}

final class MicState extends Equatable {
  const MicState({
    this.phase = MicPhase.idle,
    this.seconds = 0,
    this.transcript = '',
    this.words = '',
    this.lost = false,
  });

  final MicPhase phase;
  final int seconds;
  final String transcript;

  /// What is heard so far, while it is said, for a try that shows it.
  final String words;

  /// With [MicPhase.notHeard]: the engine or the connection lost the try, not
  /// the learner's voice.
  final bool lost;

  @override
  List<Object?> get props => [phase, seconds, transcript, words, lost];
}

/// One press to start and one to stop (requirements v3.0 §7.5). Its own cubit,
/// shared by the lessons' questions, shadowing and conversation, which have no
/// business with it (ADR 11). The level changes many times a second, so
/// it goes on [levels], never through the state.
class MicCubit extends Cubit<MicState> {
  MicCubit(
    this._listener,
    this._permission, {
    SoundPlayer sounds = const SilentSoundPlayer(),
    CloudSpeechConsent cloudConsent = const NoCloudSpeechConsent(),
  }) : _sounds = sounds,
       _cloudConsent = cloudConsent,
       super(const MicState());

  /// Stops by itself after this much silence, or this long (S §7.5).
  static const _silence = Duration(seconds: 2);
  static const _limit = Duration(seconds: 15);

  final SpeechListener _listener;
  final MicPermission _permission;
  final SoundPlayer _sounds;
  final CloudSpeechConsent _cloudConsent;
  final _levels = StreamController<double>.broadcast();
  Timer? _clock;

  Stream<double> get levels => _levels.stream;

  Future<MicAccess> access() => _permission.status();

  /// The learner must say yes or no before the cloud hears [target]
  /// (privacy policy 3.4); asked once an account.
  Future<bool> needsCloudConsent(SpeechTarget? target) =>
      _cloudConsent.needed(target);

  Future<void> answerCloudConsent({required bool yes}) =>
      _cloudConsent.answer(yes: yes);

  /// Asks the phone, after the learner has read why, and listens if it agrees,
  /// or does [then].
  Future<void> ask({Future<void> Function()? then}) async {
    final access = await _permission.request();
    if (isClosed) return;
    if (access == MicAccess.granted) {
      await (then ?? listen)();
    } else {
      emit(const MicState(phase: MicPhase.denied));
    }
  }

  void showDenied() => emit(const MicState(phase: MicPhase.denied));

  Future<void> openSettings() => _permission.openSettings();

  /// Back from the settings, it may be allowed now.
  Future<void> recheck() async {
    if (state.phase != MicPhase.denied) return;
    if (await _permission.status() == MicAccess.granted && !isClosed) {
      reset();
    }
  }

  /// Stops after [silence] or at [limit]: by default as a sentence to repeat.
  /// [target]: what the try is of, so the cloud may hear it (N-24). With
  /// [showWords] the words so far are in the state while they are said.
  Future<void> listen({
    Duration? silence,
    Duration? limit,
    SpeechTarget? target,
    bool showWords = false,
  }) async {
    if (state.phase == MicPhase.listening || state.phase == MicPhase.thinking) {
      return;
    }
    emit(const MicState(phase: MicPhase.listening));
    // Heard to its end before the engine records, so it isn't recorded;
    // then nothing sounds until it stops.
    await _sounds.play(AppSound.micOn);
    if (isClosed) return;
    if (state.phase != MicPhase.listening) {
      // Stopped before it began: heard nothing, ready again.
      if (state.phase == MicPhase.thinking) {
        emit(const MicState(phase: MicPhase.notHeard));
      }
      return;
    }
    final release = _sounds.holdQuiet();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed && state.phase == MicPhase.listening) {
        emit(
          MicState(
            phase: MicPhase.listening,
            seconds: state.seconds + 1,
            words: state.words,
          ),
        );
      }
    });
    final words = await _listener.listen(
      silence: silence ?? _silence,
      limit: limit ?? _limit,
      onLevel: _levels.add,
      target: target,
      onWords: showWords ? _onWords : null,
      onEnded: _onEnded,
    );
    release();
    unawaited(_sounds.play(AppSound.micOff));
    _clock?.cancel();
    if (isClosed || state.phase == MicPhase.idle) return;
    emit(
      words == null || words.trim().isEmpty
          ? MicState(phase: MicPhase.notHeard, lost: _listener.lost)
          : MicState(phase: MicPhase.heard, transcript: words),
    );
  }

  void _onWords(String words) {
    if (isClosed) return;
    if (state.phase case MicPhase.listening || MicPhase.thinking) {
      emit(MicState(phase: state.phase, seconds: state.seconds, words: words));
    }
  }

  void _onEnded() {
    if (isClosed || state.phase != MicPhase.listening) return;
    _clock?.cancel();
    emit(MicState(phase: MicPhase.thinking, words: state.words));
  }

  /// The last try as recorded, for «قارن»; null when the phone's engine heard
  /// it, which records nothing.
  Recording? get lastTry => _listener.lastTry;

  /// The press that stops it.
  Future<void> stop() async {
    if (state.phase != MicPhase.listening) return;
    _clock?.cancel();
    emit(MicState(phase: MicPhase.thinking, words: state.words));
    await _listener.stop();
  }

  /// A new question or a new try.
  void reset() {
    _clock?.cancel();
    if (state.phase == MicPhase.listening) {
      unawaited(_listener.stop());
    }
    emit(const MicState());
  }

  @override
  Future<void> close() async {
    _clock?.cancel();
    if (state.phase == MicPhase.listening) {
      unawaited(_listener.stop());
    }
    unawaited(_listener.release());
    await _levels.close();
    return super.close();
  }
}
