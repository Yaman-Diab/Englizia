import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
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

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final margin = ContentWidth.marginIn(
      MediaQuery.sizeOf(context).width,
      maxWidth: maxWidth,
    );
    return AppBar(
      leadingWidth: margin + kToolbarHeight,
      leading: Padding(
        padding: EdgeInsetsDirectional.only(start: margin),
        child: IconButton(
          tooltip: 'common_back'.tr(),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      title: Text(title),
    );
  }
}
