import 'dart:async';

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/clip_player.dart';
import 'package:englizia/core/audio/cloud_speech_consent.dart';
import 'package:englizia/core/audio/device_volume.dart';
import 'package:englizia/core/audio/mic_permission.dart';
import 'package:englizia/core/audio/sound_player.dart';
import 'package:englizia/core/audio/speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/media/screen_awake.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/network/token_refresh_service.dart';
import 'package:englizia/core/notifications/notification_permission.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/token_storage.dart';
import 'package:englizia/core/video/video_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTokenStorage implements TokenStorage {
  FakeTokenStorage([this.tokens]);

  AuthTokens? tokens;
  bool throwOnRead = false;

  /// Whether the phone manages to save what is written.
  bool savesWrites = true;
  int writeCount = 0;
  int clearCount = 0;

  @override
  Future<AuthTokens?> read() async {
    if (throwOnRead) throw StateError('keystore unavailable');
    return tokens;
  }

  @override
  Future<bool> write(AuthTokens tokens) async {
    this.tokens = tokens;
    writeCount++;
    return savesWrites;
  }

  @override
  Future<void> clear() async {
    tokens = null;
    clearCount++;
  }
}

class FakeTokenRefresher implements TokenRefresher {
  FakeTokenRefresher(this._onRefresh);

  final Future<AuthTokens> Function(AuthTokens current) _onRefresh;
  int calls = 0;

  @override
  Future<AuthTokens> refresh(AuthTokens current) {
    calls++;
    return _onRefresh(current);
  }
}

/// Connectivity that tests switch by hand with [online].
class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({bool online = true}) : _online = online;

  bool _online;
  final _changes = StreamController<bool>.broadcast();

  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => _online;

  /// Mobile data when false.
  bool wifi = true;

  @override
  Future<bool> isOnWifi() async => _online && wifi;

  @override
  Stream<bool> get onlineChanges => _changes.stream;

  Future<void> dispose() => _changes.close();
}

/// Answers like the phone would: [request] shows the "prompt" once and then
/// keeps the answer, as both platforms do after a refusal.
class FakeNotificationPermission implements NotificationPermission {
  FakeNotificationPermission({
    this.access = NotificationAccess.denied,
    this.answer = NotificationAccess.granted,
  });

  /// The current state.
  NotificationAccess access;

  /// What the learner taps when the prompt shows.
  NotificationAccess answer;
  var prompts = 0;
  var settingsOpened = 0;
  var _asked = false;

  @override
  Future<NotificationAccess> status() async => access;

  @override
  Future<NotificationAccess> request() async {
    if (!_asked && access == NotificationAccess.denied) {
      _asked = true;
      prompts++;
      access = answer;
    }
    return access;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

/// Counts who keeps the screen on.
class FakeScreenAwake implements ScreenAwake {
  /// How many keep it on now.
  var holds = 0;

  @override
  void Function() hold() {
    holds++;
    return () => holds--;
  }
}

/// A phone whose volume the test turns up and down.
class FakeDeviceVolume implements DeviceVolume {
  FakeDeviceVolume({bool muted = false}) : _muted = muted;

  bool _muted;
  final _changes = StreamController<bool>.broadcast();

  bool get muted => _muted;
  set muted(bool value) {
    _muted = value;
    _changes.add(value);
  }

  @override
  Future<bool> isMuted() async => _muted;

  @override
  Stream<bool> get mutedChanges => _changes.stream;

  Future<void> dispose() => _changes.close();
}

/// Records the sounds asked for; plays nothing.
/// Loads in a given [length], or fails while [fails] holds it.
class FakeClipPlayer implements ClipPlayer {
  FakeClipPlayer({this.length = const Duration(seconds: 4), this.fails = 0});

  final Duration length;
  int fails;
  final loaded = <String>[];

  /// The stretch each clip was asked for, null for a whole file.
  final stretches = <(Duration?, Duration?)?>[];
  var played = 0;
  var stopped = 0;
  double? lastSpeed;

  @override
  Future<Duration?> load(String url, {Duration? from, Duration? to}) async {
    loaded.add(url);
    stretches.add(from == null && to == null ? null : (from, to));
    if (fails > 0) {
      fails--;
      return null;
    }
    return length;
  }

  @override
  Future<void> play({double speed = 1}) async {
    played++;
    lastSpeed = speed;
  }

  @override
  Future<void> stop() async => stopped++;
}

/// Hears what widgets play through `playSound`, for one test.
FakeSoundPlayer hearSounds() {
  final sounds = FakeSoundPlayer();
  sl.registerSingleton<SoundPlayer>(sounds);
  addTearDown(() => sl.unregister<SoundPlayer>());
  return sounds;
}

class FakeSoundPlayer implements SoundPlayer {
  final played = <AppSound>[];

  /// The step each of [played] was asked with.
  final steps = <int>[];

  /// How many [holdQuiet]s are still held.
  var holds = 0;

  @override
  bool kidsMode = false;

  @override
  Future<void> preload() async {}

  @override
  Future<void> play(AppSound sound, {int step = 0}) async {
    played.add(sound);
    steps.add(step);
  }

  @override
  VoidCallback holdQuiet() {
    holds++;
    held.value = true;
    return () {
      holds--;
      held.value = holds > 0;
    };
  }

  @override
  final ValueNotifier<bool> held = ValueNotifier(false);
}

/// Hears what it is told to, when it is told to.
/// Asks for the learner's yes until [answers] has one.
class FakeCloudSpeechConsent implements CloudSpeechConsent {
  /// Whether the cloud would hear a try now.
  var cloud = true;
  final answers = <bool>[];

  @override
  Future<bool> needed(SpeechTarget? target) async =>
      cloud && target != null && !target.kids && answers.isEmpty;

  @override
  Future<void> answer({required bool yes}) async => answers.add(yes);
}

class FakeSpeechListener implements SpeechListener {
  /// What it will have understood; null when the phone can't do this.
  String? says = 'Sara feeds the chickens before school.';
  var heardSoFar = '';
  Completer<String?>? _done;
  void Function(double level)? onLevel;

  /// Says the words so far, while they are said.
  void Function(String words)? onWords;
  void Function()? onEnded;
  var stops = 0;
  var releases = 0;

  /// What each try was of.
  final targets = <SpeechTarget?>[];

  /// A recording of the try, as the cloud's makes.
  @override
  Recording? lastTry;

  @override
  var lost = false;

  bool get listening => _done != null;

  /// The learner stops talking.
  void finish() {
    final done = _done;
    _done = null;
    done?.complete(says);
  }

  @override
  Future<String?> listen({
    required Duration silence,
    required Duration limit,
    required void Function(double level) onLevel,
    SpeechTarget? target,
    void Function(String words)? onWords,
    void Function()? onEnded,
  }) {
    this.onLevel = onLevel;
    this.onWords = onWords;
    this.onEnded = onEnded;
    targets.add(target);
    return (_done = Completer<String?>()).future;
  }

  @override
  Future<void> stop() async {
    stops++;
    finish();
  }

  @override
  Future<void> release() async => releases++;
}

class FakeMicPermission implements MicPermission {
  FakeMicPermission({this.access = MicAccess.granted, this.answer});

  MicAccess access;

  /// What the system prompt ends with.
  MicAccess? answer;
  var requests = 0;
  var settingsOpened = 0;

  @override
  Future<MicAccess> status() async => access;

  @override
  Future<MicAccess> request() async {
    requests++;
    return access = answer ?? MicAccess.granted;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

class FakeVideoEngine implements VideoEngine {
  final _changes = StreamController<VideoSnapshot>.broadcast();
  final opened = <({String url, Duration from, double speed, bool play})>[];
  final seeks = <Duration>[];
  final speeds = <double>[];
  var plays = 0;
  var pauses = 0;
  var disposed = false;

  /// What the player reports.
  void report(VideoSnapshot snapshot) => _changes.add(snapshot);

  @override
  Stream<VideoSnapshot> get changes => _changes.stream;

  @override
  Future<void> open(
    String url, {
    Duration from = Duration.zero,
    double speed = 1,
    bool play = true,
  }) async => opened.add((url: url, from: from, speed: speed, play: play));

  @override
  Future<void> play() async => plays++;

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> seekTo(Duration position) async => seeks.add(position);

  @override
  Future<void> setSpeed(double speed) async => speeds.add(speed);

  @override
  Widget view() => const SizedBox.expand();

  @override
  Future<void> dispose() async {
    disposed = true;
    await _changes.close();
  }
}
