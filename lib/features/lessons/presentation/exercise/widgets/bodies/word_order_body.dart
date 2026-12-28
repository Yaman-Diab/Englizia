import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/chip_stage.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/drag_piece.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/scene_question.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/word_chip.dart';
import 'package:flutter/material.dart';

/// The meaning in Arabic in the scene, and the learner builds the English on
/// its lines, left to right in any app language. A tap sends a word up or back;
/// what follows a word taken out closes up. A long press carries a word to
/// wherever it is wanted among the others, which open a gap for it.
class WordOrderBody extends StatefulWidget {
  const WordOrderBody({
    required this.exercise,
    required this.answer,
    super.key,
  });

  final WordOrderExercise exercise;
  final BodyAnswer answer;

  @override
  State<WordOrderBody> createState() => _WordOrderBodyState();
}

class _WordOrderBodyState extends State<WordOrderBody> {
  final _stage = GlobalKey<ChipStageState>();

  List<WordChip> get _placed => switch (widget.answer.draft) {
    SequenceDraft(:final chips) => chips,
    _ => const [],
  };

  bool get _locked => widget.answer.evaluation != null;

  void _send(List<WordChip> placed, ChipMove move) {
    AppHaptics.selectionClick();
    playSound(AppSound.tap);
    _stage.currentState!.move([
      move,
    ], () => widget.answer.onDraft(SequenceDraft(placed, needed: _needed)));
  }

  int get _needed => widget.exercise.answerWords.length;

  void _add(WordChip chip) => _send(
    [..._placed, chip],
    ChipMove(
      from: ChipStageState.bank(chip.id),
      to: ChipStageState.placed(chip.id),
      face: ChipFace(text: chip.text),
    ),
  );

  void _remove(WordChip chip) => _send(
    [
      for (final placed in _placed)
        if (placed.id != chip.id) placed,
    ],
    ChipMove(
      from: ChipStageState.placed(chip.id),
      to: ChipStageState.bank(chip.id),
      face: ChipFace(text: chip.text),
    ),
  );

  /// The word being carried, and where among the others it would land; no
  /// place while the finger is off the lines.
  HeldPiece? _held;
  int? _gap;

  List<WordChip> get _others => [
    for (final chip in _placed)
      if (chip.id != _held?.chip.id) chip,
  ];

  /// The words on the lines: null is the gap a word from under them would
  /// fill. One already on them keeps its place until another is chosen.
  List<WordChip?> get _shown {
    final held = _held;
    final gap = _gap;
    if (held == null || gap == null) return _placed;
    return _others.cast<WordChip?>().toList()
      ..insert(gap, held.from == null ? null : held.chip);
  }

  void _pick(HeldPiece piece) => setState(() {
    _held = piece;
    _gap = null;
  });

  int _placeAt(HeldPiece piece, Offset topLeft) => _stage.currentState!.placeAt(
    piece.finger(topLeft),
    [for (final chip in _others) ChipStageState.placed(chip.id)],
  );

  void _carry(DragTargetDetails<HeldPiece> details) {
    if (_held == null) return;
    final at = _placeAt(details.data, details.offset);
    if (at != _gap) _open(at);
  }

  /// Opens the gap at [at], or closes it, the others sliding over.
  void _open(int? at) =>
      _stage.currentState!.move(const [], () => setState(() => _gap = at));

  void _drop(DragTargetDetails<HeldPiece> details) {
    final piece = details.data;
    final next = _others
      ..insert(_gap ?? _placeAt(piece, details.offset), piece.chip);
    AppHaptics.selectionClick();
    playSound(AppSound.tap);
    _settle(
      piece,
      details.offset,
      to: ChipStageState.placed(piece.chip.id),
      then: () => widget.answer.onDraft(SequenceDraft(next, needed: _needed)),
    );
  }

  /// Let go off the lines: it goes back to where it was.
  void _miss(HeldPiece piece, Offset topLeft) {
    if (!mounted) return;
    _settle(
      piece,
      topLeft,
      to: piece.from == null
          ? ChipStageState.bank(piece.chip.id)
          : ChipStageState.placed(piece.chip.id),
    );
  }

  void _settle(
    HeldPiece piece,
    Offset topLeft, {
    required String to,
    VoidCallback? then,
  }) => _stage.currentState!.move(
    [
      ChipMove(
        to: to,
        fromRect: piece.drawn(topLeft),
        face: ChipFace(text: piece.chip.text),
      ),
    ],
    () {
      setState(() {
        _held = null;
        _gap = null;
      });
      then?.call();
    },
  );

  Widget _piece(WordChip chip, Widget child, {int? from}) => DragPiece(
    chip: chip,
    from: from,
    enabled: !_locked,
    face: ChipFace(text: chip.text),
    away: ChipShadow(text: chip.text),
    onPicked: _pick,
    onMissed: _miss,
    child: child,
  );

  ChoiceMark? _markOf(int index) => switch (widget.answer.evaluation) {
    SequenceEvaluation(:final words) =>
      words[index] ? ChoiceMark.correct : ChoiceMark.wrong,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final placed = _placed;
    final meaning = widget.exercise.meaning;
    return ChipStage(
      key: _stage,
      builder: (context, stage) => SceneQuestion(
        face: MascotExpression.talk,
        scene: Text(
          meaning,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: QuestionScene.sentence(context, meaning),
        ),
        answers: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DragTarget<HeldPiece>(
              onWillAcceptWithDetails: (_) => !_locked,
              onMove: _carry,
              onLeave: (_) => _open(null),
              onAcceptWithDetails: _drop,
              builder: (context, _, _) => _BuildingLines(
                semanticLabel: 'lesson_your_sentence'.tr(),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: _BuildingLines.gap,
                    children: [
                      for (final (i, chip) in _shown.indexed)
                        if (chip == null)
                          ChipShadow(text: _held!.chip.text)
                        else
                          stage.slot(
                            ChipStageState.placed(chip.id),
                            _piece(chip, _word(chip, i), from: i),
                          ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            WordBank(
              stage: stage,
              chips: widget.exercise.bank,
              used: {for (final chip in placed) chip.id},
              onTap: _locked ? null : _add,
              labelOf: (chip) =>
                  'lesson_chip_add'.tr(namedArgs: {'word': chip.text}),
              drag: _piece,
            ),
          ],
        ),
      ),
    );
  }

  Widget _word(WordChip chip, int index) => WordChipButton(
    text: chip.text,
    mark: _markOf(index),
    semanticLabel: switch (_markOf(index)) {
      null => 'lesson_chip_remove'.tr(namedArgs: {'word': chip.text}),
      ChoiceMark.correct => 'lesson_chip_right'.tr(
        namedArgs: {'word': chip.text},
      ),
      ChoiceMark.wrong => 'lesson_chip_wrong'.tr(
        namedArgs: {'word': chip.text},
      ),
    },
    onTap: _locked ? null : () => _remove(chip),
  );
}

/// The writing lines under the words: two at least, and more if the sentence
/// runs longer.
class _BuildingLines extends StatelessWidget {
  const _BuildingLines({required this.semanticLabel, required this.child});

  final String semanticLabel;
  final Widget child;

  /// Between two rows of words.
  static const gap = 10.0;
  static const _minHeight = (chipExtent + gap) * 2;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticLabel,
    child: CustomPaint(
      painter: _LinesPainter(context.scheme.outline),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: _minHeight,
          minWidth: double.infinity,
        ),
        child: child,
      ),
    ),
  );
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter(this.color);

  final Color color;

  /// Under a row of words: a word's height, and half the gap between rows.
  static const _firstLine = chipExtent + _BuildingLines.gap / 2;
  static const _rowHeight = chipExtent + _BuildingLines.gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = _firstLine; y <= size.height; y += _rowHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter oldDelegate) => oldDelegate.color != color;
}
