import 'dart:async';

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:flutter/material.dart';

/// A piece of the answer in the learner's hand: a word, a letter, a sentence.
final class HeldPiece {
  HeldPiece({required this.chip, this.from});

  final WordChip chip;

  /// The place it was taken from, or null from under the question.
  final int? from;

  Size _size = Size.zero;
  Offset _anchor = Offset.zero;

  /// Where the finger is, of a drag whose piece is at [topLeft].
  Offset finger(Offset topLeft) => topLeft + _anchor;

  /// Where the piece is drawn, of a drag whose piece is at [topLeft].
  Rect drawn(Offset topLeft) => topLeft.translate(0, -DragPiece._lift) & _size;
}

/// A piece that a long press picks up, to be put exactly where the learner
/// wants it. A tap still does what [child] does with it.
class DragPiece extends StatefulWidget {
  const DragPiece({
    required this.chip,
    required this.face,
    required this.away,
    required this.child,
    required this.enabled,
    required this.onPicked,
    required this.onMissed,
    this.from,
    super.key,
  });

  /// Null for an empty place, which has nothing to carry: it stays the same
  /// widget as it is filled, so what is in it can fade in.
  final WordChip? chip;

  /// See [HeldPiece.from].
  final int? from;

  /// What the finger carries, drawn to fill the piece's own size.
  final Widget face;

  /// What stays in its place meanwhile.
  final Widget away;
  final Widget child;
  final bool enabled;
  final ValueChanged<HeldPiece> onPicked;

  /// Let go where nothing takes it, its corner at [Offset].
  final void Function(HeldPiece piece, Offset topLeft) onMissed;

  /// Over the finger, which would cover it.
  static const _lift = 20.0;
  static const _growth = 1.06;

  @override
  State<DragPiece> createState() => _DragPieceState();
}

class _DragPieceState extends State<DragPiece> {
  late HeldPiece? _piece = _held();

  HeldPiece? _held() => switch (widget.chip) {
    final chip? => HeldPiece(chip: chip, from: widget.from),
    null => null,
  };

  @override
  void didUpdateWidget(DragPiece oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chip != widget.chip || oldWidget.from != widget.from) {
      _piece = _held();
    }
  }

  Offset _anchor(
    Draggable<Object> draggable,
    BuildContext context,
    Offset position,
  ) {
    final box = context.findRenderObject()! as RenderBox;
    final anchor = box.globalToLocal(position);
    _piece
      ?.._size = box.size
      .._anchor = anchor;
    return anchor;
  }

  @override
  Widget build(BuildContext context) {
    final piece = _piece;
    return LongPressDraggable<HeldPiece>(
      data: piece,
      delay: AppMotion.pickUp,
      maxSimultaneousDrags: widget.enabled && piece != null ? 1 : 0,
      // The app's own haptics follow its setting.
      hapticFeedbackOnStart: false,
      dragAnchorStrategy: _anchor,
      onDragStarted: () {
        unawaited(AppHaptics.mediumImpact());
        playSound(AppSound.tap);
        if (piece != null) widget.onPicked(piece);
      },
      onDraggableCanceled: (_, topLeft) {
        if (piece != null) widget.onMissed(piece, topLeft);
      },
      feedback: Builder(
        builder: (context) => Transform.translate(
          offset: const Offset(0, -DragPiece._lift),
          child: Transform.scale(
            scale: DragPiece._growth,
            child: ExcludeSemantics(
              child: Material(
                type: MaterialType.transparency,
                child: SizedBox.fromSize(
                  size: piece?._size,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      boxShadow: kElevationToShadow[4],
                    ),
                    child: widget.face,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      childWhenDragging: widget.away,
      child: widget.child,
    );
  }
}

/// A place that takes the piece let go over it.
class DropPlace extends StatelessWidget {
  const DropPlace({
    required this.enabled,
    required this.onDropped,
    required this.builder,
    super.key,
  });

  final bool enabled;
  final void Function(HeldPiece piece, Offset topLeft) onDropped;

  /// With `over`, a piece is over it, and would land here.
  // ignore: avoid_positional_boolean_parameters
  final Widget Function(BuildContext context, bool over) builder;

  @override
  Widget build(BuildContext context) => DragTarget<HeldPiece>(
    onWillAcceptWithDetails: (_) => enabled,
    onAcceptWithDetails: (details) => onDropped(details.data, details.offset),
    builder: (context, candidates, _) =>
        builder(context, enabled && candidates.isNotEmpty),
  );
}

/// [slots] once [piece] is put in [at]: what was there takes the place the
/// piece came from, or goes back under the question.
List<WordChip?> slotsWith(List<WordChip?> slots, HeldPiece piece, int at) {
  final next = [...slots];
  final before = next[at];
  if (piece.from case final from?) next[from] = before;
  next[at] = piece.chip;
  return next;
}
