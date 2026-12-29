import 'package:englizia/core/l10n/localized_text.dart';
import 'package:englizia/features/onboarding/domain/entities/learning_reason.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:englizia/features/tracks/domain/entities/track_level.dart';
import 'package:equatable/equatable.dart';

/// Onboarding steps that are built (requirements v3.0 §4.2), in order. The
/// child profile (v0.5), the level question (v0.2), the daily goal, the
/// streak challenge and the reminder time (v1.0) are built ahead of plan at
/// the owner's request.
enum OnboardingStep {
  language,
  audience,
  track,
  childProfile,
  grade,
  reason,
  goal,
  challenge,
  level,
  reminder,
  saveProgress,
}

/// Ages offered for a child learner (requirements v3.0 §4.2).
const childAges = [5, 6, 7, 8, 9];

/// The longest child's name the server takes (the backend's note N-26).
const childNameMaxLength = 40;

/// The branch of onboarding the learner is on, and the answers given so far.
/// The track's entry method decides the branch (requirements §3.1), so a
/// track changed in the control panel changes the steps without a release.
/// The answers travel with it to "save progress", which shows them in "your
/// plan" and sends them with the new account (S §4.3, ADR 10).
final class OnboardingPath extends Equatable {
  const OnboardingPath({
    this.audience,
    this.trackId,
    this.trackTitle,
    this.entryMethod,
    this.childName,
    this.childAge,
    this.grade,
    this.reasons = const [],
    this.dailyGoalMinutes,
    this.challengeDays,
    this.startLevel,
    this.placementTest = false,
    this.reminder,
    this.joining = false,
    this.asksTrack = false,
  });

  /// [asksTrack] when the learner chose [track] among several suggested
  /// for the same audience.
  OnboardingPath.forTrack(LearningTrack track, {bool asksTrack = false})
    : this(
        audience: track.audience,
        trackId: track.id,
        trackTitle: track.title,
        entryMethod: track.entryMethod,
        asksTrack: asksTrack,
      );

  /// Several published tracks are suggested for [audience]: the learner
  /// chooses one on the next step (FR-A2-03), which sets the track.
  const OnboardingPath.choosingTrack(TrackAudience this.audience)
    : trackId = null,
      trackTitle = null,
      entryMethod = null,
      childName = null,
      childAge = null,
      grade = null,
      reasons = const [],
      dailyGoalMinutes = null,
      challengeDays = null,
      startLevel = null,
      placementTest = false,
      reminder = null,
      joining = false,
      asksTrack = true;

  /// Another [track] for an account that has its plan (S §19.1): only the
  /// track's own questions. A kids' one is a child's whomever it is
  /// suggested for.
  OnboardingPath.joining(LearningTrack track)
    : this(
        audience: track.kidsMode ? TrackAudience.child : track.audience,
        trackId: track.id,
        trackTitle: track.title,
        entryMethod: track.entryMethod,
        joining: true,
      );

  /// Before the learner says who will learn: an adult entering by the
  /// placement test, the most common path (requirements §3.2), so the bar
  /// rarely jumps backwards.
  static const assumed = OnboardingPath(
    audience: TrackAudience.self,
    entryMethod: TrackEntryMethod.placementTest,
  );

  final TrackAudience? audience;
  final String? trackId;
  final LocalizedText? trackTitle;
  final TrackEntryMethod? entryMethod;

  /// The child path's profile.
  final String? childName;
  final int? childAge;

  /// The school student's grade: a level of the curriculum track.
  final TrackLevel? grade;
  final List<LearningReason> reasons;

  /// The goal chosen on the goal step, in minutes; null until then.
  final int? dailyGoalMinutes;

  /// The streak challenge chosen, in days; null until then.
  final int? challengeDays;

  /// Where a learner who skips the placement test starts (now or later).
  final TrackLevel? startLevel;

  /// The learner went on to take the placement test.
  final bool placementTest;

  /// The daily reminder's time; null for none (or not asked yet).
  final ReminderTime? reminder;

  /// An account with its plan is joining one more track.
  final bool joining;

  /// The audience has several tracks, so the learner chooses one (FR-A2-03).
  final bool asksTrack;

  /// This path with the given answers set; the others stay.
  OnboardingPath copyWith({
    String? childName,
    int? childAge,
    TrackLevel? grade,
    List<LearningReason>? reasons,
    int? dailyGoalMinutes,
    int? challengeDays,
    TrackLevel? startLevel,
    bool? placementTest,
    ReminderTime? reminder,
  }) => OnboardingPath(
    audience: audience,
    trackId: trackId,
    trackTitle: trackTitle,
    entryMethod: entryMethod,
    childName: childName ?? this.childName,
    childAge: childAge ?? this.childAge,
    grade: grade ?? this.grade,
    reasons: reasons ?? this.reasons,
    dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
    challengeDays: challengeDays ?? this.challengeDays,
    startLevel: startLevel ?? this.startLevel,
    placementTest: placementTest ?? this.placementTest,
    reminder: reminder ?? this.reminder,
    joining: joining,
    asksTrack: asksTrack,
  );

  @override
  List<Object?> get props => [
    audience,
    trackId,
    trackTitle,
    entryMethod,
    childName,
    childAge,
    grade,
    reasons,
    dailyGoalMinutes,
    challengeDays,
    startLevel,
    placementTest,
    reminder,
    joining,
    asksTrack,
  ];
}

/// The steps of [path], in order.
List<OnboardingStep> onboardingStepsFor(OnboardingPath path) => [
  if (!path.joining) ...[OnboardingStep.language, OnboardingStep.audience],
  if (path.asksTrack) OnboardingStep.track,
  if (path.audience == TrackAudience.child) OnboardingStep.childProfile,
  if (path.entryMethod == TrackEntryMethod.gradeSelection) OnboardingStep.grade,
  if (!path.joining && path.audience != TrackAudience.child) ...[
    OnboardingStep.reason,
    OnboardingStep.goal,
    OnboardingStep.challenge,
  ],
  if (path.entryMethod == TrackEntryMethod.placementTest) OnboardingStep.level,
  if (!path.joining) ...[OnboardingStep.reminder, OnboardingStep.saveProgress],
];

/// Position of [step] on [path], for the progress bar (1-based).
({int current, int total}) onboardingPosition(
  OnboardingStep step, {
  OnboardingPath path = OnboardingPath.assumed,
}) {
  final steps = onboardingStepsFor(path);
  return (current: steps.indexOf(step) + 1, total: steps.length);
}

/// The step after [step] on [path], or null at the end.
OnboardingStep? onboardingNextStep(
  OnboardingStep step, {
  OnboardingPath path = OnboardingPath.assumed,
}) {
  final steps = onboardingStepsFor(path);
  final next = steps.indexOf(step) + 1;
  return next < steps.length ? steps[next] : null;
}
