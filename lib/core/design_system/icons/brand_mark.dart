import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Sign-in providers' marks, drawn as their brand guidelines ask: Google's
/// in its four colors, Apple's in the text color, Telegram's blue disc with
/// its white plane. Decorative: the button's label names the provider.
enum BrandMark { google, apple, telegram }

class BrandMarkView extends StatelessWidget {
  const BrandMarkView(this.mark, {this.size = 22, super.key});

  final BrandMark mark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final svg = switch (mark) {
      BrandMark.google => _google,
      BrandMark.apple => _apple,
      BrandMark.telegram => _telegram,
    };
    return ExcludeSemantics(
      child: SvgPicture.string(
        svg,
        width: size,
        height: size,
        colorFilter: mark == BrandMark.apple
            ? ColorFilter.mode(context.colors.textPrimary, BlendMode.srcIn)
            : null,
      ),
    );
  }

  static const _google =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">'
      '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85'
      'C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19'
      'C12.43 13.72 17.74 9.5 24 9.5z"/>'
      '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02'
      'h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 '
      '7.09-17.65z"/>'
      '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14'
      '.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78'
      'l7.97-6.19z"/>'
      '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6'
      'c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19'
      'C6.51 42.62 14.62 48 24 48z"/>'
      '</svg>';

  static const _telegram =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '<circle cx="12" cy="12" r="9" fill="#FFFFFF"/>'
      '<path fill="#26A5E4" d="M11.944 0A12 12 0 0 0 0 12a12 12 0 0 0 12 12 '
      '12 12 0 0 0 12-12A12 12 0 0 0 12 0a12 12 0 0 0-.056 0zm4.962 7.224c.1-'
      '.002.321.023.465.14a.506.506 0 0 1 .171.325c.016.093.036.306.02.472-.18 '
      '1.898-.962 6.502-1.36 8.627-.168.9-.499 1.201-.82 1.23-.696.065-1.225-.46'
      '-1.9-.902-1.056-.693-1.653-1.124-2.678-1.8-1.185-.78-.417-1.21.258-1.91.'
      '177-.184 3.247-2.977 3.307-3.23.007-.032.014-.15-.056-.212s-.174-.041-.249'
      '-.024c-.106.024-1.793 1.14-5.061 3.345-.48.33-.913.49-1.302.48-.428-.008'
      '-1.252-.241-1.865-.44-.752-.245-1.349-.374-1.297-.789.027-.216.325-.437.'
      '893-.663 3.498-1.524 5.83-2.529 6.998-3.014 3.332-1.386 4.025-1.627 4.476'
      '-1.635z"/></svg>';

  static const _apple =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '<path fill="#000000" d="M12.152 6.896c-.948 0-2.415-1.078-3.96-1.04'
      '-2.04.027-3.91 1.183-4.961 3.014-2.117 3.675-.546 9.103 1.519 12.09 '
      '1.013 1.454 2.208 3.09 3.792 3.039 1.52-.065 2.09-.987 3.935-.987 '
      '1.831 0 2.35.987 3.96.948 1.637-.026 2.676-1.48 3.676-2.948 1.156-1.688 '
      '1.636-3.325 1.662-3.415-.039-.013-3.182-1.221-3.22-4.857-.026-3.04 '
      '2.48-4.494 2.597-4.559-1.429-2.09-3.623-2.324-4.39-2.376-2-.156-3.675 '
      '1.09-4.61 1.09zM15.53 3.83c.843-1.012 1.4-2.427 1.245-3.83-1.207.052'
      '-2.662.805-3.532 1.818-.78.896-1.454 2.338-1.273 3.714 1.338.104 '
      '2.715-.688 3.559-1.701"/>'
      '</svg>';
}
