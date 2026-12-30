import 'dart:async';
import 'dart:convert';

import 'package:englizia/core/audio/speech_listener.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';

const _channel = MethodChannel('plugin.csdcorp.com/speech_to_text');

/// The phone's side of the package: what it was asked, and what it says.
class _Phone {
  _Phone(this._messenger) {
    _messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      if (call.method == 'listen') tell('notifyStatus', 'listening');
      return true;
    });
  }

  final TestDefaultBinaryMessenger _messenger;
  final calls = <String>[];

  void tell(String method, Object argument) => _messenger.handlePlatformMessage(
    _channel.name,
    _channel.codec.encodeMethodCall(MethodCall(method, argument)),
    (_) {},
  );

  void words(String words, {bool last = false}) => tell(
    'textRecognition',
    jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': .9},
      ],
      'resultType': last ? 2 : 0,
    }),
  );

  void level(double rms) => tell('soundLevelChange', rms);

  void error(String name) =>
      tell('notifyError', jsonEncode({'errorMsg': name, 'permanent': true}));
}

void main() {
  late _Phone phone;
  late DeviceSpeechListener listener;
  String? heard;
  late bool done;
  late int ended;

  Future<void> start(WidgetTester tester) async {
    phone = _Phone(tester.binding.defaultBinaryMessenger);
    listener = DeviceSpeechListener(SpeechToText.withMethodChannel());
    heard = null;
    done = false;
    ended = 0;
    unawaited(
      listener
          .listen(
            silence: const Duration(seconds: 2),
            limit: const Duration(seconds: 15),
            onLevel: (_) {},
            onEnded: () => ended++,
          )
          .then((words) {
            heard = words;
            done = true;
          }),
    );
    await tester.pump();
    expect(phone.calls, contains('listen'));
  }

  /// The package's own timers run out.
  Future<void> over(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 20));

  testWidgets('late words don\'t end it while the voice goes on', (
    tester,
  ) async {
    await start(tester);
    phone
      ..level(8)
      ..words('she has');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      phone.level(8);
    }
    expect(phone.calls, isNot(contains('stop')));

    phone
      ..words('she has breakfast with her family')
      ..level(-2);
    await tester.pump(const Duration(milliseconds: 2100));
    expect(phone.calls, contains('stop'));
    expect(ended, 1);

    phone.words('She has breakfast with her family.', last: true);
    await tester.pump();
    expect(heard, 'She has breakfast with her family.');
    await over(tester);
  });

  testWidgets('the engine stops by itself: its last words are waited for', (
    tester,
  ) async {
    await start(tester);
    phone
      ..words('she has')
      ..tell('notifyStatus', 'notListening')
      ..tell('notifyStatus', 'doneNoResult');
    await tester.pump(const Duration(milliseconds: 150));
    expect(done, isFalse);

    phone.words('she has breakfast', last: true);
    await tester.pump();
    expect(heard, 'she has breakfast');
    await over(tester);
  });

  testWidgets('the press: what was heard counts when no last words come', (
    tester,
  ) async {
    await start(tester);
    phone.words('she has');
    unawaited(listener.stop());
    await tester.pump(const Duration(seconds: 1));
    expect(done, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(heard, 'she has');
    expect(ended, 1);
    await over(tester);
  });

  testWidgets('in a loud room it ends some time after the last word', (
    tester,
  ) async {
    await start(tester);
    phone.words('she has');
    for (var i = 0; i < 60; i++) {
      phone.level(8);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(phone.calls, contains('stop'));
    await over(tester);
  });

  testWidgets('nothing said is not lost; an engine that failed is', (
    tester,
  ) async {
    await start(tester);
    phone.error('error_no_match');
    await tester.pump();
    expect(heard, '');
    expect(listener.lost, isFalse);
    await over(tester);
    await start(tester);
    phone.error('error_language_unavailable');
    await tester.pump();
    expect(heard, '');
    expect(listener.lost, isTrue);
    await over(tester);
  });
}
