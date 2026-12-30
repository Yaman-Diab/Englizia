import 'package:englizia/core/security/protected_screen.dart';
import 'package:englizia/core/security/screen_protection.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Protection implements ScreenProtection {
  var holds = 0;

  @override
  VoidCallback protect() {
    holds++;
    return () => holds--;
  }

  @override
  bool get captured => false;

  @override
  Stream<bool> get capturedChanges => const Stream.empty();
}

void main() {
  testWidgets('a lesson’s screen is protected while it is open', (
    tester,
  ) async {
    final protection = _Protection();

    await tester.pumpWidget(
      ProtectedScreen(protection: protection, child: const SizedBox()),
    );
    expect(protection.holds, 1);

    await tester.pumpWidget(const SizedBox());
    expect(protection.holds, 0);
  });
}
