import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/content_app_bar.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/settings/settings_cubit.dart';
import 'package:englizia/core/settings/settings_state.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/cubit/me_cubit.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:englizia/features/me/presentation/settings/cubit/preferences_cubit.dart';
import 'package:englizia/features/me/presentation/settings/widgets/settings_parts.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/cubit/sign_in_methods_cubit.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/pages/sign_in_methods_page.dart';
import 'package:englizia/features/onboarding/presentation/reminder/widgets/reminder_time_sheet.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What the settings lead to outside themselves.
final class SettingsActions {
  const SettingsActions({
    required this.onBack,
    required this.onWhatsApp,
    required this.onEmail,
    required this.onPrivacy,
    required this.onTerms,
    required this.onShare,
    required this.onSignOut,
    required this.onCreateAccount,
    required this.onVerifyEmail,
    required this.onPassword,
    required this.onSignInMethods,
    required this.onTelegram,
    required this.onDelete,
    required this.onLicenses,
    required this.version,
    this.onDownloads,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onWhatsApp;

  /// Writes to support's address in the phone's mail app.
  final ValueChanged<String> onEmail;
  final VoidCallback onPrivacy;
  final VoidCallback onTerms;

  /// Shares [link] through the phone's sheet, pointing from [origin] on an
  /// iPad.
  final void Function(Uri link, Rect origin) onShare;
  final Future<void> Function() onSignOut;
  final VoidCallback onCreateAccount;
  final Future<void> Function() onVerifyEmail;

  /// True once the new password was saved.
  final Future<bool?> Function() onPassword;

  /// «وسائل الدخول»; done once back from it.
  final Future<void> Function() onSignInMethods;

  /// Telegram's screens, to confirm a change; true once the number was
  /// shared.
  final Future<bool?> Function() onTelegram;
  final VoidCallback onDelete;

  /// The licences of the packages and fonts the app is built with.
  final VoidCallback onLicenses;

  /// «الدروس المنزّلة»; null while the panel doesn't offer downloads.
  final VoidCallback? onDownloads;

  final String version;
}

/// The settings (S §19.2, design "Settings"): each saved as it changes, with
/// no «حفظ». Notifications are all or none (owner, 2026-11-05).
class SettingsPage extends StatefulWidget {
  const SettingsPage({required this.actions, super.key});

  final SettingsActions actions;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final AppLifecycleListener _lifecycle;

  SettingsActions get _actions => widget.actions;

  @override
  void initState() {
    super.initState();
    // Back from the phone's settings, notifications may be allowed now.
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<PreferencesCubit>().recheck(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _failed(Failure? failure) {
    if (failure != null && mounted) showFailureSnackBar(context, failure);
  }

  Future<void> _rename(Profile profile) async {
    final cubit = context.read<MeCubit>();
    final name = await showNameSheet(context, profile.name);
    if (name == null) return;
    _failed(await cubit.rename(name));
  }

  Future<void> _goal(PreferencesState state) async {
    final goals = state.goals;
    final preferences = state.preferences;
    if (goals == null || preferences == null) return;
    final cubit = context.read<PreferencesCubit>();
    final minutes = await showGoalSheet(
      context,
      goals: goals,
      current: preferences.dailyGoalMinutes,
    );
    if (minutes != null) _failed(await cubit.setGoal(minutes));
  }

  Future<void> _reminder(PreferencesState state) async {
    final preferences = state.preferences;
    if (preferences == null) return;
    final cubit = context.read<PreferencesCubit>();
    final hour = preferences.reminderHour;
    final time = await showReminderTimeSheet(
      context,
      initial: hour != null
          ? ReminderTime(hour, preferences.reminderMinute)
          : state.defaultReminder ?? ReminderTime(DateTime.now().hour, 0),
    );
    if (time != null) _failed(await cubit.setReminder(time.hour, time.minute));
  }

  Future<void> _grade() async {
    final cubit = context.read<MeCubit>();
    final level = await showGradeSheet(context);
    if (level != null) _failed(await cubit.changeLevel(level));
  }

  Future<void> _language() async {
    final locale = await showLanguageSheet(context);
    if (locale != null && mounted) await context.setLocale(locale);
  }

  Future<void> _appearance(ThemeMode current) async {
    final cubit = context.read<SettingsCubit>();
    final mode = await showAppearanceSheet(context, current);
    if (mode != null) await cubit.setThemeMode(mode);
  }

  Future<void> _quality(PreferencesState state) async {
    final cubit = context.read<PreferencesCubit>();
    final quality = await showQualitySheet(context, state.videoQuality);
    if (quality != null) await cubit.setVideoQuality(quality);
  }

  /// Where [row] is on the screen: the share sheet points from it on an
  /// iPad.
  static Rect _boundsOf(BuildContext row) {
    final box = row.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _password() async {
    final saved = await _actions.onPassword();
    if (saved != true || !mounted) return;
    showNoticeSnackBar(
      context,
      icon: AppIcon.checkCircle,
      text: 'settings_password_saved'.tr(),
      tone: context.colors.success,
    );
  }

  Future<void> _signInMethods() async {
    await _actions.onSignInMethods();
    // A way may have been linked or unlinked there.
    if (mounted) await context.read<SignInMethodsCubit>().start();
  }

  Future<void> _addPassword() async {
    final added = await confirmAndAddPassword(
      context,
      onTelegram: _actions.onTelegram,
    );
    if (added && mounted) showWaysChanged(context);
  }

  Future<void> _signOut(bool guest) async {
    final leave = await showSignOutSheet(context, guest: guest);
    if (leave == null) return;
    if (leave) {
      await _actions.onSignOut();
    } else {
      _actions.onCreateAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.soft,
      appBar: ContentAppBar(
        title: 'settings_title'.tr(),
        onBack: _actions.onBack,
      ),
      body: BlocBuilder<MeCubit, MeState>(
        builder: (context, me) =>
            BlocBuilder<PreferencesCubit, PreferencesState>(
              builder: (context, state) =>
                  BlocBuilder<SettingsCubit, SettingsState>(
                    builder: (context, device) => ListView(
                      padding: context.contentPadding(
                        const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.xl - AppSpacing.xs,
                          AppSpacing.sm,
                          AppSpacing.xl - AppSpacing.xs,
                          AppSpacing.xl,
                        ),
                      ),
                      children: [
                        ..._account(me),
                        ..._learning(me, state),
                        ..._display(device),
                        ..._sound(device, state),
                        _support(me, state),
                        _leave(me),
                        const SizedBox(height: 28),
                        Text(
                          'settings_version'.tr(args: [_actions.version]),
                          textAlign: TextAlign.center,
                          style: context.texts.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
            ),
      ),
    );
  }

  /// The rows' squares are coloured by what they are about.
  CategoryTiles get tiles => context.colors.tiles;

  List<Widget> _account(MeState me) {
    final profile = me.profile;
    if (profile == null) return const [];
    final email = profile.email;
    final ways = context.watch<SignInMethodsCubit>().state;
    // Until the ways are read, the way of this session tells.
    final password =
        ways.ways?.password ?? profile.signIn == SignInMethod.password;
    final rows = <Widget>[
      SettingsRow(
        label: 'settings_name'.tr(),
        icon: Icons.person_outline_rounded,
        tile: tiles.blue,
        value: profile.name,
        onPressed: () => _rename(profile),
      ),
      // A trial code's account has no email and is never upgraded.
      if (me.trial)
        ...[]
      else if (me.guest)
        SettingsRow(
          label: 'me_create_account'.tr(),
          icon: Icons.person_add_alt_rounded,
          tile: tiles.blue,
          onPressed: _actions.onCreateAccount,
        )
      else ...[
        // An account made with Telegram has none.
        if (email != null)
          SettingsRow(
            label: 'settings_email'.tr(),
            icon: Icons.mail_outline_rounded,
            tile: tiles.sky,
            value: email,
            valueDirection: TextDirection.ltr,
            badge: profile.emailVerified ? const VerifiedBadge() : null,
            subtitle: profile.emailVerified ? null : 'me_unverified'.tr(),
            onPressed: profile.emailVerified ? null : _actions.onVerifyEmail,
            chevron: !profile.emailVerified,
          ),
        if (password)
          SettingsRow(
            label: 'settings_password'.tr(),
            icon: Icons.key_rounded,
            tile: tiles.navy,
            value: 'settings_change'.tr(),
            onPressed: _password,
          )
        else if (ways.canAddPassword)
          SettingsRow(
            label: 'ways_add_password'.tr(),
            icon: Icons.key_rounded,
            tile: tiles.navy,
            onPressed: _addPassword,
          ),
        SettingsRow(
          label: 'settings_sign_in'.tr(),
          icon: Icons.verified_user_outlined,
          tile: tiles.green,
          value: switch (profile.signIn) {
            SignInMethod.password => 'settings_sign_in_email'.tr(),
            SignInMethod.google => 'settings_google'.tr(),
            SignInMethod.apple => 'settings_apple'.tr(),
            SignInMethod.telegram => 'settings_telegram'.tr(),
            SignInMethod.emailCode => 'settings_email_code'.tr(),
          },
          // The providers' own names read left to right.
          valueDirection: switch (profile.signIn) {
            SignInMethod.google || SignInMethod.apple => TextDirection.ltr,
            _ => null,
          },
          onPressed: _signInMethods,
        ),
      ],
    ];
    return [SettingsGroup(title: 'settings_account'.tr(), rows: rows)];
  }

  List<Widget> _learning(MeState me, PreferencesState state) {
    final preferences = state.preferences;
    final cubit = context.read<PreferencesCubit>();
    if (preferences == null) {
      return [
        if (state.failure != null)
          SettingsGroup(
            title: 'settings_learning'.tr(),
            rows: [
              SettingsRow(
                label: state.failure.messageOrUnknown,
                value: 'common_retry'.tr(),
                onPressed: cubit.start,
              ),
            ],
          ),
      ];
    }
    final track = me.profile?.active;
    final hour = preferences.reminderHour;
    return [
      SettingsGroup(
        title: 'settings_learning'.tr(),
        rows: [
          // A child's goal is the panel's, with no choice (the backend,
          // 2026-12-04).
          if (me.profile?.active?.audience != TrackAudience.child)
            SettingsRow(
              label: 'settings_goal'.tr(),
              icon: Icons.track_changes_rounded,
              tile: tiles.green,
              value: 'settings_goal_value'.tr(
                args: ['${preferences.dailyGoalMinutes}'],
              ),
              onPressed: state.goals == null ? null : () => _goal(state),
            ),
          SettingsRow(
            label: 'settings_reminder'.tr(),
            icon: Icons.schedule_rounded,
            tile: tiles.blue,
            value: hour == null
                ? 'settings_reminder_none'.tr()
                : formatClock(hour, preferences.reminderMinute),
            onPressed: () => _reminder(state),
          ),
          if (track != null && track.isSchool)
            SettingsRow(
              label: 'settings_grade'.tr(),
              icon: Icons.school_outlined,
              tile: tiles.sky,
              value: track.levelName,
              onPressed: _grade,
            ),
        ],
      ),
      SettingsGroup(
        title: 'settings_notifications'.tr(),
        above: state.phoneBlocks
            ? NotificationsBlocked(
                onOpen: cubit.openPhoneSettings,
                prominent: true,
              )
            : null,
        rows: [
          SettingsSwitchRow(
            label: 'settings_notifications_allow'.tr(),
            icon: Icons.notifications_none_rounded,
            tile: tiles.blue,
            subtitle: 'settings_notifications_hint'.tr(),
            on: state.notificationsOn,
            enabled: !state.phoneBlocks,
            onChanged: (on) async =>
                _failed(await cubit.setNotifications(on: on)),
          ),
        ],
      ),
    ];
  }

  List<Widget> _display(SettingsState device) => [
    SettingsGroup(
      title: 'settings_display'.tr(),
      rows: [
        SettingsRow(
          label: 'settings_app_language'.tr(),
          icon: Icons.language_rounded,
          tile: tiles.sky,
          value: context.locale.languageCode == 'en'
              ? 'settings_language_en'.tr()
              : 'settings_language_ar'.tr(),
          onPressed: _language,
        ),
        SettingsRow(
          label: 'settings_theme'.tr(),
          icon: Icons.dark_mode_outlined,
          tile: tiles.navy,
          value: themeName(device.themeMode),
          onPressed: () => _appearance(device.themeMode),
        ),
      ],
    ),
  ];

  List<Widget> _sound(SettingsState device, PreferencesState state) {
    final settings = context.read<SettingsCubit>();
    return [
      SettingsGroup(
        title: 'settings_sound'.tr(),
        rows: [
          SettingsSwitchRow(
            label: 'settings_sound_effects'.tr(),
            icon: Icons.volume_up_rounded,
            tile: tiles.blue,
            on: device.soundEffects,
            onChanged: (on) => settings.setSoundEffects(on: on),
          ),
          SettingsSwitchRow(
            label: 'settings_vibration'.tr(),
            icon: Icons.vibration_rounded,
            tile: tiles.navy,
            on: device.vibration,
            onChanged: (on) => settings.setVibration(on: on),
          ),
          if (device.cloudSpeech case final cloud?)
            SettingsSwitchRow(
              label: 'settings_cloud_speech'.tr(),
              icon: Icons.mic_none_rounded,
              tile: tiles.sky,
              subtitle: 'settings_cloud_speech_hint'.tr(),
              on: cloud,
              onChanged: (on) => settings.setCloudSpeech(on: on),
            ),
          SettingsRow(
            label: 'settings_video_quality'.tr(),
            icon: Icons.smart_display_outlined,
            tile: tiles.sky,
            subtitle: 'settings_video_hint'.tr(),
            value: qualityName(state.videoQuality),
            onPressed: () => _quality(state),
          ),
          if (_actions.onDownloads case final open?)
            SettingsRow(
              label: 'downloads_settings_row'.tr(),
              icon: Icons.download_rounded,
              tile: tiles.green,
              onPressed: open,
            ),
        ],
      ),
    ];
  }

  Future<void> _copyAccount(String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    if (!mounted) return;
    showNoticeSnackBar(
      context,
      icon: AppIcon.checkCircle,
      text: 'me_copied_semantics'.tr(),
      tone: context.colors.success,
    );
  }

  Widget _support(MeState me, PreferencesState state) {
    final shareLink = state.shareLink;
    final whatsapp = me.profile?.whatsapp;
    final email = state.supportEmail;
    final account = me.profile?.accountNumber;
    return SettingsGroup(
      title: 'settings_support'.tr(),
      rows: [
        if (shareLink != null)
          Builder(
            builder: (row) => SettingsRow(
              label: 'settings_share'.tr(),
              icon: Icons.share_outlined,
              tile: tiles.blue,
              onPressed: () => _actions.onShare(shareLink, _boundsOf(row)),
            ),
          ),
        if (whatsapp != null)
          SettingsRow(
            label: 'settings_whatsapp'.tr(),
            icon: Icons.chat_bubble_outline_rounded,
            tile: tiles.green,
            onPressed: () => _actions.onWhatsApp(whatsapp),
          ),
        // ASSUMPTION(design): the design's support group has no email row;
        // it follows WhatsApp's, as the backend's note asks (B-26).
        if (email != null)
          SettingsRow(
            label: 'settings_support_email'.tr(),
            icon: Icons.mail_outline_rounded,
            tile: tiles.sky,
            onPressed: () => _actions.onEmail(email),
          ),
        // What support asks for (FR-A21-04).
        if (account != null)
          SettingsRow(
            label: 'settings_account_number'.tr(),
            icon: Icons.tag_rounded,
            tile: tiles.navy,
            value: account,
            valueDirection: TextDirection.ltr,
            chevron: false,
            onPressed: () => _copyAccount(account),
          ),
        SettingsRow(
          label: 'settings_privacy'.tr(),
          icon: Icons.shield_outlined,
          onPressed: _actions.onPrivacy,
        ),
        SettingsRow(
          label: 'settings_terms'.tr(),
          icon: Icons.description_outlined,
          onPressed: _actions.onTerms,
        ),
        // ASSUMPTION(design): the design has no row for the licences the
        // stores ask the app to show; it follows the terms.
        SettingsRow(
          label: 'settings_licenses'.tr(),
          icon: Icons.code_rounded,
          onPressed: _actions.onLicenses,
        ),
      ],
    );
  }

  Widget _leave(MeState me) => SettingsGroup(
    title: 'settings_account'.tr(),
    rows: [
      SettingsRow(
        label: 'settings_sign_out'.tr(),
        icon: Icons.logout_rounded,
        chevron: false,
        onPressed: () => _signOut(me.guest),
      ),
      SettingsRow(
        label: 'settings_delete'.tr(),
        icon: Icons.delete_outline_rounded,
        tile: TileColors(
          background: context.colors.error.surface,
          icon: context.colors.error.text,
        ),
        chevron: false,
        danger: true,
        onPressed: _actions.onDelete,
      ),
    ],
  );
}
