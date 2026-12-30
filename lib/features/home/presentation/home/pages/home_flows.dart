import 'dart:async';

import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/account/presentation/verify_email/cubit/verify_email_cubit.dart';
import 'package:englizia/features/account/presentation/verify_email/widgets/verify_email_banner.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/home_moment.dart';
import 'package:englizia/features/home/domain/entities/level_end.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/pages/home_page.dart';
import 'package:englizia/features/home/presentation/home/scene/home_scene.dart';
import 'package:englizia/features/home/presentation/home/scene/stage_metrics.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/top_bar.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/connection_strip.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/home_no_data.dart';
import 'package:englizia/features/me/presentation/me/cubit/me_cubit.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One way of drawing the «تعلّم» tab. [HomePage] chooses it.
abstract class HomeView extends StatefulWidget {
  const HomeView({
    required this.actions,
    required this.pages,
    this.openNextLesson,
    super.key,
  });

  final HomeActions actions;

  /// As [HomePage.pages].
  final RouteObserver<PageRoute<dynamic>> pages;

  /// As [HomePage.openNextLesson].
  final Object? openNextLesson;
}

/// What home does however it is drawn: it asks again on a return and on the
/// app's, hands out the day's opening, a return's moment and a level's end
/// one at a time, and opens the sheets its headers and cards lead to.
mixin HomeFlows<T extends HomeView> on State<T>, RouteAware {
  late final HomeCubit cubit = context.read<HomeCubit>();
  late final AppLifecycleListener _lifecycle;

  bool reduceMotion = false;
  bool onTop = true;

  /// The strip «انتقلت إلى …», while it shows.
  String? switchTitle;

  /// The route [HomeView.pages] reports on.
  PageRoute<dynamic>? _route;
  int _momentId = 0;

  /// The last level end the cubit told of, and one still to open once the
  /// return's moment has played.
  int _levelEnds = 0;
  LevelEnd? _levelEnd;
  int _switches = 0;
  Timer? _switchTimer;
  Timer? _failedTimer;
  bool _openingStarted = false;

  /// The [HomeView.openNextLesson] already answered.
  Object? _nextOpened;

  /// Plays a return's moment, then tells the cubit.
  void playMoment(HomeMoment moment);

  /// Plays the day's opening, then tells the cubit.
  void playOpening(HomeSnapshot home);

  /// [home] stands where it opens, so its opening can play.
  bool standsFor(HomeSnapshot home);

  /// Switches the track by [load], under this view's own fade.
  Future<void> switchTrackBy(Future<void> Function() load);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(cubit.refresh()),
    );
    _momentId = cubit.state.momentId;
    _levelEnds = cubit.state.levelEnds;
    _switches = cubit.state.switches;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduceMotion = AppMotion.reduceMotion(context);
    onTop = ModalRoute.isCurrentOf(context) ?? true;
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _route) {
      widget.pages.unsubscribe(this);
      widget.pages.subscribe(this, _route = route);
    }
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    final route = _route;
    if (oldWidget.pages == widget.pages || route == null) return;
    oldWidget.pages.unsubscribe(this);
    widget.pages.subscribe(this, route);
  }

  // A lesson or a unit over home, and back: what it changed shows.

  @override
  void didPushNext() => cubit.left();

  @override
  void didPopNext() => unawaited(cubit.returned());

  @override
  void dispose() {
    widget.pages.unsubscribe(this);
    _switchTimer?.cancel();
    _failedTimer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// The state's reactions every view shares.
  void onHomeState(HomeState state) {
    if (state.refreshFailed) {
      _failedTimer ??= Timer(AppMotion.homeFailedHold, () {
        _failedTimer = null;
        if (mounted) cubit.dismissRefreshFailure();
      });
    } else {
      _failedTimer?.cancel();
      _failedTimer = null;
    }
    if (state.switches != _switches) {
      _switches = state.switches;
      _switchTimer?.cancel();
      setState(() => switchTitle = state.switchedTo);
      _switchTimer = Timer(AppMotion.toastHold, () {
        if (mounted) setState(() => switchTitle = null);
      });
    }
    if (state.momentId != _momentId) {
      _momentId = state.momentId;
      if (state.moment case final moment?) playMoment(moment);
    }
    if (state.levelEnds != _levelEnds) {
      _levelEnds = state.levelEnds;
      _levelEnd = state.levelEnd;
    }
    // After home has shown the unit done, as the design orders.
    if (_levelEnd case final end? when state.moment == null) {
      _levelEnd = null;
      unawaited(_openLevelEnd(end));
    }
    // Once played, a new day re-arms the opening.
    if (state.openingDue) {
      openIfDue();
    } else {
      _openingStarted = false;
    }
    _celebrateFreeze(state);
  }

  /// The day's opening, once home stands where it opens.
  void openIfDue() {
    final state = cubit.state;
    final home = state.home;
    if (!state.openingDue || _openingStarted || home == null) return;
    if (!standsFor(home)) return;
    _openingStarted = true;
    playOpening(home);
  }

  /// Once home stands still: after the day's opening and a return's moment.
  void _celebrateFreeze(HomeState state) {
    final celebrate = widget.actions.celebrateFreeze;
    final home = state.home;
    if (celebrate == null || home == null || !onTop) return;
    if (state.openingDue || state.moment != null || _levelEnd != null) return;
    final event = state.freezeToCelebrate;
    if (event == null) return;
    unawaited(cubit.freezeCelebrated(event.id));
    unawaited(celebrate(event, home));
  }

  /// A tapped reminder's way to the next lesson, once per ask. With none to
  /// do ([lesson] null: locked, done, nothing kept offline) home stays.
  void openNextIfAsked(HomeLesson? lesson, void Function(HomeLesson) open) {
    final asked = widget.openNextLesson;
    if (asked == null || identical(asked, _nextOpened)) return;
    _nextOpened = asked;
    if (lesson == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) open(lesson);
    });
  }

  Future<void> openTracks() async {
    final me = context.read<MeCubit?>();
    if (me == null) return;
    // The sheet follows the cubit, so it opens without waiting for it.
    unawaited(me.openTracks());
    final track = await showTracksSheet(
      context,
      onJoin: widget.actions.joinTrack,
    );
    final home = cubit.state.home;
    if (track == null ||
        !mounted ||
        track.enrollmentId == home?.enrollment.id) {
      return;
    }
    Failure? failure;
    await switchTrackBy(() async {
      failure = await cubit.switchTrack(track);
    });
    final failed = failure;
    if (failed != null && mounted) showFailureSnackBar(context, failed);
  }

  Future<void> openStreak() async {
    final home = cubit.state.home;
    final streak = home?.streak;
    if (home == null || streak == null) return;
    await showStreakSheetOf(
      context,
      streak: streak,
      week: home.week,
      onWeekInMe: widget.actions.openMe,
    );
  }

  void openLevelCheck() {
    final home = cubit.state.home;
    final id = home?.cards.levelCheckLessonId;
    if (home == null) return;
    for (final unit in home.units) {
      for (final lesson in unit.lessons) {
        if (lesson.id == id) {
          widget.actions.openLesson(lesson.base, kids: home.kids);
          return;
        }
      }
    }
    final unit = home.currentUnit;
    if (unit != null) widget.actions.openUnit(unit.id);
  }

  Future<void> chooseLevel({required bool move}) async {
    final failure = await cubit.chooseLevel(move: move);
    if (failure != null && mounted) showFailureSnackBar(context, failure);
  }

  Future<void> _openLevelEnd(LevelEnd end) async {
    cubit.levelEndShown();
    final choice = await widget.actions.openLevelEnd?.call(end);
    if (!mounted) return;
    switch (choice) {
      case LevelEndChoice.nextGrade:
        await startLevel();
      case null:
        break;
    }
  }

  Future<void> startLevel() async {
    final failure = await cubit.startNextLevel();
    if (failure != null && mounted) showFailureSnackBar(context, failure);
  }

  void _retry() {
    _failedTimer?.cancel();
    _failedTimer = null;
    unawaited(cubit.refresh(byUser: true));
  }

  /// The strip under the top bar, or none.
  Widget? stripOf(HomeTopNotice top, {required bool canVerify}) =>
      switch (top) {
        HomeTopNotice.refreshFailed => ConnectionStrip.failed(onRetry: _retry),
        HomeTopNotice.offline => const ConnectionStrip.offline(),
        HomeTopNotice.email when canVerify => const VerifyEmailBanner(),
        _ => null,
      };

  /// Nothing to show yet: [loading]'s shapes, or no data and a retry; the top
  /// bar keeps only its capsule.
  /// [head] takes the top bar's place.
  Widget emptyHome(HomeState state, Widget loading, {Widget? head}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      head ??
          SizedBox(
            height: StageMetrics.topBar,
            child: TopBar(
              trackTitle: state.trackTitle,
              kids: state.kids,
              v01: false,
              emar: false,
              skeleton: true,
              streak: 0,
              atRisk: false,
              stars: null,
              dividerOn: false,
              overrides: HeaderOverrides.none,
              wobble: const AlwaysStoppedAnimation(0),
              onTracks: () => unawaited(openTracks()),
              onStreak: () {},
              onPageSearch: () {},
              onLongPress: widget.actions.openDev,
            ),
          ),
      Expanded(
        child: switch ((state.load, state.failure)) {
          (LoadStatus.failure, final failure?) => HomeNoData(
            failure: failure,
            onRetry: () => unawaited(cubit.refresh()),
          ),
          _ => loading,
        },
      ),
    ],
  );

  /// [builder] with home's state, and whether the account's email still
  /// waits to be confirmed, where the route provides that.
  Widget homeBuilder(
    Widget Function(
      BuildContext context,
      HomeState state, {
      required bool emailReminder,
      required bool canVerify,
    })
    builder, {
    required void Function(HomeState state) listener,
  }) {
    final verify = context.read<VerifyEmailCubit?>();
    Widget page({required bool emailReminder}) =>
        BlocConsumer<HomeCubit, HomeState>(
          listener: (_, state) => listener(state),
          builder: (context, state) => builder(
            context,
            state,
            emailReminder: emailReminder,
            canVerify: verify != null,
          ),
        );
    if (verify == null) return page(emailReminder: false);
    return BlocSelector<VerifyEmailCubit, VerifyEmailState, bool>(
      bloc: verify,
      selector: (state) => state.showsReminder,
      builder: (_, reminder) => page(emailReminder: reminder),
    );
  }
}
