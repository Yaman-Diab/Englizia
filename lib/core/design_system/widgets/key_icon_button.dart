import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:flutter/material.dart';

/// A small light key with an icon, beside a screen's main button and as high
/// as it.
class KeyIconButton extends StatelessWidget {
  const KeyIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;

  /// Null leaves it faint and still.
  final VoidCallback? onPressed;

  static const _size = 56.0;
  static const _faint = .4;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? _faint : 1,
    child: Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: RaisedCard(
        onTap: onPressed,
        raised: true,
        radius: AppRadius.lg,
        padding: EdgeInsets.zero,
        child: SizedBox.square(
          dimension: _size,
          child: Icon(icon, color: context.colors.textPrimary),
        ),
      ),
    ),
  );
}
