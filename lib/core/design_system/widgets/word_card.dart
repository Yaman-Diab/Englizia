import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:flutter/material.dart';

/// A word's card in a lesson (ADR 33): its picture, the sound's key across the
/// picture's foot with something [beside] it, and the words under.
class WordCardFace extends StatelessWidget {
  const WordCardFace({
    required this.picture,
    required this.children,
    this.say,
    this.beside,
    this.minHeight = 0,
    super.key,
  });

  final Widget picture;

  /// [sayWidth] wide.
  final Widget? say;
  final Widget? beside;
  final List<Widget> children;
  final double minHeight;

  static const sayWidth = 76.0;
  static const double radius = AppRadius.xl + AppSpacing.xs;
  static const _ratio = 16 / 11;
  static const _pad = AppSpacing.lg + AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final say = this.say;
    final beside = this.beside;
    return CardGround(
      minHeight: minHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: _ratio, child: picture),
                  SizedBox(
                    height: say == null ? _pad : sayWidth / 2 + AppSpacing.sm,
                  ),
                ],
              ),
              if (say != null)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: 0,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Spacer(),
                      say,
                      Expanded(
                        child: beside == null
                            ? const SizedBox.shrink()
                            : Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: AppSpacing.md,
                                  ),
                                  child: beside,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              _pad,
              AppSpacing.xs,
              _pad,
              _pad,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// The white a word's card is on, its corners rounder than a page's cards.
class CardGround extends StatelessWidget {
  const CardGround({required this.child, this.minHeight = 0, super.key});

  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(WordCardFace.radius),
        border: Border.all(color: colors.border, width: AppSizes.outline),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(WordCardFace.radius),
      ),
      child: child,
    );
  }
}

/// The word itself, as big as fits on its line.
class WordName extends StatelessWidget {
  const WordName(this.word, {this.color, this.size = 40, super.key});

  final String word;

  /// The page's ink when null.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      word,
      textDirection: TextDirection.ltr,
      locale: const Locale('en'),
      style: context.texts.display.copyWith(
        fontSize: size,
        height: 1.3,
        color: color ?? context.colors.textPrimary,
      ),
    ),
  );
}

/// What a word means, with its kind beside it.
class WordMeaning extends StatelessWidget {
  const WordMeaning(this.meaning, {this.kind, super.key});

  final String meaning;
  final String? kind;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm + AppSpacing.xxs,
      runSpacing: AppSpacing.xs,
      children: [
        Text(
          meaning,
          textAlign: TextAlign.center,
          style: context.texts.title.copyWith(
            color: context.colors.textPrimary,
          ),
        ),
        if (kind case final kind?) WordKindTag(kind),
      ],
    ),
  );
}

/// «اسم», «فعل»: what kind of word it is.
class WordKindTag extends StatelessWidget {
  const WordKindTag(this.kind, {super.key});

  final String kind;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.soft,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: Text(
        kind,
        style: context.texts.captionStrong.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
    ),
  );
}

/// «في جملة»: the word in a sentence on a soft box, with its sound, and what
/// goes under it.
class SentenceBox extends StatelessWidget {
  const SentenceBox({
    required this.sentence,
    this.say,
    this.children = const [],
    super.key,
  });

  final Widget sentence;
  final Widget? say;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.soft,
      borderRadius: BorderRadius.circular(AppRadius.xl),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'vocab_in_sentence'.tr(),
            style: context.texts.caption.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Expanded(child: sentence),
                if (say case final say?) ...[
                  const SizedBox(width: AppSpacing.sm),
                  say,
                ],
              ],
            ),
          ),
          ...children,
        ],
      ),
    ),
  );
}
