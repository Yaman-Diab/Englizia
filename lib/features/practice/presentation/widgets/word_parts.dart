import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/widgets/note_box.dart';
import 'package:englizia/core/design_system/widgets/say_button.dart';
import 'package:englizia/core/design_system/widgets/word_card.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';
import 'package:flutter/material.dart';

String wordKindName(WordKind kind) => switch (kind) {
  WordKind.noun => 'practice_kind_noun'.tr(),
  WordKind.verb => 'practice_kind_verb'.tr(),
  WordKind.adjective => 'practice_kind_adjective'.tr(),
  WordKind.adverb => 'practice_kind_adverb'.tr(),
  WordKind.phrase => 'practice_kind_phrase'.tr(),
  WordKind.phrasalVerb => 'practice_kind_phrasal'.tr(),
  WordKind.idiom => 'practice_kind_idiom'.tr(),
  WordKind.word => 'practice_kind_word'.tr(),
};

/// «feed، فعل، يُطعم», for a screen reader.
String wordSaid(BankWord word) => switch (word.kind) {
  final kind? => 'practice_card_said'.tr(
    namedArgs: {
      'word': word.word,
      'kind': wordKindName(kind),
      'meaning': word.arabic,
    },
  ),
  null => 'practice_card_said_plain'.tr(
    namedArgs: {'word': word.word, 'meaning': word.arabic},
  ),
};

/// The word with its sound beside it; [onHero] on a coloured block.
class SaidWordName extends StatelessWidget {
  const SaidWordName(
    this.word, {
    required this.onSay,
    this.onHero = false,
    super.key,
  });

  final String word;
  final VoidCallback onSay;
  final bool onHero;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: WordName(
            word,
            color: onHero ? context.colors.onPrimaryStrong : null,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SayButton(
          label: 'practice_listen'.tr(),
          look: onHero ? SayLook.hero : SayLook.soft,
          onTap: onSay,
        ),
      ],
    ),
  );
}

/// The back of a card, and the word's details: its meaning, its kind, the
/// content team's note when it has one (the backend, 2026-12-01), and the
/// sentence it was saved from with the word marked in it.
class WordBack extends StatelessWidget {
  const WordBack({
    required this.word,
    required this.onSayWord,
    required this.onSaySentence,
    this.named = true,
    super.key,
  });

  /// Off where the word itself is over it already.
  final bool named;
  final BankWord word;
  final VoidCallback onSayWord;
  final VoidCallback onSaySentence;

  static const _clip = 36.0;
  static const _dimmed = .5;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final kind = word.kind;
    final title = word.lessonTitle;
    final parts = word.sentence.split(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (named) ...[
          SaidWordName(word.word, onSay: onSayWord),
          const SizedBox(height: AppSpacing.xs),
        ],
        WordMeaning(
          word.arabic,
          kind: kind == null ? null : wordKindName(kind),
        ),
        // ASSUMPTION(design): the reader's box (6.04), which 9.03 and 9.06
        // don't draw yet.
        if (word.note case final note?) ...[
          const SizedBox(height: AppSpacing.md),
          NoteBox(note: note),
        ],
        const SizedBox(height: AppSpacing.lg),
        SentenceBox(
          sentence: Text.rich(
            locale: const Locale('en'),
            TextSpan(
              style: texts.reading.copyWith(color: colors.textPrimary),
              children: [
                for (final (i, part) in parts.indexed)
                  TextSpan(
                    text: i < parts.length - 1 ? '$part ' : part,
                    style: word.highlighted.contains(i)
                        ? TextStyle(
                            fontFamily: texts.bodyStrong.fontFamily,
                            color: colors.reader.selectedWord,
                          )
                        : null,
                  ),
              ],
            ),
          ),
          say: SayButton(
            label: 'practice_listen_sentence'.tr(),
            look: SayLook.light,
            onTap: onSaySentence,
          ),
          children: [
            if (title != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'practice_from'.tr(namedArgs: {'title': contentText(title)}),
                style: texts.caption.copyWith(color: colors.textSecondary),
              ),
            ],
          ],
        ),
        // ASSUMPTION(design): the design shows it dimmed with «قريبًا», where
        // S §10.3 leaves it out until after the launch.
        if (word.moment != null) ...[
          const SizedBox(height: AppSpacing.md),
          ExcludeSemantics(
            child: Opacity(
              opacity: _dimmed,
              child: Row(
                children: [
                  Container(
                    height: _clip,
                    padding: const EdgeInsetsDirectional.only(
                      start: AppSpacing.md,
                      end: AppSpacing.md + AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(_clip / 2),
                      border: Border.all(
                        color: colors.border,
                        width: AppSizes.outline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.play_circle_outline_rounded,
                          size: AppSizes.iconSm + AppSpacing.xxs,
                          color: colors.textPrimary,
                        ),
                        const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
                        Text(
                          'practice_watch_clip'.tr(),
                          style: texts.captionStrong.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'practice_soon'.tr(),
                    style: texts.caption.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// How firmly a word is kept, as the plant its box has grown into.
class StrengthPlant extends StatelessWidget {
  const StrengthPlant({required this.box, super.key});

  final int box;

  static const _width = 48.0;
  static const _height = 60.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: _width,
      height: _height,
      child: DrawingView(
        Drawing.plants[box.clamp(1, boxCount) - 1],
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
      ),
    ),
  );
}
