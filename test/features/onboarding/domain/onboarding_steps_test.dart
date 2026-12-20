import 'package:englizia/core/l10n/localized_text.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const general = OnboardingPath(
    audience: TrackAudience.self,
    trackId: 'general',
    entryMethod: TrackEntryMethod.placementTest,
  );
  const emar = OnboardingPath(
    audience: TrackAudience.schoolStudent,
    trackId: 'emar',
    entryMethod: TrackEntryMethod.gradeSelection,
  );
  const kids = OnboardingPath(
    audience: TrackAudience.child,
    trackId: 'kids',
    entryMethod: TrackEntryMethod.directStart,
  );

  test('the entry method decides the grade and level steps', () {
    expect(onboardingStepsFor(general), [
      OnboardingStep.language,
      OnboardingStep.audience,
      OnboardingStep.reason,
      OnboardingStep.goal,
      OnboardingStep.challenge,
      OnboardingStep.level,
      OnboardingStep.reminder,
      OnboardingStep.saveProgress,
    ]);
    expect(onboardingStepsFor(emar), [
      OnboardingStep.language,
      OnboardingStep.audience,
      OnboardingStep.grade,
      OnboardingStep.reason,
      OnboardingStep.goal,
      OnboardingStep.challenge,
      OnboardingStep.reminder,
      OnboardingStep.saveProgress,
    ]);
  });

  test('children get their profile instead of reasons', () {
    expect(onboardingStepsFor(kids), [
      OnboardingStep.language,
      OnboardingStep.audience,
      OnboardingStep.childProfile,
      OnboardingStep.reminder,
      OnboardingStep.saveProgress,
    ]);
  });

  test('a track switched to a direct start in the panel drops the level '
      'question', () {
    expect(
      onboardingStepsFor(
        const OnboardingPath(
          audience: TrackAudience.self,
          entryMethod: TrackEntryMethod.directStart,
        ),
      ),
      isNot(contains(OnboardingStep.level)),
    );
  });

  test('before the choice the common adult path is assumed', () {
    expect(
      onboardingStepsFor(OnboardingPath.assumed),
      onboardingStepsFor(general),
    );
    expect(onboardingPosition(OnboardingStep.language), (current: 1, total: 8));
  });

  test('position counts the steps of the actual path', () {
    expect(onboardingPosition(OnboardingStep.reason, path: emar), (
      current: 4,
      total: 8,
    ));
    expect(onboardingPosition(OnboardingStep.childProfile, path: kids), (
      current: 3,
      total: 5,
    ));
  });

  test('the next step follows the path', () {
    expect(
      onboardingNextStep(OnboardingStep.audience, path: general),
      OnboardingStep.reason,
    );
    expect(
      onboardingNextStep(OnboardingStep.audience, path: emar),
      OnboardingStep.grade,
    );
    expect(
      onboardingNextStep(OnboardingStep.audience, path: kids),
      OnboardingStep.childProfile,
    );
    expect(
      onboardingNextStep(OnboardingStep.reason, path: general),
      OnboardingStep.goal,
    );
    expect(
      onboardingNextStep(OnboardingStep.goal, path: general),
      OnboardingStep.challenge,
    );
    expect(
      onboardingNextStep(OnboardingStep.challenge, path: general),
      OnboardingStep.level,
    );
    expect(
      onboardingNextStep(OnboardingStep.challenge, path: emar),
      OnboardingStep.reminder,
    );
    expect(
      onboardingNextStep(OnboardingStep.reminder, path: kids),
      OnboardingStep.saveProgress,
    );
    expect(onboardingNextStep(OnboardingStep.saveProgress), isNull);
  });

  test('children skip the goal; the chosen goal rides on the path', () {
    expect(onboardingStepsFor(kids), isNot(contains(OnboardingStep.goal)));
    expect(onboardingStepsFor(kids), isNot(contains(OnboardingStep.challenge)));
    final chosen = general.copyWith(dailyGoalMinutes: 15, challengeDays: 30);
    expect(chosen.dailyGoalMinutes, 15);
    expect(chosen.challengeDays, 30);
    expect(chosen.copyWith(dailyGoalMinutes: 20).challengeDays, 30);
    expect(chosen.trackId, general.trackId);
    expect(chosen, isNot(general));
    expect(onboardingStepsFor(chosen), onboardingStepsFor(general));
  });

  test('a path is built from a track', () {
    const track = LearningTrack(
      id: 'emar',
      title: LocalizedText(ar: 'إيمار'),
      description: LocalizedText(ar: ''),
      order: 1,
      entryMethod: TrackEntryMethod.gradeSelection,
      audience: TrackAudience.schoolStudent,
    );
    final path = OnboardingPath.forTrack(track);
    expect(path.audience, emar.audience);
    expect(path.trackId, emar.trackId);
    expect(path.entryMethod, emar.entryMethod);
    expect(path.trackTitle, track.title);
  });

  group('joining another track', () {
    LearningTrack track(TrackEntryMethod method, {bool kids = false}) =>
        LearningTrack(
          id: 't1',
          title: const LocalizedText(ar: 'مسار'),
          description: const LocalizedText(ar: ''),
          order: 0,
          entryMethod: method,
          kidsMode: kids,
        );

    test('asks the track\'s own questions alone', () {
      List<OnboardingStep> steps(LearningTrack track) =>
          onboardingStepsFor(OnboardingPath.joining(track));
      expect(steps(track(TrackEntryMethod.placementTest)), [
        OnboardingStep.level,
      ]);
      expect(steps(track(TrackEntryMethod.gradeSelection)), [
        OnboardingStep.grade,
      ]);
      expect(steps(track(TrackEntryMethod.directStart)), isEmpty);
      expect(steps(track(TrackEntryMethod.directStart, kids: true)), [
        OnboardingStep.childProfile,
      ]);
    });

    test('it stays a joining as it is answered, and ends', () {
      final path = OnboardingPath.joining(
        track(TrackEntryMethod.gradeSelection, kids: true),
      ).copyWith(childName: 'Layan', childAge: 6);
      expect(path.joining, isTrue);
      expect(
        onboardingNextStep(OnboardingStep.childProfile, path: path),
        OnboardingStep.grade,
      );
      expect(onboardingNextStep(OnboardingStep.grade, path: path), isNull);
    });
  });
}
