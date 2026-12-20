/// How much of one star is filled.
enum KidStarFill { empty, half, full }

/// A child's stars (B-36, docs/api/home.md), counted in halves: a finished
/// lesson earns one to five stars, a unit the mean of its lessons. Whole
/// numbers only, as the server counts them.
abstract final class KidStars {
  static const count = 5;
  static const halves = count * 2;

  /// A finished lesson's halves, from its questions answered right the first
  /// time: rounded to the nearest half, one star at least.
  ///
  /// A finished lesson always has a question (docs/api/home.md, question 6);
  /// with none, all five, as nothing in it was missed.
  static int lesson({required int firstTry, required int questions}) =>
      questions <= 0
      ? halves
      : ((20 * firstTry + questions) ~/ (2 * questions)).clamp(2, halves);

  /// A unit's halves: those of its finished lessons over all the lessons on
  /// its map, an unfinished one counting none.
  static int unit(Iterable<int> lessonHalves, int lessonCount) =>
      lessonCount <= 0
      ? 0
      : (lessonHalves.fold(0, (sum, each) => sum + each) ~/ lessonCount).clamp(
          0,
          halves,
        );

  /// Star [index] (from 0) of a row showing [halves].
  static KidStarFill fillOf(int index, int halves) => halves >= 2 * index + 2
      ? KidStarFill.full
      : halves == 2 * index + 1
      ? KidStarFill.half
      : KidStarFill.empty;
}
