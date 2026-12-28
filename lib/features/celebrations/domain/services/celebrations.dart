import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/domain/repositories/told_medals.dart';
import 'package:englizia/features/me/domain/entities/medals.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';

/// What a lesson's end has to celebrate on a screen of its own: the streak
/// one day longer, then each new medal. It looks as soon as the server has
/// answered, so the screens are ready when the learner goes on.
class Celebrations {
  Celebrations(this._profiles, this._settings, this._told);

  /// The learner waits no longer than this on the way out of a lesson; what
  /// comes later is told at the next lesson's end.
  static const patience = Duration(milliseconds: 1200);

  final ProfileRepository _profiles;
  final SettingsRepository _settings;
  final ToldMedals _told;
  Future<List<Celebration>>? _coming;

  /// A lesson has just ended. [streak] when it made the streak longer.
  void lessonEnded({required bool kids, ({int from, int to})? streak}) {
    // The profile kept from before the lesson: what it had won isn't new.
    final before = _profiles.keptProfile;
    _coming = _find(before, kids: kids, streak: streak);
  }

  /// What to show now, once; empty when no lesson has ended.
  Future<List<Celebration>> take() async {
    final coming = _coming;
    _coming = null;
    return await coming ?? const [];
  }

  Future<List<Celebration>> _find(
    Profile? before, {
    required bool kids,
    ({int from, int to})? streak,
  }) async {
    final (fresh, medals) = await (
      _within(_profiles.getProfile()),
      _within(_settings.getSettings()),
    ).wait;
    final found = <Celebration>[
      if (streak != null)
        StreakGrew(
          from: streak.from,
          to: streak.to,
          week: (fresh ?? before)?.week,
          kids: kids,
        ),
    ];
    if (fresh == null || medals == null) return found;
    final now = MedalLine.of(fresh, medals.medals, kids: kids);
    final told = _told.told;
    found.addAll(
      newMedals(
        now,
        told: told,
        before: before == null
            ? null
            : MedalLine.of(before, medals.medals, kids: kids),
        kids: kids,
      ),
    );
    await _told.keep({
      ...?told,
      for (final line in now) keyOf(line.kind, kids: kids): line.last ?? 0,
    });
    return found;
  }

  Future<T?> _within<T>(Future<Result<T>> asked) => asked
      .then<T?>(
        (result) => switch (result) {
          Ok(:final value) => value,
          Err() => null,
        },
      )
      .timeout(patience, onTimeout: () => null);

  /// A child's words and points are counted apart from a grown-up's.
  static String keyOf(MedalKind kind, {required bool kids}) =>
      kids ? 'kids.${kind.name}' : kind.name;

  /// The highest new medal of each kind of [now]: past what was [told], or
  /// past what the profile had [before] the first time. With neither known,
  /// none is new: old medals are never told as if just won.
  static List<MedalWon> newMedals(
    List<MedalLine> now, {
    required Map<String, int>? told,
    required List<MedalLine>? before,
    required bool kids,
  }) => [
    for (final line in now)
      if (line.last case final last?)
        if (last > _known(line, last, told, before, kids: kids))
          MedalWon(line: line, step: last, kids: kids),
  ];

  static int _known(
    MedalLine line,
    int last,
    Map<String, int>? told,
    List<MedalLine>? before, {
    required bool kids,
  }) {
    if (told?[keyOf(line.kind, kids: kids)] case final step?) return step;
    if (before == null) return last;
    for (final old in before) {
      if (old.kind == line.kind) return old.last ?? 0;
    }
    return last;
  }
}
