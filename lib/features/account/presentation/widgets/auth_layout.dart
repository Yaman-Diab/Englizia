import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/sea_band.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:flutter/material.dart';

/// The frame of the account screens: a blue sea with the title and the guide
/// ([header]), the form as a sheet over its foot, and a footer that rides on
/// the keyboard, so the body shrinks above it and a snack bar floats over the
/// button.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    required this.onBack,
    required this.body,
    required this.footer,
    this.header,
    this.closes = false,
    super.key,
  });

  /// Null while something is being sent.
  final VoidCallback? onBack;

  /// A screen opened from a link has nothing to go back to: it closes.
  final bool closes;

  /// None on a screen with a drawing of its own.
  final AuthHeader? header;
  final Widget body;
  final Widget footer;

  static const _topBarHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final back = HeroRoundButton(
      icon: closes ? Icons.close_rounded : Icons.arrow_back_rounded,
      label: closes ? 'common_close'.tr() : 'common_back'.tr(),
      onPressed: onBack,
      solid: true,
    );
    final header = this.header;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: Padding(
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Entrance(
            motion: EntranceMotion.up,
            delay: FormEntrance.action,
            child: footer,
          ),
        ),
      ),
      body: header == null
          ? _plain(context, back)
          : SheetPage(
              onDark: true,
              sky: context.colors.primary.strong,
              maxWidth: AppSizes.contentMaxWidth,
              padding: _padding,
              head: _Head(back: back, header: header),
              children: [body],
            ),
    );
  }

  static const _padding = EdgeInsetsDirectional.fromSTEB(
    AppSpacing.xl,
    0,
    AppSpacing.xl,
    AppSpacing.lg + AppSpacing.xs,
  );

  Widget _plain(BuildContext context, Widget back) => SafeArea(
    bottom: false,
    child: Column(
      children: [
        SizedBox(
          height: _topBarHeight,
          child: Padding(
            padding: context.contentPadding(
              const EdgeInsetsDirectional.only(start: AppSpacing.lg),
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: back,
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: context.contentPadding(_padding),
            child: body,
          ),
        ),
      ],
    ),
  );
}

/// The sea behind the title, the guide on its island at the end.
class _Head extends StatelessWidget {
  const _Head({required this.back, required this.header});

  final Widget back;
  final AuthHeader header;

  /// From the column's end to the island's middle.
  static const _island = 84.0;

  /// The guide's feet are a little into the grass.
  static const _feet = SeaBand.ground - 8;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: SeaBand(
          deep: true,
          islandEnd:
              ContentWidth.marginIn(MediaQuery.sizeOf(context).width) + _island,
        ),
      ),
      SafeArea(
        bottom: false,
        child: Padding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.sm,
              0,
              _feet,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(alignment: AlignmentDirectional.centerStart, child: back),
              header,
            ],
          ),
        ),
      ),
    ],
  );
}

/// The title and its line at the start, over the sea, the guide on the island
/// at the end. [compact] folds the line away and shrinks the guide, so the
/// fields come up while the keyboard is open (design "Login v2").
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    required this.title,
    required this.expression,
    this.subtitle,
    this.line,
    this.prop = MascotProp.none,
    this.waving = false,
    this.compact = false,
    super.key,
  }) : assert(subtitle == null || line == null, 'One line under the title');

  final String title;
  final String? subtitle;

  /// In place of [subtitle], when it is more than words.
  final Widget? line;
  final MascotExpression expression;
  final MascotProp prop;

  final bool waving;
  final bool compact;

  static const _mascot = 108.0;
  static const _compactMascot = 64.0;

  /// Keeps the words over the waves.
  static const _overWaves = AppSpacing.xxl;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final ink = colors.onPrimaryStrong;
    final line =
        this.line ??
        switch (subtitle) {
          final subtitle? => Text(
            subtitle,
            style: texts.body.copyWith(color: ink),
          ),
          null => null,
        };
    return Entrance(
      motion: EntranceMotion.up,
      delay: FormEntrance.header,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                top: AppSpacing.sm,
                bottom: _overWaves,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: texts.display.copyWith(color: ink),
                    ),
                  ),
                  if (line != null)
                    SmoothSize(
                      duration: AppMotion.fast,
                      curve: AppMotion.out,
                      alignment: AlignmentDirectional.topStart,
                      child: compact
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsetsDirectional.only(
                                top: AppSpacing.xs,
                              ),
                              child: line,
                            ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          // As wide as the island on its end's side, whatever the guide's
          // size, so it stands in the middle.
          SizedBox(
            width: _Head._island + _mascot / 2,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                end: _Head._island - _mascot / 2,
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: compact ? _compactMascot : _mascot),
                duration: AppMotion.resolve(context, AppMotion.fast),
                curve: AppMotion.out,
                builder: (_, size, _) => Mascot(
                  expression: expression,
                  prop: prop,
                  waving: waving,
                  size: size,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The send button, anything [above] it while the keyboard is open (email
/// domains), and the switch to the other account screen under it while
/// the keyboard is closed (the keyboard would hide it).
class AuthFooter extends StatelessWidget {
  const AuthFooter({
    required this.keyboardOpen,
    required this.submit,
    this.switchLead,
    this.switchAction,
    this.onSwitch,
    this.above,
    this.link,
    this.onLink,
    super.key,
  });

  final bool keyboardOpen;
  final Widget submit;

  /// "Have an account?" and "Sign in", or the other way round; none when
  /// both are null.
  final String? switchLead;
  final String? switchAction;
  final VoidCallback? onSwitch;
  final Widget? above;

  /// A smaller way in under the switch («عندي رمز تجربة»), hidden with the
  /// keyboard as the switch is.
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: keyboardOpen
            ? null
            : Border(
                top: BorderSide(color: colors.border, width: AppSizes.outline),
              ),
      ),
      child: Padding(
        padding: context.contentPadding(
          const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xl,
            AppSpacing.sm + AppSpacing.xxs,
            AppSpacing.xl,
            AppSpacing.sm + AppSpacing.xxs,
          ),
        ),
        child: SmoothSize(
          duration: AppMotion.fast,
          curve: AppMotion.smoothOut,
          alignment: AlignmentDirectional.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (keyboardOpen && above != null) above!,
              submit,
              if (!keyboardOpen && switchAction != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                TextButton(
                  onPressed: onSwitch,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: switchLead ?? '',
                          style: texts.body.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const TextSpan(text: ' '),
                        TextSpan(
                          text: switchAction,
                          style: texts.bodyStrong.copyWith(
                            color: colors.primary.text,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              if (!keyboardOpen && link != null)
                TextButton(
                  onPressed: onLink,
                  child: Text(
                    link!,
                    textAlign: TextAlign.center,
                    style: texts.caption.copyWith(color: colors.primary.text),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
