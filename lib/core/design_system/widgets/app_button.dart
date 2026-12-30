import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/widgets/app_spinner.dart';
import 'package:flutter/material.dart';

enum AppButtonVariant {
  primary,
  secondary,
  text,

  /// A text button in the error color, for an action that loses something
  /// (sign out as a guest). Never the primary action of a screen.
  destructive,
}

/// What a primary button is about; its colours are the tone's strong block
/// and edge. [light] is the white one of a coloured card.
enum AppButtonTone { primary, success, error, ai, light }

/// [large] is the main call to action of a hero screen (welcome, onboarding);
/// [kids] the bigger one of kids mode (72 high, rounder, a title's text).
enum AppButtonSize { regular, large, kids }

/// The app button, built on Material buttons for semantics, focus and ripple.
/// A primary or a secondary one is a key: it stands on a thick edge and a
/// press puts it down ([PressDown]).
/// Disabled while [isLoading] or when [onPressed] is null.
///
/// Every button in the app waits the same way: while [isLoading] it keeps
/// its size and full color, takes no taps, and its label crossfades into an
/// [AppSpinner] in the label's color. Buttons outside this widget wrap their
/// label in [ButtonLoadingLabel] to match.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.tone = AppButtonTone.primary,
    this.icon,
    this.isLoading = false,
    this.isDone = false,
    this.expand = true,
    this.size = AppButtonSize.regular,
    this.focusNode,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;

  /// Of a primary button.
  final AppButtonTone tone;
  final IconData? icon;
  final bool isLoading;

  /// The action succeeded: the label becomes a check, the same way it
  /// becomes a spinner, just before the screen moves on.
  final bool isDone;
  final bool expand;
  final AppButtonSize size;

  /// To move the focus to the button, e.g. when it appears.
  final FocusNode? focusNode;

  static const _largeHeight = 56.0;
  static const _kidsHeight = 72.0;
  static const _kidsIconSize = 26.0;

  @override
  Widget build(BuildContext context) {
    final busy = isLoading || isDone;
    final callback = busy ? null : onPressed;
    final content = ButtonLoadingLabel(
      isLoading: isLoading,
      isDone: isDone,
      spinnerSize: size == AppButtonSize.regular
          ? AppSpinner.compactSize
          : AppSpinner.buttonSize,
      child: Text(label, textAlign: TextAlign.center),
    );
    // While loading, the button may hide its icon but not change size.
    final iconWidget = icon == null
        ? null
        : Opacity(opacity: busy ? 0 : 1, child: Icon(icon));
    final sizeStyle = switch (size) {
      AppButtonSize.regular => null,
      AppButtonSize.large => ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTapTarget, _largeHeight),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
        ),
      ),
      AppButtonSize.kids => ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.kidsMinTapTarget, _kidsHeight),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
        ),
        textStyle: WidgetStatePropertyAll(context.texts.title),
        iconSize: const WidgetStatePropertyAll(_kidsIconSize),
      ),
    };
    final block = _block(context.colors);
    final toned = switch (variant) {
      AppButtonVariant.destructive => TextButton.styleFrom(
        foregroundColor: context.colors.error.text,
      ),
      AppButtonVariant.primary when tone != AppButtonTone.primary =>
        FilledButton.styleFrom(
          backgroundColor: block.fill,
          foregroundColor: block.ink,
        ),
      _ => null,
    };
    final shaped = toned?.merge(sizeStyle) ?? sizeStyle;
    final style = busy ? _enabledLook(context, toned).merge(shaped) : shaped;

    final button = switch (variant) {
      AppButtonVariant.primary =>
        iconWidget == null
            ? FilledButton(
                onPressed: callback,
                focusNode: focusNode,
                style: style,
                child: content,
              )
            : FilledButton.icon(
                onPressed: callback,
                focusNode: focusNode,
                style: style,
                icon: iconWidget,
                label: content,
              ),
      AppButtonVariant.secondary =>
        iconWidget == null
            ? OutlinedButton(
                onPressed: callback,
                focusNode: focusNode,
                style: style,
                child: content,
              )
            : OutlinedButton.icon(
                onPressed: callback,
                focusNode: focusNode,
                style: style,
                icon: iconWidget,
                label: content,
              ),
      AppButtonVariant.text || AppButtonVariant.destructive =>
        iconWidget == null
            ? TextButton(
                onPressed: callback,
                focusNode: focusNode,
                style: style,
                child: content,
              )
            : TextButton.icon(
                onPressed: callback,
                focusNode: focusNode,
                style: style,
                icon: iconWidget,
                label: content,
              ),
    };

    final key = switch (variant) {
      AppButtonVariant.primary || AppButtonVariant.secondary => PressDown(
        edge: variant == AppButtonVariant.secondary
            ? context.colors.edge
            : onPressed == null && !busy
            ? context.colors.edge
            : block.edge,
        radius: _radius,
        thickness: AppSizes.keyEdge,
        enabled: callback != null,
        child: expand
            ? SizedBox(width: double.infinity, child: button)
            : button,
      ),
      _ => expand ? SizedBox(width: double.infinity, child: button) : button,
    };
    return key;
  }

  double get _radius =>
      size == AppButtonSize.kids ? AppRadius.xl : AppRadius.lg;

  ({Color fill, Color ink, Color edge}) _block(AppSemanticColors colors) {
    final on = colors.onPrimaryStrong;
    ({Color fill, Color ink, Color edge}) strong(ToneColors tone) =>
        (fill: tone.strong, ink: on, edge: tone.edge);
    return switch (tone) {
      AppButtonTone.primary => strong(colors.primary),
      AppButtonTone.success => strong(colors.success),
      AppButtonTone.error => strong(colors.error),
      AppButtonTone.ai => strong(colors.ai),
      AppButtonTone.light => (
        fill: on,
        ink: colors.primary.edge,
        edge: Color.alphaBlend(
          colors.primary.strong.withValues(alpha: _lightEdge),
          on,
        ),
      ),
    };
  }

  static const _lightEdge = .3;

  /// The variant's enabled colors, so a loading button does not fade like a
  /// disabled one.
  ButtonStyle _enabledLook(BuildContext context, ButtonStyle? toned) {
    final theme = Theme.of(context);
    final themed = switch (variant) {
      AppButtonVariant.primary =>
        toned?.merge(theme.filledButtonTheme.style) ??
            theme.filledButtonTheme.style,
      AppButtonVariant.secondary => theme.outlinedButtonTheme.style,
      AppButtonVariant.text => theme.textButtonTheme.style,
      AppButtonVariant.destructive =>
        toned?.merge(theme.textButtonTheme.style) ?? toned,
    };
    const enabled = <WidgetState>{};
    return ButtonStyle(
      backgroundColor: WidgetStatePropertyAll(
        themed?.backgroundColor?.resolve(enabled),
      ),
      foregroundColor: WidgetStatePropertyAll(
        themed?.foregroundColor?.resolve(enabled),
      ),
      side: WidgetStatePropertyAll(themed?.side?.resolve(enabled)),
    );
  }
}

/// A button's label that becomes an [AppSpinner] while [isLoading], or a
/// check once [isDone], without changing the button's size: the label keeps
/// its space, hidden, and the mark takes the label's color.
class ButtonLoadingLabel extends StatelessWidget {
  const ButtonLoadingLabel({
    required this.isLoading,
    required this.child,
    this.isDone = false,
    this.spinnerSize = AppSpinner.buttonSize,
    super.key,
  });

  final bool isLoading;
  final bool isDone;
  final Widget child;
  final double spinnerSize;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(context, AppMotion.quick);
    final marked = isLoading || isDone;
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedOpacity(
          opacity: marked ? 0 : 1,
          duration: duration,
          curve: AppMotion.out,
          child: ExcludeSemantics(excluding: marked, child: child),
        ),
        // Laid out only while needed: a spinner taller than the label must
        // not grow the button.
        if (isDone)
          Positioned.fill(
            child: OverflowBox(
              minWidth: 0,
              minHeight: 0,
              maxHeight: spinnerSize,
              maxWidth: spinnerSize,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: duration,
                curve: AppMotion.out,
                builder: (context, value, check) => Opacity(
                  opacity: value,
                  child: Transform.scale(
                    scale:
                        AppMotion.scaleMark + (1 - AppMotion.scaleMark) * value,
                    child: check,
                  ),
                ),
                child: Semantics(
                  label: 'common_done'.tr(),
                  child: AppIconView(
                    AppIcon.check,
                    size: spinnerSize,
                    color:
                        DefaultTextStyle.of(context).style.color ??
                        context.colors.onPrimaryStrong,
                  ),
                ),
              ),
            ),
          )
        else if (isLoading)
          Positioned.fill(
            child: OverflowBox(
              minWidth: 0,
              minHeight: 0,
              maxHeight: spinnerSize,
              maxWidth: spinnerSize,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: duration,
                curve: AppMotion.out,
                builder: (context, value, spinner) =>
                    Opacity(opacity: value, child: spinner),
                child: AppSpinner(
                  size: spinnerSize,
                  semanticLabel: 'common_loading'.tr(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
