import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:flutter/material.dart';

/// What a [SayButton] sits on.
enum SayLook {
  /// Blue on a soft blue circle: on a page or a card.
  soft,

  /// Blue on a white circle: on something tinted.
  light,

  /// White on a thick blue key with a white rim: a card's first sound.
  key,

  /// Blue on a white circle in both themes: on a coloured block.
  hero,
}

/// The round button that says something aloud, everywhere in the app. While
/// [playing] a ring glows around it; [failed] crosses its speaker out.
class SayButton extends StatelessWidget {
  const SayButton({
    required this.label,
    required this.onTap,
    this.size = 44,
    this.look = SayLook.soft,
    this.playing = false,
    this.failed = false,
    this.over,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final double size;
  final SayLook look;
  final bool playing;
  final bool failed;

  /// Drawn over the button, as big as it is: a ring that fills.
  final Widget? over;

  static const _halo = 4.0;
  static const _rim = 5.0;
  static const _icon = .48;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = colors.info;
    final (ground, ink) = switch (look) {
      SayLook.soft => (tone.surface, tone.fill),
      SayLook.light => (colors.surface, tone.fill),
      SayLook.key => (tone.strong, colors.onPrimaryStrong),
      SayLook.hero => (colors.onPrimaryStrong, tone.strong),
    };
    final key = look == SayLook.key;
    final face = AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.quick),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ground,
        shape: BoxShape.circle,
        border: key ? Border.all(color: colors.surface, width: _rim) : null,
        boxShadow: [
          BoxShadow(
            color: playing
                ? tone.fill.withValues(alpha: .25)
                : tone.fill.withValues(alpha: 0),
            spreadRadius: playing ? _halo : 0,
          ),
        ],
      ),
      child: AppIconView(
        failed ? AppIcon.volumeOff : AppIcon.volume,
        size: size * _icon,
        color: ink,
      ),
    );
    final over = this.over;
    final button = over == null
        ? face
        : Stack(
            clipBehavior: Clip.none,
            children: [
              face,
              Positioned.fill(child: over),
            ],
          );
    return Semantics(
      button: true,
      onTap: onTap,
      toggled: playing ? true : null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSizes.minTapTarget,
            minHeight: AppSizes.minTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: key
                ? PressDown.oval(
                    edge: tone.edge,
                    enabled: onTap != null,
                    child: button,
                  )
                : button,
          ),
        ),
      ),
    );
  }
}
