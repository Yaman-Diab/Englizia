import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/count_up.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/motion/when_seen.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/icon_square.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/widgets/island_chain.dart';
import 'package:flutter/foundation.dart' show Unicode;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

/// A number that counts up from zero on the day's first view only.
class MeNumber extends StatelessWidget {
  const MeNumber({
    required this.value,
    required this.style,
    required this.count,
    super.key,
  });

  final int value;
  final TextStyle style;
  final bool count;

  static final _format = NumberFormat.decimalPattern('en_US');

  /// «1,240», in Latin digits.
  static String format(int value) => _format.format(value);

  @override
  Widget build(BuildContext context) {
    final style = this.style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (!count) return Text(_format.format(value), style: style);
    // Zero until it is in sight, then it counts, as the design has it: a
    // number that counted while off-screen is a number nobody saw move.
    return WhenSeen(
      builder: (context, seen) => seen
          ? CountUp(
              value: value,
              builder: (context, shown) =>
                  Text(_format.format(shown), style: style),
            )
          : Text(_format.format(0), style: style),
    );
  }
}

/// The name of a part of «أنا», over it.
class MeHeading extends StatelessWidget {
  const MeHeading(this.title, {this.action, super.key});

  final String title;

  /// At its end: «عرض الكل».
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(
      start: AppSpacing.xs,
      bottom: AppSpacing.md,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: context.texts.title),
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// The name with its pencil, the email and whether it is confirmed, or «ضيف»
/// («حساب تجربة» for a trial code's), and since when.
class MeIdentity extends StatelessWidget {
  const MeIdentity({
    required this.profile,
    required this.guest,
    required this.onEditName,
    required this.onVerify,
    this.trial = false,
    super.key,
  });

  final Profile profile;
  final bool guest;
  final bool trial;
  final VoidCallback onEditName;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final email = profile.email;
    final since = profile.learningSince;
    return Padding(
      padding: context.contentPadding(
        const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.xl - AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.xl - AppSpacing.xs,
          0,
        ),
        maxWidth: AppSizes.overviewMaxWidth,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(profile.name, style: texts.display),
                ),
              ),
              IconButton(
                tooltip: 'me_edit_name'.tr(),
                onPressed: onEditName,
                color: colors.textSecondary,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: AppSizes.iconMd - 4,
                ),
              ),
            ],
          ),
          if (trial)
            Text(
              'me_trial'.tr(),
              style: texts.body.copyWith(color: colors.textSecondary),
            )
          else if (guest || email == null)
            Text(
              'me_guest'.tr(),
              style: texts.body.copyWith(color: colors.textSecondary),
            )
          else
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs + 2,
              children: [
                Text(
                  email,
                  textDirection: TextDirection.ltr,
                  style: texts.body.copyWith(
                    color: colors.textSecondary,
                    fontSize: 14,
                    height: 22 / 14,
                  ),
                ),
                if (profile.emailVerified)
                  _Chip(
                    icon: AppIcon.check,
                    label: 'me_verified'.tr(),
                    tone: colors.success,
                  )
                else
                  Semantics(
                    button: true,
                    onTap: onVerify,
                    label: 'me_unverified_semantics'.tr(),
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onVerify,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Center(
                          widthFactor: 1,
                          child: _Chip(
                            icon: AppIcon.infoCircle,
                            label: 'me_unverified'.tr(),
                            tone: colors.info,
                            trailing: true,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          if (since != null)
            Text(
              'me_since'.tr(
                args: [formatMonthYear(since, context.locale.languageCode)],
              ),
              style: texts.caption.copyWith(color: colors.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.tone,
    this.trailing = false,
  });

  final AppIcon icon;
  final String label;
  final ToneColors tone;

  /// It opens something: a chevron follows.
  final bool trailing;

  static const _height = 28.0;

  @override
  Widget build(BuildContext context) => Container(
    height: _height,
    padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.sm),
    decoration: BoxDecoration(
      color: tone.surface,
      borderRadius: BorderRadius.circular(_height / 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIconView(icon, size: 14, color: tone.text),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: context.texts.captionStrong.copyWith(
            color: tone.text,
            fontSize: 12,
            height: 16 / 12,
          ),
        ),
        if (trailing) ...[
          const SizedBox(width: AppSpacing.xxs),
          Icon(Icons.chevron_right_rounded, size: 16, color: tone.text),
        ],
      ],
    ),
  );
}

/// A guest's progress lives on this phone only: the guide asks for an account.
class GuestCard extends StatelessWidget {
  const GuestCard({required this.onCreateAccount, super.key});

  final VoidCallback onCreateAccount;

  static const _guide = 80.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return RaisedCard(
      color: colors.info.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(
                child: Mascot(size: _guide, waving: true, sparkles: false),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIconView(
                      AppIcon.phone,
                      size: AppSizes.iconMd - 4,
                      color: colors.info.fill,
                    ),
                    const SizedBox(height: AppSpacing.xs + 2),
                    Text(
                      'me_guest_note'.tr(),
                      style: context.texts.bodyStrong.copyWith(
                        color: colors.info.text,
                        fontSize: 17,
                        height: 27 / 17,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md + 2),
          AppButton(
            label: 'me_create_account'.tr(),
            onPressed: () {
              AppHaptics.selectionClick();
              onCreateAccount();
            },
          ),
        ],
      ),
    );
  }
}

/// The active track: its name and level, its units as islands, and the way
/// to another track, or another grade.
class TrackCard extends StatelessWidget {
  const TrackCard({
    required this.track,
    required this.onSwitch,
    required this.onGrade,
    super.key,
  });

  final ProfileTrack track;
  final VoidCallback onSwitch;
  final VoidCallback onGrade;

  static const _badge = 30.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final ink = colors.onPrimaryStrong;
    final unit = 'me_track_unit'.tr(
      namedArgs: {'unit': '${track.unit}', 'units': '${track.units}'},
    );
    return RaisedCard(
      gradient: heroGradient(colors.primary),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg + AppSpacing.xxs,
        AppSpacing.lg,
        AppSpacing.lg + AppSpacing.xxs,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'me_current_track'.tr(),
            style: texts.caption.copyWith(color: ink),
          ),
          Semantics(
            header: true,
            child: Text(
              contentText(track.title),
              style: texts.title.copyWith(color: ink),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Container(
                constraints: const BoxConstraints(minHeight: _badge),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(_badge / 2),
                ),
                child: Text(
                  track.isSchool ? track.levelName : track.levelLabel,
                  // On white in the dark too.
                  style: texts.captionStrong.copyWith(
                    color: colors.primary.edge,
                  ),
                ),
              ),
              if (!track.isSchool && track.levelName.isNotEmpty)
                Text(track.levelName, style: texts.body.copyWith(color: ink)),
              if (track.isSchool)
                _GlassButton(label: 'me_change_grade'.tr(), onPressed: onGrade),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            label: 'me_track_progress'.tr(),
            value: unit,
            child: ExcludeSemantics(
              child: IslandChain(unit: track.unit, units: track.units),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              ExcludeSemantics(
                child: Text(unit, style: texts.bodyStrong.copyWith(color: ink)),
              ),
              _GlassButton(
                label: 'me_switch_track'.tr(),
                icon: Icons.swap_horiz_rounded,
                onPressed: onSwitch,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small action on a coloured card.
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.onPrimaryStrong;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: ink.withValues(alpha: .2),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      icon: icon == null ? null : Icon(icon, size: AppSizes.iconMd - 4),
      label: Text(label),
    );
  }
}

/// «بنك الكلمات»: how many words, and how many are due; it opens «تدرّب».
class WordBankRow extends StatelessWidget {
  const WordBankRow({required this.tally, required this.onPressed, super.key});

  final WordBankTally tally;
  final VoidCallback onPressed;

  static const _plant = 64.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return RaisedCard(
      color: colors.success.surface,
      onTap: () {
        AppHaptics.selectionClick();
        onPressed();
      },
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          const DrawingView(Drawing.plant2, height: _plant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('me_word_bank'.tr(), style: texts.bodyStrong),
                Text(
                  'me_word_bank_line'.tr(
                    namedArgs: {
                      'words': 'me_bank_words'.plural(tally.words),
                      'due': 'me_bank_due'.plural(tally.due),
                    },
                  ),
                  style: texts.caption.copyWith(color: colors.textPrimary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
        ],
      ),
    );
  }
}

/// «نتائج الاختبارات»: the level placed at, when, and how long before it can
/// be taken again, or the way to take it again.
class TestsCard extends StatelessWidget {
  const TestsCard({
    required this.result,
    this.earlier = const [],
    required this.now,
    required this.draw,
    required this.onRetest,
    super.key,
  });

  final PlacementResult result;

  /// The tests before it, the newest first.
  // ASSUMPTION(design): the design draws the last one alone.
  final List<TakenPlacement> earlier;
  final DateTime now;

  /// The wait's ring draws itself: the day's first view.
  final bool draw;
  final VoidCallback onRetest;

  static const _level = 62.0;
  static const _ring = 52.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final left = result.daysLeft(now);
    final share = result.waitDays <= 0
        ? 0.0
        : (left / result.waitDays).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MeHeading('me_tests'.tr()),
        RaisedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Semantics(
                    label: 'me_level_semantics'.tr(args: [result.level]),
                    excludeSemantics: true,
                    child: PressDown(
                      edge: colors.primary.edge,
                      radius: _level * .34,
                      thickness: AppSizes.cardEdge,
                      enabled: false,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryStrong,
                          borderRadius: BorderRadius.circular(_level * .34),
                        ),
                        child: SizedBox.square(
                          dimension: _level,
                          child: Center(
                            child: MediaQuery.withNoTextScaling(
                              child: Text(
                                result.level,
                                textDirection: TextDirection.ltr,
                                style: texts.title.copyWith(
                                  color: colors.onPrimaryStrong,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('me_placement'.tr(), style: texts.bodyStrong),
                        Text(
                          formatDay(
                            result.takenAt,
                            context.locale.languageCode,
                          ),
                          style: texts.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (left > 0)
                    Semantics(
                      label: 'me_retest_semantics'.tr(
                        namedArgs: {
                          'left': 'me_days'.plural(left),
                          'wait': 'me_days'.plural(result.waitDays),
                        },
                      ),
                      excludeSemantics: true,
                      child: SizedBox(
                        width: 84,
                        child: Column(
                          children: [
                            SizedBox.square(
                              dimension: _ring,
                              // The key matters: a builder already in the tree
                              // only animates when its end changes, so the ring
                              // is built afresh the moment it is in sight.
                              child: WhenSeen(
                                builder: (context, seen) =>
                                    TweenAnimationBuilder<double>(
                                      key: ValueKey(seen),
                                      tween: Tween(
                                        begin: draw && seen ? 0 : share,
                                        end: share,
                                      ),
                                      duration: AppMotion.resolve(
                                        context,
                                        AppMotion.countUp,
                                      ),
                                      curve: AppMotion.smoothOut,
                                      builder: (context, value, child) =>
                                          CustomPaint(
                                            painter: _WaitRing(
                                              share: value,
                                              track: colors.border,
                                              fill: colors.ice.fill,
                                            ),
                                            child: child,
                                          ),
                                      child: Center(
                                        child: Text(
                                          '$left',
                                          style: texts.bodyStrong,
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'me_retest_in'.plural(left),
                              textAlign: TextAlign.center,
                              style: texts.caption.copyWith(
                                color: colors.textSecondary,
                                fontSize: 12,
                                height: 18 / 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              if (left <= 0) ...[
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'me_retest'.tr(),
                  onPressed: onRetest,
                  variant: AppButtonVariant.secondary,
                ),
              ],
              if (earlier.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Divider(height: 1, color: colors.border),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'me_tests_earlier'.tr(),
                  style: texts.captionStrong.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                for (final test in earlier)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatDay(
                              test.takenAt,
                              context.locale.languageCode,
                            ),
                            style: texts.caption,
                          ),
                        ),
                        Text(
                          test.level,
                          textDirection: TextDirection.ltr,
                          style: texts.captionStrong,
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _WaitRing extends CustomPainter {
  _WaitRing({required this.share, required this.track, required this.fill});

  final double share;
  final Color track;
  final Color fill;

  static const _width = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(rect, 0, math.pi * 2, false, paint..color = track)
      ..drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * share,
        false,
        paint..color = fill,
      );
  }

  @override
  bool shouldRepaint(_WaitRing old) =>
      old.share != share || old.track != track || old.fill != fill;
}

/// One row of «أنا»'s menu: its icon in a square, the label, a chevron.
class MeMenuRow extends StatelessWidget {
  const MeMenuRow({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tile,
    this.badge,
    this.below,
    super.key,
  });

  final IconData icon;
  final String label;

  /// The square's colour; grey when null.
  final TileColors? tile;
  final VoidCallback onPressed;

  /// What is new behind it, at its end.
  final Widget? badge;

  /// What sits under the row: the account number.
  final Widget? below;

  static const _height = 60.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _height),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                IconSquare(icon, tile: tile),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(label, style: context.texts.bodyStrong)),
                ?badge,
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
      ?below,
    ],
  );
}

/// «رقم حسابك» under the WhatsApp row, with a copy that says it copied.
class AccountNumberLine extends StatefulWidget {
  const AccountNumberLine({required this.number, super.key});

  final String number;

  @override
  State<AccountNumberLine> createState() => _AccountNumberLineState();
}

class _AccountNumberLineState extends State<AccountNumberLine> {
  var _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.number));
    if (!mounted) return;
    setState(() => _copied = true);
    if (!mounted) return;
    await SemanticsService.sendAnnouncement(
      View.of(context),
      'me_copied_semantics'.tr(),
      Directionality.of(context),
    );
    await Future<void>.delayed(AppMotion.copiedHold);
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg + IconSquare.side + AppSpacing.md,
        0,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'me_account_number'.tr(args: ['']),
                children: [
                  TextSpan(
                    text: '${Unicode.LRI}${widget.number}${Unicode.PDI}',
                    style: texts.bodyStrong.copyWith(
                      color: colors.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              style: texts.body.copyWith(
                color: colors.textSecondary,
                fontSize: 14,
                height: 22 / 14,
              ),
            ),
          ),
          Semantics(
            button: true,
            onTap: _copy,
            label: _copied
                ? 'me_copied_semantics'.tr()
                : 'me_copy_semantics'.tr(args: [widget.number]),
            excludeSemantics: true,
            child: TextButton.icon(
              onPressed: _copy,
              style: TextButton.styleFrom(
                foregroundColor: _copied ? colors.success.text : null,
              ),
              icon: Icon(
                _copied ? Icons.check_rounded : Icons.copy_rounded,
                size: 18,
              ),
              label: Text(_copied ? 'me_copied'.tr() : 'me_copy'.tr()),
            ),
          ),
        ],
      ),
    );
  }
}
