import 'package:equatable/equatable.dart';

/// The five stations' waits in days, as the server had them when its note was
/// written: what a bank that names none goes by (S §11.1).
const stationDays = [1, 3, 7, 14, 30];

const stationCount = 5;

/// The schedule the server keeps a concept by (`GET /app/mistake-bank`'s
/// `stations`): the wait after a right answer at each station, and the
/// station a wrong one goes back to, counted from 1.
final class StationRule extends Equatable {
  const StationRule({
    this.days = stationDays,
    this.wrongBackTo = const [1, 1, 1, 2, 3],
  });

  final List<int> days;
  final List<int> wrongBackTo;

  @override
  List<Object?> get props => [days, wrongBackTo];
}

enum OutcomeKind {
  /// A station passed: the next one waits.
  step,

  /// The fifth passed.
  mastered,

  /// Wrong: from the first two the cycle starts again; later on it goes back
  /// two stations, and what came before is kept.
  again,
}

/// What an answer at a station did.
final class ConceptOutcome extends Equatable {
  const ConceptOutcome({
    required this.kind,
    required this.from,
    required this.to,
    this.wait,
  });

  final OutcomeKind kind;

  /// Stations passed before the answer, and after.
  final int from;
  final int to;

  /// Days until the concept comes back; none once mastered.
  final int? wait;

  /// Wrong at the first or second station.
  bool get startsOver => kind == OutcomeKind.again && from < 2;

  @override
  List<Object?> get props => [kind, from, to, wait];
}

/// The day after a wrong answer, whatever the station: the server makes the
/// concept due then (the backend's note B-34).
const _wrongWait = 1;

ConceptOutcome outcomeOf(
  int passed, {
  required bool correct,
  StationRule rule = const StationRule(),
}) {
  final at = passed.clamp(0, stationCount - 1);
  if (correct) {
    final to = at + 1;
    return to >= stationCount
        ? ConceptOutcome(kind: OutcomeKind.mastered, from: at, to: to)
        : ConceptOutcome(
            kind: OutcomeKind.step,
            from: at,
            to: to,
            // The next station's wait: right at the first is three days.
            wait: to < rule.days.length ? rule.days[to] : stationDays[to],
          );
  }
  final back = at < rule.wrongBackTo.length ? rule.wrongBackTo[at] : 1;
  return ConceptOutcome(
    kind: OutcomeKind.again,
    from: at,
    to: (back - 1).clamp(0, at),
    wait: _wrongWait,
  );
}
