import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The app stays upright on every device (ADR 28). A test can't turn a real
/// phone, so it holds what keeps it so.
void main() {
  test('nothing in the app asks for a sideways screen', () {
    final asking = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (file.readAsStringSync().contains('DeviceOrientation.landscape'))
            file.path,
    ];
    expect(asking, isEmpty);
    expect(
      File('lib/main.dart').readAsStringSync(),
      contains('setPreferredOrientations([DeviceOrientation.portraitUp])'),
    );
  });

  test('Android is upright, on Android 16\'s large screens too', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:screenOrientation="portrait"'));
    expect(
      manifest,
      matches(
        RegExp(
          'PROPERTY_COMPAT_ALLOW_RESTRICTED_RESIZABILITY"\\s+'
          'android:value="true"',
        ),
      ),
    );
  });

  test('iPhone and iPad are upright', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('UIInterfaceOrientationPortrait<'));
    expect(plist, isNot(contains('UIInterfaceOrientationLandscape')));
    expect(plist, isNot(contains('UpsideDown')));
    // Without it an iPad app that isn't for every orientation is refused.
    expect(
      plist,
      matches(RegExp(r'<key>UIRequiresFullScreen</key>\s*<true/>')),
    );
  });
}
