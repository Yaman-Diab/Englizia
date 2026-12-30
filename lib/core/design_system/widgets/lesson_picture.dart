import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/app_spinner.dart';
import 'package:englizia/core/media/kept_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A picture from the server, on a soft circle or, with a [radius], a rounded
/// square. Mock lessons name bundled files.
class LessonPicture extends StatelessWidget {
  const LessonPicture({required this.url, this.radius, super.key});

  final String url;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = this.radius;
    return ExcludeSemantics(
      child: Container(
        clipBehavior: radius == null ? Clip.none : Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.primary.surface,
          shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: radius == null ? null : BorderRadius.circular(radius),
        ),
        child: url.startsWith('http')
            ? Image(
                image: KeptMedia.image(url),
                fit: BoxFit.contain,
                loadingBuilder: (_, image, progress) =>
                    progress == null ? image : const AppSpinner(),
                errorBuilder: (context, _, _) => Center(
                  child: AppIconView(
                    AppIcon.infoCircle,
                    color: colors.textSecondary,
                  ),
                ),
              )
            : SvgPicture.asset(url),
      ),
    );
  }
}
