import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/illustrations/guide_isle.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/burst.dart';
import 'package:englizia/core/design_system/sea_palette.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/path/path_motion.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_plan.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/say_bubble.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone_card.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/next_bubble.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_lesson_card.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_stop.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_tones.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/trail_painter.dart';
import 'package:englizia/features/home/presentation/home/widgets/text_measure.dart';
import 'package:englizia/features/lessons/presentation/complete/widgets/kind_icon.dart';
import 'package:flutter/material.dart';

/// The guide beside a unit's path: its face, a wave and its words.
typedef PathGuide = ({
  MascotExpression face,
  bool waving,
  String? says,
  VoidCallback? onTap,
});

/// The unit being learned: its lessons on the path, «تابع» over the one to
/// do now and its name under it, the guide beside the bend, and the card of
/// the stop that was tapped ([open]).
class CurrentUnitPath extends StatelessWidget {
  const CurrentUnitPath({
    required this.plan,
    required this.geometry,
    required this.frame,
    required this.tone,
    required this.guide,
    required this.emar,
    required this.offline,
    required this.open,
    required this.found,
    required this.onStop,
    required this.onGo,
    required this.onAction,
    this.before,
    this.bubbleKey,
    this.cardKey,
    super.key,
  });

  final UnitPathPlan plan;
  final UnitPathGeometry geometry;

  /// Where the stops stood before the lesson just done.
  final UnitPathGeometry? before;
  final PathFrame frame;
  final SeaTone tone;
  final PathGuide guide;
  final bool emar;
  final bool offline;

  /// The stop whose card is open.
  final int? open;

  /// The stop to beat, and how many times one has been asked to.
  final ({int stop, int times})? found;
  final ValueChanged<int> onStop;

  /// «تابع».
  final VoidCallback onGo;

  /// A card's button.
  final ValueChanged<int> onAction;
  final Key? bubbleKey;
  final Key? cardKey;

  /// Where the stops stand in a room [width] wide, the words measured;
  /// [now] overrides the stop to do now.
  static UnitPathGeometry geometryOf(
    BuildContext context,
    UnitPathPlan plan,
    double width, {
    int? Function()? now,
  }) {
    final current = now != null ? now() : plan.now;
    final first = UnitPathGeometry.compute(
      width: width,
      stops: plan.lessons.length,
      current: current,
    );
    final label = first.label;
    if (label == null) return first;
    final (title, meta) = _wordsAt(plan, current!);
    final measure = TextMeasure(context);
    return UnitPathGeometry.compute(
      width: width,
      stops: plan.lessons.length,
      current: current,
      labelHeight:
          measure.height(title, _title(context), label.width, _lines) +
          measure.height(meta, _meta(context), label.width, _lines),
      bubbleRoom: MediaQuery.textScalerOf(
        context,
      ).scale(UnitPathGeometry.defaultBubbleRoom),
    );
  }

  static (String, String) _wordsAt(UnitPathPlan plan, int stop) {
    final content = plan.content;
    if (stop == plan.now && content != null) {
      return (content.title, content.meta);
    }
    final lesson = plan.lessonAt(stop);
    return lesson == null
        ? ('', '')
        : (shownTitle(lesson.title, lesson.kind), lessonMeta(lesson));
  }

  static const _lines = 2;

  static TextStyle _title(BuildContext context) =>
      context.texts.bodyStrong.copyWith(color: context.colors.textPrimary);

  static TextStyle _meta(BuildContext context) =>
      context.texts.caption.copyWith(color: context.colors.textSecondary);

  @override
  Widget build(BuildContext context) {
    final from = before;
    final shown = from == null || frame.turning == null
        ? geometry
        : UnitPathGeometry.lerp(from, geometry, frame.move);
    final now = plan.now;
    final open = this.open;
    final card = open == null ? null : _card(context, shown, open);
    // The words keep out of an open card's way, and of a lesson's end.
    final arrived = frame.arrive > 0 && now != null;
    final label = shown.label;
    final guideAt = shown.guide;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: shown.width,
          height: shown.height,
          child: CustomPaint(
            painter: TrailPainter(
              geometry: shown,
              drawn: [
                for (var i = 0; i + 1 < shown.stops.length; i++)
                  plan.drawnAfter(i, frame),
              ],
              done: PathTones.trail(context),
              ahead: PathTones.muted(context).fill,
              direction: Directionality.of(context),
            ),
          ),
        ),
        if (guideAt != null)
          ...placeGuide(
            context,
            at: guideAt,
            size: shown.guideSize,
            guide: guide,
            tone: tone,
            opacity: frame.riseOf(2, first: 0),
          ),
        for (final (i, at) in shown.stops.indexed)
          PositionedDirectional(
            start: at.dx - PathStop.box / 2,
            top: at.dy - PathStop.box / 2,
            child: _rising(i, _stop(context, i)),
          ),
        if (arrived && label != null && open != now)
          PositionedDirectional(
            start: label.left,
            top: label.top,
            width: label.width,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: frame.arrive.clamp(0.0, 1.0),
                  child: _label(context, now),
                ),
              ),
            ),
          ),
        if (arrived && open == null)
          PositionedDirectional(
            start: shown.stops[now].dx - _roomBeside(shown, now),
            width: 2 * _roomBeside(shown, now),
            bottom: shown.height - (shown.stops[now].dy - _bubbleFoot),
            child: _bubble(),
          ),
        if (card != null && open != null)
          Padding(
            padding: EdgeInsetsDirectional.only(
              top: shown.stops[open].dy + _cardTop,
              bottom: _cardUnder,
            ),
            child: card,
          ),
      ],
    );
  }

  /// The tail's foot, from its stop's middle: just into the ring.
  static const _bubbleFoot = 46.0;
  static const _cardTop = 62.0;
  static const _cardUnder = 16.0;

  Widget _rising(int i, Widget child) {
    final rise = frame.riseOf(i, first: 0);
    if (rise >= 1) return child;
    return Opacity(
      opacity: rise,
      child: Transform.translate(
        offset: Offset(0, (1 - rise) * AppMotion.homeRiseDistance),
        child: child,
      ),
    );
  }

  Widget _label(BuildContext context, int now) {
    final (title, meta) = _wordsAt(plan, now);
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: _lines,
          overflow: TextOverflow.ellipsis,
          style: _title(context),
        ),
        Text(
          meta,
          textAlign: TextAlign.center,
          maxLines: _lines,
          overflow: TextOverflow.ellipsis,
          style: _meta(context),
        ),
      ],
    );
  }

  /// The same room on both sides of stop [i], to centre «تابع» on it.
  double _roomBeside(UnitPathGeometry path, int i) =>
      math.min(path.stops[i].dx, path.width - path.stops[i].dx);

  Widget _bubble() {
    final content = plan.content;
    if (content == null) return const SizedBox.shrink();
    final arrive = frame.arrive.clamp(0.0, 1.0);
    return Center(
      heightFactor: 1,
      child: Transform.scale(
        scale: NextBubble.scaleAt(arrive),
        alignment: Alignment.bottomCenter,
        child: Opacity(
          opacity: arrive,
          child: NextBubble(
            text: content.cta,
            semantics: content.semantics,
            boxKey: bubbleKey,
            onPressed: onGo,
          ),
        ),
      ),
    );
  }

  Widget _stop(BuildContext context, int i) {
    final lesson = plan.lessonAt(i);
    final state = plan.stateOf(i, frame);
    final current = state == StoneState.current;
    final turning = frame.turning != null && plan.lessons[i] == frame.turning;
    final beat = found;
    final pulse = beat?.stop == i ? beat?.times : null;
    if (lesson == null) {
      final review = plan.content;
      return PathStop(
        state: state,
        ring: frame.arrive,
        pulse: pulse,
        icon: (color, size) =>
            AppIconView(AppIcon.reviewCycle, color: color, size: size),
        label: 'home_station_semantics'.tr(args: [review?.meta ?? '']),
        onPressed: () => onStop(i),
      );
    }
    final dimmed = offline && !lesson.kept && !current;
    final stop = PathStop(
      state: state,
      icon: (color, size) => kindIcon(lesson, color: color, size: size),
      share: current && !turning ? plan.content?.share ?? 0 : 0,
      ring: current && !turning ? frame.arrive : 1,
      pop: turning && frame.filled ? frame.pop : 1,
      ai: lesson.ai,
      offline: dimmed,
      pulse: pulse,
      label: lessonStoneLabel(
        lesson,
        plan.lessons[i]!,
        state,
        emar: emar,
        offline: dimmed,
      ),
      onPressed: () => onStop(i),
    );
    return Burst(
      on: turning && frame.filled,
      color: context.colors.success.fill,
      child: stop,
    );
  }

  Widget _card(BuildContext context, UnitPathGeometry shown, int i) {
    final lesson = plan.lessonAt(i);
    final state = plan.stateOf(i, PathFrame.still);
    final strong = i == plan.now;
    final content = plan.content;
    final PathCardWords words;
    if (strong && content != null) {
      final question = content.question;
      words = (
        kicker: content.label,
        title: content.title,
        meta: question == null ? content.meta : '${content.meta} · $question',
        lock: null,
        action: content.cta,
      );
    } else if (lesson != null) {
      final waits = plan.reviewFirst && i == plan.now! + 1;
      final lock = StoneCard.lockLineOf(
        lesson,
        state: waits ? StoneState.current : state,
        lockedAfter: plan.lockedAfter(i),
        reviewFirst: waits,
      );
      words = (
        kicker: state == StoneState.done
            ? 'unit_status_done'.tr()
            : 'unit_lesson_number'.tr(args: ['${plan.lessons[i]! + 1}']),
        title: shownTitle(lesson.title, lesson.kind),
        meta: lessonMeta(lesson),
        lock: lock,
        action: lock != null
            ? null
            : state == StoneState.done
            ? 'unit_redo'.tr()
            : 'unit_start'.tr(),
      );
    } else {
      return const SizedBox.shrink();
    }
    final width = shown.width - 2 * _cardSide;
    final shownWidth = width < PathLessonCard.width
        ? width
        : PathLessonCard.width;
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: SizedBox(
        // Outside the card's pop, so its box is whole from the first frame.
        key: cardKey,
        width: shownWidth,
        // A tap on the card itself doesn't close it.
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: () {},
          child: PathLessonCard(
            key: ValueKey(i),
            words: words,
            strong: strong,
            tailStart: shown.stops[i].dx - (shown.width - shownWidth) / 2,
            onAction: () => onAction(i),
          ),
        ),
      ),
    );
  }

  static const _cardSide = 16.0;
}

/// A locked unit's lessons as its preview knows them, grey, the whole path
/// one tap to the preview. A drawing only to a screen reader: the unit's bar
/// says what it is. The guide wonders beside the next one ([guide]).
class LockedUnitPath extends StatelessWidget {
  const LockedUnitPath({
    required this.preview,
    required this.width,
    required this.guide,
    required this.onTap,
    super.key,
  });

  final HomeUnitPreview preview;
  final double width;
  final bool guide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final geometry = UnitPathGeometry.compute(
      width: width,
      stops: preview.lessons.length,
      current: null,
    );
    final guideAt = geometry.guide;
    final ahead = PathTones.muted(context).fill;
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: RepaintBoundary(
          child: SizedBox(
            width: width,
            height: geometry.height,
            child: CustomPaint(
              painter: TrailPainter(
                geometry: geometry,
                drawn: List.filled(geometry.stops.length, 0),
                done: ahead,
                ahead: ahead,
                direction: Directionality.of(context),
              ),
              child: Stack(
                children: [
                  if (guide && guideAt != null)
                    ...placeGuide(
                      context,
                      at: guideAt,
                      size: geometry.guideSize * _smaller,
                      guide: (
                        face: MascotExpression.curious,
                        waving: false,
                        says: null,
                        onTap: null,
                      ),
                      tone: null,
                    ),
                  for (final (i, at) in geometry.stops.indexed)
                    PositionedDirectional(
                      start: at.dx - PathStop.box / 2,
                      top: at.dy - PathStop.box / 2,
                      child: PathStop(
                        state: StoneState.locked,
                        icon: (color, size) => AppIconView(
                          lessonKindIcon(preview.lessons[i].kind),
                          color: color,
                          size: size,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _smaller = .88;
}

/// The guide on its island, its middle at [at], and what it says over its
/// head. [tone] colours the island; null leaves it grey.
List<Widget> placeGuide(
  BuildContext context, {
  required Offset at,
  required double size,
  required PathGuide guide,
  required SeaTone? tone,
  double opacity = 1,
}) {
  const margin = 13.0;
  const isle = 58.0;
  const stands = 24.0;
  final colors = context.colors;
  final sea = SeaPalette.of(context);
  final muted = PathTones.muted(context);
  final land = switch (tone) {
    null => (muted.edge, muted.fill, muted.fill),
    final tone => switch (tone == SeaTone.emar ? sea.emarIsland : sea.island) {
      final island => (island.sandEdge, island.sand, island.grass),
    },
  };
  final box = size + 2 * margin;
  final says = guide.says;
  return [
    PositionedDirectional(
      start: at.dx - box / 2,
      top: at.dy - box / 2,
      width: box,
      height: box,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: guide.onTap,
          child: ExcludeSemantics(
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                SizedBox(
                  width: box,
                  height: isle,
                  child: CustomPaint(
                    painter: GuideIslePainter(
                      shore: colors.primary.fill.withValues(alpha: .1),
                      edge: land.$1,
                      sand: land.$2,
                      grass: land.$3,
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: stands,
                  child: Mascot(
                    expression: guide.face,
                    size: size,
                    animate: guide.waving,
                    waving: guide.waving,
                    sparkles: false,
                    shadow: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    if (says != null)
      PositionedDirectional(
        start: at.dx - box / 2,
        top: at.dy - box / 2 - _wordsRise,
        child: GuideWords(text: says),
      ),
  ];
}

const _wordsRise = 34.0;
