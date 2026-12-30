import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The redesign's drawings (ADR 33): soft cartoon, light from the upper left.
/// Written to `assets/illustrations/` by `tool/illustrations/export.mjs`; the
/// sources are beside it. [ratio] is width over height.
enum Drawing {
  tree('tree', 76 / 80),
  pine('pine', 56 / 74),
  barn('barn', 118 / 90),
  hay('hay', 56 / 34),
  cow('cow', 98 / 66),
  fence('fence', 82 / 28),
  flowerCoral('flower_coral', 16 / 28),
  flowerAmber('flower_amber', 16 / 28),
  flowerBlue('flower_blue', 16 / 28),
  cloud('cloud', 92 / 54),
  sun('sun', 1),
  housePeach('house_peach', 104 / 108),
  houseBlue('house_blue', 104 / 108),

  /// A word growing in memory, from a sprout to a tree with fruit.
  plant0('plant_0', 88 / 122),
  plant1('plant_1', 88 / 122),
  plant2('plant_2', 88 / 122),
  plant3('plant_3', 88 / 122),
  plant4('plant_4', 88 / 122),

  /// People, to the waist.
  adult('adult', 250 / 236),
  kid('kid', 250 / 236),
  pupil('pupil', 250 / 236),
  jake('jake', 250 / 236),
  lina('lina', 250 / 236),
  sami('sami', 250 / 236),
  maya('maya', 250 / 236),

  /// Whole scenes with someone in them, wide.
  sceneBox('scene_box', 340 / 200),
  sceneStreet('scene_street', 340 / 200),
  sceneMarket('scene_market', 340 / 200),
  sceneCafe('scene_cafe', 340 / 200),

  /// The same for a card's top.
  stripBox('strip_box', 360 / 92),
  stripStreet('strip_street', 360 / 92),
  stripMarket('strip_market', 360 / 92),
  stripCafe('strip_cafe', 360 / 92);

  const Drawing(this._file, this.ratio);

  final String _file;
  final double ratio;

  String get asset => 'assets/illustrations/$_file.svg';

  /// The scene a person stands in.
  Drawing? get scene => switch (this) {
    jake => sceneBox,
    lina => sceneStreet,
    sami => sceneMarket,
    maya => sceneCafe,
    _ => null,
  };

  static Drawing? ofAsset(String? asset) => asset == null
      ? null
      : values.where((drawing) => drawing.asset == asset).firstOrNull;

  static const plants = [plant0, plant1, plant2, plant3, plant4];
}

/// A [Drawing] at [height], or filling its box as [fit] says when null.
/// Decorative: never read out, and never mirrored.
class DrawingView extends StatelessWidget {
  const DrawingView(
    this.drawing, {
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    super.key,
  });

  final Drawing drawing;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    drawing.asset,
    height: height,
    width: height == null ? null : height! * drawing.ratio,
    fit: fit,
    alignment: alignment,
    excludeFromSemantics: true,
  );
}
