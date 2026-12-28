import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/home_moment.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/geometry/island_layout.dart';
import 'package:englizia/features/home/presentation/home/geometry/map_layout.dart';
import 'package:englizia/features/home/presentation/home/motion/choreographer.dart';
import 'package:englizia/features/home/presentation/home/motion/flight_layer.dart';
import 'package:englizia/features/home/presentation/home/motion/loop_budget.dart';
import 'package:englizia/features/home/presentation/home/motion/pull_guide.dart';
import 'package:englizia/features/home/presentation/home/motion/skip_layer.dart';
import 'package:englizia/features/home/presentation/home/pages/home_flows.dart';
import 'package:englizia/features/home/presentation/home/pages/path_page.dart';
import 'package:englizia/features/home/presentation/home/paint/island_art.dart';
import 'package:englizia/features/home/presentation/home/scene/home_scene.dart';
import 'package:englizia/features/home/presentation/home/scene/map_frame.dart';
import 'package:englizia/features/home/presentation/home/scene/stage_metrics.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/day_header.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/goal_ring.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/say_bubble.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/top_bar.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/back_to_lesson_button.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/bubble_content.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/lesson_bubble.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/locked_unit_sheet.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/page_search_sheet.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/units_sheet.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/home_map.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/home_stage.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/level_header.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/map_scroll_view.dart';
import 'package:englizia/features/home/presentation/home/widgets/stage/stage_controller.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/home_skeleton.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/switch_strip.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';

/// A child's «تعلّم» tab (S §6.1, design "Home Archipelago", ADR 17): the
/// level as an archipelago, one island per unit, today's island open with its
/// stones and the next lesson's bubble, under a day header that folds as the
/// map scrolls. It opens pinned on today's island with the header open,
/// plays the day's opening once, and on coming back from a lesson celebrates
/// what changed.
///
/// It still draws a grown learner's track too, which [PathPage] replaced
/// (STATUS D-184).
class ArchipelagoPage extends HomeView {
  const ArchipelagoPage({
    required super.actions,
    required super.pages,
    super.openNextLesson,
    super.key,
  });

  @override
  State<ArchipelagoPage> createState() => _ArchipelagoPageState();
}

class _ArchipelagoPageState extends State<ArchipelagoPage>
    with TickerProviderStateMixin, RouteAware, HomeFlows<ArchipelagoPage> {
  final _scroll = ScrollController();
  late final _stage = StageController(
    vsync: this,
    reduceMotion: () => reduceMotion,
  );
  late final _flights = FlightLayerController(vsync: this);
  late final HomeChoreographer _choreo;
  final _guideTap = GuideTapController();
  final _mainKey = GlobalKey();
  final _bubbleKey = GlobalKey();
  final _cardGuideKey = GlobalKey();

  /// The map as last built: the day before when a moment arrives.
  HomeMapScene? _scene;

  /// The header: the design's height as last used, and how much taller it
  /// was measured.
  double _formula = 0;
  double _extra = 0;
  double? _topSlot;

  /// The enrollment and level the scroll was last anchored for.
  String? _anchoredFor;
  bool _anchoring = false;

  int? _card;
  int? _toast;
  Timer? _toastTimer;

  BackDirection? _backDir;
  bool _backEver = false;
  bool _arrived = false;
  bool _backShowing = false;
  bool _returning = false;

  bool _collapsed = false;
  bool _hanging = false;
  String? _glinted;

  /// The map's motions, the loops that run and the guide's tap; a flight
  /// starting or landing comes through the choreographer.
  Listenable get _motion =>
      Listenable.merge([_choreo, _choreo.loops, _guideTap]);

  @override
  void initState() {
    super.initState();
    _choreo = HomeChoreographer(
      vsync: this,
      reduceMotion: () => reduceMotion,
      stage: _stage,
      cubit: cubit,
      flights: _flights,
    );
    _stage
      ..attach(_scroll)
      ..collapsedChanged = _onCollapsed
      ..holdSnap = (() => _choreo.busy)
      ..onIdle = _onIdle
      ..addListener(_onStage);
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _choreo.dispose();
    _flights.dispose();
    _stage.dispose();
    _scroll.dispose();
    _guideTap.dispose();
    super.dispose();
  }

  // The state's reactions.

  void _onState(HomeState state) {
    onHomeState(state);
    _budget();
    _checkBack();
  }

  @override
  bool standsFor(HomeSnapshot home) => _anchoredFor == _anchorKey(home);

  @override
  void playOpening(HomeSnapshot home) => unawaited(_choreo.playOpening(home));

  @override
  Future<void> switchTrackBy(Future<void> Function() load) =>
      _choreo.switchTrack(load);

  /// A return's moment, played on the map as it was drawn the day before.
  @override
  void playMoment(HomeMoment moment) {
    final scene = _scene;
    final island = scene?.island;
    if (scene == null || island == null) {
      cubit.momentPlayed();
      return;
    }
    _closeCard();
    unawaited(
      _choreo.playMoment(
        moment,
        layout: island,
        map: scene.map,
        after: () => _scene?.map ?? scene.map,
      ),
    );
  }

  // The stage's reactions.

  void _onStage() {
    final metrics = _stage.metrics;
    final collapsed = metrics.collapsed;
    final hanging = metrics.pull >= AppMotion.homePullGuideAt;
    if (collapsed == _collapsed && hanging == _hanging) return;
    if (collapsed && !_collapsed) _guideTap.clear();
    _collapsed = collapsed;
    _hanging = hanging;
    if (mounted) setState(() {});
  }

  void _onCollapsed(bool collapsed) {
    if (_scene?.island == null || _backDir != null || _backShowing) return;
    unawaited(_choreo.modeFlip(collapsed: collapsed));
  }

  void _onIdle() {
    if (!mounted) return;
    _checkBack();
    _budget();
  }

  /// What shows of the map now, in its own coordinates.
  ({double top, double bottom}) _shown() {
    final metrics = _stage.metrics;
    final top = metrics.scroll - metrics.pt;
    return (top: top, bottom: top + metrics.view);
  }

  /// The ambient loops that may run, of those on screen (M2).
  void _budget() {
    final scene = _scene;
    final home = cubit.state.home;
    if (scene == null || home == null || !mounted) return;
    final shown = _shown();
    bool shows(Rect rect) => rect.bottom > shown.top && rect.top < shown.bottom;
    var clouds = 0;
    var flags = 0;
    for (final slot in scene.map.islands) {
      if (slot.index == scene.map.currentIndex || !shows(slot.rect)) continue;
      switch (slot.status) {
        case UnitLessonStatus.locked:
          clouds += _cloudsPerIsland;
        case UnitLessonStatus.done:
          flags++;
        case UnitLessonStatus.open || UnitLessonStatus.current:
          break;
      }
    }
    final target = scene.target;
    final stone =
        target != null &&
        shows(
          Rect.fromCircle(
            center: target.translate(0, scene.islandTop),
            radius: _stoneReach,
          ),
        );
    final box = scene.map.reviewBox;
    _choreo.budget(
      {
        HomeLoop.flame: cubit.state.atRisk,
        HomeLoop.stonePulse: stone && scene.bubbleFrame != null,
        HomeLoop.guideBreath: true,
        HomeLoop.reviewBox: scene.reviewBox && box != null && shows(box),
        HomeLoop.waves: true,
        HomeLoop.clouds: clouds > 0,
        HomeLoop.flags: flags > 0,
      },
      counts: {HomeLoop.clouds: clouds, HomeLoop.flags: flags},
    );
  }

  static const _cloudsPerIsland = 3;
  static const _stoneReach = 40.0;

  /// The back-to-lesson button: the current stone above the
  /// level header's edge or under the view's bottom.
  void _checkBack() {
    final scene = _scene;
    // Pressed: it stays until the map arrives.
    if (scene == null || _returning) return;
    BackDirection? direction;
    final target = scene.target;
    if (target != null && onTop && !_choreo.busy && !_stage.pulling) {
      final metrics = _stage.metrics;
      final y = metrics.pt + scene.islandTop + target.dy - metrics.scroll;
      final top = metrics.pt - metrics.collapse;
      if (y < top - _backAbove) {
        direction = BackDirection.up;
      } else if (y > metrics.view - _backBelow) {
        direction = BackDirection.down;
      }
    }
    unawaited(_setBack(direction));
  }

  static const _backAbove = 8.0;
  static const _backBelow = 24.0;

  Future<void> _setBack(BackDirection? direction) async {
    if (_backShowing) return;
    if (direction == _backDir) return;
    if (direction == null) {
      setState(() {
        _backDir = null;
        _arrived = false;
      });
      _choreo.backButtonHidden();
      return;
    }
    if (_backDir != null) {
      setState(() => _backDir = direction);
      return;
    }
    // The guide flies into the button first, then it pops.
    _backShowing = true;
    try {
      await _choreo.backButtonShown();
    } finally {
      _backShowing = false;
    }
    if (!mounted) return;
    setState(() {
      _backDir = direction;
      _backEver = true;
      _arrived = !reduceMotion;
    });
    _checkBack();
  }

  /// The back button: to today's island with the header kept folded, then
  /// the guide flies back beside the stone. Pressed again on
  /// the way, it's already going.
  Future<void> _back() async {
    final scene = _scene;
    final slot = scene?.map.current;
    if (scene == null || slot == null || _returning) return;
    _closeCard();
    _returning = true;
    try {
      await _stage.scrollTo(
        _islandOffset(scene, slot),
        AppMotion.homeBackScroll,
      );
      if (!mounted) return;
      setState(() {
        _backDir = null;
        _arrived = false;
      });
      await _choreo.backButtonLanded();
    } finally {
      _returning = false;
    }
  }

  /// Today's island just under the folded header.
  double _islandOffset(HomeMapScene scene, IslandSlot slot) =>
      _stage.head +
      slot.rect.top -
      (scene.map.anchor.box == BoxPlace.top ? _boxAbove : _plainAbove);

  static const _boxAbove = 62.0;
  static const _plainAbove = 10.0;

  // Header sizes.

  /// The header measured taller than the design's: untouched, the map
  /// opens on its anchor for the measured height; once moved, it shifts by
  /// the difference so nothing under the finger jumps.
  void _onHead(double measured) {
    if (!mounted) return;
    final extra = math.max(0.0, measured - _formula);
    final delta = extra - _extra;
    if (delta.abs() < .5) return;
    setState(() => _extra = extra);
    if (_anchoredFor == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_stage.moved) {
        _stage.shiftScroll(delta);
      } else {
        _toAnchor();
      }
    });
  }

  void _onTopSlot(double measured) {
    if (!mounted || ((_topSlot ?? -1) - measured).abs() < .5) return;
    setState(() => _topSlot = measured);
  }

  /// Once per enrollment and level, after the first layout: the map opens on
  /// today's island with the header open, then the day's opening plays.
  void _scheduleAnchor(HomeSnapshot home) {
    final key = _anchorKey(home);
    if (_anchoredFor == key || _anchoring) return;
    _anchoring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _anchoring = false;
      if (!mounted) return;
      final scene = _scene;
      if (scene == null || !_scroll.hasClients) {
        setState(() {});
        return;
      }
      _toAnchor();
      // The map shows from the next frame, on its anchor.
      setState(() => _anchoredFor = key);
      _checkBack();
      _budget();
      openIfDue();
    });
  }

  static String _anchorKey(HomeSnapshot home) =>
      '${home.enrollment.id}|${home.level.id}';

  /// Today's island where the design opens it, the header open.
  void _toAnchor() {
    final scene = _scene;
    if (scene == null) return;
    final metrics = _stage.metrics;
    _stage.jumpTo(scene.map.initialScroll(pt: metrics.pt, view: metrics.view));
  }

  // Taps.

  void _closeCard() {
    if (_card != null && mounted) setState(() => _card = null);
  }

  Rect? _globalRect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// [key]'s box in the stage's right-to-left frame.
  Rect? _stageRect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    final main = _mainKey.currentContext?.findRenderObject();
    if (box is! RenderBox || main is! RenderBox || !box.hasSize) return null;
    final rect = box.localToGlobal(Offset.zero, ancestor: main) & box.size;
    if (Directionality.of(context) == TextDirection.rtl) return rect;
    return Rect.fromLTWH(
      main.size.width - rect.right,
      rect.top,
      rect.width,
      rect.height,
    );
  }

  void _openLesson(HomeLesson lesson, {bool grow = false}) {
    final home = cubit.state.home;
    if (home == null) return;
    playSound(AppSound.tap);
    _closeCard();
    void push() => widget.actions.openLesson(lesson.base, kids: home.kids);
    final rect = grow ? _globalRect(_bubbleKey) : null;
    if (rect == null) {
      push();
    } else {
      unawaited(_choreo.openLesson(rect, push));
    }
  }

  void _onBubble() {
    final scene = _scene;
    if (scene == null) return;
    if (scene.reviewFirst) {
      _closeCard();
      widget.actions.openReview();
      return;
    }
    final lesson = scene.bubbleLesson;
    if (lesson != null) _openLesson(lesson, grow: true);
  }

  void _onStone(int k) {
    final scene = _scene;
    final unit = scene?.unit;
    if (scene == null || unit == null || k >= unit.lessons.length) return;
    final state = scene.stoneState(k);
    if (state == StoneState.current &&
        scene.bubbleFrame != null &&
        !scene.reviewFirst) {
      _onBubble();
      return;
    }
    if (scene.kids) {
      // No cards for kids; a done stone replays its lesson.
      if (state == StoneState.done) _openLesson(unit.lessons[k]);
      return;
    }
    setState(() => _card = _card == k ? null : k);
  }

  void _onCardLesson(int k) {
    final unit = _scene?.unit;
    if (unit == null || k >= unit.lessons.length) return;
    _openLesson(unit.lessons[k]);
  }

  void _onIsland(int index) {
    final home = cubit.state.home;
    final unit = _scene?.home.units[index];
    if (home == null || unit == null) return;
    _closeCard();
    if (unit.status == UnitLessonStatus.locked) {
      _locked(index);
    } else {
      widget.actions.openUnit(unit.id);
    }
  }

  /// M9: the island shakes, says when it opens, then shows its preview.
  void _locked(int index) {
    unawaited(_choreo.lockedTap(index));
    setState(() => _toast = index);
    _toastTimer?.cancel();
    _toastTimer = Timer(
      reduceMotion ? Duration.zero : AppMotion.homeToastHold,
      () => unawaited(_preview(index)),
    );
  }

  Future<void> _preview(int index) async {
    if (!mounted) return;
    setState(() => _toast = null);
    final home = cubit.state.home;
    final current = home?.currentUnit;
    if (home == null || current == null || index >= home.units.length) return;
    final unit = home.units[index];
    final action = await showLockedUnitSheet(
      context,
      unit: unit,
      current: current,
    );
    if (!mounted) return;
    switch (action) {
      case LockedSheetAction.goToCurrent:
        await Future<void>.delayed(AppMotion.homeGoDelay);
        if (mounted) await _goToCurrent();
      case LockedSheetAction.openUnit:
        widget.actions.openUnit(unit.id);
      case null:
        break;
    }
  }

  /// «اذهب إلى الوحدة 3»: today's island, folding the header, then the
  /// current stone's double pulse.
  Future<void> _goToCurrent() async {
    final scene = _scene;
    final slot = scene?.map.current;
    if (scene == null || slot == null) return;
    await _stage.scrollTo(_islandOffset(scene, slot), AppMotion.homeGoScroll);
    if (!mounted) return;
    _checkBack();
    unawaited(_choreo.pulseStone(scene.current));
  }

  /// Every unit of the level, from its header: the one being learned is
  /// scrolled to, a locked one shows its preview, the rest open.
  Future<void> _openUnits() async {
    final home = cubit.state.home;
    if (home == null || home.units.isEmpty) return;
    _closeCard();
    final index = await showUnitsSheet(context, home: home);
    if (index == null || !mounted) return;
    switch (home.units[index].status) {
      case UnitLessonStatus.current:
        await _goToCurrent();
      case UnitLessonStatus.locked:
        await _preview(index);
      case UnitLessonStatus.done || UnitLessonStatus.open:
        widget.actions.openUnit(home.units[index].id);
    }
  }

  Future<void> _openPageSearch() async {
    final home = cubit.state.home;
    if (home == null) return;
    final hit = await showPageSearchSheet(context, home: home);
    if (hit == null || !mounted) return;
    await Future<void>.delayed(AppMotion.homeSearchDelay);
    final scene = _scene;
    if (!mounted || scene == null) return;
    final island = scene.island;
    final head = _stage.head;
    if (hit is PageLessonHit &&
        island != null &&
        hit.unitIndex == scene.unitIndex &&
        hit.lessonIndex < island.n) {
      final stone = island.stones[hit.lessonIndex];
      await _stage.scrollTo(
        head + scene.islandTop + stone.dy - _pageAbove,
        AppMotion.homeGoScroll,
      );
      if (mounted) {
        unawaited(_choreo.pulseStone(hit.lessonIndex, hit: true));
      }
      return;
    }
    if (hit.unitIndex >= scene.map.islands.length) return;
    final slot = scene.map.islands[hit.unitIndex];
    await _stage.scrollTo(
      head + slot.rect.top - _unitAbove,
      AppMotion.homeGoScroll,
    );
    if (mounted) {
      unawaited(_choreo.pulseStone(hit.unitIndex, island: true));
    }
  }

  static const _pageAbove = 300.0;
  static const _unitAbove = 160.0;

  void _closeEvent(HomeNotices notices, HomeCardNotice slot) {
    final event = notices.event;
    if (event == null) return;
    final guide = _stageRect(_cardGuideKey);
    if (guide != null) {
      unawaited(
        _choreo.cardClosed(cardGuide: guide, dh: DayHeader.cardSlotOf(slot)),
      );
    }
    unawaited(cubit.closeEvent(event.id));
  }

  void _guideTapped() {
    final home = cubit.state.home;
    if (home == null) return;
    _guideTap.tap(
      guideSayText(today: home.todayMinutes, goal: home.goalMinutes),
    );
  }

  /// The freeze card's one glint of snow on the flame.
  void _glintFor(HomeNotices notices, HomeCardNotice slot) {
    final event = notices.event;
    if (slot != HomeCardNotice.freeze || event == null) return;
    if (_glinted == event.id) return;
    _glinted = event.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_choreo.freezeGlint());
    });
  }

  // The scene.

  HomeMapScene _sceneFor(
    BuildContext context,
    HomeState state,
    HomeSnapshot drawn,
    MapOverrides overrides,
    StageMetrics metrics,
  ) {
    final frame = MapFrame(metrics.width);
    final units = drawn.units;
    final unitIndex = overrides.unitIndex ?? drawn.currentUnitIndex;
    final unit = unitIndex >= 0 && unitIndex < units.length
        ? units[unitIndex]
        : null;
    final kids = drawn.kids;
    final reviewFirst = HomeRules.reviewFirst(drawn);
    final reviewBox = HomeRules.reviewBox(drawn);
    final mode = bubbleModeOf(state);
    IslandLayout? island;
    var current = 0;
    var done = const <int>{};
    HomeLesson? lesson;
    BubbleFrame? bubbleFrame;
    var bubbleHeight = 0.0;
    if (unit != null && unit.lessons.isNotEmpty) {
      final n = unit.lessons.length;
      current = overrides.cur ?? unit.currentLesson;
      done =
          overrides.done ??
          {
            for (final (k, lesson) in unit.lessons.indexed)
              if (lesson.done) k,
          };
      lesson = current < n ? unit.lessons[current] : null;
      IslandLayout layout(double extra) => IslandLayout.compute(
        lessons: n,
        current: current,
        kids: kids,
        frame: frame,
        rowFrom: overrides.rowFrom,
        rowT: overrides.rowT,
        reviewStation: reviewFirst,
        gapExtra: extra,
      );
      BubbleFrame frameOf(IslandLayout layout) {
        final target = math.min(n - 1, current);
        final tail = overrides.tail;
        if (tail == null) {
          return layout.bubbleFrame(
            reviewFirst: reviewFirst,
            targetX: layout.stones[target].dx,
            targetRow: layout.rowOf(target),
          );
        }
        final a = layout.stones[tail.a.clamp(0, n - 1)].dx;
        final b = layout.stones[tail.b.clamp(0, n - 1)].dx;
        return layout.bubbleFrame(
          reviewFirst: reviewFirst,
          targetX: lerpDouble(a, b, tail.t)!,
          targetRow: layout.rowOf(tail.b.clamp(0, n - 1)),
        );
      }

      island = layout(0);
      if (current < n || reviewFirst) {
        bubbleHeight = LessonBubble.measure(
          context,
          mode: mode,
          lesson: lesson,
          home: drawn,
          width: frameOf(island).width,
        );
        final reserved = kids
            ? LessonBubble.reserved.kids
            : mode == BubbleMode.resume
            ? LessonBubble.reserved.partial
            : LessonBubble.reserved.normal;
        final extra = bubbleHeight - reserved;
        if (extra > 0) island = layout(extra);
        bubbleFrame = frameOf(island);
      }
    }
    final anchor = island == null
        ? const MapAnchor(box: null, rel: 0)
        : MapAnchor.compute(
            island: island,
            current: current,
            kids: kids,
            reviewBox: reviewBox,
            reviewStation: reviewFirst,
            partial: mode == BubbleMode.resume,
            pt: metrics.pt,
            view: metrics.view,
            bubbleHeight: bubbleHeight,
            lastLandmark: lastStoneOf(unit!, kids: kids) != LastStone.none,
          );
    final map = MapLayout.compute(
      units: [for (final u in units) u.status],
      currentUnit: unitIndex < 0 ? units.length : unitIndex,
      ordered: drawn.enrollment.ordered,
      current: island,
      anchor: anchor,
      reviewBox: reviewBox,
      frame: frame,
    );
    return HomeMapScene(
      home: drawn,
      frame: frame,
      map: map,
      island: island,
      unitIndex: island == null ? -1 : unitIndex,
      current: current,
      done: done,
      reviewFirst: reviewFirst && island != null,
      reviewBox: reviewBox,
      bubbleMode: mode,
      bubbleLesson: lesson,
      bubbleFrame: bubbleFrame,
      bubbleHeight: bubbleHeight,
    );
  }

  GuidePlacement _guideFor(
    StageMetrics metrics,
    HomeMapScene scene,
    HomeCardNotice slot,
    bool levelCard,
  ) => resolveGuide(
    forced: _choreo.forcedGuide,
    flying: _flights.flying,
    collapsed: metrics.collapsed,
    hasCurrentIsland: scene.island != null,
    backButton: _backDir != null,
    pull: metrics.pull,
    levelCardShown: levelCard,
    card: slot,
    current: scene.reviewFirst ? -1 : scene.current,
  );

  @override
  Widget build(BuildContext context) {
    // Back closes a lesson's open card first; only then does it leave.
    return PopScope(
      canPop: _card == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeCard();
      },
      child: ColoredBox(
        color: context.colors.background,
        child: SafeArea(
          bottom: false,
          child: homeBuilder(
            listener: _onState,
            (context, state, {required emailReminder, required canVerify}) =>
                LayoutBuilder(
                  builder: (context, box) {
                    final home = state.home;
                    if (home == null) {
                      return emptyHome(state, const HomeSkeleton());
                    }
                    return ListenableBuilder(
                      listenable: _motion,
                      builder: (context, _) => _stageOf(
                        context,
                        state,
                        home,
                        box.biggest,
                        emailReminder: emailReminder,
                        canVerify: canVerify,
                      ),
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }

  Widget _stageOf(
    BuildContext context,
    HomeState state,
    HomeSnapshot home,
    Size size, {
    required bool emailReminder,
    required bool canVerify,
  }) {
    final notices = state.notices(emailReminder: emailReminder);
    final slot = DayHeader.slotCard(state, notices);
    _formula = DayHeader.formula(kids: home.kids, top: notices.top, card: slot);
    _stage
      ..width = size.width
      ..height = size.height
      ..kids = home.kids
      ..head = _formula + _extra
      ..topSlot = _topSlot ?? DayHeader.topSlotOf(notices.top);
    if (_stage.collapse > _stage.head) _stage.collapse = _stage.head;
    final metrics = _stage.metrics;
    final overrides = _choreo.map;
    final drawn = overrides.snapshot ?? home;
    final scene = _sceneFor(context, state, drawn, overrides, metrics);
    _scene = scene;
    openNextIfAsked(
      scene.bubbleLesson,
      (lesson) => _openLesson(lesson, grow: true),
    );
    _choreo
      ..island = scene.island
      ..mapLayout = scene.map;
    _scheduleAnchor(home);
    _glintFor(notices, slot);

    final levelCard = state.levelJustDone && drawn.level.completed;
    final guide = _guideFor(metrics, scene, slot, levelCard);
    final fraction = home.goalMinutes <= 0
        ? 0.0
        : math.min(1.0, home.todayMinutes / home.goalMinutes);
    final goalReached = home.goalMinutes > 0 && fraction >= 1;
    final ringFace =
        _choreo.guideExpression ??
        (home.kids || fraction <= 0
            ? MascotExpression.welcome
            : goalReached
            ? MascotExpression.happy
            : MascotExpression.encourage);
    final parkedFace =
        _choreo.guideExpression ??
        overrides.guideExpression ??
        (goalReached ? MascotExpression.happy : MascotExpression.encourage);

    final map = HomeMap(
      scene: scene,
      overrides: overrides,
      guide: guide,
      guideExpression: parkedFace,
      offline: state.offline,
      loops: _choreo.loops,
      scroll: _stage.scrollListenable,
      card: _card,
      toast: _toast,
      levelCard: levelCard,
      kidSaying: _choreo.kidSaying,
      bubbleKey: _bubbleKey,
      actions: HomeMapActions(
        onBubble: _onBubble,
        onStone: _onStone,
        onStation: () {
          _closeCard();
          widget.actions.openReview();
        },
        onBanner: () {
          final unit = scene.unit;
          if (unit != null) widget.actions.openUnit(unit.id);
        },
        onKidListen: _choreo.sayUnit,
        onReviewBox: widget.actions.openReview,
        onIsland: _onIsland,
        onStartLevel: () => unawaited(startLevel()),
        onCloseCard: _closeCard,
        onReplay: _onCardLesson,
        onStart: _onCardLesson,
      ),
    );
    final streak = home.streak;
    return KeyedSubtree(
      key: _mainKey,
      child: HomeStage(
        stage: _stage,
        scrollController: _scroll,
        // Hidden until it stands on its anchor: the first frame of an open
        // or a switch never shows the level's top.
        mapOpacity: _anchoredFor == _anchorKey(home) ? overrides.mapOpacity : 0,
        contentShift: _choreo.header.contentShift,
        scrollView: MapScrollView(
          controller: _scroll,
          stage: _stage,
          top: metrics.pt,
          canPull: !_choreo.busy,
          onPull: _choreo.pullMoved,
          onRelease: (pull) =>
              _choreo.pullReleased(pull, onPull: _stage.setPull),
          onScrolled: _closeCard,
          child: map,
        ),
        dayHeader: (context, m) => DayHeader(
          state: state,
          notices: notices,
          freezeSounds: widget.actions.celebrateFreeze == null,
          greetingOpacity: m.greetingOpacity,
          onHeight: _onHead,
          onTopSlot: _onTopSlot,
          topStrip: stripOf(notices.top, canVerify: canVerify),
          onCloseEvent: () => _closeEvent(notices, slot),
          onLevelCheck: openLevelCheck,
          onPlacement: widget.actions.openPlacement,
          onStartLevel: () => unawaited(startLevel()),
          onChooseLevel: (move) => unawaited(chooseLevel(move: move)),
          onListen: () => unawaited(cubit.sayGreeting()),
          minutesInRing: ringShowsMinutes(
            kids: home.kids,
            guide: _guideFor(m, scene, slot, levelCard),
            m: m,
          ),
          overrides: _choreo.header,
          cardGuide: _guideFor(m, scene, slot, levelCard) is GuideOnCard,
          cardGuideKey: _cardGuideKey,
        ),
        levelHeader: (context, m) => LevelHeader(
          home: drawn,
          progress: m.progress,
          onUnits: home.kids ? null : () => unawaited(_openUnits()),
        ),
        // Mounted only while it shows: one guide, from the ring's threshold.
        pullGuide: (context, m) => PullGuide.shows(m.pull)
            ? PullGuide(pull: m.pull, spinning: _choreo.pullSpinning)
            : const SizedBox.shrink(),
        topBar: (context, m) => TopBar(
          trackTitle: home.enrollment.title,
          kids: home.kids,
          // No flame without a streak to show.
          v01: home.v01 || streak == null,
          emar: scene.emar,
          skeleton: false,
          streak: streak?.current ?? 0,
          atRisk: state.atRisk,
          stars: home.learner.stars,
          dividerOn: m.dividerOn,
          overrides: _choreo.header,
          wobble: _choreo.flameWobble,
          onTracks: () => unawaited(openTracks()),
          onStreak: () => unawaited(openStreak()),
          onPageSearch: () => unawaited(_openPageSearch()),
          onLongPress: widget.actions.openDev,
          freezes: streak?.freezes ?? 0,
          maxFreezes: streak?.maxFreezes ?? 0,
        ),
        ring: (context, m) {
          final placed = _guideFor(m, scene, slot, levelCard);
          return GoalRingOverlay(
            metrics: m,
            fraction: fraction,
            success: goalReached,
            minutes: home.todayMinutes,
            goal: home.goalMinutes,
            minutesInside: ringShowsMinutes(
              kids: home.kids,
              guide: placed,
              m: m,
            ),
            guide: placed,
            expression: ringFace,
            waving: _guideTap.waving || fraction <= 0,
            overrides: _choreo.header,
            kids: home.kids,
            v01: home.v01,
            onGuideTap: _guideTapped,
          );
        },
        say: (context, m) => SayBubble(text: _guideTap.say, metrics: m),
        switchStrip: SwitchStrip(title: switchTitle),
        // Mounted from its first showing on, so it can hide itself.
        backButton: scene.island == null || !_backEver
            ? null
            : BackToLessonButton(
                direction: _backDir,
                kids: home.kids,
                lessonTitle: scene.bubbleLesson?.title ?? '',
                reviewFirst: scene.reviewFirst,
                arrivedByFlight: _arrived,
                onPressed: () => unawaited(_back()),
              ),
        flights: FlightLayer(controller: _flights),
        skip: SkipLayer(active: _choreo.skippable, onSkip: _choreo.skip),
      ),
    );
  }
}
