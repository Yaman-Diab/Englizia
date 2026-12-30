import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/dashed_border.dart';
import 'package:englizia/core/design_system/widgets/say_button.dart';
import 'package:englizia/core/design_system/widgets/word_card.dart';
import 'package:englizia/core/design_system/widgets/word_image.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/presentation/widgets/karaoke_text.dart';
import 'package:englizia/features/lessons/presentation/widgets/save_star.dart';
import 'package:flutter/material.dart';

/// A kind of word, as its badge says it.
String vocabKindName(VocabKind kind) => switch (kind) {
  VocabKind.noun => 'vocab_kind_noun'.tr(),
  VocabKind.verb => 'vocab_kind_verb'.tr(),
  VocabKind.adjective => 'vocab_kind_adjective'.tr(),
  VocabKind.adverb => 'vocab_kind_adverb'.tr(),
  VocabKind.preposition => 'vocab_kind_preposition'.tr(),
  VocabKind.pronoun => 'vocab_kind_pronoun'.tr(),
  VocabKind.conjunction => 'vocab_kind_conjunction'.tr(),
  VocabKind.phrase => 'vocab_kind_phrase'.tr(),
};

/// What a card needs from the lesson. A card behind the top one has none of the
/// presses and none of the sounds.
final class VocabCardView {
  const VocabCardView({
    this.saved = false,
    this.revealed = false,
    this.wordRun,
    this.exampleRun,
    this.audioFailed = false,
    this.covered = false,
    this.slow = false,
    this.handsFree = false,
  });

  final bool saved;
  final bool revealed;
  final SoundRun? wordRun;
  final SoundRun? exampleRun;
  final bool audioFailed;

  /// The word alone, its meaning still to guess.
  final bool covered;

  /// Everything is said slower already, so there is no button for it.
  final bool slow;
  final bool handsFree;
}

/// One card: the picture, the word with its sound, its kind and meaning, and the
/// word in a sentence whose translation shows when asked for (S §8.5).
class VocabCard extends StatelessWidget {
  const VocabCard({
    required this.word,
    this.view = const VocabCardView(),
    this.onSave,
    this.onSayWord,
    this.onSayExample,
    this.onReveal,
    this.onSayWordSlowly,
    this.onUncover,
    super.key,
  });

  final VocabWord word;
  final VocabCardView view;
  final VoidCallback? onSave;
  final VoidCallback? onSayWord;
  final VoidCallback? onSayExample;
  final VoidCallback? onReveal;
  final VoidCallback? onSayWordSlowly;

  /// «أظهر المعنى», on a covered card; none while the cards go by
  /// themselves, where a touch only stops them.
  final VoidCallback? onUncover;

  @override
  Widget build(BuildContext context) {
    final kind = word.kind;
    final onSave = this.onSave;
    final covered = view.covered;
    final label = covered
        ? 'vocab_card_covered_said'.tr(namedArgs: {'word': word.word})
        : kind == null
        ? 'vocab_card_said_plain'.tr(
            namedArgs: {'word': word.word, 'meaning': word.arabic},
          )
        : 'reader_span_card_said'.tr(
            namedArgs: {
              'base': word.word,
              'kind': vocabKindName(kind),
              'meaning': word.arabic,
            },
          );
    final example = word.example;
    final canSay = word.audioUrl != null;
    return Semantics(
      container: true,
      label: label,
      child: WordCardFace(
        picture: Stack(
          fit: StackFit.expand,
          children: [
            WordImage(word: word.word, url: word.imageUrl),
            AnimatedSwitcher(
              duration: AppMotion.resolve(context, AppMotion.medium),
              child: covered
                  ? _Guess(onUncover: onUncover)
                  : const SizedBox.shrink(),
            ),
            if (onSave != null)
              PositionedDirectional(
                end: AppSpacing.md,
                top: AppSpacing.md,
                child: SaveStar(saved: view.saved, onTap: onSave, raised: true),
              ),
          ],
        ),
        // A word with no sound has no button for it.
        say: !canSay
            ? null
            : _SayWordButton(
                run: view.wordRun,
                failed: view.audioFailed,
                onTap: onSayWord,
              ),
        beside: !canSay || onSayWordSlowly == null || view.slow
            ? null
            : _SlowButton(onTap: onSayWordSlowly!),
        children: [
          Semantics(
            button: canSay,
            onTap: canSay ? onSayWord : null,
            label: canSay
                ? 'reader_listen_to'.tr(namedArgs: {'text': word.word})
                : word.word,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: canSay ? onSayWord : null,
              child: WordName(word.word),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ExcludeSemantics(
            child: _Uncovering(
              covered: covered,
              child: WordMeaning(
                word.arabic,
                kind: kind == null ? null : vocabKindName(kind),
              ),
            ),
          ),
          // «في جملة», for a card that has an example.
          if (example != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _Uncovering(
              covered: covered,
              child: SentenceBox(
                sentence: VocabExampleText(
                  example: example,
                  run: view.exampleRun,
                ),
                say: example.audioUrl == null
                    ? null
                    : SayButton(
                        label: 'vocab_listen_example'.tr(),
                        look: SayLook.light,
                        playing: view.exampleRun != null,
                        failed: view.audioFailed,
                        onTap: onSayExample,
                      ),
                children: [
                  SmoothSize(
                    child: view.revealed
                        ? Padding(
                            padding: const EdgeInsetsDirectional.only(
                              top: AppSpacing.sm,
                            ),
                            child: SizedBox(
                              width: double.infinity,
                              child: Text(
                                example.arabic ?? '',
                                textDirection: TextDirection.rtl,
                                style: context.texts.body.copyWith(
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  // An example with no translation offers none.
                  if (!view.revealed &&
                      onReveal != null &&
                      example.arabic != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    _RevealButton(onTap: onReveal!),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What waits, in its place, for the meaning to show.
class _Uncovering extends StatelessWidget {
  const _Uncovering({required this.covered, required this.child});

  final bool covered;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: covered,
    child: ExcludeSemantics(
      excluding: covered,
      child: AnimatedOpacity(
        opacity: covered ? 0 : 1,
        duration: AppMotion.resolve(context, AppMotion.medium),
        curve: AppMotion.out,
        child: child,
      ),
    ),
  );
}

/// Over the picture, which would give the meaning away: «ما معناها؟» and the
/// way to see it now.
class _Guess extends StatelessWidget {
  const _Guess({required this.onUncover});

  final VoidCallback? onUncover;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onUncover = this.onUncover;
    return ColoredBox(
      color: colors.primary.surface,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xxl,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'vocab_guess'.tr(),
              textAlign: TextAlign.center,
              style: context.texts.title.copyWith(color: colors.textPrimary),
            ),
            if (onUncover != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'vocab_guess_show'.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: onUncover,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The word once more, slower.
class _SlowButton extends StatelessWidget {
  const _SlowButton({required this.onTap});

  final VoidCallback onTap;

  static const _height = 32.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    onTap: onTap,
    label: 'vocab_listen_slowly'.tr(),
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: AppSizes.minTapTarget,
        child: Center(
          widthFactor: 1,
          child: Container(
            height: _height,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.sm + AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: context.colors.info.surface,
              borderRadius: BorderRadius.circular(_height / 2),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                'vocab_slow_mark'.tr(),
                style: context.texts.captionStrong.copyWith(
                  color: context.colors.info.text,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The word's sound, with a ring that fills around it as long as it is said.
class _SayWordButton extends StatelessWidget {
  const _SayWordButton({
    required this.run,
    required this.failed,
    required this.onTap,
  });

  final SoundRun? run;
  final bool failed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final run = this.run;
    return SayButton(
      label: 'vocab_listen_word'.tr(),
      look: SayLook.key,
      size: WordCardFace.sayWidth,
      failed: failed,
      onTap: onTap,
      over: run == null || AppMotion.reduceMotion(context)
          ? null
          : _Ring(key: ValueKey(run.id), length: run.length),
    );
  }
}

class _Ring extends StatefulWidget {
  const _Ring({required this.length, super.key});

  /// How long the word is said: the ring is full at its end.
  final Duration length;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final _fill = AnimationController(vsync: this, duration: widget.length)
    ..forward();

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _fill,
        builder: (_, _) => CustomPaint(
          painter: _RingPainter(
            share: _fill.value,
            color: context.colors.info.fill,
            track: context.colors.info.surface,
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.share,
    required this.color,
    required this.track,
  });

  final double share;
  final Color color;
  final Color track;

  /// On the key's white rim.
  static const _stroke = 3.0;
  static const _gap = -4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 + _gap + _stroke / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(rect, 0, math.pi * 2, false, paint..color = track)
      ..drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * share,
        false,
        paint..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.share != share ||
      oldDelegate.color != color ||
      oldDelegate.track != track;
}

/// «اضغط لترى الترجمة»: the meaning is the learner's to ask for.
class _RevealButton extends StatelessWidget {
  const _RevealButton({required this.onTap});

  final VoidCallback onTap;

  static const _height = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      onTap: onTap,
      label: 'vocab_reveal_said'.tr(),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          child: Center(
            heightFactor: 1,
            child: DashedBorder(
              color: colors.border,
              radius: AppRadius.md,
              width: AppSizes.outline,
              child: Container(
                constraints: const BoxConstraints(minHeight: _height),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIconView(
                      AppIcon.eye,
                      size: AppSizes.iconSm + AppSpacing.xxs,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'vocab_reveal'.tr(),
                      style: context.texts.captionStrong.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The example, the word in it marked, and a mark following the words as its
/// sound says them.
class VocabExampleText extends StatelessWidget {
  const VocabExampleText({required this.example, this.run, super.key});

  final VocabExample example;
  final SoundRun? run;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = context.texts.reading.copyWith(color: colors.textPrimary);
    final strong = TextStyle(
      fontFamily: context.texts.bodyStrong.fontFamily,
      color: colors.reader.selectedWord,
    );
    final tokens = example.tokens;
    return KaraokeText(
      count: tokens.length,
      run: run,
      // The words' times are the file's own, whatever speed it is said at.
      saidAt: (at, length) =>
          example.tokenAt(at * (run?.speed ?? 1), length * (run?.speed ?? 1)),
      spacing:
          MediaQuery.textScalerOf(context).scale(style.fontSize ?? 20) * .28,
      word: (context, i) => Text(
        tokens[i].text,
        locale: const Locale('en'),
        style: example.highlighted.contains(tokens[i].id)
            ? style.merge(strong)
            : style,
      ),
    );
  }
}
