import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/say_button.dart';
import 'package:englizia/core/design_system/widgets/word_card.dart';
import 'package:englizia/core/design_system/widgets/word_image.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/presentation/widgets/word_parts.dart';
import 'package:flutter/material.dart';

/// A review's card (ADR 33), one side of it: the word on a blue block, or on
/// the [back] its meaning on white under the word's green head.
// ASSUMPTION(design): the owner asked for the new identity here (2026-12-31);
// no picture of it was sent.
class FlipCard extends StatelessWidget {
  const FlipCard({
    required this.word,
    required this.back,
    required this.onFlip,
    required this.onSayWord,
    required this.onSaySentence,
    super.key,
  });

  final BankWord word;
  final bool back;
  final VoidCallback onFlip;
  final VoidCallback onSayWord;
  final VoidCallback onSaySentence;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: back ? wordSaid(word) : word.word,
    onTapHint: back ? null : 'practice_tap_meaning'.tr(),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onFlip,
      child: back
          ? _Back(
              word: word,
              onSayWord: onSayWord,
              onSaySentence: onSaySentence,
            )
          : _Front(word: word, onSayWord: onSayWord),
    ),
  );
}

/// The card's body on its thick edge: a block of [tone], or white with none.
class FlipSlab extends StatelessWidget {
  const FlipSlab({required this.child, this.tone, super.key});

  final ToneColors? tone;
  final Widget child;

  static const minHeight = 400.0;
  static const _edge = 8.0;
  static final _corners = BorderRadius.circular(WordCardFace.radius);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = this.tone;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone?.edge ?? colors.edge,
        borderRadius: _corners,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: _edge),
        child: Container(
          constraints: const BoxConstraints(minHeight: minHeight),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: tone == null ? colors.surface : null,
            gradient: tone == null ? null : heroGradient(tone),
            borderRadius: _corners,
          ),
          foregroundDecoration: tone == null
              ? BoxDecoration(
                  borderRadius: _corners,
                  border: Border.all(
                    color: colors.border,
                    width: AppSizes.outline,
                  ),
                )
              : null,
          child: child,
        ),
      ),
    );
  }
}

class _Front extends StatelessWidget {
  const _Front({required this.word, required this.onSayWord});

  final BankWord word;
  final VoidCallback onSayWord;

  static const _pictureRatio = 16 / 10;
  static const _name = 48.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final say = SayButton(
      label: 'practice_listen'.tr(),
      look: SayLook.hero,
      size: WordCardFace.sayWidth,
      onTap: onSayWord,
    );
    final picture = word.imageUrl;
    return FlipSlab(
      tone: colors.primary,
      child: HeroHill(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: FlipSlab.minHeight - 2 * AppSpacing.md,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (picture == null)
                  const SizedBox(height: AppSpacing.xl)
                else
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: AppSpacing.md,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      child: AspectRatio(
                        aspectRatio: _pictureRatio,
                        child: WordImage(word: word.word, url: picture),
                      ),
                    ),
                  ),
                Column(
                  children: [
                    if (picture == null) ...[
                      say,
                      const SizedBox(height: AppSpacing.lg),
                      WordName(
                        word.word,
                        color: colors.onPrimaryStrong,
                        size: _name,
                      ),
                    ] else
                      SaidWordName(word.word, onSay: onSayWord, onHero: true),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
                Center(
                  child: HeroPill(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.touch_app_outlined,
                          size: AppSizes.iconMd - AppSpacing.xs,
                          color: colors.onPrimaryStrong,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            'practice_tap_meaning'.tr(),
                            style: context.texts.bodyStrong.copyWith(
                              color: colors.onPrimaryStrong,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({
    required this.word,
    required this.onSayWord,
    required this.onSaySentence,
  });

  final BankWord word;
  final VoidCallback onSayWord;
  final VoidCallback onSaySentence;

  @override
  Widget build(BuildContext context) => FlipSlab(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: heroGradient(context.colors.success),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: SaidWordName(word.word, onSay: onSayWord, onHero: true),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
          child: WordBack(
            word: word,
            named: false,
            onSayWord: onSayWord,
            onSaySentence: onSaySentence,
          ),
        ),
      ],
    ),
  );
}
