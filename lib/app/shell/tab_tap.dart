import 'dart:async';

import 'package:englizia/core/settings/app_haptics.dart';
import 'package:flutter/foundation.dart';

/// A tap on [tab] of a tabs' bar, the learner's and the child's: a tick of
/// the phone as it leaves [current], nothing on the tab already open. Only a
/// finger comes this way: a tab opened by the app itself doesn't tick.
VoidCallback tabTap<T>(
  T tab, {
  required T current,
  required ValueChanged<T> onSelect,
}) => () {
  if (tab != current) unawaited(AppHaptics.selectionClick());
  onSelect(tab);
};
