import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/security/screen_protection.dart';
import 'package:flutter/widgets.dart';

/// A lesson's screen, kept out of screenshots and recordings on Android while
/// it is open (ADR 18, NFR-14). iOS can't stop a screenshot; there only the
/// video is hidden from a recording.
class ProtectedScreen extends StatefulWidget {
  const ProtectedScreen({required this.child, this.protection, super.key});

  final Widget child;

  /// The app's, unless a test gives its own.
  final ScreenProtection? protection;

  @override
  State<ProtectedScreen> createState() => _ProtectedScreenState();
}

class _ProtectedScreenState extends State<ProtectedScreen> {
  late final VoidCallback _release;

  @override
  void initState() {
    super.initState();
    _release = (widget.protection ?? appScreenProtection()).protect();
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The app's protection; none where it isn't registered, as in a widget's
/// test.
ScreenProtection appScreenProtection() => sl.isRegistered<ScreenProtection>()
    ? sl<ScreenProtection>()
    : const NoScreenProtection();
