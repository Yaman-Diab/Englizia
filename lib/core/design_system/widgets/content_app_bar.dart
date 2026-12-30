import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:flutter/material.dart';

/// The bar of a page opened over another: the way back and a [title], in
/// line with the page's column on a tablet.
class ContentAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ContentAppBar({
    required this.title,
    required this.onBack,
    this.maxWidth = AppSizes.contentMaxWidth,
    super.key,
  });

  final String title;

  /// Null while the page can't be left.
  final VoidCallback? onBack;

  /// The page's own column.
  final double maxWidth;

  static const _height = 68.0;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final margin = ContentWidth.marginIn(
      MediaQuery.sizeOf(context).width,
      maxWidth: maxWidth,
    );
    return AppBar(
      // The page's own ground.
      forceMaterialTransparency: true,
      toolbarHeight: _height,
      leadingWidth: margin + AppSpacing.lg + AppSizes.minTapTarget,
      leading: Padding(
        padding: EdgeInsetsDirectional.only(start: margin + AppSpacing.lg),
        child: Center(
          child: IconButton(
            tooltip: 'common_back'.tr(),
            onPressed: onBack,
            style: IconButton.styleFrom(
              fixedSize: const Size.square(AppSizes.minTapTarget),
              backgroundColor: context.colors.surface,
              side: BorderSide(
                color: context.colors.border,
                width: AppSizes.outline,
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
      ),
      titleSpacing: AppSpacing.md,
      centerTitle: false,
      title: Text(
        title,
        style: context.texts.display.copyWith(
          color: context.colors.textPrimary,
        ),
      ),
    );
  }
}
