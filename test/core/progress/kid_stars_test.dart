import 'package:englizia/core/progress/kid_stars.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KidStars.lesson', () {
    test('rounds to the nearest half star, as the note shows', () {
      // B-36's examples: 7/10 → 3.5, 6/10 → 3, 1/4 → 1.5, 0/4 → 1.
      expect(KidStars.lesson(firstTry: 7, questions: 10), 7);
      expect(KidStars.lesson(firstTry: 6, questions: 10), 6);
      expect(KidStars.lesson(firstTry: 1, questions: 4), 3);
      expect(KidStars.lesson(firstTry: 0, questions: 4), 2);
    });

    test('gives five stars for every answer right, one at least', () {
      expect(KidStars.lesson(firstTry: 10, questions: 10), 10);
      expect(KidStars.lesson(firstTry: 4, questions: 4), 10);
      expect(KidStars.lesson(firstTry: 0, questions: 1), 2);
      expect(KidStars.lesson(firstTry: 0, questions: 20), 2);
    });

    test('a lesson with no question earns all five', () {
      expect(KidStars.lesson(firstTry: 0, questions: 0), 10);
    });

    test('never passes five stars for a count the server sends wrong', () {
      expect(KidStars.lesson(firstTry: 12, questions: 10), 10);
    });
  });

  group('KidStars.unit', () {
    test('is the mean of the lessons, an unfinished one counting none', () {
      expect(KidStars.unit([10, 7, 6], 3), 7);
      expect(KidStars.unit([10, 10, 0], 3), 6);
      expect(KidStars.unit([7], 3), 2);
      expect(KidStars.unit(const [], 3), 0);
    });

    test('a unit with no lesson has no star', () {
      expect(KidStars.unit(const [], 0), 0);
    });
  });

  test('a row of 3.5 stars fills three, half the fourth, none after', () {
    expect(
      [for (var i = 0; i < KidStars.count; i++) KidStars.fillOf(i, 7)],
      [
        KidStarFill.full,
        KidStarFill.full,
        KidStarFill.full,
        KidStarFill.half,
        KidStarFill.empty,
      ],
    );
    expect(KidStars.fillOf(0, 0), KidStarFill.empty);
    expect(KidStars.fillOf(4, 10), KidStarFill.full);
  });
}
