import 'dart:math' as math;
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/timed_value.dart';
import 'package:englizia/core/design_system/motion/when_seen.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/features/me/domain/entities/medals.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sections.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:flutter/material.dart';

// ASSUMPTION(design): the medals are in no design of ours; built from the
// owner's reference and the bento's own tones and icons.

/// The colour a kind of medal is drawn in.
ToneColors medalTone(BuildContext context, MedalKind kind) {
  final colors = context.colors;
  return switch (kind) {
    MedalKind.streak => colors.streak,
    MedalKind.lessons => colors.success,
    MedalKind.words => colors.speech,
    MedalKind.points => colors.reward,
  };
}

/// The icon on a medal of [kind]: white, but dark on the points' amber.
Color medalInk(BuildContext context, MedalKind kind) => kind == MedalKind.points
    ? context.colors.onStreakStrong
    : context.colors.onPrimaryStrong;

Widget medalIcon(
  MedalKind kind, {
  required double size,
  required Color color,
}) => switch (kind) {
  MedalKind.streak => AppIconView(AppIcon.flame, size: size, color: color),
  MedalKind.lessons => AppIconView(AppIcon.book, size: size, color: color),
  MedalKind.words => AppIconView(
    AppIcon.lessonVocabulary,
    size: size,
    color: color,
  ),
  MedalKind.points => Icon(Icons.star_rounded, size: size, color: color),
};

/// «7 أيام متتالية», «25 درسًا مكتملًا»: [count] of [kind] in words. A child's
/// points are stars.
String medalSaid(MedalKind kind, int count, {bool kids = false}) =>
    switch (kind) {
      MedalKind.streak => 'me_streak_count'.plural(count),
      MedalKind.lessons => 'me_lessons_semantics'.plural(count),
      MedalKind.words => 'me_words_semantics'.plural(count),
      MedalKind.points when kids => 'me_kid_stars'.plural(count),
      MedalKind.points => 'me_medal_xp'.tr(args: [MeNumber.format(count)]),
    };

/// How far the learner is; the streak by its longest, which its medals count.
String _soFar(MedalLine line, {required bool kids}) =>
    line.kind == MedalKind.streak
    ? 'me_streak_longest'.tr(args: ['${line.value}'])
    : medalSaid(line.kind, line.value, kids: kids);

/// «الميدالية التالية: 14 يومًا متتاليًا», or that none is left.
String medalNextSaid(MedalLine line, {required bool kids}) =>
    switch (line.next) {
      final next? => 'me_medal_next'.tr(
        args: [medalSaid(line.kind, next, kids: kids)],
      ),
      null => 'me_medal_none_left'.tr(),
    };

/// «ميدالياتك»: the last medal won of each kind and how near the next is.
class MedalsCard extends StatelessWidget {
  const MedalsCard({
    required this.medals,
    required this.grow,
    required this.onAll,
    this.kids = false,
    super.key,
  });

  final List<MedalLine> medals;

  /// A child's: bigger medals, stars for points, no numbers to read.
  final bool kids;

  /// The day's first view: the medals arrive and the bars grow.
  final bool grow;
  final VoidCallback onAll;

  static const _gap = AppSpacing.lg;

  Widget _tile(MedalLine line) =>
      _MedalTile(line: line, grow: grow, kids: kids);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MeHeading(
        'me_medals'.tr(),
        action: TextButton(
          onPressed: onAll,
          child: Text(
            'me_medals_all'.tr(),
            semanticsLabel: 'me_medals_all_semantics'.tr(),
          ),
        ),
      ),
      RaisedCard(
        child: Column(
          children: [
            for (var i = 0; i < medals.length; i += 2) ...[
              if (i > 0) const SizedBox(height: _gap),
              if (i + 1 < medals.length)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _tile(medals[i])),
                    const SizedBox(width: _gap),
                    Expanded(child: _tile(medals[i + 1])),
                  ],
                )
              else
                // One left over stands in the middle.
                Row(
                  children: [
                    const Spacer(),
                    Expanded(flex: 2, child: _tile(medals[i])),
                    const Spacer(),
                  ],
                ),
            ],
          ],
        ),
      ),
    ],
  );
}

class _MedalTile extends StatelessWidget {
  const _MedalTile({
    required this.line,
    required this.grow,
    required this.kids,
  });

  final MedalLine line;
  final bool grow;
  final bool kids;

  static const _medal = 92.0;
  static const _kidsMedal = 104.0;
  static const _bar = 10.0;
  static const _kidsBar = 12.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final next = line.next;
    final last = line.last;
    final medal = Medal(
      kind: line.kind,
      step: last ?? line.steps.first,
      won: last != null,
      kids: kids,
      size: kids ? _kidsMedal : _medal,
    );
    final height = kids ? _kidsBar : _bar;
    Widget bar(double share) => ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: ColoredBox(
          color: context.scheme.outlineVariant,
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: share,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: medalTone(context, line.kind).fill,
                borderRadius: BorderRadius.circular(height / 2),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      label: [
        _soFar(line, kids: kids),
        if (last != null)
          'me_medal_won'.tr(args: [medalSaid(line.kind, last, kids: kids)]),
        medalNextSaid(line, kids: kids),
      ].join('. '),
      excludeSemantics: true,
      child: Column(
        children: [
          if (grow)
            WhenSeen(
              builder: (context, seen) => seen
                  ? Entrance(
                      motion: EntranceMotion.pop,
                      delay: Duration.zero,
                      child: medal,
                    )
                  : Opacity(opacity: 0, child: medal),
            )
          else
            medal,
          const SizedBox(height: AppSpacing.md),
          if (grow)
            WhenSeen(
              builder: (context, seen) => seen
                  ? TimedValue(
                      delay: AppMotion.fast,
                      duration: AppMotion.countUp,
                      builder: (_, t) => bar(line.share * t),
                    )
                  : bar(0),
            )
          else
            bar(line.share),
          if (!kids) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              next == null
                  ? 'me_medal_none_left'.tr()
                  : 'me_medal_progress'.tr(
                      namedArgs: {
                        'have': MeNumber.format(line.value),
                        'next': MeNumber.format(next),
                      },
                    ),
              textAlign: TextAlign.center,
              style: context.texts.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One medal: a six-sided face with its ribbons once [won], and until then a
/// dashed outline with the icon grey, so the shape says it and not the color alone.
class Medal extends StatelessWidget {
  const Medal({
    required this.kind,
    required this.step,
    required this.won,
    this.size = 64,
    this.kids = false,
    super.key,
  });

  final MedalKind kind;
  final int step;
  final bool won;
  final bool kids;

  /// The face's; the number hangs under it.
  final double size;

  static const _pill = 24.0;

  /// How much of the number's pill hangs under the face.
  static const _hang = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = medalTone(context, kind);
    final icon = medalIcon(
      kind,
      size: size * .4,
      color: won ? medalInk(context, kind) : colors.textSecondary,
    );
    return Semantics(
      label: won
          ? 'me_medal_won'.tr(args: [medalSaid(kind, step, kids: kids)])
          : 'me_medal_ahead'.tr(args: [medalSaid(kind, step, kids: kids)]),
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size + _hang,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            SizedBox.square(
              dimension: size,
              child: won
                  ? CustomPaint(
                      painter: MedalPainter(
                        rim: tone.edge,
                        face: tone.fill,
                        light: colors.onPrimaryStrong,
                      ),
                      child: MedalPainter.onFace(icon),
                    )
                  : CustomPaint(
                      painter: _MedalAheadPainter(context.scheme.outline),
                      child: MedalPainter.onFace(icon),
                    ),
            ),
            PositionedDirectional(
              bottom: 0,
              child: Container(
                height: _pill,
                constraints: const BoxConstraints(minWidth: _pill + 8),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(_pill / 2),
                  border: Border.all(
                    color: won ? tone.edge : context.scheme.outlineVariant,
                    width: AppSizes.outline,
                  ),
                ),
                child: Center(
                  widthFactor: 1,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(
                      MeNumber.format(step),
                      style: context.texts.captionStrong.copyWith(
                        height: 1,
                        color: won ? tone.text : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A six-sided face with a lighter heart, in a dark rim, two ribbons under it.
class MedalPainter extends CustomPainter {
  const MedalPainter({
    required this.rim,
    required this.face,
    required this.light,
    this.rimGrown = 1,
    this.ribbonsGrown = 1,
  });

  final Color rim;
  final Color face;

  /// Laid thinly over the face's heart.
  final Color light;

  /// How far the corners stand out of the disc and the ribbons hang, from 0
  /// to 1: a medal opens as it is won.
  final double rimGrown;
  final double ribbonsGrown;

  static const _corners = .88;
  static const _disc = .7;
  static const _heart = .64;

  /// The face stands a little over the box's middle, for the ribbons.
  static const _rise = .1;
  static const _steps = 72;

  /// [icon] in the middle of the face.
  static Widget onFace(Widget icon) =>
      Align(alignment: const Alignment(0, -_rise * 1.6), child: icon);

  static Offset _middle(Size size) =>
      size.center(Offset.zero) - Offset(0, size.shortestSide / 2 * _rise);

  /// From a disc at 0 to a hexagon standing on a corner at 1.
  static Path _outline(Offset middle, double radius, double grown) {
    final path = Path();
    for (var i = 0; i < _steps; i++) {
      final angle = math.pi * 2 * i / _steps;
      final aside = (angle + math.pi / 6) % (math.pi / 3) - math.pi / 6;
      final hexagon =
          radius *
          _corners *
          math.cos(math.pi / 6) /
          math.cos(aside.abs() - math.pi / 6);
      final reach = radius * _disc + (hexagon - radius * _disc) * grown;
      // The first corner is at the top.
      final point = middle + Offset.fromDirection(angle - math.pi / 2, reach);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final middle = _middle(size);
    final radius = size.shortestSide / 2;
    final dark = Paint()..color = rim;
    double hang(double y) =>
        middle.dy + radius * (.5 + (y - .5) * ribbonsGrown);
    for (final side
        in ribbonsGrown > 0 ? const [-1.0, 1.0] : const <double>[]) {
      canvas.drawPath(
        Path()
          ..moveTo(middle.dx + side * radius * .04, hang(.5))
          ..lineTo(middle.dx + side * radius * .5, hang(.4))
          ..lineTo(middle.dx + side * radius * .68, hang(1.16))
          ..lineTo(middle.dx + side * radius * .38, hang(1.02))
          ..lineTo(middle.dx + side * radius * .2, hang(1.2))
          ..close(),
        dark,
      );
    }
    final outline = _outline(middle, radius, rimGrown);
    final heart = Path()
      ..addPath(outline, Offset.zero, matrix4: _about(middle, _heart));
    canvas
      ..drawPath(outline, Paint()..color = face)
      ..drawPath(
        outline,
        Paint()
          ..color = rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = radius * .09
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(heart, Paint()..color = light.withValues(alpha: _thin));
  }

  static const _thin = .24;

  static Float64List _about(Offset middle, double scale) =>
      (Matrix4.translationValues(middle.dx, middle.dy, 0)
            ..scaleByDouble(scale, scale, 1, 1)
            ..translateByDouble(-middle.dx, -middle.dy, 0, 1))
          .storage;

  @override
  bool shouldRepaint(MedalPainter old) =>
      rim != old.rim ||
      face != old.face ||
      light != old.light ||
      rimGrown != old.rimGrown ||
      ribbonsGrown != old.ribbonsGrown;
}

/// The place of a medal not won yet: its outline, dashed.
class _MedalAheadPainter extends CustomPainter {
  const _MedalAheadPainter(this.color);

  final Color color;

  static const _dash = 6.0;
  static const _gap = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSizes.outline
      ..strokeCap = StrokeCap.round;
    final outline = MedalPainter._outline(
      MedalPainter._middle(size),
      size.shortestSide / 2,
      1,
    );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _gap) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_MedalAheadPainter old) => old.color != color;
}

/// Every medal, won and ahead, by kind.
Future<void> showMedalsSheet(
  BuildContext context,
  List<MedalLine> medals, {
  bool kids = false,
}) =>
    showMeSheet<void>(context, (_) => _MedalsSheet(medals: medals, kids: kids));

class _MedalsSheet extends StatelessWidget {
  const _MedalsSheet({required this.medals, required this.kids});

  final List<MedalLine> medals;
  final bool kids;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final quiet = texts.caption.copyWith(color: context.colors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MeSheetHeading(title: 'me_medals'.tr()),
        Text(
          kids ? 'me_medals_note_kids'.tr() : 'me_medals_note'.tr(),
          style: quiet,
        ),
        for (final line in medals) ...[
          const SizedBox(height: AppSpacing.xl),
          Semantics(
            header: true,
            child: Text(_soFar(line, kids: kids), style: texts.bodyStrong),
          ),
          Text(medalNextSaid(line, kids: kids), style: quiet),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.lg,
            children: [
              for (final step in line.steps)
                Medal(
                  kind: line.kind,
                  step: step,
                  won: line.won(step),
                  kids: kids,
                ),
            ],
          ),
        ],
      ],
    );
  }
}
