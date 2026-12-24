import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/motion/shake.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:englizia/core/design_system/widgets/dashed_border.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/lesson_picture.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/slot_answer.dart';
import 'package:flutter/material.dart';

/// The word's picture and sound, a place for each letter, and letters with two
/// extra among them. A tap sends a letter to the first empty place, or to the
/// empty one tapped; a tap on a placed one sends it back to where it was, and
/// one on another empty place then puts it there ([SlotAnswer]). Nothing
/// travels: the letter fades
/// into its place as its key fades out, and a letter taken back leaves its
/// place at once while its key fades back in (the owner's reference,
/// 2026-12-18).
class SpellingBody extends StatefulWidget {
  const SpellingBody({
    required this.exercise,
    required this.answer,
    required this.clip,
    super.key,
  });

  final SpellingExercise exercise;
  final BodyAnswer answer;
  final BodyClip clip;

  @override
  State<SpellingBody> createState() => _SpellingBodyState();
}

class _SpellingBodyState extends State<SpellingBody> with SlotAnswer {
  static const _picture = 120.0;
  static const _circle = 40.0;
  static const _iconSize = 20.0;
  static const _ring = 4.0;

  @override
  BodyAnswer get answer => widget.answer;

  @override
  int get slotCount => widget.exercise.word.length;

  /// The empty place chosen for the next letter; null goes by the first one.
  int? _chosen;

  /// Where the next letter goes; null once the word is full.
  int? get _next {
    final slots = this.slots;
    final chosen = _chosen;
    if (chosen != null && slots[chosen] == null) return chosen;
    final first = slots.indexOf(null);
    return first < 0 ? null : first;
  }

  void _put(WordChip chip, int? at) {
    if (at == null || !canPlace(chip, at)) return;
    AppHaptics.selectionClick();
    playSound(AppSound.letterIn, step: at);
    // From a chosen place the word goes on to its right.
    final after = _chosen == at ? slots.indexOf(null, at + 1) : -1;
    place(chip, at);
    _chosen = after < 0 ? null : after;
  }

  void _tapPlace(int index) {
    if (slots[index] == null) {
      if (inHandFor(index) case final held?) return _put(held, index);
      setState(() => _chosen = index);
      return;
    }
    AppHaptics.selectionClick();
    playSound(AppSound.letterOut);
    takeBack(index);
    _chosen = null;
  }

  ChoiceMark? _markOf(int index) => switch (widget.answer.evaluation) {
    SlotsEvaluation(:final slots) =>
      slots[index] ? ChoiceMark.correct : ChoiceMark.wrong,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final colors = context.colors;
    final clip = widget.clip;
    final slots = this.slots;
    final next = _next;
    final inHand = inHandId;
    final used = {
      for (final chip in slots)
        if (chip != null) chip.id,
    };
    return Column(
      children: [
        // A word with no picture is spelled from its sound alone.
        if (exercise.image.isNotEmpty) ...[
          Semantics(
            image: true,
            label: exercise.alt,
            child: SizedBox.square(
              dimension: _picture,
              child: LessonPicture(url: exercise.image),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        IconButton(
          onPressed: clip.onToggle,
          tooltip: 'lesson_listen_word'.tr(),
          style: IconButton.styleFrom(
            padding: EdgeInsetsDirectional.zero,
            fixedSize: const Size.square(AppSizes.minTapTarget),
          ),
          icon: AnimatedContainer(
            duration: AppMotion.resolve(context, AppMotion.quick),
            width: _circle,
            height: _circle,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.info.fill,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: clip.status == ClipStatus.playing
                      ? colors.info.surface
                      : Colors.transparent,
                  spreadRadius: _ring,
                ),
              ],
            ),
            child: AppIconView(
              AppIcon.volume,
              size: _iconSize,
              color: colors.surface,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              for (final (i, chip) in slots.indexed)
                _LetterPlace(
                  number: i + 1,
                  letter: chip?.text,
                  active: !locked && i == next,
                  takes: inHandFor(i)?.text,
                  mark: _markOf(i),
                  onTap: locked ? null : () => _tapPlace(i),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              for (final chip in exercise.bank)
                _LetterKey(
                  letter: chip.text,
                  used: used.contains(chip.id),
                  inHand: chip.id == inHand,
                  onTap: locked ? null : () => _put(chip, _next),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A place for a letter, with a line under it, in the primary color when next.
/// A letter fades in with its card; taken back, it leaves at once.
class _LetterPlace extends StatelessWidget {
  const _LetterPlace({
    required this.number,
    required this.letter,
    required this.active,
    required this.takes,
    required this.mark,
    required this.onTap,
  });

  final int number;
  final String? letter;
  final bool active;

  /// The letter a tap puts in it, while one is in hand.
  final String? takes;
  final ChoiceMark? mark;
  final VoidCallback? onTap;

  static const _width = 44.0;
  static const _height = 52.0;
  static const _iconSize = 12.0;
  static const _iconInset = 3.0;
  static const _pop = .06;
  static const _corners = BorderRadiusDirectional.vertical(
    top: Radius.circular(AppRadius.sm),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final letter = this.letter;
    final tone = switch (mark) {
      ChoiceMark.correct => colors.success,
      ChoiceMark.wrong => colors.error,
      null => null,
    };
    return Semantics(
      button: onTap != null,
      label: letter == null && takes != null
          ? 'lesson_slot_put'.tr(
              namedArgs: {'word': takes!, 'number': '$number'},
            )
          : letter == null
          ? 'lesson_letter_empty'.tr(namedArgs: {'number': '$number'})
          : 'lesson_letter'.tr(
              namedArgs: {'number': '$number', 'letter': letter},
            ),
      child: ExcludeSemantics(
        child: Shake(
          trigger: mark == ChoiceMark.wrong,
          child: Pulse(
            trigger: mark == ChoiceMark.correct,
            growth: _pop,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: AnimatedContainer(
                duration: AppMotion.resolve(context, AppMotion.quick),
                width: _width,
                height: _height,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: _corners,
                  border: Border(
                    bottom: BorderSide(
                      color:
                          tone?.fill ??
                          (active
                              ? colors.primaryStrong
                              : context.scheme.outline),
                      width: 2,
                    ),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: AnimatedOpacity(
                        opacity: letter == null ? 0 : 1,
                        duration: letter == null
                            ? Duration.zero
                            : AppMotion.resolve(context, AppMotion.letterIn),
                        curve: AppMotion.linear,
                        child: AnimatedContainer(
                          duration: AppMotion.resolve(context, AppMotion.quick),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tone?.surface ?? colors.surface,
                            borderRadius: _corners,
                          ),
                          child: Text(
                            letter ?? '',
                            locale: const Locale('en'),
                            style: context.texts.title.copyWith(
                              color: tone?.text ?? colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (mark case final mark?)
                      Positioned.directional(
                        textDirection: TextDirection.ltr,
                        top: _iconInset,
                        end: _iconInset,
                        child: Icon(
                          mark == ChoiceMark.correct
                              ? Icons.check_rounded
                              : Icons.close_rounded,
                          size: _iconSize,
                          color: tone?.fill,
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

/// A letter to tap over its dashed shadow, which keeps its place once in use:
/// the letter fades out where it stands, and fades back in when taken back.
class _LetterKey extends StatelessWidget {
  const _LetterKey({
    required this.letter,
    required this.used,
    required this.inHand,
    required this.onTap,
  });

  final String letter;
  final bool used;

  /// Just taken back, and next to go where a place is tapped.
  final bool inHand;
  final VoidCallback? onTap;

  static const _size = AppSizes.minTapTarget;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final outline = context.scheme.outline;
    return Stack(
      children: [
        ExcludeSemantics(
          child: DashedBorder(
            color: outline,
            radius: AppRadius.md,
            child: const SizedBox.square(dimension: _size),
          ),
        ),
        AnimatedOpacity(
          opacity: used ? 0 : 1,
          duration: AppMotion.resolve(
            context,
            used ? AppMotion.letterIn : AppMotion.letterBack,
          ),
          curve: AppMotion.linear,
          child: IgnorePointer(
            ignoring: used,
            child: ExcludeSemantics(
              excluding: used,
              child: PressScale(
                enabled: onTap != null && !used,
                child: Semantics(
                  button: true,
                  selected: inHand,
                  label: 'lesson_chip_add'.tr(namedArgs: {'word': letter}),
                  child: ExcludeSemantics(
                    child: Material(
                      color: inHand ? colors.primary.surface : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        side: inHand
                            ? BorderSide(color: colors.primaryStrong, width: 2)
                            : BorderSide(color: outline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onTap,
                        child: SizedBox.square(
                          dimension: _size,
                          child: Center(
                            child: Text(
                              letter,
                              locale: const Locale('en'),
                              style: context.texts.title.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
