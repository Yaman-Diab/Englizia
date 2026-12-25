import 'dart:async';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/answer_card.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/lesson_picture.dart';
import 'package:flutter/material.dart';

enum _Side { meaning, word }

final class _Pick {
  const _Pick(this.side, this.pair);

  final _Side side;
  final MatchPair pair;

  bool same(_Side side, MatchPair pair) =>
      this.side == side && this.pair.id == pair.id;
}

/// Two shuffled columns to pair up, checked pair by pair, so there is no
/// «تحقق»: a right pair stays, a wrong one shakes and goes back, and the last
/// pair ends the question. The picks and flashes only draw this question, so
/// they stay here; only what the attempt needs goes up.
class MatchingBody extends StatefulWidget {
  const MatchingBody({required this.exercise, required this.answer, super.key});

  final MatchingExercise exercise;
  final BodyAnswer answer;

  @override
  State<MatchingBody> createState() => _MatchingBodyState();
}

class _MatchingBodyState extends State<MatchingBody> {
  _Pick? _picked;
  List<_Pick> _wrong = const [];
  final _locked = <String>{};

  /// Counts wrong pairs per card, so each one shakes again.
  final _shakes = <String, int>{};
  String _said = '';
  final _timers = <Timer>[];
  Timer? _wrongTimer;

  /// A unit's test: each word linked freely, nothing said right or wrong.
  bool get _free => widget.answer.blind;

  LinksDraft get _links => switch (widget.answer.draft) {
    final LinksDraft draft => draft,
    _ => LinksDraft(total: widget.exercise.pairs.length),
  };

  PairsDraft get _draft => switch (widget.answer.draft) {
    final PairsDraft draft => draft,
    _ => PairsDraft(total: widget.exercise.pairs.length),
  };

  @override
  void initState() {
    super.initState();
    if (widget.answer.evaluation != null) {
      _locked.addAll(_draft.matched);
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _wrongTimer?.cancel();
    super.dispose();
  }

  /// A test's linking: a word and a meaning picked one after the other go
  /// together; picking a linked card frees it, and a card linked again
  /// leaves its old partner.
  void _link(_Side side, MatchPair pair) {
    AppHaptics.selectionClick();
    playSound(AppSound.tap);
    final links = {..._links.links};
    final picked = _picked;
    final linkedWord = side == _Side.word
        ? (links.containsKey(pair.id) ? pair.id : null)
        : links.entries.where((e) => e.value == pair.id).firstOrNull?.key;
    if (picked == null || picked.side == side) {
      if (linkedWord != null) links.remove(linkedWord);
      setState(
        () => _picked = picked != null && picked.same(side, pair)
            ? null
            : _Pick(side, pair),
      );
      if (linkedWord != null) {
        widget.answer.onDraft(LinksDraft(total: _links.total, links: links));
      }
      return;
    }
    final word = side == _Side.word ? pair : picked.pair;
    final meaning = side == _Side.word ? picked.pair : pair;
    links
      ..remove(word.id)
      ..removeWhere((_, value) => value == meaning.id)
      ..[word.id] = meaning.id;
    setState(() {
      _picked = null;
      _said = 'lesson_pair_linked'.tr(
        namedArgs: {'word': word.id, 'meaning': _spoken(meaning)},
      );
    });
    widget.answer.onDraft(LinksDraft(total: _links.total, links: links));
  }

  /// What a meaning's card says to a screen reader.
  String _spoken(MatchPair pair) {
    if (pair.image.isEmpty) return pair.meaning;
    if (pair.alt.isNotEmpty) {
      return 'lesson_picture_named'.tr(namedArgs: {'name': pair.alt});
    }
    return 'lesson_picture_of'.tr(
      namedArgs: {
        'n': '${widget.exercise.meaningsShown.indexOf(pair) + 1}',
        'total': '${widget.exercise.meaningsShown.length}',
      },
    );
  }

  /// The number a link shows on both its cards: its word's place.
  int? _linkNumber(_Side side, MatchPair pair) {
    final links = _links.links;
    final word = side == _Side.word
        ? (links.containsKey(pair.id) ? pair.id : null)
        : links.entries.where((e) => e.value == pair.id).firstOrNull?.key;
    if (word == null) return null;
    final at = widget.exercise.wordsShown.indexWhere((p) => p.id == word);
    return at < 0 ? null : at + 1;
  }

  void _tap(_Side side, MatchPair pair) {
    if (_free) return _link(side, pair);
    final draft = _draft;
    if (draft.matched.contains(pair.id)) return;
    final picked = _picked;
    if (picked == null || picked.side == side) {
      AppHaptics.selectionClick();
      playSound(AppSound.tap);
      setState(() {
        _picked = picked != null && picked.same(side, pair)
            ? null
            : _Pick(side, pair);
        _wrong = const [];
      });
      return;
    }
    picked.pair.id == pair.id
        ? _matched(draft, pair)
        : _mismatched(draft, picked, _Pick(side, pair));
  }

  void _matched(PairsDraft draft, MatchPair pair) {
    AppHaptics.lightImpact();
    playSound(AppSound.correct);
    final next = PairsDraft(
      total: draft.total,
      matched: {...draft.matched, pair.id},
      mistakes: draft.mistakes,
      wrong: draft.wrong,
    );
    setState(() {
      _picked = null;
      _wrong = const [];
      _said = 'lesson_pair_right'.tr(namedArgs: {'word': pair.id});
    });
    widget.answer.onDraft(next);
    _timers.add(
      Timer(AppMotion.pairLock, () {
        if (mounted) setState(() => _locked.add(pair.id));
      }),
    );
    if (next.isComplete) {
      _timers.add(Timer(AppMotion.pairsDone, widget.answer.onSubmit));
    }
  }

  void _mismatched(PairsDraft draft, _Pick first, _Pick second) {
    AppHaptics.mediumImpact();
    final word = first.side == _Side.word ? first : second;
    final meaning = first.side == _Side.word ? second : first;
    // The first mistake of a pair counts, and only the first (S §7.3).
    widget.answer.onDraft(
      PairsDraft(
        total: draft.total,
        matched: draft.matched,
        mistakes: {...draft.mistakes, first.pair.id},
        wrong: {...draft.wrong}
          ..putIfAbsent(word.pair.id, () => meaning.pair.id),
      ),
    );
    setState(() {
      _picked = null;
      _wrong = [first, second];
      _said = 'lesson_pair_wrong'.tr();
      for (final pick in _wrong) {
        _shakes.update(_keyOf(pick), (n) => n + 1, ifAbsent: () => 1);
      }
    });
    _wrongTimer?.cancel();
    _wrongTimer = Timer(AppMotion.pairWrongHold, () {
      if (mounted) setState(() => _wrong = const []);
    });
  }

  String _keyOf(_Pick pick) => '${pick.side.name}:${pick.pair.id}';

  AnswerLook _lookOf(_Side side, MatchPair pair) {
    if (_free) {
      return _picked?.same(side, pair) ?? false
          ? AnswerLook.selected
          : AnswerLook.idle;
    }
    if (_draft.matched.contains(pair.id)) return AnswerLook.correct;
    if (_wrong.any((pick) => pick.same(side, pair))) return AnswerLook.wrong;
    return _picked?.same(side, pair) ?? false
        ? AnswerLook.selected
        : AnswerLook.idle;
  }

  static const _gap = AppSpacing.lg;

  /// The question's words over the cards: a line or two, and the space under.
  static const _head = 72.0;

  /// The cards share the height the question has, so a few are big and five
  /// still fit a small phone without scrolling.
  double _cardHeight(BuildContext context) {
    final room = QuestionScroll.roomOf(context);
    final pairs = widget.exercise.pairs.length;
    if (room == null || pairs == 0) return _MatchCard.minHeight;
    return ((room - _head - _gap * (pairs - 1)) / pairs).clamp(
      _MatchCard.minHeight,
      _MatchCard.maxHeight,
    );
  }

  /// One size of text for every card: the biggest at which each holds its
  /// words whole. Where the smallest is still too big, the cards grow.
  _CardFit _fit(BuildContext context, double width) {
    final height = _cardHeight(context);
    final room = Size(
      (width - _gap) / 2 - _MatchCard.inset * 2,
      height - _MatchCard.padding * 2,
    );
    final labels = [
      for (final pair in widget.exercise.pairs) ...[
        _Label(pair.id, english: true),
        if (pair.image.isEmpty) _Label(pair.meaning, english: false),
      ],
    ];
    var tallest = 0.0;
    for (final size in _Label.sizes) {
      final taken = [
        for (final label in labels) label.measure(context, size, room.width),
      ];
      tallest = taken.fold(0, (most, one) => math.max(most, one.height));
      if (tallest <= room.height &&
          taken.every((one) => one.width <= room.width)) {
        return _CardFit(height, size);
      }
    }
    return _CardFit(
      math.max(height, tallest + _MatchCard.padding * 2),
      _Label.sizes.last,
    );
  }

  Widget _card(_Side side, MatchPair pair, _CardFit fit) {
    final look = _lookOf(side, pair);
    final matched = look == AnswerLook.correct;
    final picture = side == _Side.meaning && pair.image.isNotEmpty;
    final number = _free ? _linkNumber(side, pair) : null;
    final label = switch (side) {
      _Side.word => pair.id,
      _Side.meaning when picture && pair.alt.isNotEmpty =>
        'lesson_picture_named'.tr(namedArgs: {'name': pair.alt}),
      // With no text, by its place among the pictures.
      _Side.meaning when picture => 'lesson_picture_of'.tr(
        namedArgs: {
          'n': '${widget.exercise.meaningsShown.indexOf(pair) + 1}',
          'total': '${widget.exercise.meaningsShown.length}',
        },
      ),
      _Side.meaning => pair.meaning,
    };
    return _MatchCard(
      look: look,
      height: fit.height,
      locked: _locked.contains(pair.id),
      shake: _shakes[_keyOf(_Pick(side, pair))] ?? 0,
      number: number,
      semanticLabel: number == null
          ? label
          : 'lesson_pair_numbered'.tr(
              namedArgs: {'n': '$number', 'name': label},
            ),
      onTap: matched ? null : () => _tap(side, pair),
      child: switch (side) {
        _Side.word => _Label(pair.id, english: true, size: fit.text),
        _Side.meaning when picture => _MatchPicture(url: pair.image),
        _Side.meaning => _Label(pair.meaning, english: false, size: fit.text),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          label: _said,
          child: const SizedBox.shrink(),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final fit = _fit(context, box.maxWidth);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Column(
                    label: exercise.pictures
                        ? 'lesson_pictures'.tr()
                        : 'lesson_meanings'.tr(),
                    children: [
                      for (final pair in exercise.meaningsShown)
                        _card(_Side.meaning, pair, fit),
                    ],
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: _Column(
                      label: 'lesson_english_words'.tr(),
                      children: [
                        for (final pair in exercise.wordsShown)
                          _card(_Side.word, pair, fit),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// What every card of the question shares.
final class _CardFit {
  const _CardFit(this.height, this.text);

  final double height;

  /// The size of the words, in the design's px.
  final double text;
}

class _Column extends StatelessWidget {
  const _Column({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(height: _MatchingBodyState._gap),
          child,
        ],
      ],
    ),
  );
}

/// A card of a pair. A right pair shows its check and then fades out of the way.
class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.look,
    required this.height,
    required this.locked,
    required this.shake,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.number,
  });

  final AnswerLook look;
  final double height;
  final bool locked;
  final int shake;

  /// A test's link: the same number on a word and what it was put with.
  final int? number;
  final String semanticLabel;
  final VoidCallback? onTap;
  final Widget child;

  static const minHeight = 56.0;
  static const maxHeight = 88.0;
  static const inset = AppSpacing.md;
  static const padding = AppSpacing.xs;

  /// The check and a link's number sit over the card's corner, so that the
  /// words have its whole width.
  static const _badge = 22.0;
  static const _badgeOut = -8.0;
  static const _lockedOpacity = .4;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: locked ? _lockedOpacity : 1,
    duration: AppMotion.resolve(context, AppMotion.fast),
    curve: AppMotion.out,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        AnswerCard(
          look: look,
          radius: AppRadius.md,
          shake: shake,
          semanticLabel: semanticLabel,
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: inset,
              vertical: padding,
            ),
            alignment: Alignment.center,
            child: child,
          ),
        ),
        if (number case final n?)
          PositionedDirectional(
            start: _badgeOut,
            top: _badgeOut,
            child: IgnorePointer(
              child: ExcludeSemantics(child: _LinkNumber(n)),
            ),
          ),
        if (look == AnswerLook.correct)
          const PositionedDirectional(
            start: _badgeOut,
            top: _badgeOut,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: ChoiceCheck(
                  selected: true,
                  mark: ChoiceMark.correct,
                  showRing: false,
                  size: _badge,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The number of a test's link, in a small circle.
class _LinkNumber extends StatelessWidget {
  const _LinkNumber(this.number);

  final int number;

  static const _size = _MatchCard._badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.primary.fill,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: context.texts.captionStrong.copyWith(
          color: colors.onPrimaryStrong,
        ),
      ),
    );
  }
}

/// A card's words, over two lines or more when they need them. Only a single
/// word wider than the card at the smallest size shrinks alone.
class _Label extends StatelessWidget {
  const _Label(this.text, {required this.english, this.size = 0});

  final String text;
  final bool english;
  final double size;

  // ASSUMPTION(design): the biggest is a step over the options' 16.
  static const sizes = [18.0, 17.0, 16.0, 15.0, 14.0];
  static const _bodySize = 16.0;
  static const _line = 1.45;

  TextDirection get _direction =>
      english ? TextDirection.ltr : TextDirection.rtl;

  /// [size] on this screen, as the body text it is measured against.
  TextStyle _style(BuildContext context, double size) {
    final texts = context.texts;
    final own = texts.body.fontSize! * size / _bodySize;
    return DefaultTextStyle.of(context).style.merge(
      texts
          .sized(texts.body, size: own, line: own * _line, running: !english)
          .copyWith(color: context.colors.textPrimary, letterSpacing: 0),
    );
  }

  /// The height the words take at [size] in [width], and their longest word.
  Size measure(BuildContext context, double size, double width) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: _style(context, size),
        locale: english ? const Locale('en') : null,
      ),
      textDirection: _direction,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // Read before wrapping, which would cut a word too wide in two.
    final longest = painter.minIntrinsicWidth;
    painter.layout(maxWidth: math.max(longest, width));
    final taken = Size(longest, painter.height);
    painter.dispose();
    return taken;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(
            box.maxWidth,
            measure(context, size, box.maxWidth).width.ceilToDouble(),
          ),
        ),
        child: Text(
          text,
          locale: english ? const Locale('en') : null,
          textDirection: _direction,
          textAlign: TextAlign.center,
          style: _style(context, size),
        ),
      ),
    ),
  );
}

class _MatchPicture extends StatelessWidget {
  const _MatchPicture({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) =>
      AspectRatio(aspectRatio: 1, child: LessonPicture(url: url));
}
