import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:flutter/material.dart';

/// One age of [childAges], as onboarding and the parent's «اسم الطفل وعمره»
/// offer it.
class ChildAgePill extends StatelessWidget {
  const ChildAgePill({
    super.key,
    required this.age,
    required this.selected,
    required this.onTap,
  });

  final int age;
  final bool selected;
  final VoidCallback onTap;

  static const _height = 48.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ChoiceSurface(
      selected: selected,
      onTap: onTap,
      shape: ChoiceShape.pill,
      semanticLabel: 'onboarding_child_age_label'.tr(
        namedArgs: {'age': '$age'},
      ),
      child: SizedBox(
        height: _height,
        child: Center(
          child: Text(
            '$age',
            style: context.texts.bodyStrong.copyWith(
              color: selected ? colors.onPrimaryStrong : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
