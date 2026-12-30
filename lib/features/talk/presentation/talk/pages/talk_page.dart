import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/ai_spark.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:englizia/features/talk/presentation/talk/cubit/talk_cubit.dart';
import 'package:englizia/features/talk/presentation/widgets/talk_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «تحدّث» (requirements v3.0 §8.6, design "Talk"): the scenarios by unit, with
/// what the learner did in each. A conversation changes them and today's
/// count, so the page reads them again on return.
class TalkPage extends StatelessWidget {
  const TalkPage({required this.onOpen, super.key});

  final Future<void> Function(ScenarioCard scenario) onOpen;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TalkCubit>();
    return BlocBuilder<TalkCubit, TalkState>(
      builder: (context, state) => switch (state.load) {
        LoadStatus.loading => const AppStateView.loading(),
        LoadStatus.failure => AppStateView.error(
          message: state.failure.messageOrUnknown,
          onRetry: cubit.start,
        ),
        LoadStatus.ready => SheetPage(
          sky: context.colors.ai.strong,
          onDark: true,
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
          maxWidth: double.infinity,
          head: _Head(home: state.home!),
          children: [
            // ASSUMPTION(design): a track with no conversation yet.
            if (state.home!.units.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: AppStateView.empty(
                  message: 'talk_empty'.tr(),
                  icon: Icons.chat_bubble_outline_rounded,
                ),
              ),
            if (!state.online)
              Padding(
                padding: _sides(
                  context,
                ).add(const EdgeInsetsDirectional.only(bottom: AppSpacing.lg)),
                child: const _Offline(),
              ),
            for (final unit in state.home!.units)
              _Unit(
                unit: unit,
                state: state,
                onOpen: (scenario) async {
                  await onOpen(scenario);
                  await cubit.refresh();
                },
              ),
          ],
        ),
      },
    );
  }
}

EdgeInsetsGeometry _sides(BuildContext context) => context.contentPadding(
  const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.lg),
  maxWidth: AppSizes.overviewMaxWidth,
);

/// The violet head: what the tab is for, today's smart conversations, and the
/// guide, which talks too.
class _Head extends StatelessWidget {
  const _Head({required this.home});

  final TalkHome home;

  static const _guide = 140.0;
  static const _sunk = 18.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return HeroGround(
      tone: colors.ai,
      child: Padding(
        padding: _sides(context),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  top: AppSpacing.lg,
                  bottom: SheetPage.overlap + AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'tab_talk'.tr(),
                        style: texts.display.copyWith(
                          color: colors.onPrimaryStrong,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'talk_subtitle'.tr(),
                      style: texts.body.copyWith(color: colors.onPrimaryStrong),
                    ),
                    if ((home.quotaLeft, home.quotaTotal) case (
                      final left?,
                      final total?,
                    )) ...[
                      const SizedBox(height: AppSpacing.md),
                      _Quota(left: left, total: total),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const SizedBox(
              height: _guide + SheetPage.overlap - _sunk,
              child: Align(
                alignment: Alignment.topCenter,
                child: Mascot(
                  expression: MascotExpression.talk,
                  size: _guide,
                  animate: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Today's smart conversations: one spark each, the used ones faint, and the
/// count in words.
class _Quota extends StatelessWidget {
  const _Quota({required this.left, required this.total});

  final int left;
  final int total;

  /// More than this says it in words alone.
  static const _most = 5;
  static const _width = 34.0;
  static const _height = 30.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (total <= _most) ...[
          Wrap(
            spacing: AppSpacing.xs + AppSpacing.xxs,
            runSpacing: AppSpacing.xs,
            children: [
              for (var i = 0; i < total; i++)
                Container(
                  width: _width,
                  height: _height,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.onPrimaryStrong.withValues(
                      alpha: i < left ? 1 : .22,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: AiSpark(
                    size: AppSizes.iconSm,
                    color: i < left ? colors.ai.strong : colors.onPrimaryStrong,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
        ],
        Text(
          'talk_quota'.tr(namedArgs: {'left': '$left', 'total': '$total'}),
          style: context.texts.caption.copyWith(color: colors.onPrimaryStrong),
        ),
      ],
    );
  }
}

/// Offline, nothing starts: a conversation needs the internet (S §8.6).
class _Offline extends StatelessWidget {
  const _Offline();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md + AppSpacing.xxs,
          vertical: AppSpacing.sm + AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: colors.info.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            AppIconView(
              AppIcon.wifiOff,
              size: AppSizes.iconMd - AppSpacing.xs,
              color: colors.info.fill,
            ),
            const SizedBox(width: AppSpacing.sm + AppSpacing.xxs),
            Expanded(
              child: Text(
                'talk_offline'.tr(),
                style: context.texts.caption.copyWith(color: colors.info.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A unit's conversations: one takes the width, more stand side by side.
class _Unit extends StatelessWidget {
  const _Unit({required this.unit, required this.state, required this.onOpen});

  final TalkUnit unit;
  final TalkState state;
  final ValueChanged<ScenarioCard> onOpen;

  /// How much of the width a card takes beside others, so the next one shows.
  static const _share = .66;
  static const _widest = 280.0;

  @override
  Widget build(BuildContext context) {
    final sides = _sides(context);
    final width = math.min(MediaQuery.sizeOf(context).width * _share, _widest);
    Widget card(ScenarioCard scenario, {double? ratio}) => _Scenario(
      scenario: scenario,
      ratio: ratio,
      enabled: state.canOpen(scenario),
      quotaOut: state.quotaOut,
      onTap: () => onOpen(scenario),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: sides.add(
            const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
          ),
          child: Semantics(
            header: true,
            child: Text(
              'lesson_done_unit_title'.tr(
                namedArgs: {
                  'unit': '${unit.number}',
                  'title': contentText(unit.title),
                },
              ),
              style: context.texts.bodyStrong.copyWith(
                color: context.colors.textPrimary,
              ),
            ),
          ),
        ),
        if (unit.scenarios.length == 1)
          Padding(
            padding: sides,
            child: card(unit.scenarios.single, ratio: _Scenario.wide),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: sides,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [
                  for (final scenario in unit.scenarios)
                    SizedBox(width: width, child: card(scenario)),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

/// A conversation to have: who it is with and where, and what the learner did
/// in it. One not opened yet has lost its colours.
class _Scenario extends StatelessWidget {
  const _Scenario({
    required this.scenario,
    required this.enabled,
    required this.quotaOut,
    required this.onTap,
    this.ratio,
  });

  final ScenarioCard scenario;
  final bool enabled;
  final bool quotaOut;
  final VoidCallback onTap;

  /// The scene's width over its height.
  final double? ratio;

  static const wide = 358 / 144;
  static const _ratio = 236 / 164;
  static const _faded = .5;
  static const _gray = ColorFilter.matrix([
    .32, .54, .14, 0, 0, //
    .22, .64, .14, 0, 0, //
    .22, .54, .24, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final unlock = scenario.unlockUnit;
    final waitsForTomorrow =
        quotaOut && scenario.kind == TalkKind.ai && unlock == null;
    final faded = unlock != null || waitsForTomorrow;
    final subtitle = unlock != null
        ? 'talk_unlocks'.tr(namedArgs: {'unit': '$unlock'})
        : 'talk_with'.tr(
            namedArgs: {
              'name': scenario.character.name,
              'tasks': 'talk_tasks'.plural(scenario.taskCount),
            },
          );
    final scene = CharacterScene(
      character: scenario.character,
      kind: scenario.kind,
      alignment: Alignment.topCenter,
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: unlock != null
          ? 'talk_locked'.tr(
              namedArgs: {
                'title': contentText(scenario.title),
                'unit': '$unlock',
              },
            )
          : null,
      child: RaisedCard(
        onTap: enabled ? onTap : null,
        raised: true,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSizes.outline),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl - AppSizes.outline),
                ),
                child: AspectRatio(
                  aspectRatio: ratio ?? _ratio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (faded)
                        Opacity(
                          opacity: _faded,
                          child: ColorFiltered(
                            colorFilter: _gray,
                            child: scene,
                          ),
                        )
                      else
                        scene,
                      PositionedDirectional(
                        top: AppSpacing.md,
                        start: AppSpacing.md,
                        child: _Status(scenario: scenario),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contentText(scenario.title),
                    style: texts.bodyStrong.copyWith(color: colors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle,
                    style: texts.caption.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TalkKindLine(kind: scenario.kind),
                  if (waitsForTomorrow) ...[
                    const SizedBox(height: AppSpacing.xs),
                    const _Tomorrow(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tomorrow extends StatelessWidget {
  const _Tomorrow();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        AppIconView(
          AppIcon.clock,
          size: AppSizes.iconSm,
          color: colors.textSecondary,
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            'talk_quota_tomorrow'.tr(),
            style: context.texts.caption.copyWith(color: colors.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// On the scene's corner: a lock, «جديد», what the learner did at best, or ✓
/// when every task was done. Never by color alone: the words say it.
class _Status extends StatelessWidget {
  const _Status({required this.scenario});

  final ScenarioCard scenario;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (scenario.locked) {
      return Container(
        width: ScenePill.height + AppSpacing.sm,
        height: ScenePill.height + AppSpacing.sm,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
        ),
        child: AppIconView(
          AppIcon.lock,
          size: AppSizes.iconSm + AppSpacing.xs,
          color: colors.textSecondary,
        ),
      );
    }
    final best = scenario.bestDone;
    final all = best != null && best >= scenario.taskCount;
    final ink = best == null || all
        ? colors.onPrimaryStrong
        : colors.textPrimary;
    return ScenePill(
      color: best == null
          ? colors.primaryStrong
          : all
          ? colors.success.strong
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (all) ...[
            Icon(Icons.check_rounded, size: AppSizes.iconSm, color: ink),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            best == null
                ? 'talk_new'.tr()
                : 'talk_done_of'.tr(
                    namedArgs: {
                      'done': '$best',
                      'total': '${scenario.taskCount}',
                    },
                  ),
            style: context.texts.captionStrong.copyWith(color: ink),
          ),
        ],
      ),
    );
  }
}
