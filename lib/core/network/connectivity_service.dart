import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the phone is connected, for screens that must react when the
/// connection drops or returns (offline banners, actions that need the
/// network). It reports a network interface, not a reachable server: a
/// request can still fail, and `ApiClient` reports that separately.
abstract interface class ConnectivityService {
  Future<bool> isOnline();

  /// On Wi-Fi or a cable: a connection that doesn't spend mobile data.
  Future<bool> isOnWifi();

  /// Emits on every change only.
  Stream<bool> get onlineChanges;
}

/// Follows the phone's connection once for the whole app, and answers from
/// what it last heard. Every ask of the phone, and every listener of its
/// own, is work on the thread that draws: a screen that asked as it opened
/// (home, «تحدّث») dropped frames of its entrance, and heard the connection
/// "change" to what it already was, so it fetched twice.
final class PlusConnectivityService implements ConnectivityService {
  PlusConnectivityService([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  final _changes = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _following;

  /// What the phone last said; null before it has.
  List<ConnectivityResult>? _last;
  Future<List<ConnectivityResult>>? _asking;

  void _follow() =>
      _following ??= _connectivity.onConnectivityChanged.listen((results) {
        final before = _last;
        _last = results;
        // The first word isn't a change, nor is another interface while
        // connected.
        if (before != null && _isOnline(before) != _isOnline(results)) {
          _changes.add(_isOnline(results));
        }
      }, onError: _changes.addError);

  /// The phone is asked once; after that its changes are followed. While it
  /// says there is no connection it is asked again, so a change that was
  /// never told can't keep the app offline.
  Future<List<ConnectivityResult>> _read() async {
    _follow();
    final last = _last;
    if (last != null && _isOnline(last)) return last;
    return _asking ??= _connectivity
        .checkConnectivity()
        .then((results) {
          final before = _last;
          _last = results;
          if (before != null && _isOnline(before) != _isOnline(results)) {
            _changes.add(_isOnline(results));
          }
          return results;
        })
        .whenComplete(() => _asking = null);
  }

  @override
  Future<bool> isOnline() async => _isOnline(await _read());

  @override
  Future<bool> isOnWifi() async => (await _read()).any(
    (r) => r == ConnectivityResult.wifi || r == ConnectivityResult.ethernet,
  );

  @override
  Stream<bool> get onlineChanges {
    _follow();
    return _changes.stream;
  }

  /// The app's own lives as long as the app; a test ends its own.
  Future<void> dispose() async {
    await _following?.cancel();
    _following = null;
    await _changes.close();
  }

  static bool _isOnline(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}
