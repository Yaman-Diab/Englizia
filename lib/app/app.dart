import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/app/router/app_router.dart';
import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/router/notification_routes.dart';
import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/design_system/app_theme.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/l10n/synced_strings.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/push_channel.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:englizia/core/router/app_redirect.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/settings/settings_cubit.dart';
import 'package:englizia/core/settings/settings_state.dart';
import 'package:englizia/features/downloads/presentation/downloads/cubit/downloads_cubit.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_cubit.dart';
import 'package:englizia/features/lessons/data/answers_sync.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:englizia/features/lessons/presentation/preview/widgets/lesson_preview_bar.dart';
import 'package:englizia/features/notifications/data/services/push_token_sync.dart';
import 'package:englizia/features/notifications/data/services/reminder_scheduler.dart';
import 'package:englizia/features/notifications/presentation/banner/cubit/in_app_notifications_cubit.dart';
import 'package:englizia/features/notifications/presentation/banner/widgets/notification_banner_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

/// Root widget. Expects an `EasyLocalization` ancestor (see `main.dart`).
class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  /// The opening: the splash shows it, the router waits for it.
  final _launch = sl<SplashCubit>();
  late final GoRouter _router = createAppRouter(
    sl<AppSessionController>(),
    launch: _launch,
    suspension: sl<AccountSuspension>(),
  );
  late final AnswersSync _answers;

  /// The downloaded lessons (ADR 22): one for the app, as a download goes on
  /// while the screens change.
  final _downloads = sl<DownloadsCubit>();

  /// Notifications that arrive while the app is open (ADR 21).
  final _notifications = sl<InAppNotificationsCubit>();
  final _session = sl<AppSessionController>();
  final _subscriptions = <StreamSubscription<Object?>>[];

  final _strings = SyncedStrings();

  /// The language on the screen. `context.locale` is already the one chosen
  /// while its strings are still being read; this waits for them.
  late Locale _locale;

  /// The language the theme was last made for.
  bool? _themedArabic;

  AppLifecycleListener? _lifecycle;

  /// A tapped notification waiting for the opening or a sign-in.
  PushMessage? _toOpen;

  @override
  void initState() {
    super.initState();
    unawaited(_launch.start());
    _answers = sl<AnswersSync>()..start();
    _session.addListener(_startDownloads);
    _startDownloads();
    // Back online: what was cut carries on, and what ran out is asked about.
    _subscriptions.add(
      sl<ConnectivityService>().onlineChanges
          .where((online) => online)
          .listen((_) => unawaited(_downloads.tidy())),
    );
    _router.routerDelegate.addListener(_onRoute);
    _session.addListener(_openWaiting);
    _subscriptions.add(_launch.stream.listen((_) => _openWaiting()));
    unawaited(_startPush());
  }

  /// Downloads are the account's: they start with a session.
  void _startDownloads() {
    if (_session.hasSession) unawaited(_downloads.start());
  }

  Future<void> _startPush() async {
    final push = sl<PushChannel>();
    final local = sl<LocalNotifications>();
    await (push.start(), local.start()).wait;
    if (!mounted) return;
    _nameChannels();
    _subscriptions
      ..add(
        push.arrived.listen(
          (message) =>
              _notifications.arrived(message, learning: isLearningPath(_path)),
        ),
      )
      ..add(push.opened.listen(_open))
      ..add(local.opened.listen(_open));
    final reminders = sl<ReminderScheduler>()..start();
    final first = await push.launchedBy() ?? await local.launchedBy();
    if (first != null && mounted) _open(first);
    // Back from the phone's settings, notifications may have been turned on
    // or off there.
    final tokens = sl<PushTokenSync>()..start();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(_launch.recheck());
        unawaited(tokens.sync());
        unawaited(reminders.sync());
      },
    );
  }

  /// Android lists the kinds by these in the phone's settings.
  void _nameChannels() => unawaited(
    sl<LocalNotifications>().nameChannels({
      PushKind.teacherReply: 'notification_channel_teacher'.tr(),
      PushKind.dailyGoal: 'notification_channel_goal'.tr(),
      PushKind.streak: 'notification_channel_streak'.tr(),
      PushKind.reportFixed: 'notification_channel_fixed'.tr(),
    }),
  );

  /// The top route's path, a pushed one included.
  String get _path => _router.routerDelegate.currentConfiguration.isEmpty
      ? ''
      : _router.state.uri.path;

  final _messenger = GlobalKey<ScaffoldMessengerState>();
  String _shownPath = '';

  void _onRoute() {
    final path = _path;
    if (path == _shownPath) return;
    _shownPath = path;
    // A band belongs to the page it was shown on, not the next one.
    _messenger.currentState?.clearSnackBars();
    // «أنا» seen: its dot has done its work.
    if (path == AppRoutes.me) unawaited(_notifications.seenMe());
    if (path == AppRoutes.home && _session.takeDeletionCancelled()) {
      _welcomeBack();
    }
  }

  /// The sign-in that led home cancelled the account's deletion (the
  /// backend's note B-38): said once, on home, after its frame.
  void _welcomeBack() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final context = _router.routerDelegate.navigatorKey.currentContext;
        if (context == null || !context.mounted) return;
        showNoticeSnackBar(
          context,
          icon: AppIcon.checkCircle,
          text: 'account_deletion_cancelled'.tr(),
          tone: context.colors.success,
        );
      })
      ..scheduleFrame();
  }

  /// A notification was tapped, on the phone or as the banner.
  void _open(PushMessage message) {
    _toOpen = message;
    _openWaiting();
  }

  /// Opens the tapped notification once nothing stands before it (design
  /// 11): an update to make keeps it waiting on the splash, no account sends
  /// to sign in first.
  void _openWaiting() {
    final message = _toOpen;
    if (message == null || !mounted) return;
    if (_launch.state.launch != LaunchStatus.ready) return;
    if (!_session.hasSession) {
      if (_session.status == SessionStatus.signedOut &&
          _path != AppRoutes.signIn) {
        unawaited(_router.push(AppRoutes.signIn));
      }
      return;
    }
    _toOpen = null;
    if (message.kind == PushKind.teacherReply) {
      unawaited(_notifications.seenMe());
    }
    // After the frame: a sign-in that just ended goes home first, and this
    // must come after it, not be replaced by it.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        final to = notificationDestination(message);
        if (to.push) {
          unawaited(_router.push(to.location, extra: to.extra));
        } else {
          _router.go(to.location, extra: to.extra);
        }
      })
      ..scheduleFrame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _locale = context.locale;
    sl<CurrentLanguage>().code = _locale.languageCode;
    // The new strings are in place once the frame has them.
    WidgetsBinding.instance.addPostFrameCallback((_) => _nameChannels());
    unawaited(sl<ReminderScheduler>().sync());
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _lifecycle?.dispose();
    _session.removeListener(_openWaiting);
    _session.removeListener(_startDownloads);
    _router.routerDelegate.removeListener(_onRoute);
    unawaited(_notifications.close());
    _answers.stop();
    _router.dispose();
    unawaited(_launch.close());
    super.dispose();
  }

  /// Light and dark fade into each other. A new language doesn't: its line
  /// heights differ, and the whole screen would drift to them.
  Duration _themeFade({required bool isArabic}) {
    final sameLanguage = _themedArabic == isArabic;
    _themedArabic = isArabic;
    return sameLanguage ? kThemeAnimationDuration : Duration.zero;
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _locale.languageCode == AppLocales.arabic.languageCode;
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<SettingsCubit>()),
        BlocProvider.value(value: _launch),
        BlocProvider.value(value: _notifications),
        BlocProvider.value(value: _downloads),
      ],
      child: ScreenUtilInit(
        designSize: AppTheme.designSize,
        fontSizeResolver: AppTheme.fontSize,
        builder: (context, _) => BlocBuilder<SettingsCubit, SettingsState>(
          buildWhen: (previous, current) =>
              previous.themeMode != current.themeMode,
          builder: (context, settings) => MaterialApp.router(
            scaffoldMessengerKey: _messenger,
            onGenerateTitle: (_) => 'app_name'.tr(),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(isArabic: isArabic),
            darkTheme: AppTheme.dark(isArabic: isArabic),
            themeMode: settings.themeMode,
            themeAnimationDuration: _themeFade(isArabic: isArabic),
            locale: _locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: _strings.over(
              context.localizationDelegates,
            ),
            routerConfig: _router,
            builder: (context, child) => _AppFrame(
              child: LessonPreviewFrame(
                previews: sl<LessonPreviewRepository>(),
                child: NotificationBannerHost(
                  onOpen: _open,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clamps system text scaling so layouts stay usable, and marks non-prod
/// builds with the environment name.
class _AppFrame extends StatelessWidget {
  const _AppFrame({required this.child});

  static const _minTextScale = 0.9;
  static const _maxTextScale = 1.3;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final content = MediaQuery.withClampedTextScaling(
      minScaleFactor: _minTextScale,
      maxScaleFactor: _maxTextScale,
      child: StatusBarInk(
        onDark: Theme.of(context).brightness == Brightness.dark,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (AppConfig.isProd || AppConfig.appEnv.isEmpty) return content;
    return Banner(
      message: AppConfig.appEnv.toUpperCase(),
      location: BannerLocation.topEnd,
      color: Theme.of(context).colorScheme.tertiary,
      child: content,
    );
  }
}
