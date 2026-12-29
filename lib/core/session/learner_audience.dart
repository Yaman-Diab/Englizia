import 'package:flutter/foundation.dart';

/// Whether the learner in front of the phone is a child, as home knows it.
/// It starts as a child, so nothing that a child must not use (the cloud's
/// speech to text, NFR-05) runs before home has said otherwise.
final class LearnerAudience {
  final kids = ValueNotifier<bool>(true);
}
