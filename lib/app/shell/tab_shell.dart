import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/shell/tab_item.dart';
import 'package:englizia/app/shell/tab_tap.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/features/notifications/presentation/banner/cubit/in_app_notifications_cubit.dart';
import 'package:flutter/foundation.dart';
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
    this.due,
    super.key,
  });

  final AppTab current;
  final ValueChanged<AppTab> onSelect;
  final Widget child;

  /// What is due for review today, on «تدرّب»'s badge.
  final ValueListenable<int>? due;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: child,
    bottomNavigationBar: _TabBar(
      current: current,
      due: due,
      onSelect: onSelect,
    ),
  );
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.current,
    required this.due,
    required this.onSelect,
  });

  final AppTab current;
  final ValueListenable<int>? due;
  final ValueChanged<AppTab> onSelect;

  static const _height = 74.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final meDot = context.select(
      (InAppNotificationsCubit notifications) => notifications.state.meDot,
    );
    final due = this.due;
    Widget bar(int waiting) => TabsBar(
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
            badge: tab == AppTab.practice ? waiting : 0,
            dot: tab == AppTab.me && meDot,
            onTap: tabTap(tab, current: current, onSelect: onSelect),
          ),
      ],
    );
    return due == null
        ? bar(0)
        : ValueListenableBuilder(
            valueListenable: due,
            builder: (_, waiting, _) => bar(waiting),
          );
  }
}
