import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/shell/tab_tap.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/features/notifications/presentation/banner/cubit/in_app_notifications_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The app's four tabs (S §6).
enum AppTab { learn, practice, talk, me }

/// A tab's page with the tabs' bar under it; each tab's route builds it
/// around its page (plain routes, D-084). «أنا» carries a dot while a
/// teacher's reply that came during a lesson waits (design "Notifications"
/// 05); the app's [InAppNotificationsCubit] says so.
class TabShell extends StatelessWidget {
  const TabShell({
    required this.current,
    required this.onSelect,
    required this.child,
    this.badges = const {},
    super.key,
  });

  final AppTab current;
  final ValueChanged<AppTab> onSelect;
  final Widget child;

  /// What waits on a tab, as «تدرّب»'s reviews due today.
  final Map<AppTab, int> badges;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: child,
    bottomNavigationBar: _TabBar(
      current: current,
      badges: badges,
      onSelect: onSelect,
    ),
  );
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.current,
    required this.badges,
    required this.onSelect,
  });

  final AppTab current;
  final Map<AppTab, int> badges;
  final ValueChanged<AppTab> onSelect;

  static const _height = 68.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final meDot = context.select(
      (InAppNotificationsCubit notifications) => notifications.state.meDot,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: context.scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _height,
          child: ContentWidth(
            child: Row(
              children: [
                for (final tab in AppTab.values)
                  Expanded(
                    child: _TabItem(
                      tab: tab,
                      current: tab == current,
                      badge: badges[tab] ?? 0,
                      dot: tab == AppTab.me && meDot,
                      onTap: tabTap(tab, current: current, onSelect: onSelect),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.current,
    required this.badge,
    required this.dot,
    required this.onTap,
  });

  final AppTab tab;
  final bool current;
  final int badge;

  /// Something waits here, with no count to it.
  final bool dot;
  final VoidCallback onTap;

  static const _pillWidth = 56.0;
  static const _pillHeight = 30.0;
  static const _badge = 18.0;
  static const _dot = 10.0;
  static const _dotRing = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final (IconData icon, String label) = switch (tab) {
      AppTab.learn => (Icons.menu_book_rounded, 'tab_learn'.tr()),
      AppTab.practice => (Icons.style_outlined, 'tab_practice'.tr()),
      AppTab.talk => (Icons.chat_bubble_outline_rounded, 'tab_talk'.tr()),
      AppTab.me => (Icons.person_outline_rounded, 'tab_me'.tr()),
    };
    // «تحدّث» is the AI's tab, so it is chosen in violet (design "Talk").
    final tone = tab == AppTab.talk ? colors.ai : colors.primary;
    final ink = current
        ? (tab == AppTab.talk ? tone.text : tone.fill)
        : colors.textSecondary;
    return Semantics(
      button: true,
      selected: current,
      label: switch ((badge, dot)) {
        (> 0, _) => 'tab_with_badge'.tr(
          namedArgs: {'tab': label, 'count': '$badge'},
        ),
        (_, true) => 'tab_with_dot'.tr(namedArgs: {'tab': label}),
        _ => label,
      },
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.quick),
                  width: _pillWidth,
                  height: _pillHeight,
                  decoration: BoxDecoration(
                    color: current ? tone.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(_pillHeight / 2),
                  ),
                  child: Icon(icon, size: AppSizes.iconMd, color: ink),
                ),
                if (dot && badge == 0)
                  PositionedDirectional(
                    end: AppSpacing.md,
                    top: 1,
                    child: Container(
                      width: _dot,
                      height: _dot,
                      decoration: BoxDecoration(
                        color: colors.primary.fill,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.surface,
                          width: _dotRing,
                        ),
                      ),
                    ),
                  ),
                if (badge > 0)
                  PositionedDirectional(
                    end: AppSpacing.sm,
                    top: -AppSpacing.xs,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: _badge,
                        minHeight: _badge,
                      ),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryStrong,
                        borderRadius: BorderRadius.circular(_badge / 2),
                        border: Border.all(color: colors.surface, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$badge',
                        style: texts.captionStrong.copyWith(
                          color: colors.onPrimaryStrong,
                          fontSize: texts.caption.fontSize! * .77,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              style: (current ? texts.captionStrong : texts.caption).copyWith(
                color: ink,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
