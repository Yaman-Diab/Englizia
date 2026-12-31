import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_cubit.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_state.dart';
import 'package:englizia/features/launch/presentation/splash/widgets/store_link_field.dart';
import 'package:englizia/features/settings/domain/entities/app_version.dart';
import 'package:englizia/features/settings/domain/entities/version_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// When the update reminder is due (design App Update 03): at most once a day
/// for a version, whatever the learner chose, so «لاحقًا», a swipe or the
/// scrim all put it off until the next day, or a newer version.
final class UpdateReminder {
  UpdateReminder(this._storage, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final SettingsStorageService _storage;
  final DateTime Function() _now;

  bool dueFor(AppVersion? version) =>
      _storage.updateReminderDay != _today(version);

  Future<void> shownFor(AppVersion? version) =>
      _storage.setUpdateReminderDay(_today(version));

  String _today(AppVersion? version) {
    final now = _now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)} ${version ?? ''}';
  }
}

/// Offers a newer version over home as soon as one is recommended and home is
/// [settled] with nothing over it: at once, or when what covers it closes.
class UpdateReminderHost extends StatefulWidget {
  const UpdateReminderHost({
    required this.reminder,
    required this.settled,
    required this.child,
    super.key,
  });

  final UpdateReminder reminder;

  /// Home has its data, its opening and celebrations have played, and it
  /// isn't a child's.
  final bool settled;
  final Widget child;

  @override
  State<UpdateReminderHost> createState() => _UpdateReminderHostState();
}

class _UpdateReminderHostState extends State<UpdateReminderHost> {
  var _inFront = true;
  Timer? _back;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final before = _inFront;
    _inFront = ModalRoute.isCurrentOf(context) ?? true;
    _back?.cancel();
    // What the return itself celebrates comes first.
    if (_inFront && !before) {
      _back = Timer(AppMotion.updateReminderAfterReturn, _offer);
    }
  }

  @override
  void didUpdateWidget(UpdateReminderHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settled && !oldWidget.settled) _afterFrame();
  }

  @override
  void initState() {
    super.initState();
    _afterFrame();
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  void _afterFrame() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _offer());

  void _offer() {
    if (!mounted || !widget.settled || (_back?.isActive ?? false)) return;
    unawaited(remindToUpdate(context, widget.reminder));
  }

  @override
  Widget build(BuildContext context) => BlocListener<SplashCubit, SplashState>(
    listenWhen: (before, now) =>
        before.need != now.need || before.newest != now.newest,
    listener: (_, _) => _offer(),
    child: widget.child,
  );
}

/// Offers a newer version when one is recommended and it is due. Nothing may
/// cover the caller, since another sheet is never stacked on.
Future<void> remindToUpdate(
  BuildContext context,
  UpdateReminder reminder,
) async {
  final splash = context.read<SplashCubit>();
  final newest = splash.state.newest;
  final covered = !(ModalRoute.of(context)?.isCurrent ?? false);
  if (splash.state.need != UpdateNeed.suggested ||
      covered ||
      !reminder.dueFor(newest)) {
    return;
  }
  unawaited(reminder.shownFor(newest));
  final action = await showActionSheet(
    context,
    title: 'update_reminder_title'.tr(),
    body: 'update_reminder_body'.tr(),
    primaryLabel: 'update_reminder_update'.tr(),
    secondaryLabel: 'update_reminder_later'.tr(),
    guide: MascotExpression.happy,
    outlinedSecondary: true,
  );
  if (action != SheetAction.primary) return;
  await splash.openStore();
  if (!context.mounted || !splash.state.storeFailed) return;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    sheetAnimationStyle: sheetAnimation(context),
    builder: (_) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: StoreLinkField(link: splash.state.storePage),
    ),
  );
}
