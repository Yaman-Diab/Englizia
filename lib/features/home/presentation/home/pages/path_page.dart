import 'dart:async';
import 'dart:math' as math;

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot_expression.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/home_moment.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/motion/container_reveal.dart';
import 'package:englizia/features/home/presentation/home/pages/home_flows.dart';
import 'package:englizia/features/home/presentation/home/path/path_motion.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_plan.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/day_header.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/day_notice.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/say_bubble.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/back_to_lesson_button.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/day_lines.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_stop.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_top_bar.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/unit_bar.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/unit_path.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/locked_unit_sheet.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/page_search_sheet.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/units_sheet.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/home_map.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/horizon_flag.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/home_skeleton.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/switch_strip.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A grown learner's «تعلّم» tab (S §6.1, ADR 30): the level as one path,
/// unit under unit. The unit in view keeps its name at the top; the lesson to
/// do now stands out with «تابع» over it, and any stop tells more when
/// tapped. It opens on today's lesson, plays the day's opening once, and on
/// coming back from a lesson shows what changed.
class PathPage extends HomeView {
  const PathPage({
    required super.actions,
    required super.pages,
    super.openNextLesson,
    super.key,
  });

  @override
  State<PathPage> createState() => _PathPageState();
}

class _PathPageState extends State<PathPage>
    with TickerProviderStateMixin, RouteAware, HomeFlows<PathPage> {
  final _scroll = ScrollController();

  /// The motion that plays, and the path's fade while its units change.
  late final AnimationController _clock;
  late final AnimationController _veil;
  final _guideTap = GuideTapController();
  final _unitKeys = <String, GlobalKey>{};
  final _barKey = GlobalKey();
  final _bubbleKey = GlobalKey();
  final _cardKey = GlobalKey();
  final _viewKey = GlobalKey();

  PathMotion? _motion;
  int? _turning;

  /// Drawn instead of the state's home until a finished unit has rested.
  HomeSnapshot? _drawn;
  bool _revealing = false;

  UnitPathPlan? _plan;
  UnitPathGeometry? _geometry;
  int? _open;
  ({int stop, int times})? _found;

  /// The enrollment and level the path last opened on.
  String? _anchoredFor;
  bool _anchoring = false;
  BackDirection? _back;
  bool _backEver = false;

  bool get _busy => _motion != null && _motion != PathMotion.opening;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkBack);
    _clock = AnimationController(vsync: this);
    _veil = AnimationController(vsync: this, value: 1);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _clock.dispose();
    _veil.dispose();
    _guideTap.dispose();
    super.dispose();
  }

  // Motions.

  PathFrame get _frame {
    final motion = _motion;
    final length = _clock.duration;
    if (motion == null || length == null) return PathFrame.still;
    final at = length * _clock.value - (length - motion.length);
    return motion.frameAt(
      at < Duration.zero ? Duration.zero : at,
      lesson: _turning,
    );
  }

  /// Plays [motion] after [delay], then rests on its last frame; [cues] run
  /// at their times. Under reduce motion only the cues do, at once.
  Future<void> _run(
    PathMotion motion, {
    Duration delay = Duration.zero,
    List<({Duration at, VoidCallback run})> cues = const [],
  }) async {
    if (reduceMotion) {
      for (final cue in cues) {
        cue.run();
      }
      return;
    }
    setState(() => _motion = motion);
    final length = delay + motion.length;
    _clock.duration = length;
    var next = 0;
    void tick() {
      while (next < cues.length &&
          length * _clock.value >= delay + cues[next].at) {
        cues[next++].run();
      }
    }

    _clock.addListener(tick);
    try {
      await _clock.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Another motion took over, or home went: it owns the clock now.
    } finally {
      _clock.removeListener(tick);
    }
  }

  void _rest() {
    if (mounted) {
      setState(() {
        _motion = null;
        _turning = null;
      });
    }
  }

  @override
  void playOpening(HomeSnapshot home) => unawaited(_opening());

  Future<void> _opening() async {
    await _run(PathMotion.opening);
    if (!mounted || cubit.isClosed) return;
    if (_motion == PathMotion.opening) _rest();
    cubit.openingPlayed();
  }

  @override
  void playMoment(HomeMoment moment) {
    _open = null;
    unawaited(
      switch (moment) {
        LessonDoneMoment() => _lessonDone(moment),
        UnitDoneMoment() => _unitDone(moment),
      }.whenComplete(() {
        if (!mounted || cubit.isClosed) return;
        _rest();
        cubit.momentPlayed();
        _checkBack();
      }),
    );
  }

  void _filled() => unawaited(AppHaptics.lightImpact());

  void _goal() {
    unawaited(AppHaptics.mediumImpact());
    cubit.cheer(HomeCheer.goal);
  }

  Future<void> _lessonDone(LessonDoneMoment moment) async {
    _turning = moment.lesson;
    await _run(
      PathMotion.lessonDone,
      delay: AppMotion.homeReturnDelay,
      cues: [
        (at: Duration.zero, run: _filled),
        if (moment.goalReached) (at: PathMotion.goalAt, run: _goal),
      ],
    );
    if (mounted) unawaited(_showNow());
  }

  /// The last stop turns done on the day before's path; then, under a fade,
  /// the unit folds behind the learner and the next one is here.
  Future<void> _unitDone(UnitDoneMoment moment) async {
    void cheer() {
      unawaited(AppHaptics.mediumImpact());
      cubit.cheer(moment.levelDone ? HomeCheer.level : HomeCheer.unit);
    }

    if (reduceMotion) {
      cheer();
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) _toAnchor();
      return;
    }
    _drawn = moment.before;
    _turning = moment.before.currentUnit?.currentLesson;
    await _run(
      PathMotion.unitDone,
      delay: AppMotion.homeReturnDelay,
      cues: [(at: Duration.zero, run: cheer)],
    );
    if (!mounted) return;
    await _under(() async {
      setState(() {
        _drawn = null;
        _motion = null;
        _turning = null;
      });
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) _toAnchor();
    });
    if (!mounted || cubit.isClosed) return;
    if (moment.nextUnit != null) cubit.cheer(HomeCheer.island);
    await _run(PathMotion.arrival);
  }

  /// [change] while the path is faded out.
  Future<void> _under(Future<void> Function() change) async {
    try {
      if (!reduceMotion) {
        await _veil
            .animateTo(
              0,
              duration: AppMotion.homeSwitchOut,
              curve: AppMotion.easeIn,
            )
            .orCancel;
      }
      await change();
      if (!mounted) return;
      await _veil
          .animateTo(
            1,
            duration: reduceMotion ? AppMotion.quick : AppMotion.homeSwitchIn,
            curve: AppMotion.out,
          )
          .orCancel;
    } on TickerCanceled {
      // Home is gone.
    }
  }

  @override
  Future<void> switchTrackBy(Future<void> Function() load) => _under(load);

  // Where the path stands.

  static String _anchorKey(HomeSnapshot home) =>
      '${home.enrollment.id}|${home.level.id}';

  @override
  bool standsFor(HomeSnapshot home) => _anchoredFor == _anchorKey(home);

  GlobalKey _keyOf(HomeUnit unit) =>
      _unitKeys.putIfAbsent(unit.id, GlobalKey.new);

  /// Where the path scrolls to put [unit] at the top, its bar over it.
  double? _topOf(HomeUnit? unit) {
    if (unit == null || !_scroll.hasClients) return null;
    final box = _unitKeys[unit.id]?.currentContext?.findRenderObject();
    if (box == null || !box.attached) return null;
    return RenderAbstractViewport.maybeOf(
      box,
    )?.getOffsetToReveal(box, 0).offset;
  }

  /// The path's room under the unit's bar.
  double get _view {
    final bar = _barKey.currentContext?.size?.height ?? 0;
    return _scroll.position.viewportDimension - bar;
  }

  /// Puts [stop] of today's unit near the middle, or the unit's top when the
  /// stop shows from there.
  double? _offsetOf(int? stop) {
    final top = _topOf((_drawn ?? cubit.state.home)?.currentUnit);
    final geometry = _geometry;
    if (top == null || geometry == null || stop == null) return top;
    if (geometry.bottomOf(stop) + AppSpacing.lg <= _view) return top;
    return top + geometry.stops[stop].dy - _view * _middle;
  }

  static const _middle = .45;

  double _kept(double offset) => offset.clamp(
    _scroll.position.minScrollExtent,
    _scroll.position.maxScrollExtent,
  );

  /// Today's lesson where home opens on it; a finished level's end.
  void _toAnchor() {
    if (!_scroll.hasClients) return;
    final offset = cubit.state.home?.currentUnit == null
        ? _scroll.position.maxScrollExtent
        : _offsetOf(_plan?.now);
    if (offset != null) _scroll.jumpTo(_kept(offset));
  }

  Future<void> _scrollTo(double? offset, Duration duration) async {
    if (offset == null || !_scroll.hasClients) return;
    final to = _kept(offset);
    if (reduceMotion) {
      _scroll.jumpTo(to);
      return;
    }
    await _scroll.animateTo(
      to,
      duration: duration,
      curve: AppMotion.homeScrollCurve,
    );
  }

  /// Once per enrollment and level: the path opens on today's lesson, then
  /// the day's opening plays.
  void _scheduleAnchor(HomeSnapshot home) {
    final key = _anchorKey(home);
    if (_anchoredFor == key || _anchoring) return;
    _anchoring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _anchoring = false;
      if (!mounted) return;
      _toAnchor();
      setState(() => _anchoredFor = key);
      _checkBack();
      openIfDue();
    });
  }

  /// The back button: today's lesson over the view, or under it.
  void _checkBack() {
    final home = cubit.state.home;
    if (home == null || !standsFor(home)) return;
    final geometry = _geometry;
    final now = _plan?.now;
    final top = _topOf(home.currentUnit);
    BackDirection? direction;
    if (geometry != null && now != null && top != null && !_busy) {
      final y = top + geometry.stops[now].dy - _scroll.position.pixels;
      if (y < 0) {
        direction = BackDirection.up;
      } else if (y > _view) {
        direction = BackDirection.down;
      }
    }
    if (direction == _back) return;
    setState(() {
      _back = direction;
      _backEver = _backEver || direction != null;
    });
  }

  /// Today's lesson into view, if it isn't.
  Future<void> _showNow() async {
    final geometry = _geometry;
    final now = _plan?.now;
    final top = _topOf(cubit.state.home?.currentUnit);
    if (geometry == null || now == null || top == null) return;
    final from = _scroll.position.pixels - top;
    if (geometry.topOf(now) >= from && geometry.bottomOf(now) <= from + _view) {
      return;
    }
    await _scrollTo(_offsetOf(now), AppMotion.homeBackScroll);
  }

  // Taps.

  void _close() {
    if (_open != null) setState(() => _open = null);
  }

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Opens [lesson], growing out of [from] where it shows. One at a time.
  Future<void> _openLesson(HomeLesson lesson, {GlobalKey? from}) async {
    if (_busy || _revealing) return;
    playSound(AppSound.tap);
    final rect = from == null ? null : _rectOf(from);
    void push() => widget.actions.openLesson(lesson.base, kids: false);
    if (rect == null) {
      push();
    } else {
      _revealing = true;
      try {
        await ContainerReveal.run(context, from: rect, push: push);
      } finally {
        _revealing = false;
      }
    }
    if (mounted) _close();
  }

  /// «تابع»: the review when it comes first, or today's lesson.
  void _go({GlobalKey? from}) {
    final plan = _plan;
    final now = plan?.now;
    if (plan == null || now == null) return;
    final lesson = plan.lessonAt(now);
    if (lesson != null) {
      unawaited(_openLesson(lesson, from: from));
    } else {
      _close();
      widget.actions.openReview();
    }
  }

  /// A stop opens its card, or closes it.
  void _onStop(int i) {
    if (_busy) return;
    unawaited(AppHaptics.selectionClick());
    setState(() => _open = _open == i ? null : i);
    if (_open == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_showCard());
    });
  }

  /// An open card whole over the view's bottom; a tall one keeps its stop.
  Future<void> _showCard() async {
    final card = _rectOf(_cardKey);
    final view = _rectOf(_viewKey);
    if (card == null || view == null) return;
    final under = card.bottom + AppSpacing.lg - view.bottom;
    final room = card.top - PathStop.box - (view.bottom - _view);
    final by = math.min(under, room);
    if (by > 0) await _scrollTo(_scroll.position.pixels + by, AppMotion.medium);
  }

  void _onCardAction(int i) {
    final plan = _plan;
    if (plan == null) return;
    if (i == plan.now) {
      _go(from: _cardKey);
    } else if (plan.lessonAt(i) case final lesson?) {
      unawaited(_openLesson(lesson, from: _cardKey));
    }
  }

  void _onUnit(HomeUnit unit) {
    _close();
    if (unit.status == UnitLessonStatus.locked) {
      unawaited(_preview(unit));
    } else {
      widget.actions.openUnit(unit.id);
    }
  }

  Future<void> _preview(HomeUnit unit) async {
    final current = cubit.state.home?.currentUnit;
    if (current == null) return;
    final action = await showLockedUnitSheet(
      context,
      unit: unit,
      current: current,
    );
    if (!mounted) return;
    switch (action) {
      case LockedSheetAction.goToCurrent:
        await _goToNow();
      case LockedSheetAction.openUnit:
        widget.actions.openUnit(unit.id);
      case null:
        break;
    }
  }

  /// Today's lesson, then a beat on it.
  Future<void> _goToNow() async {
    await _scrollTo(_offsetOf(_plan?.now), AppMotion.homeGoScroll);
    if (_plan?.now case final now? when mounted) _beat(now);
  }

  void _beat(int stop) =>
      setState(() => _found = (stop: stop, times: (_found?.times ?? 0) + 1));

  Future<void> _openUnits() async {
    final home = cubit.state.home;
    if (home == null) return;
    _close();
    final index = await showUnitsSheet(context, home: home);
    if (index == null || !mounted) return;
    final unit = home.units[index];
    if (unit.status == UnitLessonStatus.current) {
      await _goToNow();
    } else {
      _onUnit(unit);
    }
  }

  Future<void> _openPageSearch() async {
    final home = cubit.state.home;
    if (home == null) return;
    _close();
    final hit = await showPageSearchSheet(context, home: home);
    if (hit == null || !mounted) return;
    final plan = _plan;
    if (hit is PageLessonHit && plan != null) {
      final stop = plan.stopOf(hit.lessonIndex);
      await _scrollTo(_offsetOf(stop), AppMotion.homeGoScroll);
      if (mounted) _onStop(stop);
    } else {
      await _scrollTo(
        _topOf(home.units[hit.unitIndex]),
        AppMotion.homeGoScroll,
      );
    }
  }

  void _onState(HomeState state) {
    onHomeState(state);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkBack();
    });
  }

  // The page.

  @override
  Widget build(BuildContext context) => PopScope(
    // Back closes an open card first; only then does it leave.
    canPop: _open == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: ColoredBox(
      color: context.colors.background,
      child: SafeArea(
        bottom: false,
        child: homeBuilder(listener: _onState, (
          context,
          state, {
          required emailReminder,
          required canVerify,
        }) {
          final home = state.home;
          if (home == null) {
            return emptyHome(state, const HomeSkeleton.path());
          }
          return LayoutBuilder(
            builder: (context, box) => _body(
              context,
              state,
              home,
              box.biggest,
              notices: state.notices(emailReminder: emailReminder),
              canVerify: canVerify,
            ),
          );
        }),
      ),
    ),
  );

  Widget _body(
    BuildContext context,
    HomeState state,
    HomeSnapshot home,
    Size size, {
    required HomeNotices notices,
    required bool canVerify,
  }) {
    final drawn = _drawn ?? home;
    final width = size.width - 2 * ContentWidth.marginIn(size.width);
    final plan = _plan = UnitPathPlan.of(state, drawn);
    final geometry = _geometry = plan == null
        ? null
        : CurrentUnitPath.geometryOf(context, plan, width);
    if ((_open ?? -1) >= (plan?.lessons.length ?? 0)) _open = null;
    _scheduleAnchor(home);
    openNextIfAsked(
      plan == null || plan.unit.currentLesson >= plan.unit.lessons.length
          ? null
          : plan.unit.lessons[plan.unit.currentLesson],
      (lesson) => unawaited(_openLesson(lesson, from: _bubbleKey)),
    );
    final strip = stripOf(notices.top, canVerify: canVerify);
    return Stack(
      children: [
        Column(
          children: [
            PathTopBar(
              home: home,
              onTracks: () => unawaited(openTracks()),
              onStreak: () => unawaited(openStreak()),
              onPageSearch: HomeRules.bookRange(home) == null
                  ? null
                  : () => unawaited(_openPageSearch()),
              onLongPress: widget.actions.openDev,
            ),
            SmoothSize(
              child: ConstrainedBox(
                // Large text on a small phone still leaves the path its room.
                constraints: BoxConstraints(maxHeight: size.height * _dayShare),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (strip != null)
                        StripSlot(
                          email: notices.top == HomeTopNotice.email,
                          child: strip,
                        ),
                      _day(state, home, notices),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: FadeTransition(
                opacity: _veil,
                child: Opacity(
                  // Never the level's top for a frame before today's lesson.
                  opacity: standsFor(home) ? 1 : 0,
                  // A tap beside an open card closes it.
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    excludeFromSemantics: true,
                    onTap: _open == null ? null : _close,
                    child: _path(context, state, drawn, plan, geometry, width),
                  ),
                ),
              ),
            ),
          ],
        ),
        SwitchStrip(title: switchTitle),
        if (_backEver)
          PositionedDirectional(
            end: BackToLessonButton.endInset,
            bottom: BackToLessonButton.bottomInset,
            child: BackToLessonButton(
              direction: _back,
              kids: false,
              lessonTitle: plan?.content?.title ?? '',
              reviewFirst: plan?.reviewFirst ?? false,
              arrivedByFlight: false,
              onPressed: () => unawaited(
                _scrollTo(_offsetOf(_plan?.now), AppMotion.homeBackScroll),
              ),
            ),
          ),
      ],
    );
  }

  static const _dayShare = .42;

  /// The day's card, or what today says, then what is due for review.
  Widget _day(HomeState state, HomeSnapshot home, HomeNotices notices) {
    // The path has no other place for a level just finished.
    final slot = DayHeader.slotCard(
      state.copyWith(levelJustDone: false),
      notices,
    );
    final review = home.review;
    final lines = [
      if (slot != HomeCardNotice.none)
        DayNotice(
          slot: slot,
          state: state,
          home: home,
          event: notices.event,
          freezeSounds: widget.actions.celebrateFreeze == null,
          onClose: () {
            if (notices.event case final event?) {
              unawaited(cubit.closeEvent(event.id));
            }
          },
          onLevelCheck: openLevelCheck,
          onPlacement: widget.actions.openPlacement,
          onStartLevel: () => unawaited(startLevel()),
          onChooseLevel: (move) => unawaited(chooseLevel(move: move)),
        )
      else if (DayStatusLine.shows(state))
        DayStatusLine(state: state, home: home),
      if (review != null && HomeRules.reviewBox(home))
        ReviewLine(review: review, onPressed: widget.actions.openReview),
    ];
    return ContentWidth(
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: _side),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final line in lines)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: AppSpacing.sm,
                ),
                child: line,
              ),
          ],
        ),
      ),
    );
  }

  static const _side = 20.0;

  Widget _path(
    BuildContext context,
    HomeState state,
    HomeSnapshot home,
    UnitPathPlan? plan,
    UnitPathGeometry? geometry,
    double width,
  ) {
    final current = home.currentUnitIndex;
    final nextLocked = home.units.indexWhere(
      (unit) => unit.status == UnitLessonStatus.locked,
    );
    final next = home.level.next;
    return RefreshIndicator(
      onRefresh: () => cubit.refresh(byUser: true),
      child: CustomScrollView(
        key: _viewKey,
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: [
          for (final (i, unit) in home.units.indexed)
            if (i == current && plan != null && geometry != null)
              _section(
                bar: UnitBar(
                  key: _barKey,
                  unit: unit,
                  onPressed: () => _onUnit(unit),
                  onUnits: () => unawaited(_openUnits()),
                ),
                unit: unit,
                path: ListenableBuilder(
                  listenable: Listenable.merge([_clock, _guideTap]),
                  builder: (context, _) =>
                      _current(context, state, home, plan, geometry),
                ),
              )
            else if (unit.preview case final preview?
                when unit.status == UnitLessonStatus.locked &&
                    preview.lessons.isNotEmpty)
              _section(
                bar: UnitBar(unit: unit, onPressed: () => _onUnit(unit)),
                unit: unit,
                path: LockedUnitPath(
                  preview: preview,
                  width: width,
                  guide: i == nextLocked,
                  onTap: () => _onUnit(unit),
                ),
              )
            else
              SliverToBoxAdapter(
                key: ValueKey(unit.id),
                child: UnitBar(
                  key: _keyOf(unit),
                  unit: unit,
                  onPressed: () => _onUnit(unit),
                ),
              ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                top: AppSpacing.lg,
                bottom: AppSpacing.xxxl,
              ),
              child: next == null
                  ? null
                  : Center(child: HorizonFlag(text: nextLevelText(home, next))),
            ),
          ),
        ],
      ),
    );
  }

  /// A unit's bar, which stays at the top while its lessons are in view.
  Widget _section({
    required Widget bar,
    required HomeUnit unit,
    required Widget path,
  }) => SliverMainAxisGroup(
    key: ValueKey(unit.id),
    slivers: [
      PinnedHeaderSliver(
        child: ColoredBox(color: context.colors.background, child: bar),
      ),
      SliverToBoxAdapter(
        child: ContentWidth(key: _keyOf(unit), child: path),
      ),
    ],
  );

  Widget _current(
    BuildContext context,
    HomeState state,
    HomeSnapshot home,
    UnitPathPlan plan,
    UnitPathGeometry geometry,
  ) {
    final goal = home.goalMinutes;
    final today = home.todayMinutes;
    final reached = goal > 0 && today >= goal;
    final turning = _turning;
    return CurrentUnitPath(
      plan: plan,
      geometry: geometry,
      before: turning == null || plan.reviewFirst
          ? null
          : CurrentUnitPath.geometryOf(
              context,
              plan,
              geometry.width,
              now: () => plan.stopOf(turning),
            ),
      frame: _frame,
      tone: toneOf(home.enrollment),
      guide: (
        face: reached || _busy
            ? MascotExpression.happy
            : today > 0
            ? MascotExpression.encourage
            : MascotExpression.welcome,
        waving: _guideTap.waving,
        says: _guideTap.say,
        onTap: home.v01
            ? null
            : () => _guideTap.tap(guideSayText(today: today, goal: goal)),
      ),
      emar: HomeRules.bookRange(home) != null,
      offline: state.offline,
      open: _open,
      found: _found,
      bubbleKey: _bubbleKey,
      cardKey: _cardKey,
      onStop: _onStop,
      onGo: () => _go(from: _bubbleKey),
      onAction: _onCardAction,
    );
  }
}
