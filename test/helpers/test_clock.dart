import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lets [time] pass on a widget test's clock: at once, each timer due by then
/// fired in its order, however busy the machine is.
Future<void> later([Duration time = Duration.zero]) =>
    TestWidgetsFlutterBinding.instance.delayed(time);

/// The cubits the [testOnClock] running closes at its end.
List<BlocBase<Object?>>? _closing;

/// A test of timed code on a widget test's clock, which moves only through
/// [later] or a pump, so it waits on no real time. The cubits given to
/// [closeAtEnd] are closed at its end, as a screen closes its own, and the
/// widget test then checks that no timer is left.
///
/// They are closed off the clock: a close can wait on a future of the root
/// zone (a subscription cancelled twice gives one), and after it nothing
/// would run the clock's own queue.
void testOnClock(String description, Future<void> Function() body) =>
    testWidgets(description, (tester) async {
      final closing = _closing = [];
      try {
        await body();
      } finally {
        _closing = null;
        for (final cubit in closing) {
          await tester.runAsync(cubit.close);
        }
      }
    });

/// Closes [cubit] once the test is done with it: at the end of a
/// [testOnClock], on its clock, and otherwise at the tear-down. A cubit of
/// the clock's closed at the tear-down would wait on that clock, which no
/// longer runs.
T closeAtEnd<T extends BlocBase<Object?>>(T cubit) {
  if (_closing case final closing?) {
    closing.add(cubit);
  } else {
    addTearDown(cubit.close);
  }
  return cubit;
}
