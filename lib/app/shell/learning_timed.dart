import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Counts the time its page is the one in front with the app open, and says
/// each stretch as it ends ([onSpent]): when another page covers it, when
/// the app leaves the screen, when the page goes, and when the learner has
/// left it alone. A sheet over the page is still the page. Less than a
/// second isn't said.
///
/// Left alone: [idleAfter] with no touch stops the count there, unless
/// [busy] says a video or a sound plays or the microphone records; the next
/// touch starts it again.
class LearningTimed extends StatefulWidget {
  const LearningTimed({
    required this.pages,
    required this.onSpent,
    required this.idleAfter,
    required this.child,
    this.busy,
    this.now = DateTime.now,
    super.key,
  });

  /// The router's observer, which says when a page covers this one.
  final RouteObserver<PageRoute<dynamic>> pages;
  final ValueChanged<Duration> onSpent;
  final Duration idleAfter;

  /// A video or a clip is playing, or the microphone is recording.
  final ValueListenable<bool>? busy;
  final DateTime Function() now;
  final Widget child;

  /// Says the stretch now, and counts no more: the page gives way to one
  /// that shows the day the server answers with, which must count it.
  static void end(BuildContext context) =>
      context.findAncestorStateOfType<_LearningTimedState>()?._end();

  @override
  State<LearningTimed> createState() => _LearningTimedState();
}

class _LearningTimedState extends State<LearningTimed> with RouteAware {
  late final AppLifecycleListener _lifecycle;
  PageRoute<dynamic>? _route;
  DateTime? _since;

  /// The last touch, or the last moment something played or recorded.
  DateTime? _active;
  var _covered = false;
  var _away = false;
  var _gone = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _appChanged);
    widget.busy?.addListener(_busyChanged);
    _count();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route == null && route is PageRoute<dynamic>) {
      _route = route;
      widget.pages.subscribe(this, route);
    }
  }

  /// Off the screen, the clock stops; a system sheet over the app
  /// (`inactive`) doesn't stop it.
  void _appChanged(AppLifecycleState state) {
    _away = switch (state) {
      AppLifecycleState.resumed || AppLifecycleState.inactive => false,
      _ => true,
    };
    _away ? _say() : _count();
  }

  @override
  void didPushNext() {
    _covered = true;
    _say();
  }

  @override
  void didPopNext() {
    _covered = false;
    _count();
  }

  /// Said as the page starts to leave, so what is under it hears of the time
  /// in the same turn as its own return.
  @override
  void didPop() => _end();

  void _end() {
    _gone = true;
    _say();
  }

  bool get _busy => widget.busy?.value ?? false;

  void _count() {
    if (_gone || _covered || _away) return;
    final now = widget.now();
    _since ??= now;
    _active = now;
  }

  /// A touch on the page.
  void _touched() => _mark(wasBusy: _busy);

  /// A video, a sound or the microphone started or stopped: until now it
  /// was the other way.
  void _busyChanged() => _mark(wasBusy: !_busy);

  /// Something happened. If the page had been left alone, what counted is
  /// said up to where it stopped, and the count starts again from here.
  void _mark({required bool wasBusy}) {
    if (_since == null) return;
    final now = widget.now();
    if (!wasBusy && _idleSince(now) != null) {
      _say(busy: false);
      _count();
    }
    _active = now;
  }

  /// When the count stopped by itself, if it has by [now].
  DateTime? _idleSince(DateTime now) {
    final end = _active?.add(widget.idleAfter);
    return end == null || !end.isBefore(now) ? null : end;
  }

  /// Says the stretch so far; [busy] is whether something played or
  /// recorded until now, which keeps the whole of it.
  void _say({bool? busy}) {
    final since = _since;
    if (since == null) return;
    _since = null;
    final now = widget.now();
    final end = (busy ?? _busy) ? now : _idleSince(now) ?? now;
    final time = end.difference(since);
    if (time >= const Duration(seconds: 1)) widget.onSpent(time);
  }

  @override
  void dispose() {
    _say();
    widget.busy?.removeListener(_busyChanged);
    widget.pages.unsubscribe(this);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _touched(),
    child: widget.child,
  );
}
