import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/timed_value.dart';
import 'package:englizia/core/design_system/motion/when_seen.dart';
import 'package:englizia/core/design_system/widgets/dashed_border.dart';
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
    MedalKind.words => colors.info,
    MedalKind.points => colors.reward,
  };
}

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
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('me_medals'.tr(), style: context.texts.bodyStrong),
            ),
          ),
          TextButton(
            onPressed: onAll,
            child: Text(
              'me_medals_all'.tr(),
              semanticsLabel: 'me_medals_all_semantics'.tr(),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xs),
      Container(
        padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
        decoration: meCard(context),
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

  static const _medal = 72.0;
  static const _kidsMedal = 96.0;
  static const _bar = 6.0;
  static const _kidsBar = 10.0;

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
            child: ColoredBox(color: medalTone(context, line.kind).fill),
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

/// One medal: a rosette with its ribbons once [won], and until then a dashed
/// ring with the icon grey, so the shape says it and not the color alone.
class Medal extends StatelessWidget {
  const Medal({
    required this.kind,
    required this.step,
    required this.won,
    this.size = 56,
    this.kids = false,
    super.key,
  });

  final MedalKind kind;
  final int step;
  final bool won;
  final bool kids;

  /// The ring's; the number hangs under it.
  final double size;

  static const _pill = 20.0;

  /// How much of the number's pill hangs under the ring.
  static const _hang = 10.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = medalTone(context, kind);
    final icon = medalIcon(
      kind,
      size: size * .4,
      color: won ? tone.text : colors.textSecondary,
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
                      painter: RosettePainter(
                        rim: tone.fill,
                        face: tone.surface,
                      ),
                      child: Center(child: icon),
                    )
                  : DashedBorder(
                      color: context.scheme.outline,
                      radius: size / 2,
                      width: 1.5,
                      child: Center(child: icon),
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
                    color: won ? tone.fill : context.scheme.outlineVariant,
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

/// A round face in a scalloped rim, two ribbons under it.
class RosettePainter extends CustomPainter {
  const RosettePainter({
    required this.rim,
    required this.face,
    this.rimGrown = 1,
    this.ribbonsGrown = 1,
  });

  final Color rim;
  final Color face;

  /// How far the scallops stand out of the disc and the ribbons hang, from 0
  /// to 1: a medal opens as it is won.
  final double rimGrown;
  final double ribbonsGrown;

  static const _scallops = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final paint = Paint()..color = rim;
    double hang(double y) =>
        center.dy + radius * (.5 + (y - .5) * ribbonsGrown);
    for (final side
        in ribbonsGrown > 0 ? const [-1.0, 1.0] : const <double>[]) {
      final ribbon = Path()
        ..moveTo(center.dx + side * radius * .12, hang(.6))
        ..lineTo(center.dx + side * radius * .62, hang(.5))
        ..lineTo(center.dx + side * radius * .74, hang(1.22))
        ..lineTo(center.dx + side * radius * .48, hang(1.08))
        ..lineTo(center.dx + side * radius * .28, hang(1.26))
        ..close();
      canvas.drawPath(ribbon, paint);
    }
    const turn = math.pi * 2 / _scallops;
    final bump = radius * .2;
    for (var i = 0; i < _scallops; i++) {
      canvas.drawCircle(
        center + Offset.fromDirection(i * turn, radius - bump * (2 - rimGrown)),
        bump,
        paint,
      );
    }
    canvas
      ..drawCircle(center, radius - bump, paint)
      ..drawCircle(center, radius * .74, Paint()..color = face);
  }

  @override
  bool shouldRepaint(RosettePainter old) =>
      rim != old.rim ||
      face != old.face ||
      rimGrown != old.rimGrown ||
      ribbonsGrown != old.ribbonsGrown;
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
