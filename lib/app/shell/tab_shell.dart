import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/shell/tab_item.dart';
import 'package:englizia/app/shell/tab_tap.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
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

  static const _height = 74.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final meDot = context.select(
      (InAppNotificationsCubit notifications) => notifications.state.meDot,
    );
    return TabsBar(
      height: _height,
      items: [
        for (final tab in AppTab.values)
          TabItem(
            icon: switch (tab) {
              AppTab.learn => AppIcon.openBook,
              AppTab.practice => AppIcon.cards,
              AppTab.talk => AppIcon.bubble,
              AppTab.me => AppIcon.person,
            },
            label: switch (tab) {
              AppTab.learn => 'tab_learn'.tr(),
              AppTab.practice => 'tab_practice'.tr(),
              AppTab.talk => 'tab_talk'.tr(),
              AppTab.me => 'tab_me'.tr(),
            },
            // «تحدّث» is the AI's tab, so it is chosen in violet.
            tone: switch (tab) {
              AppTab.learn || AppTab.me => colors.primary,
              AppTab.practice => colors.success,
              AppTab.talk => colors.ai,
            },
            current: tab == current,
            badge: badges[tab] ?? 0,
            dot: tab == AppTab.me && meDot,
            onTap: tabTap(tab, current: current, onSelect: onSelect),
          ),
      ],
    );
  }
}
