import 'dart:async';

import 'package:flutter/foundation.dart';

/// Runs the route guard again on each event of a stream, as a router's
/// `refreshListenable`: the opening moving on (ADR 19), a lesson's preview
/// opening or closing.
final class StreamRefresh extends ChangeNotifier {
  StreamRefresh(Stream<Object?> changes) {
    _changes = changes.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _changes;

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }
}
