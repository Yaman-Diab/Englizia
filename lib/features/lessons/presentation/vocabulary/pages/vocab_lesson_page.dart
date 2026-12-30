import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/lesson_progress_bar.dart';
import 'package:englizia/core/design_system/widgets/letter_panel.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/media/kept_media.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/presentation/reader/widgets/reader_controls.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/cubit/vocab_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/widgets/vocab_card.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/widgets/vocab_deck.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A vocabulary lesson's cards (requirements v3.0 §8.5, design "Vocab Lesson"),
/// then the lesson's words together, before its exercises.
class VocabLessonPage extends StatefulWidget {
  const VocabLessonPage({
    required this.onExit,
    required this.onStartExercises,
    required this.onShowWords,
    super.key,
  });

  final VoidCallback onExit;
  final VoidCallback onStartExercises;

  /// «اعرض»: done when «كلماتي» has closed.
  final Future<void> Function() onShowWords;

  @override
  State<VocabLessonPage> createState() => _VocabLessonPageState();
}

class _VocabLessonPageState extends State<VocabLessonPage> {
  /// Cards whose pictures load before they show (S §8.5).
  static const _ahead = 2;

  late final _cubit = context.read<VocabLessonCubit>();

  /// Cards don't go on by themselves with nobody looking.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _cubit.stopHandsFree);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _showWords() async {
    await widget.onShowWords();
    if (mounted) _cubit.wordsShown();
  }

  /// The next cards' pictures, so a slow connection doesn't hold them up.
  void _loadAhead(VocabLessonState state) {
    for (var i = state.index + 1; i <= state.index + _ahead; i++) {
      if (i >= state.words.length) break;
      final url = state.words[i].imageUrl;
      if (url != null && url.startsWith('http')) {
        unawaited(precacheImage(NetworkImage(url), context));
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<VocabLessonCubit, VocabLessonState>(
        listenWhen: (before, now) =>
            before.index != now.index || before.load != now.load,
        listener: (_, state) {
          if (state.load == LoadStatus.ready) _loadAhead(state);
        },
        child: Scaffold(
          body: SafeArea(
            child: BlocBuilder<VocabLessonCubit, VocabLessonState>(
              buildWhen: (before, now) =>
                  before.load != now.load ||
                  before.index != now.index ||
                  before.review != now.review ||
                  before.words != now.words ||
                  before.handsFree != now.handsFree ||
                  before.prefs != now.prefs,
              builder: (context, state) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(state: state, onExit: widget.onExit),
                  Expanded(
                    child: switch (state.load) {
                      LoadStatus.loading => const AppStateView.loading(),
                      LoadStatus.failure => AppStateView.error(
                        message: state.failure.messageOrUnknown,
                        onRetry: _cubit.start,
                      ),
                      LoadStatus.ready => _ready(state),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _ready(VocabLessonState loaded) => loaded.handsFree
      ? Semantics(
          button: true,
          label: 'vocab_hands_free_stop'.tr(),
          excludeSemantics: true,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => _cubit.stopHandsFree(),
            child: AbsorbPointer(child: _body(loaded)),
          ),
        )
      : _body(loaded);

  Widget _body(VocabLessonState loaded) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (loaded.review)
              _Review(onSay: _cubit.sayWordAt)
            else
              SingleChildScrollView(
                padding: context.contentPadding(
                  const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.xl - AppSpacing.xs,
                    AppSpacing.sm,
                    AppSpacing.xl - AppSpacing.xs,
                    AppSpacing.xl - AppSpacing.xs,
                  ),
                ),
                child: VocabDeck(
                  index: loaded.index,
                  count: loaded.words.length,
                  onNext: _cubit.next,
                  onPrevious: _cubit.previous,
                  cardAt: (index, {required top}) => top
                      ? _TopCard(index: index)
                      : VocabCard(
                          word: loaded.words[index],
                          view: VocabCardView(
                            covered: _cubit.state.covered(index),
                          ),
                        ),
                ),
              ),
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: AppSpacing.sm,
              child: Padding(
                padding: context.contentPadding(
                  const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.xl - AppSpacing.xs,
                  ),
                ),
                child: _Notices(onShowWords: _showWords),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: context.contentPadding(
          const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xl - AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xl - AppSpacing.xs,
            AppSpacing.md,
          ),
        ),
        child: loaded.handsFree
            ? const _HandsFreeNote()
            : loaded.review
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    label: 'vocab_start_exercises'.tr(),
                    size: AppButtonSize.large,
                    onPressed: widget.onStartExercises,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'vocab_again'.tr(),
                    variant: AppButtonVariant.text,
                    onPressed: _cubit.again,
                  ),
                ],
              )
            : Row(
                children: [
                  _PreviousButton(
                    onTap: loaded.index == 0 ? null : _cubit.previous,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppButton(
                      label: 'vocab_next'.tr(),
                      size: AppButtonSize.large,
                      onPressed: _cubit.next,
                    ),
                  ),
                ],
              ),
      ),
    ],
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.state, required this.onExit});

  final VocabLessonState state;
  final VoidCallback onExit;

  static const _height = 56.0;
  static const _counter = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final count = state.words.length;
    return SizedBox(
      height: _height,
      child: Padding(
        padding: context.contentPadding(
          const EdgeInsetsDirectional.only(
            start: AppSpacing.md,
            end: AppSpacing.xs,
          ),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: onExit,
              tooltip: 'lesson_gv_exit'.tr(),
              color: colors.textSecondary,
              icon: const Icon(Icons.close_rounded),
            ),
            const SizedBox(width: AppSpacing.xs),
            if (count > 0) ...[
              Expanded(
                child: LessonProgressBar(
                  position: state.review ? count : state.index + 1,
                  total: count,
                ),
              ),
              if (state.review)
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: _counter),
                  child: Text(
                    'vocab_review_counter'.tr(),
                    textAlign: TextAlign.end,
                    style: context.texts.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                )
              else
                _Counter(at: state.index + 1, of: count),
              IconButton(
                onPressed: state.handsFree
                    ? context.read<VocabLessonCubit>().stopHandsFree
                    : context.read<VocabLessonCubit>().startHandsFree,
                tooltip: state.handsFree
                    ? 'vocab_hands_free_stop'.tr()
                    : 'vocab_hands_free'.tr(),
                isSelected: state.handsFree,
                icon: AppIconView(
                  AppIcon.headphones,
                  color: state.handsFree
                      ? colors.info.fill
                      : colors.textSecondary,
                ),
              ),
              IconButton(
                onPressed: () => _showCardSettings(context),
                tooltip: 'vocab_settings'.tr(),
                color: colors.textSecondary,
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// «2 من 8», which opens every word of the lesson to go to.
class _Counter extends StatelessWidget {
  const _Counter({required this.at, required this.of});

  final int at;
  final int of;

  @override
  Widget build(BuildContext context) {
    final quiet = context.colors.textSecondary;
    final text = 'vocab_counter'.tr(namedArgs: {'at': '$at', 'of': '$of'});
    return TextButton(
      onPressed: () => _showAllWords(context),
      style: TextButton.styleFrom(
        foregroundColor: quiet,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
        ),
        minimumSize: const Size(0, AppSizes.minTapTarget),
        textStyle: context.texts.caption,
      ),
      child: Text(
        text,
        semanticsLabel: 'vocab_all_open'.tr(namedArgs: {'at': text}),
      ),
    );
  }
}

/// A sheet over the cards, with the lesson's cubit in it. The cards stop going
/// by themselves meanwhile.
Future<void> _showOver(BuildContext context, Widget child) {
  final cubit = context.read<VocabLessonCubit>()..stopHandsFree();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: sheetAnimation(context),
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg + AppSpacing.xs,
            0,
            AppSpacing.lg + AppSpacing.xs,
            AppSpacing.md,
          ),
          child: child,
        ),
      ),
    ),
  );
}

Future<void> _showCardSettings(BuildContext context) =>
    _showOver(context, const _CardSettings());

Future<void> _showAllWords(BuildContext context) =>
    _showOver(context, const _AllWords());

/// «كيف تظهر البطاقات»: both choices stay on the phone.
class _CardSettings extends StatelessWidget {
  const _CardSettings();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final cubit = context.read<VocabLessonCubit>();
    Widget choice(
      String title,
      String detail, {
      required bool value,
      required ValueChanged<bool> onChanged,
    }) => SwitchListTile(
      contentPadding: EdgeInsetsDirectional.zero,
      value: value,
      onChanged: onChanged,
      title: Text(
        title,
        style: texts.bodyStrong.copyWith(color: colors.textPrimary),
      ),
      subtitle: Text(
        detail,
        style: texts.caption.copyWith(color: colors.textSecondary),
      ),
    );
    return BlocSelector<VocabLessonCubit, VocabLessonState, VocabPrefs>(
      selector: (state) => state.prefs,
      builder: (context, prefs) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('vocab_settings'.tr(), style: texts.title),
          ),
          const SizedBox(height: AppSpacing.sm),
          choice(
            'vocab_guess_first'.tr(),
            'vocab_guess_first_detail'.tr(),
            value: prefs.guessFirst,
            onChanged: (on) => cubit.setPrefs(prefs.copyWith(guessFirst: on)),
          ),
          choice(
            'vocab_slow'.tr(),
            'vocab_slow_detail'.tr(),
            value: prefs.slow,
            onChanged: (on) => cubit.setPrefs(prefs.copyWith(slow: on)),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'reader_settings_done'.tr(),
            size: AppButtonSize.large,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// Every word of the lesson, to go to its card.
class _AllWords extends StatelessWidget {
  const _AllWords();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VocabLessonCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('vocab_all'.tr(), style: context.texts.title),
        ),
        Text(
          'vocab_all_hint'.tr(),
          style: context.texts.caption.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _WordGrid(
          said: (word) => 'vocab_card_said_plain'.tr(
            namedArgs: {'word': word.word, 'meaning': word.arabic},
          ),
          onTap: (i) {
            Navigator.of(context).pop();
            cubit.goTo(i);
          },
        ),
      ],
    );
  }
}

/// In place of the buttons while the cards go by themselves.
class _HandsFreeNote extends StatelessWidget {
  const _HandsFreeNote();

  static const _height = 56.0;

  @override
  Widget build(BuildContext context) {
    final info = context.colors.info;
    return Container(
      constraints: const BoxConstraints(minHeight: _height),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: info.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIconView(AppIcon.headphones, color: info.text),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              'vocab_hands_free_hint'.tr(),
              style: context.texts.captionStrong.copyWith(color: info.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// The top card, following what is said and saved on it.
class _TopCard extends StatelessWidget {
  const _TopCard({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VocabLessonCubit>();
    return BlocSelector<VocabLessonCubit, VocabLessonState, VocabCardView>(
      selector: (state) => VocabCardView(
        saved: state.saved.contains(state.words[index].id),
        revealed: state.revealed.contains(index),
        wordRun: state.index == index ? state.wordRun : null,
        exampleRun: state.index == index ? state.exampleRun : null,
        audioFailed: state.audioFailed,
        covered: state.covered(index),
        slow: state.prefs.slow,
        handsFree: state.handsFree,
      ),
      builder: (context, view) => VocabCard(
        word: cubit.state.words[index],
        view: view,
        onSave: cubit.toggleSaved,
        onSayWord: cubit.sayWord,
        onSayExample: cubit.sayExample,
        onReveal: cubit.reveal,
        onSayWordSlowly: cubit.sayWordSlowly,
        onUncover: view.handsFree ? null : cubit.uncover,
      ),
    );
  }
}

class _PreviousButton extends StatelessWidget {
  const _PreviousButton({required this.onTap});

  final VoidCallback? onTap;

  static const _size = 56.0;
  static const _dimmed = .38;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Opacity(
      opacity: onTap == null ? _dimmed : 1,
      child: PressScale(
        child: Semantics(
          button: true,
          enabled: onTap != null,
          label: 'vocab_previous'.tr(),
          excludeSemantics: true,
          child: Material(
            color: colors.surface,
            shape: CircleBorder(
              side: BorderSide(color: colors.border, width: AppSizes.outline),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox.square(
                dimension: _size,
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Over the buttons: the sound's trouble, and that a word was saved.
class _Notices extends StatelessWidget {
  const _Notices({required this.onShowWords});

  final VoidCallback onShowWords;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<VocabLessonCubit, VocabLessonState>(
        buildWhen: (before, now) =>
            before.audioFailed != now.audioFailed ||
            before.muted != now.muted ||
            before.index != now.index ||
            before.review != now.review ||
            before.savedNotice != now.savedNotice ||
            before.handsFree != now.handsFree,
        builder: (context, state) {
          final cubit = context.read<VocabLessonCubit>();
          final cards = !state.review;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (cards && state.audioFailed)
                _SoundNote(
                  text: 'vocab_audio_failed'.tr(),
                  onRetry: cubit.retryAudio,
                )
              else if (cards &&
                  state.muted &&
                  (state.index == 0 || state.handsFree))
                _SoundNote(text: 'vocab_muted'.tr()),
              if (state.savedNotice) ...[
                const SizedBox(height: AppSpacing.sm),
                ReaderSavedNotice(
                  text: 'reader_saved_notice'.tr(),
                  onShow: onShowWords,
                ),
              ],
            ],
          );
        },
      );
}

class _SoundNote extends StatelessWidget {
  const _SoundNote({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  static const _height = 48.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onRetry = this.onRetry;
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: const EdgeInsetsDirectional.only(
          start: AppSpacing.md + AppSpacing.xxs,
          end: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.info.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            AppIconView(
              onRetry == null ? AppIcon.volume : AppIcon.volumeOff,
              size: AppSizes.iconSm + AppSpacing.xs,
              color: colors.info.fill,
            ),
            const SizedBox(width: AppSpacing.sm + AppSpacing.xxs),
            Expanded(
              child: Text(
                text,
                style: context.texts.caption.copyWith(color: colors.info.text),
              ),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: Text('vocab_retry'.tr())),
          ],
        ),
      ),
    );
  }
}

/// «كلمات هذا الدرس»: each card's picture, word and meaning, and a star on those
/// saved. Pressing one says it.
class _Review extends StatelessWidget {
  const _Review({required this.onSay});

  final ValueChanged<int> onSay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl - AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xl - AppSpacing.xs,
              AppSpacing.xl - AppSpacing.xs,
            ),
          ),
          sliver: SliverList.list(
            children: [
              Semantics(
                header: true,
                child: Text(
                  'vocab_review_title'.tr(),
                  style: texts.title.copyWith(color: colors.textPrimary),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'vocab_review_hint'.tr(),
                style: texts.caption.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              _WordGrid(
                said: (word) => 'vocab_review_tile_said'.tr(
                  namedArgs: {'word': word.word, 'meaning': word.arabic},
                ),
                onTap: onSay,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The lesson's words two in a row, a star on those saved.
class _WordGrid extends StatelessWidget {
  const _WordGrid({required this.said, required this.onTap});

  /// What a screen reader says of a word.
  final String Function(VocabWord word) said;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<VocabLessonCubit, VocabLessonState>(
        buildWhen: (before, now) => before.saved != now.saved,
        builder: (context, state) => LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - AppSpacing.md) / 2;
            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (final (i, word) in state.words.indexed)
                  SizedBox(
                    width: width,
                    child: _ReviewTile(
                      word: word,
                      said: said(word),
                      saved: state.saved.contains(word.id),
                      onTap: () => onTap(i),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.word,
    required this.said,
    required this.saved,
    required this.onTap,
  });

  final VocabWord word;
  final String said;
  final bool saved;
  final VoidCallback onTap;

  static const _letter = 48.0;
  static const _star = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final url = word.imageUrl;
    return PressScale(
      child: Semantics(
        button: true,
        label: said,
        excludeSemantics: true,
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: colors.border, width: AppSizes.outline),
          ),
          child: InkWell(
            customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(
                AppSpacing.sm + AppSpacing.xxs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        AppRadius.md - AppSpacing.xxs,
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (url == null)
                            LetterPanel(word: word.word, size: _letter)
                          else
                            ColoredBox(
                              color: colors.tiles.neutral.background,
                              child: url.startsWith('http')
                                  ? Image(
                                      image: KeptMedia.image(url),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => LetterPanel(
                                        word: word.word,
                                        size: _letter,
                                      ),
                                    )
                                  : SvgPicture.asset(url),
                            ),
                          PositionedDirectional(
                            end: AppSpacing.sm,
                            top: AppSpacing.sm,
                            child: AnimatedOpacity(
                              opacity: saved ? 1 : 0,
                              duration: AppMotion.resolve(
                                context,
                                AppMotion.quick,
                              ),
                              child: Icon(
                                Icons.star_rounded,
                                size: _star,
                                color: colors.reward.fill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xxs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          word.word,
                          textDirection: TextDirection.ltr,
                          locale: const Locale('en'),
                          style: texts.bodyStrong.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          word.arabic,
                          textDirection: TextDirection.rtl,
                          style: texts.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
