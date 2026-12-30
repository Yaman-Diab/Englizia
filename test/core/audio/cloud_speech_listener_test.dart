import 'dart:async';
import 'dart:typed_data';

import 'package:englizia/core/audio/cloud_speech_listener.dart';
import 'package:englizia/core/audio/live_speech.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/speech_transcriber.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/audio/voice_stream.dart';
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

  /// The sound sent whole, for a conversation whose live words broke.
  final sounds = <(int, SpeechTarget)>[];

  @override
  Future<Transcription> transcribeSound(
    Uint8List pcm,
    SpeechTarget target,
  ) async {
    sounds.add((pcm.length, target));
    return answer;
  }
}

/// 100 ms of a voice, or of a quiet room.
Uint8List _sound({required bool loud}) {
  final samples = Int16List(1600)..fillRange(0, 1600, loud ? 12000 : 3);
  return samples.buffer.asUint8List();
}

class _Voice implements VoiceStream {
  var starts = true;
  StreamController<Uint8List>? _open;

  bool get on => _open != null;

  void hear({required bool loud}) => _open!.add(_sound(loud: loud));

  @override
  Future<Stream<Uint8List>?> start() async =>
      starts ? (_open = StreamController<Uint8List>()).stream : null;

  @override
  Future<void> stop() async {
    unawaited(_open?.close());
    _open = null;
  }
}

class _Live implements LiveSpeech {
  final conversations = <String>[];
  late void Function(String words) onWords;
  late void Function() onEnded;
  late Completer<LiveOutcome> outcome;
  var bytes = 0;
  var soundOver = false;
  var releases = 0;

  @override
  Future<LiveOutcome> hear(
    String conversationId,
    Stream<Uint8List> sound, {
    required Duration silence,
    required void Function(String words) onWords,
    required void Function() onEnded,
  }) {
    conversations.add(conversationId);
    this.onWords = onWords;
    this.onEnded = onEnded;
    soundOver = false;
    sound.listen((pcm) => bytes += pcm.length, onDone: () => soundOver = true);
    return (outcome = Completer<LiveOutcome>()).future;
  }

  @override
  Future<void> release() async => releases++;
}

void main() {
  const target = SpeechTarget.sentence(lessonVersionId: 'v1', itemId: 's2');
  late FakeSpeechListener device;
  late _Recorder recorder;
  late _Transcriber transcriber;
  late CloudSpeech settings;
  late bool online;
  late CloudSpeechListener listener;
  late _Live live;
  late _Voice voice;

  setUp(() {
    live = _Live();
    voice = _Voice();
    device = FakeSpeechListener();
    recorder = _Recorder();
    transcriber = _Transcriber();
    settings = const CloudSpeech(on: true);
    online = true;
    listener = CloudSpeechListener(
      device: device,
      recorder: recorder,
      transcriber: transcriber,
      settings: () async => settings,
      online: () async => online,
      live: live,
      voice: voice,
      tail: Duration.zero,
      rest: const Duration(milliseconds: 100),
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

  test('a failure loses that try only, and says so; the phone hears the next '
      'ones, until the cloud has rested', () async {
    transcriber.answer = const NotTranscribed(forNow: false);
    expect(await say(), '');
    expect(listener.lost, isTrue);

    transcriber.answer = const Transcribed('again');
    expect(await say(), device.says);
    expect(listener.lost, isFalse);
    expect(await say(), device.says);

    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(await say(), 'again');
  });

  test('without a connection the phone hears it, and no try is lost', () async {
    online = false;
    expect(await say(), device.says);
    expect(await say(), device.says);
    expect(transcriber.sent, isEmpty);

    online = true;
    expect(await say(), 'Sara feeds the chickens.');
  });

  test('silence is not a lost try, and the phone\'s own failure is', () async {
    transcriber.answer = const Transcribed('');
    expect(await say(), '');
    expect(listener.lost, isFalse);

    online = false;
    device
      ..says = ''
      ..lost = true;
    expect(await say(), '');
    expect(listener.lost, isTrue);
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

  group('a conversation (N-39)', () {
    const talk = SpeechTarget.conversation('c1');
    late List<String> words;
    var ended = 0;

    setUp(() {
      words = [];
      ended = 0;
      settings = const CloudSpeech(on: true, conversations: true, live: true);
    });

    Future<String?> listen({
      Duration silence = const Duration(milliseconds: 20),
    }) => listener.listen(
      silence: silence,
      limit: const Duration(seconds: 10),
      onLevel: (_) {},
      target: talk,
      onWords: words.add,
      onEnded: () => ended++,
    );

    test('the words come while they are said; the server hears the end, and '
        'its last words are the sentence', () async {
      final heard = listen();
      await pumpEventQueue();
      voice.hear(loud: true);
      live
        ..onWords('My name')
        ..onWords('My name is Rami');
      await pumpEventQueue();
      expect(words, ['My name', 'My name is Rami']);
      expect(live.bytes, 3200);
      expect(voice.on, isTrue);

      live.onEnded();
      await pumpEventQueue();
      expect(voice.on, isFalse);
      expect(ended, 1);
      live.outcome.complete(const LiveHeard('My name is Rami.'));

      expect(await heard, 'My name is Rami.');
      expect(transcriber.sounds, isEmpty);
      expect(listener.lastTry, isNull);
    });

    test('the press ends the sound, and waits for the last words', () async {
      final heard = listen(silence: const Duration(seconds: 5));
      await pumpEventQueue();
      voice.hear(loud: true);
      await listener.stop();
      await pumpEventQueue();
      expect(live.soundOver, isTrue);

      live.outcome.complete(const LiveHeard('One.'));
      expect(await heard, 'One.');
    });

    test('broken in the middle: the learner goes on, and the whole sound is '
        'sent once', () async {
      transcriber.answer = const Transcribed('I want the big red one.');
      final heard = listen();
      await pumpEventQueue();
      voice.hear(loud: true);
      await pumpEventQueue();
      live.outcome.complete(const LiveLost('I want'));
      await pumpEventQueue();
      expect(voice.on, isTrue);
      voice
        ..hear(loud: true)
        ..hear(loud: false);

      expect(await heard, 'I want the big red one.');
      expect(transcriber.sounds, [(9600, talk)]);
    });

    test('broken, and the sound can\'t be sent either: the words so far '
        'stay', () async {
      transcriber.answer = const NotTranscribed(forNow: false);
      final heard = listen();
      await pumpEventQueue();
      voice.hear(loud: true);
      live.outcome.complete(const LiveLost('I want'));
      await pumpEventQueue();
      voice.hear(loud: false);

      expect(await heard, 'I want');
    });

    test(
      'refused for good: the phone hears this sentence and the rest',
      () async {
        final heard = listen();
        await pumpEventQueue();
        live.outcome.complete(const LiveRefused('speech.daily_limit'));
        await pumpEventQueue();
        expect(voice.on, isFalse);
        expect(device.targets, hasLength(1));
        device.onWords!('Sara');
        device.finish();
        expect(await heard, device.says);
        expect(words, ['Sara']);

        final next = listen();
        await pumpEventQueue();
        device.finish();
        await next;
        expect(live.conversations, hasLength(1));
      },
    );

    test('no live words here: this sentence is sent whole, the next is '
        'recorded and its file deleted', () async {
      final heard = listen();
      await pumpEventQueue();
      live.outcome.complete(const LiveRefused('speech.live_off'));
      await pumpEventQueue();
      voice
        ..hear(loud: true)
        ..hear(loud: false);
      expect(await heard, 'Sara feeds the chickens.');
      expect(transcriber.sounds, hasLength(1));

      final next = listen();
      await pumpEventQueue();
      recorder.onLevel!(.8);
      recorder.onLevel!(.05);
      expect(await next, 'Sara feeds the chickens.');
      expect(live.conversations, hasLength(1));
      expect(transcriber.sent.single.$2, talk);
      expect(recorder.deleted, hasLength(1));
      expect(listener.lastTry, isNull);
    });

    test('nothing said and the line broke: nothing goes', () async {
      final heard = listen();
      await pumpEventQueue();
      live.outcome.complete(const LiveLost(''));
      voice.hear(loud: false);
      await pumpEventQueue();
      await listener.stop();

      expect(await heard, '');
      expect(transcriber.sounds, isEmpty);
    });

    test('today\'s time used up by this sentence: the phone next', () async {
      final heard = listen();
      await pumpEventQueue();
      live.outcome.complete(const LiveHeard('Hi.', secondsLeft: 0));
      expect(await heard, 'Hi.');

      final next = listen();
      await pumpEventQueue();
      device.finish();
      expect(await next, device.says);
    });

    test('a server without N-39, or a microphone that can\'t stream: the '
        'phone', () async {
      settings = const CloudSpeech(on: true);
      var heard = listen();
      await pumpEventQueue();
      device.finish();
      expect(await heard, device.says);

      settings = const CloudSpeech(on: true, conversations: true, live: true);
      voice.starts = false;
      heard = listen();
      await pumpEventQueue();
      device.finish();
      expect(await heard, device.says);
      expect(live.conversations, isEmpty);
    });

    test('the screen closed in the middle: the connection and the microphone '
        'close, and the sound goes nowhere', () async {
      final heard = listen(silence: const Duration(seconds: 5));
      await pumpEventQueue();
      voice.hear(loud: true);
      await pumpEventQueue();
      await listener.release();
      expect(live.releases, 1);
      live.outcome.complete(const LiveLost('I want'));

      expect(await heard, '');
      expect(voice.on, isFalse);
      expect(transcriber.sounds, isEmpty);
    });
  });
}
