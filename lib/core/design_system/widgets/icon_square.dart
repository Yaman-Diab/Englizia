import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:flutter/material.dart';

/// A row's or a tile's icon in a solid square of its category's colour, or in
/// grey without one. Decorative: the words beside it say the same.
class IconSquare extends StatelessWidget {
  const IconSquare(
    IconData this._data, {
    this.tile,
    this.size = side,
    super.key,
  }) : _app = null;

  const IconSquare.app(
    AppIcon this._app, {
    this.tile,
    this.size = side,
    super.key,
  }) : _data = null;

  final IconData? _data;
  final AppIcon? _app;
  final TileColors? tile;
  final double size;

  static const side = 38.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = tile?.background ?? colors.surface;
    final icon = size * .55;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tile?.icon ?? colors.textSecondary,
          borderRadius: BorderRadius.circular(size * .3),
        ),
        child: switch (_app) {
          final app? => AppIconView(app, size: icon, color: ink),
          null => Icon(_data, size: icon, color: ink),
        },
      ),
    );
  }
}

/// The line between two rows that start with an [IconSquare]: under the words
/// alone.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: AppSizes.outline,
    thickness: AppSizes.outline,
    indent: AppSpacing.lg + IconSquare.side + AppSpacing.md,
    endIndent: AppSpacing.lg,
    color: context.scheme.outlineVariant,
  );
}

/// Rows in one card, with a [RowDivider] between two.
class RowsCard extends StatelessWidget {
  const RowsCard({required this.rows, super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => RaisedCard(
    padding: const EdgeInsets.all(AppSizes.outline),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xl - AppSizes.outline),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const RowDivider(),
            row,
          ],
        ],
      ),
    ),
  );
}
