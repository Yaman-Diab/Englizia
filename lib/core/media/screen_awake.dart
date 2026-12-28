import 'dart:async';

import 'package:englizia/core/logging/app_logger.dart';

import 'package:flutter/services.dart';

/// Keeps the phone's screen on while something plays that the learner follows
/// without touching it.
abstract interface class ScreenAwake {
  /// Keeps it on until the returned function is called. Each one who asks
  /// holds it; the last to let go gives the phone its own time back.
  VoidCallback hold();
}

/// [ScreenAwake] through a small native channel (`MainActivity.kt`,
/// `AppDelegate.swift`): no keep-awake package fits the Flutter pin (ADR 15).
/// Never fails its caller: a platform that can't simply goes dark in its time.
final class PlatformScreenAwake implements ScreenAwake {
  PlatformScreenAwake();

  static const _channel = MethodChannel('englizia/screen_awake');

  var _holds = 0;

  @override
  VoidCallback hold() {
    if (_holds++ == 0) _set(true);
    var released = false;
    return () {
      if (released) return;
      released = true;
      if (--_holds == 0) _set(false);
    };
  }

  void _set(bool on) => unawaited(
    _channel.invokeMethod<void>('set', on).catchError((Object error) {
      AppLogger.error(error, StackTrace.current, 'Keeping the screen on');
    }),
  );
}
