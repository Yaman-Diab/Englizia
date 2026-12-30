import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Fullscreen hides the system's bars. The app itself never turns (ADR 28):
/// [SidewaysView] lays the video sideways in the upright window.
Future<void> setVideoFullscreen({required bool fullscreen}) =>
    SystemChrome.setEnabledSystemUIMode(
      fullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );

/// [child] turned a quarter, as wide as the screen is tall, for a phone held
/// on its side; in a window already wider than tall it stays as it is. What
/// opens from it (the speed's sheet) opens in it, turned the same way:
/// [navigator] is the way to close that.
class SidewaysView extends StatelessWidget {
  const SidewaysView({required this.navigator, required this.child, super.key});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  /// Closes what is open over the view; false when nothing is.
  static bool closeSheet(GlobalKey<NavigatorState> navigator) {
    final state = navigator.currentState;
    if (state == null || !state.canPop()) return false;
    state.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final view = Navigator(
      key: navigator,
      onDidRemovePage: (_) {},
      pages: [_StillPage(child: child)],
    );
    if (media.size.width >= media.size.height) return view;
    EdgeInsets turned(EdgeInsets of) => of.copyWith(
      left: of.top,
      top: of.right,
      right: of.bottom,
      bottom: of.left,
    );
    return RotatedBox(
      quarterTurns: 1,
      child: MediaQuery(
        data: media.copyWith(
          size: media.size.flipped,
          padding: turned(media.padding),
          viewPadding: turned(media.viewPadding),
          viewInsets: turned(media.viewInsets),
        ),
        child: view,
      ),
    );
  }
}

/// The video's own page: there from the start, with no way in to play.
class _StillPage extends Page<void> {
  const _StillPage({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) =>
        (ModalRoute.of(context)!.settings as _StillPage).child,
  );
}

/// The lesson's video over what follows it: as wide as the page, and in a
/// short window no taller than leaves room under it.
class VideoFrame extends StatelessWidget {
  const VideoFrame({required this.child, super.key});

  final Widget child;

  static const _maxShare = .45;
  static const _rim = 4.0;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * _maxShare,
    ),
    child: Center(
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.onPrimaryStrong,
          borderRadius: BorderRadius.circular(AppRadius.xl + _rim),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(_rim),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: AspectRatio(aspectRatio: 16 / 9, child: child),
          ),
        ),
      ),
    ),
  );
}
