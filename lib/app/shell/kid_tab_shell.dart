import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/shell/tab_item.dart';
import 'package:englizia/app/shell/tab_tap.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:flutter/material.dart';

/// Kids mode's three tabs (requirements v3.0 §13.4, design "Kid Media").
enum KidTab { learn, words, me }

/// A kids' tab with its bar: taller, with bigger icons, and no badges.
class KidTabShell extends StatelessWidget {
  const KidTabShell({
    required this.current,
    required this.onSelect,
    required this.child,
    super.key,
  });

  final KidTab current;
  final ValueChanged<KidTab> onSelect;
  final Widget child;

  static const _height = 84.0;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.background,
    body: child,
    bottomNavigationBar: TabsBar(
      height: _height,
      items: [
        for (final tab in KidTab.values)
          TabItem(
            icon: _icon(tab),
            label: _label(tab),
            tone: tab == KidTab.words
                ? context.colors.success
                : context.colors.primary,
            current: tab == current,
            big: true,
            onTap: tabTap(tab, current: current, onSelect: onSelect),
          ),
      ],
    ),
  );

  static String _label(KidTab tab) => switch (tab) {
    KidTab.learn => 'tab_learn'.tr(),
    KidTab.words => 'kid_words_title'.tr(),
    KidTab.me => 'tab_me'.tr(),
  };

  static AppIcon _icon(KidTab tab) => switch (tab) {
    KidTab.learn => AppIcon.openBook,
    KidTab.words => AppIcon.cards,
    KidTab.me => AppIcon.person,
  };
}
