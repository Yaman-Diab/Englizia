import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/level_end.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/pages/archipelago_page.dart';
import 'package:englizia/features/home/presentation/home/pages/path_page.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where home's taps lead; the router gives them.
final class HomeActions {
  const HomeActions({
    required this.openLesson,
    required this.openUnit,
    required this.openReview,
    required this.openPlacement,
    required this.openMe,
    required this.joinTrack,
    this.openLevelEnd,
    this.celebrateFreeze,
    this.openDev,
  });

  /// As a unit's screen opens a lesson.
  final void Function(UnitLesson lesson, {required bool kids}) openLesson;

  /// A unit's screen, by its id: done, open, current or a locked preview.
  final ValueChanged<String> openUnit;

  /// The word review (kids: their own).
  final VoidCallback openReview;
  final VoidCallback openPlacement;

  /// «أنا», for «هذا الأسبوع في «أنا»».
  final VoidCallback openMe;

  /// The tracks sheet's «أضف مسارًا», as on «أنا».
  final ValueChanged<LearningTrack> joinTrack;

  /// «أكملت المستوى» (N-14), over home, for the learner's choice.
  final Future<LevelEndChoice?> Function(LevelEnd end)? openLevelEnd;

  /// A freeze kept the streak: its moment on a screen of its own, once, over
  /// home; the card stays after it. Without it the card alone tells it.
  final Future<void> Function(HomeEvent event, HomeSnapshot home)?
  celebrateFreeze;

  /// Mock mode only: the dev page, from a long press on the top bar.
  final VoidCallback? openDev;
}

/// The «تعلّم» tab (S §6.1): a grown learner's lessons on one path
/// ([PathPage], ADR 30), a child's on islands ([ArchipelagoPage], ADR 17).
class HomePage extends StatelessWidget {
  const HomePage({
    required this.actions,
    required this.pages,
    this.openNextLesson,
    super.key,
  });

  final HomeActions actions;

  /// Set when a reminder was tapped (the daily goal, the streak): once it is
  /// drawn, home opens the next lesson as «تابع» does. A new value asks
  /// again; none leaves home as it is.
  final Object? openNextLesson;

  /// The navigator's page routes: a page that covers home and closes again
  /// is a return (a lesson, a unit); a sheet or a dialog isn't one.
  final RouteObserver<PageRoute<dynamic>> pages;

  /// The kids' shell and bar.
  static bool isKids(HomeState state) => state.kids;

  @override
  Widget build(BuildContext context) =>
      context.select((HomeCubit cubit) => isKids(cubit.state))
      ? ArchipelagoPage(
          actions: actions,
          pages: pages,
          openNextLesson: openNextLesson,
        )
      : PathPage(
          actions: actions,
          pages: pages,
          openNextLesson: openNextLesson,
        );
}
