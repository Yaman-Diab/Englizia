import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/services/answer_given.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WordChip chip(String text) => WordChip(id: text, text: text);

  test('a choice: its sentence with the blank, and the option picked', () {
    const exercise = MultipleChoiceExercise(
      id: 'q',
      instruction: 'اختر',
      options: [
        ExerciseOption(id: 'a', text: 'goes'),
        ExerciseOption(id: 'b', text: 'go'),
      ],
      answerId: '',
      before: 'They',
      after: '.',
    );

    expect(questionAsked(exercise), 'They ____.');
    expect(answerGiven(exercise, const ChoiceDraft('a')), ['goes']);
    expect(answerGiven(exercise, null), isEmpty);
  });

  test('a picture chosen is shown, not named', () {
    const exercise = ImageChoiceExercise(
      id: 'q',
      instruction: 'اختر',
      options: [ExerciseOption(id: 'a', image: 'x.webp', alt: 'قطة')],
      answerId: '',
      word: 'dog',
    );

    expect(questionAsked(exercise), 'dog');
    expect(answerGiven(exercise, const ChoiceDraft('a')), isEmpty);
    expect(pictureGiven(exercise, const ChoiceDraft('a')), (
      option: exercise.options.single,
      place: 1,
    ));
    expect(pictureGiven(exercise, null), isNull);
  });

  test('words in blanks, and words in order', () {
    final fill = FillChoicesExercise(
      id: 'q',
      instruction: 'أكمل',
      segments: const ['He', 'and she', ''],
      blanks: const [
        FillBlank(answer: ''),
        FillBlank(answer: ''),
      ],
      bank: [chip('is'), chip('are')],
    );
    final order = WordOrderExercise(
      id: 'q',
      instruction: 'رتّب',
      meaning: 'أنا هنا.',
      answer: '',
      answerWords: const [],
      bank: [chip('am'), chip('I')],
    );

    expect(questionAsked(fill), 'He ____ and she ____');
    expect(answerGiven(fill, SlotsDraft(fill.bank)), ['is / are']);
    expect(questionAsked(order), 'أنا هنا.');
    expect(answerGiven(order, SequenceDraft(order.bank, needed: 2)), ['am I']);
  });

  test('links are said a pair a line, as the learner put them', () {
    const pairs = [
      MatchPair(id: 'cat', meaning: 'قطة'),
      MatchPair(id: 'dog', meaning: 'كلب'),
    ];
    const exercise = MatchingExercise(
      id: 'q',
      instruction: 'صِل',
      pairs: pairs,
      meaningsShown: pairs,
      wordsShown: pairs,
      pictures: false,
    );

    expect(questionAsked(exercise), isNull);
    expect(
      answerGiven(
        exercise,
        const LinksDraft(total: 2, links: {'cat': 'dog', 'dog': 'cat'}),
      ),
      ['cat = كلب', 'dog = قطة'],
    );
  });

  test('a word to spell is never named, as it is the answer', () {
    final exercise = SpellingExercise(
      id: 'q',
      instruction: 'تهجَّ',
      word: 'cat',
      image: '',
      alt: 'cat',
      bank: [chip('k'), chip('a'), chip('t')],
    );

    expect(questionAsked(exercise), isNull);
    expect(answerGiven(exercise, SequenceDraft(exercise.bank, needed: 3)), [
      'kat',
    ]);
  });

  test('a sentence corrected is shown as the learner made it', () {
    final exercise = ErrorCorrectionExercise(
      id: 'q',
      instruction: 'صحّح',
      tokens: [chip('He'), chip('go'), chip('home')],
      wrongTokenId: '',
      correction: '',
      corrections: [chip('goes')],
    );

    expect(questionAsked(exercise), 'He go home');
    expect(
      answerGiven(
        exercise,
        const CorrectionDraft(tokenId: 'home', replacement: 'goes'),
      ),
      ['He go goes'],
    );
  });
}
