import 'package:englizia/core/media/screen_awake.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('englizia/screen_awake');
  final sent = <Object?>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    sent.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent.add(call.arguments);
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('stays on until the last to hold it lets go, once each', () {
    final screen = PlatformScreenAwake();
    final video = screen.hold();
    final cards = screen.hold();
    expect(sent, [true]);

    video();
    video();
    expect(sent, [true]);
    cards();
    expect(sent, [true, false]);

    screen.hold()();
    expect(sent, [true, false, true, false]);
  });

  test('a platform with no channel fails nobody', () async {
    messenger.setMockMethodCallHandler(channel, null);
    PlatformScreenAwake().hold()();
    await Future<void>.delayed(Duration.zero);
  });
}
