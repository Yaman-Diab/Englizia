import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:flutter/material.dart';

/// The sky a word's cards lie on: a page's ground, under the status bar too.
class SkyGround extends StatelessWidget {
  const SkyGround({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final land = LandPalette.of(context);
    return StatusBarInk(
      onDark: Theme.of(context).brightness == Brightness.dark,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [land.skyTop, land.skyLow],
          ),
        ),
        child: SafeArea(child: child),
      ),
    );
  }
}
