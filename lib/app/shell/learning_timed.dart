import 'package:flutter/widgets.dart';

/// Counts the time its page is the one in front with the app open, and says
/// each stretch as it ends ([onSpent]): when another page covers it, when
/// the app leaves the screen, and when the page goes. A sheet over the page
/// is still the page. Less than a second isn't said.
class LearningTimed extends StatefulWidget {
  const LearningTimed({
    required this.pages,
    required this.onSpent,
    required this.child,
    this.now = DateTime.now,
    super.key,
  });

  /// The router's observer, which says when a page covers this one.
  final RouteObserver<PageRoute<dynamic>> pages;
  final ValueChanged<Duration> onSpent;
  final DateTime Function() now;
  final Widget child;

  @override
  State<LearningTimed> createState() => _LearningTimedState();
}

class _LearningTimedState extends State<LearningTimed> with RouteAware {
  late final AppLifecycleListener _lifecycle;
  PageRoute<dynamic>? _route;
  DateTime? _since;
  var _covered = false;
  var _away = false;
  var _gone = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _appChanged);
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
  void didPop() {
    _gone = true;
    _say();
  }

  void _count() {
    if (_gone || _covered || _away) return;
    _since ??= widget.now();
  }

  void _say() {
    final since = _since;
    if (since == null) return;
    _since = null;
    final time = widget.now().difference(since);
    if (time >= const Duration(seconds: 1)) widget.onSpent(time);
  }

  @override
  void dispose() {
    _say();
    widget.pages.unsubscribe(this);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
