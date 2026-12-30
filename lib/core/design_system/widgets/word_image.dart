import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/letter_panel.dart';
import 'package:englizia/core/media/kept_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A word's picture, filling its box, or its first letter on a soft panel
/// where it has none or it can't load. Mock words name bundled files.
class WordImage extends StatelessWidget {
  const WordImage({
    required this.word,
    required this.url,
    this.letter = 96,
    super.key,
  });

  final String word;
  final String? url;

  /// How big the letter is.
  final double letter;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final panel = LetterPanel(word: word, size: letter);
    return ExcludeSemantics(
      child: url == null
          ? panel
          : ColoredBox(
              color: context.colors.tiles.neutral.background,
              child: url.startsWith('http')
                  ? Image(
                      image: KeptMedia.image(url),
                      fit: BoxFit.cover,
                      loadingBuilder: (_, image, progress) =>
                          progress == null ? image : const PictureSkeleton(),
                      errorBuilder: (_, _, _) => panel,
                    )
                  : SvgPicture.asset(url, fit: BoxFit.cover),
            ),
    );
  }
}

/// Where a picture is still loading: a slow pulse, still under reduce motion.
class PictureSkeleton extends StatefulWidget {
  const PictureSkeleton({super.key});

  @override
  State<PictureSkeleton> createState() => _PictureSkeletonState();
}

class _PictureSkeletonState extends State<PictureSkeleton>
    with SingleTickerProviderStateMixin {
  static const _low = .18;
  static const _high = .38;
  static const _still = .28;

  late final _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.characterPulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final border = context.colors.border;
    final still = AppMotion.reduceMotion(context);
    return Semantics(
      label: 'vocab_picture_loading'.tr(),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (_, _) => ColoredBox(
          color: border.withValues(
            alpha: still ? _still : _low + (_high - _low) * _pulse.value,
          ),
        ),
      ),
    );
  }
}
