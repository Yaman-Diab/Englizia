import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/drag_piece.dart';
import 'package:flutter/widgets.dart';

/// An answer of cards put one to a slot, each in one slot at most: a
/// sentence's words, a word's letters. A tap takes a card back and leaves it in
/// hand, and the next tap on another empty slot puts it there, so a card moves
/// in two taps. How a card looks and travels is the body's own.
// ASSUMPTION(design): the designs draw placing and taking back only (STATUS
// D-172).
mixin SlotAnswer<T extends StatefulWidget> on State<T> {
  BodyAnswer get answer;
  int get slotCount;

  /// What was just changed, until the answer comes back with it: a second tap
  /// in the same frame builds on the first.
  List<WordChip?>? _ahead;

  ({WordChip chip, int from})? _inHand;

  List<WordChip?> get slots =>
      _ahead ??
      switch (answer.draft) {
        SlotsDraft(:final chips) => chips,
        _ => List.filled(slotCount, null),
      };

  bool get locked => answer.evaluation != null;

  /// The card in hand, while there is another empty slot for it.
  String? get inHandId {
    final held = _inHand;
    if (held == null || locked) return null;
    final now = slots;
    for (var i = 0; i < now.length; i++) {
      if (now[i] == null && i != held.from) return held.chip.id;
    }
    return null;
  }

  /// What a tap on the empty slot [at] puts in it; null where it only makes
  /// the slot the next to fill, as the one the card was taken from.
  WordChip? inHandFor(int at) {
    final held = _inHand;
    return held == null || held.from == at || !canPlace(held.chip, at)
        ? null
        : held.chip;
  }

  bool canPlace(WordChip chip, int at) {
    final now = slots;
    return !locked &&
        now[at] == null &&
        !now.any((placed) => placed?.id == chip.id);
  }

  /// Puts [chip] in the empty slot [at].
  void place(WordChip chip, int at) => _change(at, chip, inHand: null);

  /// Empties the slot [at], leaving its card in hand.
  void takeBack(int at) {
    final chip = slots[at];
    if (chip != null) _change(at, null, inHand: (chip: chip, from: at));
  }

  /// Puts a piece carried by the finger in the slot [at], empty or not.
  void putPiece(HeldPiece piece, int at) {
    if (!locked) _set(slotsWith(slots, piece, at));
  }

  void _change(
    int at,
    WordChip? chip, {
    required ({WordChip chip, int from})? inHand,
  }) => _set([...slots]..[at] = chip, inHand: inHand);

  void _set(List<WordChip?> next, {({WordChip chip, int from})? inHand}) {
    setState(() {
      _ahead = next;
      _inHand = inHand;
    });
    answer.onDraft(SlotsDraft(next));
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ahead = null;
  }
}
