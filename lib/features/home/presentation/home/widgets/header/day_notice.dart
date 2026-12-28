import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/level_complete_card.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/notice_cards.dart';
import 'package:englizia/features/lessons/presentation/unit_test/pages/unit_test_page.dart';
import 'package:flutter/widgets.dart';

/// The one card home shows for its [slot]: a freeze used, a streak ended, a
/// level finished, the level check, the placement put off, or the level the
/// server suggests.
class DayNotice extends StatelessWidget {
  const DayNotice({
    required this.slot,
    required this.state,
    required this.home,
    required this.event,
    required this.onClose,
    required this.onLevelCheck,
    required this.onPlacement,
    required this.onStartLevel,
    required this.onChooseLevel,
    this.guide = true,
    this.guideKey,
    this.freezeSounds = true,
    super.key,
  });

  final HomeCardNotice slot;
  final HomeState state;
  final HomeSnapshot home;

  /// Behind a freeze or a broke card.
  final HomeEvent? event;

  /// The card carries the guide; [guideKey] marks its box.
  final bool guide;
  final Key? guideKey;

  /// The freeze's card is heard as it shows; not when a screen of its own
  /// has told it.
  final bool freezeSounds;
  final VoidCallback onClose;
  final VoidCallback onLevelCheck;
  final VoidCallback onPlacement;
  final VoidCallback onStartLevel;

  /// «انتقل» (true) or «ابقَ» on the level suggested.
  final ValueChanged<bool>? onChooseLevel;

  Widget get _freeze => NoticeCard.freeze(
    event: event!,
    streak: home.streak!,
    perWeek: home.freezesPerWeek,
    showGuide: guide,
    guideKey: guideKey,
    onClose: onClose,
  );

  @override
  Widget build(BuildContext context) => switch (slot) {
    HomeCardNotice.freeze when freezeSounds => SoundOnShow(
      sound: AppSound.freeze,
      child: _freeze,
    ),
    HomeCardNotice.freeze => _freeze,
    HomeCardNotice.broke => NoticeCard.broke(
      event: event!,
      showGuide: guide,
      guideKey: guideKey,
      onClose: onClose,
    ),
    HomeCardNotice.levelDone => LevelCompleteCard(
      home: home,
      showGuide: guide,
      guideKey: guideKey,
      onStart: onStartLevel,
    ),
    HomeCardNotice.levelCheck => NoticeCard.levelCheck(onStart: onLevelCheck),
    HomeCardNotice.levelSuggestion => LevelSuggestionCard(
      suggestion: home.cards.levelSuggestion!,
      busy: state.choosingLevel,
      onChoose: (move) => onChooseLevel?.call(move),
    ),
    HomeCardNotice.placement => NoticeCard.placement(
      minutes: home.cards.placementMinutes!,
      onStart: onPlacement,
    ),
    HomeCardNotice.none => const SizedBox.shrink(),
  };
}
