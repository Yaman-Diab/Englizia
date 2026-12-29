import 'package:englizia/core/audio/cloud_speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/speech_transcriber.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

class _Recorder implements VoiceRecorder {
  var starts = true;
  void Function(double level)? onLevel;
  final deleted = <Recording>[];
  var count = 0;
  var recording = false;

  @override
  Future<bool> start({required void Function(double level) onLevel}) async {
    if (!starts) return false;
    this.onLevel = onLevel;
    recording = true;
    return true;
  }

  @override
  Future<Recording?> stop() async {
    recording = false;
    return Recording(
      Uri.file('/tmp/try${count++}.m4a'),
      const Duration(seconds: 2),
    );
  }

  @override
  Future<void> delete(Recording recording) async => deleted.add(recording);
}

class _Transcriber implements SpeechTranscriber {
  Transcription answer = const Transcribed('Sara feeds the chickens.');
  final sent = <(Recording, SpeechTarget)>[];

  @override
  Future<Transcription> transcribe(
    Recording recording,
    SpeechTarget target,
  ) async {
    sent.add((recording, target));
    return answer;
  }
}

void main() {
  const target = SpeechTarget.sentence(lessonVersionId: 'v1', itemId: 's2');
  late FakeSpeechListener device;
  late _Recorder recorder;
  late _Transcriber transcriber;
  late CloudSpeech settings;
  late CloudSpeechListener listener;

  setUp(() {
    device = FakeSpeechListener();
    recorder = _Recorder();
    transcriber = _Transcriber();
    settings = const CloudSpeech(on: true);
    listener = CloudSpeechListener(
      device: device,
      recorder: recorder,
      transcriber: transcriber,
      settings: () async => settings,
    );
  });

  /// Listens, then the learner speaks and goes quiet.
  Future<String?> say({
    SpeechTarget? about = target,
    Duration silence = const Duration(milliseconds: 20),
  }) async {
    final heard = listener.listen(
      silence: silence,
      limit: const Duration(seconds: 10),
      onLevel: (_) {},
      target: about,
    );
    await pumpEventQueue();
    if (recorder.recording) {
      recorder.onLevel!(.8);
      recorder.onLevel!(.05);
    } else {
      device.finish();
    }
    return heard;
  }

  test('off, the phone hears it and nothing is recorded', () async {
    settings = const CloudSpeech();

    expect(await say(), device.says);
    expect(transcriber.sent, isEmpty);
    expect(listener.lastTry, isNull);
  });

  test('on, the try is recorded, ends after the silence, goes once to the '
      'cloud with what it is of, and stays for «قارن»', () async {
    expect(await say(), 'Sara feeds the chickens.');

    final (recording, about) = transcriber.sent.single;
    expect(about, target);
    expect(listener.lastTry, recording);
    expect(device.targets, isEmpty);

    // The next try deletes the last one's file first.
    await say();
    expect(recorder.deleted, [recording]);
  });

  test('a child\'s try and a try of nothing in particular never go', () async {
    await say(
      about: const SpeechTarget.sentence(
        lessonVersionId: 'v1',
        itemId: 's2',
        kids: true,
      ),
    );
    await say(about: null);

    expect(transcriber.sent, isEmpty);
    expect(device.targets, hasLength(2));
  });

  test('silence before any word records nothing to keep', () async {
    final heard = listener.listen(
      silence: const Duration(milliseconds: 20),
      limit: const Duration(milliseconds: 50),
      onLevel: (_) {},
      target: target,
    );
    await pumpEventQueue();
    recorder.onLevel!(.05);

    expect(await heard, '');
    expect(transcriber.sent, isEmpty);
    expect(recorder.deleted, hasLength(1));
  });

  test('the press that stops it sends what was said so far', () async {
    final heard = listener.listen(
      silence: const Duration(seconds: 5),
      limit: const Duration(seconds: 10),
      onLevel: (_) {},
      target: target,
    );
    await pumpEventQueue();
    recorder.onLevel!(.8);
    await listener.stop();

    expect(await heard, 'Sara feeds the chickens.');
  });

  test('refused for now, the phone hears the rest of the run', () async {
    transcriber.answer = const NotTranscribed(forNow: true);
    expect(await say(), '');

    transcriber.answer = const Transcribed('again');
    expect(await say(), device.says);
    expect(await say(), device.says);
    expect(transcriber.sent, hasLength(1));
  });

  test('a failure loses that try only; the phone hears the next', () async {
    transcriber.answer = const NotTranscribed(forNow: false);
    expect(await say(), '');

    transcriber.answer = const Transcribed('again');
    expect(await say(), device.says);
    expect(await say(), 'again');
  });

  test('without the fallback, a failure is only not heard', () async {
    settings = const CloudSpeech(on: true, fallbackToDevice: false);
    transcriber.answer = const NotTranscribed(forNow: true);
    expect(await say(), '');

    transcriber.answer = const Transcribed('again');
    expect(await say(), 'again');
  });

  test('the day\'s cloud time used up, the phone hears the rest', () async {
    transcriber.answer = const Transcribed('last', secondsLeft: 0);
    expect(await say(), 'last');
    expect(await say(), device.says);
  });

  test('a recorder that can\'t start leaves it to the phone', () async {
    recorder.starts = false;

    expect(await say(), device.says);
  });
}
