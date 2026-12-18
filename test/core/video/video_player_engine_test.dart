import 'dart:async';

import 'package:englizia/core/video/video_player_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

/// A controller with no platform behind it: it is ready when the test says.
final class _FakeController extends VideoPlayerController {
  _FakeController(super.uri) : super.networkUrl();

  final ready = Completer<void>();
  bool playing = false;
  bool disposed = false;

  @override
  Future<void> initialize() async {
    await ready.future;
    value = value.copyWith(
      isInitialized: true,
      duration: const Duration(minutes: 1),
    );
  }

  @override
  Future<void> play() async => playing = true;

  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> setPlaybackSpeed(double speed) async {}

  @override
  Future<void> dispose() async {
    disposed = true;
    playing = false;
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const screen = MethodChannel('englizia/screen_awake');

  late List<_FakeController> made;
  late VideoPlayerEngine engine;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(screen, (_) async => null);
    made = [];
    engine = VideoPlayerEngine(
      controllerFor: (uri) {
        final controller = _FakeController(uri);
        made.add(controller);
        return controller;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(screen, null);
  });

  test('a video opened while another loads is the only one left', () async {
    final first = engine.open('https://example.com/360.m3u8');
    await pumpEventQueue();
    final second = engine.open('https://example.com/240.m3u8');
    await pumpEventQueue();
    expect(made, hasLength(2));

    made[1].ready.complete();
    await second;
    made[0].ready.complete();
    await first;

    expect(made[0].disposed, isTrue);
    expect(made[0].playing, isFalse);
    expect(made[1].disposed, isFalse);
    expect(made[1].playing, isTrue);
    await engine.dispose();
  });

  test('the video that loaded last still gives way to the newer one', () async {
    final first = engine.open('https://example.com/360.m3u8');
    await pumpEventQueue();
    final second = engine.open('https://example.com/240.m3u8');
    await pumpEventQueue();

    made[0].ready.complete();
    await first;
    made[1].ready.complete();
    await second;

    expect(made[0].disposed, isTrue);
    expect(made[1].playing, isTrue);
    await engine.dispose();
  });

  test('a video still loading when the engine closes never plays', () async {
    final opening = engine.open('https://example.com/360.m3u8');
    await pumpEventQueue();
    await engine.dispose();
    made.single.ready.complete();
    await opening;

    expect(made.single.disposed, isTrue);
    expect(made.single.playing, isFalse);
  });

  test('the next open closes the video that plays', () async {
    final opening = engine.open('https://example.com/360.m3u8');
    await pumpEventQueue();
    made.single.ready.complete();
    await opening;

    final next = engine.open('https://example.com/240.m3u8', play: false);
    await pumpEventQueue();
    made.last.ready.complete();
    await next;

    expect(made.first.disposed, isTrue);
    expect(made.last.playing, isFalse);
    expect(made.last.disposed, isFalse);
    await engine.dispose();
  });
}
