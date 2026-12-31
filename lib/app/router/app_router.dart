import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/router/home_restart.dart';
import 'package:englizia/app/router/lesson_paths.dart';
import 'package:englizia/app/router/notification_routes.dart';
import 'package:englizia/app/router/route_policies.dart';
import 'package:englizia/app/shell/foundation_page.dart';
import 'package:englizia/app/shell/kid_tab_shell.dart';
import 'package:englizia/app/shell/learning_timed.dart';
import 'package:englizia/app/shell/pending_page.dart';
import 'package:englizia/app/shell/practice_due.dart';
import 'package:englizia/app/shell/tab_shell.dart';
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/audio/sound_player.dart';
import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/config/app_info.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot_expression.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/links/external_link.dart';
import 'package:englizia/core/links/share_sheet.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/router/app_redirect.dart';
import 'package:englizia/core/router/stream_refresh.dart';
import 'package:englizia/core/security/protected_screen.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/core/storage/token_storage.dart';
import 'package:englizia/features/account/domain/entities/password_link.dart';
import 'package:englizia/features/account/domain/entities/social_provider.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/account/cubit/account_cubit.dart';
import 'package:englizia/features/account/presentation/check_email/cubit/check_email_cubit.dart';
import 'package:englizia/features/account/presentation/check_email/pages/check_email_page.dart';
import 'package:englizia/features/account/presentation/email_code/cubit/email_code_cubit.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_args.dart';
import 'package:englizia/features/account/presentation/email_code/pages/email_code_page.dart';
import 'package:englizia/features/account/presentation/forgot_password/cubit/forgot_password_cubit.dart';
import 'package:englizia/features/account/presentation/forgot_password/pages/forgot_password_page.dart';
import 'package:englizia/features/account/presentation/new_password/cubit/new_password_cubit.dart';
import 'package:englizia/features/account/presentation/new_password/pages/new_password_page.dart';
import 'package:englizia/features/account/presentation/password_changed/pages/password_changed_page.dart';
import 'package:englizia/features/account/presentation/password_changed/password_changed_args.dart';
import 'package:englizia/features/account/presentation/sign_in/cubit/sign_in_cubit.dart';
import 'package:englizia/features/account/presentation/sign_in/pages/sign_in_page.dart';
import 'package:englizia/features/account/presentation/sign_up/cubit/sign_up_cubit.dart';
import 'package:englizia/features/account/presentation/sign_up/pages/sign_up_page.dart';
import 'package:englizia/features/account/presentation/suspended/cubit/suspended_cubit.dart';
import 'package:englizia/features/account/presentation/suspended/pages/account_suspended_page.dart';
import 'package:englizia/features/account/presentation/telegram/cubit/telegram_cubit.dart';
import 'package:englizia/features/account/presentation/telegram/pages/telegram_page.dart';
import 'package:englizia/features/account/presentation/telegram/telegram_args.dart';
import 'package:englizia/features/account/presentation/trial_code/cubit/trial_code_cubit.dart';
import 'package:englizia/features/account/presentation/trial_code/pages/trial_code_page.dart';
import 'package:englizia/features/account/presentation/verify_email/cubit/email_link_cubit.dart';
import 'package:englizia/features/account/presentation/verify_email/cubit/verify_email_cubit.dart';
import 'package:englizia/features/account/presentation/verify_email/pages/email_link_page.dart';
import 'package:englizia/features/account/presentation/verify_email/widgets/verify_email_host.dart';
import 'package:englizia/features/account/presentation/verify_email/widgets/verify_email_sheet.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/domain/services/celebrations.dart';
import 'package:englizia/features/celebrations/presentation/celebration/pages/celebration_page.dart';
import 'package:englizia/features/downloads/domain/entities/lesson_download.dart';
import 'package:englizia/features/downloads/presentation/downloads/cubit/downloads_cubit.dart';
import 'package:englizia/features/downloads/presentation/downloads/pages/downloads_page.dart';
import 'package:englizia/features/downloads/presentation/downloads/widgets/download_parts.dart';
import 'package:englizia/features/home/domain/entities/level_end.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/pages/home_page.dart';
import 'package:englizia/features/home/presentation/level_complete/pages/level_complete_page.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_cubit.dart';
import 'package:englizia/features/launch/presentation/splash/pages/splash_page.dart';
import 'package:englizia/features/launch/presentation/update_reminder/update_reminder.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/lessons/domain/repositories/learning_time_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:englizia/features/lessons/presentation/complete/cubit/lesson_complete_cubit.dart';
import 'package:englizia/features/lessons/presentation/complete/pages/lesson_complete_page.dart';
import 'package:englizia/features/lessons/presentation/concepts/cubit/concept_session_cubit.dart';
import 'package:englizia/features/lessons/presentation/concepts/cubit/concepts_cubit.dart';
import 'package:englizia/features/lessons/presentation/concepts/pages/concept_session_page.dart';
import 'package:englizia/features/lessons/presentation/concepts/pages/concepts_page.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:englizia/features/lessons/presentation/explain/cubit/explain_cubit.dart';
import 'package:englizia/features/lessons/presentation/explain/widgets/explain_sheet.dart';
import 'package:englizia/features/lessons/presentation/grammar/cubit/grammar_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/grammar/cubit/teacher_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/grammar/pages/grammar_lesson_page.dart';
import 'package:englizia/features/lessons/presentation/kids/cubit/kid_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/kids/pages/kid_lesson_page.dart';
import 'package:englizia/features/lessons/presentation/preview/cubit/lesson_preview_cubit.dart';
import 'package:englizia/features/lessons/presentation/preview/pages/lesson_preview_page.dart';
import 'package:englizia/features/lessons/presentation/questions/cubit/my_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/questions/pages/my_questions_page.dart';
import 'package:englizia/features/lessons/presentation/questions/widgets/my_questions_row.dart';
import 'package:englizia/features/lessons/presentation/reader/cubit/interactive_text_cubit.dart';
import 'package:englizia/features/lessons/presentation/reader/cubit/interactive_video_cubit.dart';
import 'package:englizia/features/lessons/presentation/reader/pages/interactive_text_page.dart';
import 'package:englizia/features/lessons/presentation/reader/pages/interactive_video_page.dart';
import 'package:englizia/features/lessons/presentation/shadowing/cubit/shadowing_cubit.dart';
import 'package:englizia/features/lessons/presentation/shadowing/pages/shadowing_page.dart';
import 'package:englizia/features/lessons/presentation/unit/cubit/unit_cubit.dart';
import 'package:englizia/features/lessons/presentation/unit/pages/unit_page.dart';
import 'package:englizia/features/lessons/presentation/unit_test/cubit/unit_test_cubit.dart';
import 'package:englizia/features/lessons/presentation/unit_test/pages/unit_test_page.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/cubit/vocab_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/pages/vocab_lesson_page.dart';
import 'package:englizia/features/me/presentation/legal/pages/legal_page.dart';
import 'package:englizia/features/me/presentation/me/cubit/me_cubit.dart';
import 'package:englizia/features/me/presentation/me/pages/me_page.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/delete_account_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/preferences_cubit.dart';
import 'package:englizia/features/me/presentation/settings/pages/account_pages.dart';
import 'package:englizia/features/me/presentation/settings/pages/settings_page.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/cubit/sign_in_methods_cubit.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/pages/sign_in_methods_page.dart';
import 'package:englizia/features/notifications/presentation/off_card/cubit/notifications_card_cubit.dart';
import 'package:englizia/features/notifications/presentation/off_card/widgets/reminders_card.dart';
import 'package:englizia/features/notifications/presentation/prompt/cubit/notification_prompt_cubit.dart';
import 'package:englizia/features/notifications/presentation/prompt/pages/notification_prompt_page.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/audience/cubit/audience_cubit.dart';
import 'package:englizia/features/onboarding/presentation/audience/pages/audience_page.dart';
import 'package:englizia/features/onboarding/presentation/challenge/cubit/challenge_cubit.dart';
import 'package:englizia/features/onboarding/presentation/challenge/pages/challenge_page.dart';
import 'package:englizia/features/onboarding/presentation/child_profile/cubit/child_profile_cubit.dart';
import 'package:englizia/features/onboarding/presentation/child_profile/pages/child_profile_page.dart';
import 'package:englizia/features/onboarding/presentation/finish_setup/cubit/finish_setup_cubit.dart';
import 'package:englizia/features/onboarding/presentation/finish_setup/pages/finish_setup_page.dart';
import 'package:englizia/features/onboarding/presentation/goal/cubit/goal_cubit.dart';
import 'package:englizia/features/onboarding/presentation/goal/pages/goal_page.dart';
import 'package:englizia/features/onboarding/presentation/grade/cubit/grade_cubit.dart';
import 'package:englizia/features/onboarding/presentation/grade/pages/grade_page.dart';
import 'package:englizia/features/onboarding/presentation/join_track/cubit/join_track_cubit.dart';
import 'package:englizia/features/onboarding/presentation/join_track/pages/join_track_page.dart';
import 'package:englizia/features/onboarding/presentation/kid_welcome/cubit/kid_welcome_cubit.dart';
import 'package:englizia/features/onboarding/presentation/kid_welcome/pages/kid_welcome_page.dart';
import 'package:englizia/features/onboarding/presentation/language/pages/language_page.dart';
import 'package:englizia/features/onboarding/presentation/level/cubit/level_cubit.dart';
import 'package:englizia/features/onboarding/presentation/level/pages/level_page.dart';
import 'package:englizia/features/onboarding/presentation/preparing/cubit/preparing_cubit.dart';
import 'package:englizia/features/onboarding/presentation/preparing/pages/preparing_page.dart';
import 'package:englizia/features/onboarding/presentation/preparing/preparing_args.dart';
import 'package:englizia/features/onboarding/presentation/reason/cubit/reason_cubit.dart';
import 'package:englizia/features/onboarding/presentation/reason/pages/reason_page.dart';
import 'package:englizia/features/onboarding/presentation/reminder/cubit/reminder_cubit.dart';
import 'package:englizia/features/onboarding/presentation/reminder/pages/reminder_page.dart';
import 'package:englizia/features/onboarding/presentation/save_progress/cubit/save_progress_cubit.dart';
import 'package:englizia/features/onboarding/presentation/save_progress/pages/save_progress_page.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/cubit/track_choice_cubit.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/pages/track_choice_page.dart';
import 'package:englizia/features/onboarding/presentation/welcome/pages/welcome_page.dart';
import 'package:englizia/features/placement/presentation/intro/cubit/placement_intro_cubit.dart';
import 'package:englizia/features/placement/presentation/intro/pages/placement_intro_page.dart';
import 'package:englizia/features/placement/presentation/result/cubit/placement_result_cubit.dart';
import 'package:englizia/features/placement/presentation/result/pages/placement_result_page.dart';
import 'package:englizia/features/placement/presentation/test/cubit/placement_test_cubit.dart';
import 'package:englizia/features/placement/presentation/test/pages/placement_test_page.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/repositories/practice_repository.dart';
import 'package:englizia/features/practice/presentation/kids/cubit/kid_words_cubit.dart';
import 'package:englizia/features/practice/presentation/kids/pages/kid_review_page.dart';
import 'package:englizia/features/practice/presentation/kids/pages/kid_words_page.dart';
import 'package:englizia/features/practice/presentation/practice/cubit/practice_cubit.dart';
import 'package:englizia/features/practice/presentation/practice/pages/practice_page.dart';
import 'package:englizia/features/practice/presentation/review/cubit/review_cubit.dart';
import 'package:englizia/features/practice/presentation/review/pages/review_page.dart';
import 'package:englizia/features/practice/presentation/words/cubit/my_words_cubit.dart';
import 'package:englizia/features/practice/presentation/words/pages/my_words_page.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:englizia/features/talk/presentation/conversation/cubit/conversation_cubit.dart';
import 'package:englizia/features/talk/presentation/conversation/pages/conversation_page.dart';
import 'package:englizia/features/talk/presentation/talk/cubit/talk_cubit.dart';
import 'package:englizia/features/talk/presentation/talk/pages/talk_page.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:englizia/features/tracks/domain/entities/track_level.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show LicensePage;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

GoRouter createAppRouter(
  AppSessionController session, {
  required SplashCubit launch,
  AccountSuspension? suspension,
}) {
  final previews = sl<LessonPreviewRepository>();

  // A lesson's preview link opened on a phone without the panel's account:
  // signing in for it comes back to it. In memory, until it opens or is left.
  String? previewAfterSignIn;
  final redirect = AppRedirect(
    status: () => session.status,
    launch: () => launch.state.launch,
    policyFor: policyFor,
    needsSetup: () =>
        heldForSetup(session.needsSetup, previewing: previews.current),
    suspended: () => suspension?.raised ?? false,
    trialEnded: () => session.trialEnded,
    afterSignIn: () => previewAfterSignIn,
    splashLocation: AppRoutes.splash,
    homeLocation: AppRoutes.home,
    signedOutLocation: AppRoutes.welcome,
    setupLocation: AppRoutes.onboardingAudience,
    suspendedLocation: AppRoutes.accountSuspended,
    trialEndedLocation: AppRoutes.trialCode,
  );

  // "Preparing" and the kids' welcome start the new account's session, and
  // the refresh that follows drops the route's `extra`; their arguments (a
  // session) stay here, in memory only, until the learner leaves.
  PreparingArgs? newAccount;

  PreparingArgs argsOf(GoRouterState state) =>
      newAccount = switch (state.extra) {
        final PreparingArgs args => args,
        _ => newAccount!,
      };
  String? withoutArgs(GoRouterState state) =>
      state.extra is PreparingArgs || newAccount != null
      ? null
      : AppRoutes.home;
  void leave(BuildContext context, String location, {Object? extra}) {
    newAccount = null;
    context.go(location, extra: extra);
  }

  // Tells home when a page covers it and closes again (a return).
  final pages = RouteObserver<PageRoute<dynamic>>();

  // The time a learning page is in front counts toward the day's goal
  // (docs/api/progress.md).
  GoRouterWidgetBuilder timed(LearningKind kind, GoRouterWidgetBuilder page) =>
      (context, state) => LearningTimed(
        pages: pages,
        idleAfter: learningIdleLimit,
        busy: sl<SoundPlayer>().held,
        onSpent: (time) =>
            unawaited(sl<LearningTimeRepository>().add(kind, time)),
        // The page's own context is under the count, to end it itself.
        child: Builder(
          builder: (context) => _protects(kind)
              ? ProtectedScreen(child: page(context, state))
              : page(context, state),
        ),
      );

  // The dev page's last restart of home: a later way there without one
  // keeps the home it started.
  HomeRestart? homeRestart;

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: Listenable.merge([
      session,
      StreamRefresh(launch.stream.map((state) => state.launch).distinct()),
      StreamRefresh(previews.changes),
      ?suspension,
    ]),
    debugLogDiagnostics: kDebugMode,
    redirect: redirect.call,
    observers: [pages],
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashPage()),
      GoRoute(
        path: AppRoutes.home,
        builder: (_, state) {
          previewAfterSignIn = null;
          return _homeTab(
            state,
            pages,
            restart: homeRestart = switch (state.extra) {
              final HomeRestart restart => restart,
              _ => homeRestart,
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.foundation,
        builder: (_, _) => const FoundationPage(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, _) => WelcomePage(
          onStart: () => context.push(AppRoutes.onboardingLanguage),
          onSignIn: () => context.push(AppRoutes.signIn),
        ),
      ),
      GoRoute(
        path: AppRoutes.onboardingLanguage,
        builder: (context, _) => LanguagePage(
          onContinue: () => context.push(AppRoutes.onboardingAudience),
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.welcome),
        ),
      ),
      GoRoute(
        path: AppRoutes.onboardingAudience,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<AudienceCubit>()..load(),
          child: AudiencePage(
            onContinue: (path) =>
                _pushNextStep(context, OnboardingStep.audience, path),
            // The first step of an account setting itself up has nothing
            // behind it: back leaves the account, for the welcome screen.
            onBack: () =>
                context.canPop() ? context.pop() : unawaited(_leaveAccount()),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.onboardingTrack,
        builder: (context, state) {
          final path = _pathOf(state);
          final audience = path.audience;
          if (audience == null) {
            return PendingPage(title: 'onboarding_track_question'.tr());
          }
          return BlocProvider(
            create: (_) =>
                sl<TrackChoiceCubit>(param1: audience, param2: path.trackId)
                  ..load(),
            child: TrackChoicePage(
              path: path,
              onContinue: (track) => _pushNextStep(
                context,
                OnboardingStep.track,
                OnboardingPath.forTrack(track, asksTrack: true),
              ),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      // Placeholders until the next onboarding steps and sign-in exist.
      GoRoute(path: AppRoutes.onboardingChildProfile, builder: _childStep),
      GoRoute(path: AppRoutes.onboardingGrade, builder: _gradeStep),
      GoRoute(
        path: AppRoutes.onboardingReason,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) => sl<ReasonCubit>(),
            child: ReasonPage(
              path: path,
              onContinue: (reasons) => _pushNextStep(
                context,
                OnboardingStep.reason,
                path.copyWith(reasons: reasons),
              ),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingGoal,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) => sl<GoalCubit>()..load(chosen: path.dailyGoalMinutes),
            child: GoalPage(
              path: path,
              onContinue: (minutes) => _pushNextStep(
                context,
                OnboardingStep.goal,
                path.copyWith(dailyGoalMinutes: minutes),
              ),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingChallenge,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) =>
                sl<ChallengeCubit>()..load(chosen: path.challengeDays),
            child: ChallengePage(
              path: path,
              onContinue: (days) => _pushNextStep(
                context,
                OnboardingStep.challenge,
                path.copyWith(challengeDays: days),
              ),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(path: AppRoutes.onboardingLevel, builder: _levelStep),
      GoRoute(
        path: AppRoutes.onboardingSaveProgress,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) => sl<SaveProgressCubit>()..start(),
            child: SaveProgressPage(
              path: path,
              onCreateAccount: (provider) => switch (provider) {
                AccountProvider.email => context.push(
                  AppRoutes.signUp,
                  extra: path,
                ),
                AccountProvider.telegram => context.push(
                  AppRoutes.telegram,
                  extra: TelegramArgs(answers: path),
                ),
                AccountProvider.apple => context.push(
                  AppRoutes.signUpWithProvider,
                  extra: path,
                ),
              },
              onTerms: () => _openLegal(context, privacy: false),
              onPrivacy: () => _openLegal(context, privacy: true),
              onGuestCreated: (session) =>
                  _accountCreated(context, path, session),
              onGoogleSession: (google) async {
                await sl<SettingsStorageService>().setLastSignInMethod(
                  SocialProvider.google.name,
                );
                if (!context.mounted) return;
                // A new account took these answers; so did one that existed
                // with no plan. Neither goes back through the steps.
                if (google.isNewAccount || google.tookAnswers) {
                  return _accountCreated(context, path, google.tokens);
                }
                // The Google account had an account already: it carries on
                // with its own plan, not these answers.
                if (!await _enterAccount(context, google.tokens)) return;
                if (context.mounted) context.go(AppRoutes.home);
              },
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingFinishSetup,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) => sl<FinishSetupCubit>()..send(path),
            child: FinishSetupPage(
              path: path,
              onDone: () {
                session.setUp();
                _accountCreated(context, path, null);
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) {
          final path = _pathOf(state);
          // A guest signing up (from «أنا») upgrades the guest account and
          // goes straight back: the progress is already there.
          final upgrading = session.status == SessionStatus.guest;
          return BlocProvider(
            create: (_) => sl<SignUpCubit>(
              param1: upgrading,
              param2: upgrading ? null : path,
            )..start(),
            child: SignUpPage(
              onCreated: (account, name) async {
                if (!upgrading) {
                  return _accountCreated(context, path, account, name: name);
                }
                await session.upgrade(account);
                // Pushed over home, which the guard leaves as it is.
                if (context.mounted) context.go(AppRoutes.home);
              },
              onCodeSent: (email, name, sent) => context.push(
                AppRoutes.emailCode,
                extra: EmailCodeArgs(
                  email: email,
                  sent: sent,
                  name: name,
                  answers: upgrading ? null : path,
                ),
              ),
              onSignIn: (email) => context.push(AppRoutes.signIn, extra: email),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingPreparing,
        redirect: (_, state) => withoutArgs(state),
        builder: (context, state) {
          final args = argsOf(state);
          return BlocProvider(
            create: (_) =>
                sl<PreparingCubit>()
                  ..start(path: args.path, account: args.session),
            child: PreparingPage(
              name: args.name,
              // Home opens on the first lesson's bubble (D-045).
              onStartLesson: () => leave(context, AppRoutes.home),
              onStartTest: () => leave(
                context,
                AppRoutes.onboardingPlacement,
                extra: args.path,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingKidWelcome,
        redirect: (_, state) => withoutArgs(state),
        builder: (context, state) {
          final args = argsOf(state);
          return BlocProvider(
            create: (_) => sl<KidWelcomeCubit>()..start(args.session),
            child: KidWelcomePage(
              childName: args.path.childName ?? '',
              // Home opens on the first lesson's bubble (D-045).
              onPlay: () => leave(context, AppRoutes.home),
            ),
          );
        },
      ),
      // Apple sign-up is not built yet.
      GoRoute(
        path: AppRoutes.signUpWithProvider,
        builder: (_, _) => PendingPage(title: 'account_create_title'.tr()),
      ),
      GoRoute(
        path: AppRoutes.legalTerms,
        builder: (_, _) => const LegalPage(document: LegalDocument.terms),
      ),
      GoRoute(
        path: AppRoutes.legalPrivacy,
        builder: (_, _) => const LegalPage(document: LegalDocument.privacy),
      ),
      GoRoute(
        path: AppRoutes.onboardingReminder,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) => sl<ReminderCubit>()..load(),
            child: ReminderPage(
              path: path,
              onContinue: (time) => _pushNextStep(
                context,
                OnboardingStep.reminder,
                path.copyWith(reminder: time),
              ),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboardingPlacement,
        builder: (context, state) {
          final path = state.extra is OnboardingPath
              ? state.extra! as OnboardingPath
              : null;
          return BlocProvider(
            create: (_) =>
                sl<PlacementIntroCubit>()
                  ..start(path?.trackId, newAccount: path != null),
            child: PlacementIntroPage(
              // Preparing leaves nothing under this screen.
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onStart: () => context.push(AppRoutes.placementQuestions),
              onSkip: () => context.go(AppRoutes.home),
              onLessons: () => context.go(AppRoutes.home),
              onResult: (attemptId) =>
                  context.go(AppRoutes.placementResult, extra: attemptId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.placementQuestions,
        builder: timed(
          LearningKind.placement,
          (context, _) => BlocProvider(
            create: (_) => sl<PlacementTestCubit>()..start(),
            child: PlacementTestPage(
              onStop: () => context.pop(),
              // `go` leaves the test behind: back never returns to it.
              onFinished: (attemptId) =>
                  context.go(AppRoutes.placementResult, extra: attemptId),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.placementResult,
        redirect: (_, state) => state.extra is String ? null : AppRoutes.home,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              sl<PlacementResultCubit>(param1: state.extra! as String)..load(),
          child: PlacementResultPage(
            onStart: () => context.go(AppRoutes.home),
            onLeave: () => context.go(AppRoutes.home),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) {
          // Sign-up hands over the email it was given, and so does "password
          // changed"; welcome hands none.
          final fromSignUp = state.extra is String;
          final settings = sl<SettingsStorageService>();
          return BlocProvider(
            create: (_) => sl<SignInCubit>(
              param1: switch (state.extra) {
                final String email => email,
                final PasswordChangedArgs args => args.email,
                _ => '',
              },
              // A password just set is the way in.
              param2: state.extra is PasswordChangedArgs,
            )..start(),
            child: SignInPage(
              lastProvider: SocialProvider.values
                  .asNameMap()[settings.lastSignInMethod],
              onSignedIn: (account, provider, keptGuest) async {
                // The badge marks Google or Apple; an email sign-in clears it.
                await settings.setLastSignInMethod(provider?.name ?? _byEmail);
                // A guest's own account upgraded keeps what the phone holds.
                if (keptGuest) {
                  await session.upgrade(account);
                } else if (!context.mounted ||
                    !await _enterAccount(context, account)) {
                  return;
                }
                // Pushed over home for a guest, which the guard leaves.
                if (context.mounted) context.go(AppRoutes.home);
              },
              onCodeSent: (email, sent) => context.push(
                AppRoutes.emailCode,
                extra: EmailCodeArgs(email: email, sent: sent),
              ),
              onApple: () => context.push(AppRoutes.signInWithProvider),
              onTelegram: () => context.push(AppRoutes.telegram),
              onForgotPassword: (email) =>
                  context.push(AppRoutes.forgotPassword, extra: email),
              // Back to sign-up when it led here; else from the start of
              // onboarding, where accounts are made (S §4.3).
              onCreateAccount: () {
                previewAfterSignIn = null;
                if (fromSignUp) return context.pop();
                unawaited(context.push(AppRoutes.onboardingLanguage));
              },
              onBack: () => context.pop(),
              onTrialCode: () => context.push(AppRoutes.trialCode),
              onSuspended: () => context.push<void>(AppRoutes.accountSuspended),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.emailCode,
        // Its code is in memory only: a page restored without it starts
        // from sign-in.
        redirect: (_, state) =>
            state.extra is EmailCodeArgs ? null : AppRoutes.signIn,
        builder: (context, state) {
          final args = state.extra! as EmailCodeArgs;
          return BlocProvider(
            create: (_) => sl<EmailCodeCubit>(param1: args),
            child: EmailCodePage(
              onSignedIn: (account) => _signedInWithoutPassword(
                context,
                account,
                way: _byEmail,
                path: args.answers,
                name: args.name ?? '',
              ),
              onChangeEmail: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.telegram,
        builder: (context, state) {
          final args = switch (state.extra) {
            final TelegramArgs args => args,
            _ => const TelegramArgs(),
          };
          return BlocProvider(
            create: (_) => sl<TelegramCubit>(param1: args),
            child: TelegramPage(
              onSignedIn: (account) => _signedInWithoutPassword(
                context,
                account,
                way: SocialProvider.telegram.name,
                path: args.answers,
              ),
              onOpenBot: (link) => sl<ExternalLink>().open(link),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.trialCode,
        builder: (context, _) => BlocProvider(
          create: (_) =>
              sl<TrialCodeCubit>(param1: 'trial_code_default_name'.tr()),
          child: TrialCodePage(
            // A new trial account has joined no track: home sends it through
            // onboarding's steps, then the placement test (ADR 23).
            onSignedIn: (account) async {
              if (!await _enterAccount(context, account)) return;
              if (context.mounted) context.go(AppRoutes.home);
            },
            // An ended trial lands here with nothing under it.
            onBack: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.welcome),
            onSuspended: () => context.push<void>(AppRoutes.accountSuspended),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountSuspended,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<SuspendedCubit>()..start(),
          child: AccountSuspendedPage(
            onWhatsApp: _openWhatsApp,
            onEmail: _openEmail,
            onLifted: () => context.go(AppRoutes.home),
            onBack: () => _back(context),
          ),
        ),
      ),
      // Apple sign-in is not built yet.
      GoRoute(
        path: AppRoutes.signInWithProvider,
        builder: (_, _) => PendingPage(title: 'sign_in_title'.tr()),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) {
          // Sign-in hands over its email; an expired link, the link's.
          final link = state.extra is PasswordLink
              ? state.extra! as PasswordLink
              : null;
          return BlocProvider(
            create: (_) => sl<ForgotPasswordCubit>(
              param1:
                  link?.email ??
                  (state.extra is String ? state.extra! as String : ''),
            ),
            child: ForgotPasswordPage(
              onSent: (email) =>
                  context.push(AppRoutes.forgotPasswordSent, extra: email),
              // Google is on sign-in: the screen before this one, unless a
              // link led here.
              onGoogle: () =>
                  link == null ? context.pop() : context.push(AppRoutes.signIn),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.forgotPasswordSent,
        redirect: (_, state) =>
            state.extra is String ? null : AppRoutes.forgotPassword,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<CheckEmailCubit>(param1: state.extra! as String),
          child: CheckEmailPage(onChange: () => context.pop()),
        ),
      ),
      GoRoute(
        path: AppRoutes.newPassword,
        builder: (context, state) {
          // The link in the email is the one way in, so this route alone
          // reads its arguments from the URL. A second link replaces the first.
          final query = state.uri.queryParameters;
          final link = PasswordLink(
            token: query['token'] ?? '',
            email: query['email'] ?? '',
          );
          return BlocProvider(
            key: ValueKey(link),
            create: (_) => sl<NewPasswordCubit>(param1: link)..verify(),
            child: NewPasswordPage(
              onClose: () => context.go(AppRoutes.home),
              onNewLink: () =>
                  context.push(AppRoutes.forgotPassword, extra: link),
              onSaved: (account) async {
                if (account != null) {
                  if (!await _enterAccount(context, account)) return;
                } else if (session.status == SessionStatus.member) {
                  // The server closed this phone's session with the others;
                  // a guest's is another account, and stays.
                  await session.signOut();
                }
                if (context.mounted) {
                  context.go(
                    AppRoutes.passwordChanged,
                    extra: PasswordChangedArgs(
                      email: link.email,
                      signedIn: account != null,
                    ),
                  );
                }
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.lessonGrammar,
        builder: timed(LearningKind.lesson, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          return MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    sl<GrammarLessonCubit>(param1: lessonId)..start(),
              ),
              BlocProvider(
                create: (_) =>
                    sl<TeacherQuestionsCubit>(param1: lessonId)..load(),
              ),
            ],
            child: GrammarLessonPage(
              openQuestions: state.extra is OpenQuestions,
              onCreateAccount: session.status == SessionStatus.guest
                  ? () => context.push<void>(AppRoutes.signUp)
                  : null,
              onStartExercises: () =>
                  context.pushReplacement(AppRoutes.exercisesOf(lessonId)),
              onExit: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
            ),
          );
        }),
      ),
      GoRoute(
        path: AppRoutes.lessonText,
        builder: timed(LearningKind.lesson, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          return BlocProvider(
            create: (_) => sl<InteractiveTextCubit>(param1: lessonId)..start(),
            child: InteractiveTextPage(
              onExit: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onContinue: (shadowing) =>
                  continueFromReader(context, lessonId, shadowing: shadowing),
              onShowWords: () => context.push(AppRoutes.savedWords),
            ),
          );
        }),
      ),
      GoRoute(
        path: AppRoutes.lessonVideo,
        builder: timed(LearningKind.lesson, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          return BlocProvider(
            create: (_) => sl<InteractiveVideoCubit>(param1: lessonId)..start(),
            child: InteractiveVideoPage(
              onExit: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onContinue: (shadowing) =>
                  continueFromReader(context, lessonId, shadowing: shadowing),
              onShowWords: () => context.push(AppRoutes.savedWords),
            ),
          );
        }),
      ),
      GoRoute(
        path: AppRoutes.lessonKids,
        builder: timed(
          LearningKind.lesson,
          (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    sl<KidLessonCubit>(param1: state.pathParameters['lessonId'])
                      ..start(),
              ),
              BlocProvider(create: (_) => sl<MicCubit>()),
            ],
            child: KidLessonPage(
              onExit: () => _back(context),
              // Home, which shows what the lesson changed (D-087), after the
              // reminders' prompt the first time.
              onNext: () => _afterLessonEnd(
                context,
                kids: true,
                then: () => context.go(AppRoutes.home),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.lessonVocabulary,
        builder: timed(LearningKind.lesson, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          return BlocProvider(
            create: (_) => sl<VocabLessonCubit>(param1: lessonId)..start(),
            child: VocabLessonPage(
              onExit: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onStartExercises: () =>
                  context.pushReplacement(AppRoutes.exercisesOf(lessonId)),
              onShowWords: () => context.push(AppRoutes.savedWords),
            ),
          );
        }),
      ),
      GoRoute(
        path: AppRoutes.lessonShadowing,
        builder: timed(LearningKind.shadowing, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          // Opened by a reader (`extra`), it hands back to it, and the reader
          // goes on to the exercises in its own place; opened alone, it goes
          // on by itself.
          void toExercises() => state.extra == true
              ? context.pop(true)
              : context.pushReplacement(AppRoutes.exercisesOf(lessonId));
          return MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => sl<ShadowingCubit>(param1: lessonId)..start(),
              ),
              BlocProvider(create: (_) => sl<MicCubit>()),
            ],
            child: ShadowingPage(
              onExit: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onDone: toExercises,
              onSkip: toExercises,
            ),
          );
        }),
      ),
      GoRoute(
        path: AppRoutes.lessonExercises,
        builder: timed(LearningKind.lesson, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          return MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => sl<ExerciseCubit>(param1: lessonId)..start(),
              ),
              BlocProvider(create: (_) => sl<MicCubit>()),
            ],
            child: ExercisePage(
              onExit: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              // The lesson's time is said first: its end shows the day
              // the server answers with.
              onFinished: (summary) {
                LearningTimed.end(context);
                context.pushReplacement(
                  AppRoutes.completeOf(lessonId),
                  extra: summary,
                );
              },
              onExplain: (request) => showExplainSheet(
                context,
                cubit: () => sl<ExplainCubit>(param1: request),
              ),
              onShadowing: (question) => context.push<ExerciseDraft>(
                AppRoutes.shadowingQuestionOf(lessonId),
                extra: question,
              ),
            ),
          );
        }),
      ),
      // A shadowing question, on the shadowing screens: it answers with each
      // sentence's best try, or as skipped.
      GoRoute(
        path: AppRoutes.lessonShadowingQuestion,
        redirect: (context, state) => state.extra is ShadowingExercise
            ? null
            : AppRoutes.exercisesOf(state.pathParameters['lessonId']!),
        builder: timed(LearningKind.lesson, (context, state) {
          final lessonId = state.pathParameters['lessonId']!;
          final question = state.extra! as ShadowingExercise;
          return MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => sl<ShadowingCubit>(
                  param1: lessonId,
                  param2: question.content,
                )..start(),
              ),
              BlocProvider(create: (_) => sl<MicCubit>()),
            ],
            child: Builder(
              builder: (context) => ShadowingPage(
                onExit: () => context.pop(),
                onDone: () => context.pop(
                  ShadowingDraft(context.read<ShadowingCubit>().bests),
                ),
                onSkip: () => context.pop(const SkippedDraft()),
              ),
            ),
          );
        }),
      ),
      GoRoute(
        path: AppRoutes.unitTest,
        builder: timed(
          LearningKind.unitTest,
          (context, state) => BlocProvider(
            create: (_) =>
                sl<UnitTestCubit>(param1: state.pathParameters['testId']!)
                  ..start(),
            child: UnitTestPage(
              onDone: () => _back(context),
              onLessons: (unitId) => _toUnit(context, unitId),
              // Home celebrates the unit done and goes on to the next.
              onNextUnit: () => context.go(AppRoutes.home),
            ),
          ),
        ),
      ),
      // "Explain it to me" has no design yet.
      GoRoute(
        path: AppRoutes.lessonComplete,
        // Only a lesson that has just ended has anything to show.
        redirect: (_, state) =>
            state.extra is LessonSummary ? null : AppRoutes.home,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              sl<LessonCompleteCubit>(param1: state.extra! as LessonSummary)
                ..start(),
          // The reminders' prompt comes first, the first time (design
          // "Notifications" 06).
          child: BlocListener<LessonCompleteCubit, LessonCompleteState>(
            listenWhen: (before, now) =>
                before.result == null && now.result != null,
            listener: (_, state) => sl<Celebrations>().lessonEnded(
              kids: false,
              streak: switch (state.result) {
                LessonResult(goal: DailyGoal(justMet: true), :final streak?)
                    when streak.now > streak.before =>
                  (from: streak.before, to: streak.now),
                _ => null,
              },
            ),
            child: LessonCompletePage(
              onNext: (next) => _afterLessonEnd(
                context,
                kids: false,
                then: () => switch (next.lessonId) {
                  final lessonId? => context.pushReplacement(
                    lessonPath(
                      id: lessonId,
                      kind: next.lessonKind,
                      scenarioId: next.scenarioId,
                    ),
                  ),
                  // Home celebrates the unit done and goes on to the next.
                  null => context.go(AppRoutes.home),
                },
              ),
              // Back to the unit it was opened from.
              onBack: () => _afterLessonEnd(
                context,
                kids: false,
                then: () => _back(context),
              ),
              onWords: () => context.push(AppRoutes.savedWords),
            ),
          ),
        ),
      ),
      // The learner's words, a unit's review and the next unit have no design yet.
      GoRoute(
        path: AppRoutes.savedWords,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<MyWordsCubit>()..start(),
          child: MyWordsPage(onBack: () => _back(context)),
        ),
      ),
      GoRoute(
        path: AppRoutes.practice,
        builder: (context, _) => BlocProvider(
          create: (_) {
            final practice = sl<PracticeCubit>();
            sl<PracticeDue>().follow(
              practice.stream.map((s) => s.bank == null ? null : s.badge),
            );
            return practice..start();
          },
          child: Builder(
            builder: (context) => TabShell(
              current: AppTab.practice,
              due: sl<PracticeDue>(),
              onSelect: (tab) => _openTab(context, tab),
              child: PracticePage(
                onReview: () => context.push<void>(AppRoutes.practiceReview),
                onWords: () => context.push<void>(AppRoutes.savedWords),
                onConcepts: () =>
                    context.push<void>(AppRoutes.practiceConcepts),
                onSentences: (sentences) => context.push<void>(
                  AppRoutes.practiceSentences,
                  extra: sentences,
                ),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.practiceReview,
        builder: timed(
          LearningKind.wordReview,
          // From home the bank on the phone may be days old, or not there:
          // `extra` says to ask for it first.
          (context, state) => BlocProvider(
            create: (_) =>
                sl<ReviewCubit>()..start(refresh: state.extra == true),
            child: ReviewPage(onExit: () => _back(context)),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.practiceConcepts,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<ConceptsCubit>()..start(),
          child: ConceptsPage(
            onBack: () => _back(context),
            onStart: () async =>
                await context.push<Set<String>>(
                  AppRoutes.practiceConceptSession,
                ) ??
                const {},
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.practiceConceptSession,
        builder: timed(
          LearningKind.mistakeBank,
          (context, _) => BlocProvider(
            create: (_) => sl<ConceptSessionCubit>()..start(),
            child: ConceptSessionPage(
              onExit: (mastered) => context.canPop()
                  ? context.pop(mastered)
                  : context.go(AppRoutes.practice),
              onExplain: (request) => showExplainSheet(
                context,
                cubit: () => sl<ExplainCubit>(param1: request),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.practiceSentences,
        redirect: (_, state) =>
            state.extra is ReaderContent ? null : AppRoutes.practice,
        builder: timed(
          LearningKind.shadowing,
          (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => sl<ShadowingCubit>(
                  param1: '',
                  param2: state.extra! as ReaderContent,
                )..start(),
              ),
              BlocProvider(create: (_) => sl<MicCubit>()),
            ],
            child: ShadowingPage(
              onExit: () => _back(context),
              onDone: () => _back(context),
              onSkip: () => _back(context),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.talk,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<TalkCubit>()..start(),
          child: TabShell(
            current: AppTab.talk,
            due: sl<PracticeDue>(),
            onSelect: (tab) => _openTab(context, tab),
            child: TalkPage(
              onOpen: (scenario) =>
                  context.push<void>(AppRoutes.talkScenarioOf(scenario.id)),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.kidsWords,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<KidWordsCubit>()..start(),
          child: KidTabShell(
            current: KidTab.words,
            onSelect: (tab) => switch (tab) {
              KidTab.learn => context.go(AppRoutes.home),
              KidTab.words => null,
              KidTab.me => context.go(AppRoutes.me),
            },
            child: KidWordsPage(
              onPlay: () => context.push<void>(AppRoutes.kidsReview),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.kidsReview,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              sl<ReviewCubit>()
                ..start(refresh: state.extra == true, kids: true),
          child: KidReviewPage(
            voice:
                sl<PracticeRepository>().keptBank(kids: true)?.kidsVoice ??
                const KidWordsVoice(),
            onExit: () => _back(context),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.talkScenario,
        // A conversation's time is a lesson's, wherever it opens from
        // (docs/api/progress.md).
        builder: timed(
          LearningKind.lesson,
          (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => sl<ConversationCubit>(
                  param1: state.pathParameters['scenarioId'],
                )..start(),
              ),
              BlocProvider(create: (_) => sl<MicCubit>()),
            ],
            child: ConversationPage(
              onClose: () => _back(context),
              // A unit's lesson goes on to its exercises, which complete it;
              // from «تحدّث» it goes back to the tab.
              onDone: () => switch (state.uri.queryParameters['lesson']) {
                final lessonId? => context.pushReplacement(
                  AppRoutes.exercisesOf(lessonId),
                ),
                null => _back(context),
              },
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.me,
        builder: (context, _) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => sl<MeCubit>()..start()),
            BlocProvider(create: (_) => sl<VerifyEmailCubit>()..load()),
            BlocProvider(create: (_) => sl<AccountCubit>()),
          ],
          child: Builder(
            builder: (context) {
              final page = MePage(
                notice: BlocProvider(
                  create: (_) => sl<NotificationsCardCubit>()..check(),
                  child: RemindersCard(
                    onEnable: () =>
                        context.push<void>(AppRoutes.notificationPrompt),
                  ),
                ),
                // Asking the teacher is for a full account: the server takes
                // no question of a guest's or a trial's.
                questions:
                    session.status == SessionStatus.member && !session.isTrial
                    ? BlocProvider(
                        create: (_) => sl<MyQuestionsCubit>()..load(),
                        child: MyQuestionsRow(
                          onOpen: () =>
                              context.push<void>(AppRoutes.meQuestions),
                        ),
                      )
                    : null,
                actions: MeActions(
                  // What the settings changed (the goal, the name) shows
                  // on the way back.
                  onSettings: () async {
                    await context.push<void>(AppRoutes.meSettings);
                    if (context.mounted) {
                      unawaited(context.read<MeCubit>().refresh());
                    }
                  },
                  onWhatsApp: _openWhatsApp,
                  onPractice: () => context.go(AppRoutes.practice),
                  onCreateAccount: () => context.push<void>(AppRoutes.signUp),
                  onSignOut: context.read<AccountCubit>().signOut,
                  onVerifyEmail: () => showVerifyEmailSheet(context),
                  onRetest: () =>
                      context.push<void>(AppRoutes.onboardingPlacement),
                  onJoin: (track) => _joinTrack(context, track),
                ),
              );
              return BlocSelector<MeCubit, MeState, bool>(
                selector: MePage.isKids,
                builder: (context, kids) => kids
                    ? KidTabShell(
                        current: KidTab.me,
                        onSelect: (tab) => switch (tab) {
                          KidTab.learn => context.go(AppRoutes.home),
                          KidTab.words => context.go(AppRoutes.kidsWords),
                          KidTab.me => null,
                        },
                        child: page,
                      )
                    : TabShell(
                        current: AppTab.me,
                        due: sl<PracticeDue>(),
                        onSelect: (tab) => _openTab(context, tab),
                        child: page,
                      ),
              );
            },
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.meQuestions,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<MyQuestionsCubit>()..load(),
          child: MyQuestionsPage(
            onBack: () => _back(context),
            onOpen: (question) => context.push<void>(
              AppRoutes.grammarOf(question.lessonId),
              extra: const OpenQuestions(),
            ),
          ),
        ),
      ),
      // The settings screen, and joining another track from «أنا», have no
      // design yet.
      GoRoute(
        path: AppRoutes.meSettings,
        builder: (context, _) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => sl<MeCubit>()..start()),
            BlocProvider(create: (_) => sl<PreferencesCubit>()..start()),
            BlocProvider(create: (_) => sl<VerifyEmailCubit>()..load()),
            BlocProvider(create: (_) => sl<AccountCubit>()),
            BlocProvider(create: (_) => sl<SignInMethodsCubit>()..start()),
            BlocProvider(create: (_) => sl<OwnerProofCubit>()..start()),
          ],
          child: Builder(
            builder: (context) => SettingsPage(
              actions: SettingsActions(
                onBack: () => _back(context),
                onWhatsApp: _openWhatsApp,
                onEmail: _openEmail,
                onPrivacy: () => _openLegal(context, privacy: true),
                onTerms: () => _openLegal(context, privacy: false),
                onShare: (link, origin) => _shareApp(context, link, origin),
                onDownloads:
                    context.select<DownloadsCubit, bool>(
                      (cubit) => cubit.state.available,
                    )
                    ? () => context.push<void>(AppRoutes.meSettingsDownloads)
                    : null,
                onSignOut: context.read<AccountCubit>().signOut,
                onCreateAccount: () => context.push<void>(AppRoutes.signUp),
                onVerifyEmail: () => showVerifyEmailSheet(context),
                onPassword: () =>
                    context.push<bool>(AppRoutes.meSettingsPassword),
                onSignInMethods: () =>
                    context.push<void>(AppRoutes.meSignInMethods),
                onTelegram: () => _telegramFor(context, TelegramAim.confirm),
                onDelete: () => context.push<void>(AppRoutes.meSettingsDelete),
                onLicenses: () =>
                    context.push<void>(AppRoutes.meSettingsLicenses),
                version: sl<AppInfo>().version,
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.meSettingsPassword,
        builder: (context, _) => BlocProvider(
          create: (_) => sl<PreferencesCubit>(),
          child: PasswordPage(
            onBack: () => _back(context),
            onSaved: () => context.pop(true),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.meSettingsDelete,
        builder: (context, _) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => sl<DeleteAccountCubit>()..readWays()),
            BlocProvider(create: (_) => sl<OwnerProofCubit>()..start()),
          ],
          child: DeleteAccountPage(
            onBack: () => _back(context),
            onTelegram: () => _telegramFor(context, TelegramAim.confirm),
            // The server has ended the account's sessions: the phone's
            // ends too. The last page first, which the guard leaves open.
            onDeleted: (deletion) async {
              context.go(AppRoutes.accountDeleted, extra: deletion.deletesAt);
              await session.signOut();
            },
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.meSignInMethods,
        builder: (context, _) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => sl<SignInMethodsCubit>()..start()),
            BlocProvider(create: (_) => sl<OwnerProofCubit>()..start()),
          ],
          child: SignInMethodsPage(
            onBack: () => _back(context),
            onTelegram: (aim) => _telegramFor(context, aim),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.meTelegram,
        builder: (context, state) {
          final args = switch (state.extra) {
            final TelegramArgs args => args,
            _ => const TelegramArgs(aim: TelegramAim.confirm),
          };
          return BlocProvider(
            create: (_) => sl<TelegramCubit>(param1: args),
            child: TelegramPage(
              onProved: () => context.pop(true),
              onOpenBot: (link) => sl<ExternalLink>().open(link),
              onBack: () => context.pop(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.accountDeleted,
        builder: (context, state) => AccountDeletedPage(
          deletesAt: state.extra is DateTime ? state.extra! as DateTime : null,
          onStart: () => context.go(AppRoutes.welcome),
        ),
      ),
      GoRoute(
        path: AppRoutes.meJoinChild,
        redirect: _withoutJoining,
        builder: _childStep,
      ),
      GoRoute(
        path: AppRoutes.meJoinGrade,
        redirect: _withoutJoining,
        builder: _gradeStep,
      ),
      GoRoute(
        path: AppRoutes.meJoinLevel,
        redirect: _withoutJoining,
        builder: _levelStep,
      ),
      GoRoute(
        path: AppRoutes.meJoin,
        redirect: _withoutJoining,
        builder: (context, state) {
          final path = _pathOf(state);
          return BlocProvider(
            create: (_) => sl<JoinTrackCubit>()..join(path),
            child: JoinTrackPage(
              path: path,
              // The new track is the active one: its test first when the
              // learner chose it, else its home, afresh.
              onJoined: () => path.placementTest
                  ? context.go(AppRoutes.onboardingPlacement, extra: path)
                  : context.go(AppRoutes.home, extra: HomeRestart()),
              onBack: () => _back(context),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.notificationPrompt,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<NotificationPromptCubit>()..start(),
          child: NotificationPromptPage(
            kids: state.extra == true,
            // A child's reminders are the parent's to turn on (FR-A15-05).
            askParent: state.extra == true ? () => askParent(context) : null,
            onDone: () => _back(context),
          ),
        ),
      ),
      // After a lesson, or over home for a freeze.
      GoRoute(
        path: AppRoutes.celebration,
        // Only a moment that has just come has anything to show.
        redirect: (_, state) => switch (state.extra) {
          final List<Celebration> moments when moments.isNotEmpty => null,
          _ => AppRoutes.home,
        },
        builder: (context, state) => CelebrationPage(
          celebrations: state.extra! as List<Celebration>,
          onDone: () => context.pop(),
        ),
      ),
      // Opened by home over itself, with the level it found finished.
      GoRoute(
        path: AppRoutes.levelComplete,
        redirect: (_, state) => state.extra is LevelEnd ? null : AppRoutes.home,
        builder: (context, state) => LevelCompletePage(
          end: state.extra! as LevelEnd,
          onShown: () =>
              unawaited(sl<SoundPlayer>().play(AppSound.achievement)),
          onDone: (choice) => context.pop(choice),
        ),
      ),
      GoRoute(
        path: AppRoutes.unit,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              sl<UnitCubit>(param1: state.pathParameters['unitId'])..start(),
          child: UnitPage(
            onBack: () => _back(context),
            // Home plays the level's change, and has the map as it is now.
            onGone: () => context.go(AppRoutes.home),
            onOpen: (lesson, {required kids}) =>
                context.push(_unitLessonPath(lesson, kids: kids)),
            onUnit: (unit) =>
                context.pushReplacement(AppRoutes.unitOf(unit.id)),
            // A parent downloads for a child from the settings' page; the
            // kids' grid has no place for it.
            lessonTrailing: (plan, lesson) => lesson.canDownload
                ? LessonDownloadButton(request: _downloadOf(plan, lesson))
                : null,
            aboveLessons: (plan) => plan.kids
                ? null
                : UnitDownloadButton(
                    requests: [
                      for (final lesson in plan.lessons)
                        if (lesson.canDownload) _downloadOf(plan, lesson),
                    ],
                  ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.meSettingsDownloads,
        builder: (context, _) => DownloadsPage(onBack: () => _back(context)),
      ),
      // Flutter's own page: every package's licence, the fonts' with them
      // (`main.dart`), in the app's theme and language.
      GoRoute(
        path: AppRoutes.meSettingsLicenses,
        builder: (_, _) => LicensePage(
          applicationName: 'app_name'.tr(),
          applicationVersion: sl<AppInfo>().version,
        ),
      ),
      // A lesson's preview link (N-8): the lesson's own screens open over it,
      // as a learner's would, and it holds the preview while they do.
      GoRoute(
        path: AppRoutes.lessonPreview,
        builder: (context, state) {
          final externalId = state.pathParameters['externalId']!;
          Future<void> signIn() {
            previewAfterSignIn = AppRoutes.lessonPreviewOf(externalId);
            return context.push(AppRoutes.signIn);
          }

          return BlocProvider(
            // Another account asks for it anew.
            key: ValueKey((externalId, session.status, session.userId)),
            create: (_) => sl<LessonPreviewCubit>(param1: externalId)..open(),
            child: LessonPreviewPage(
              onOpen: (preview) {
                previewAfterSignIn = null;
                unawaited(
                  context.push(
                    lessonPath(
                      id: preview.lesson.id,
                      kind: preview.kind,
                      kids: preview.kids,
                    ),
                  ),
                );
              },
              onSignIn: signIn,
              onOtherAccount: () async {
                // A guest is the phone's own account, and isn't left for it.
                if (session.status == SessionStatus.member) {
                  await _leaveAccount();
                }
                if (context.mounted) unawaited(signIn());
              },
              onLeave: () {
                previewAfterSignIn = null;
                context.go(AppRoutes.home);
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) {
          // Like the recovery link, the email is the one way in.
          final token = state.uri.queryParameters['token'] ?? '';
          return BlocProvider(
            key: ValueKey(token),
            create: (_) => sl<EmailLinkCubit>(param1: token)..verify(),
            child: EmailLinkPage(
              onContinue: () => context.go(AppRoutes.home),
              onNewLink: () => session.status == SessionStatus.member
                  ? context.go(
                      AppRoutes.home,
                      extra: const SendEmailLinkRequest(),
                    )
                  : context.go(AppRoutes.signIn),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.passwordChanged,
        redirect: (_, state) =>
            state.extra is PasswordChangedArgs ? null : AppRoutes.home,
        builder: (context, state) {
          final args = state.extra! as PasswordChangedArgs;
          return PasswordChangedPage(
            signedIn: args.signedIn,
            onContinue: () => args.signedIn
                ? context.go(AppRoutes.home)
                : context.push(AppRoutes.signIn, extra: args),
            onLeave: () => context.go(AppRoutes.home),
          );
        },
      ),
    ],
  );
}

/// A lesson's screens and a unit's test can't be captured (NFR-14); in a build
/// for trying the app they can, so a tester can send what they see.
bool _protects(LearningKind kind) =>
    AppConfig.isProd &&
    switch (kind) {
      LearningKind.lesson ||
      LearningKind.shadowing ||
      LearningKind.unitTest => true,
      _ => false,
    };

/// The last sign-in method kept for an email sign-in, which no badge marks.
const _byEmail = 'email';

/// The way on from a lesson's end: what it has to celebrate, then the
/// reminders' prompt, once ever
/// (design "Notifications" 06), then [then].
Future<void> _afterLessonEnd(
  BuildContext context, {
  required bool kids,
  required void Function() then,
}) async {
  // A second tap while the first waits would leave twice.
  if (_leavingLesson) return;
  _leavingLesson = true;
  try {
    // A child's lesson doesn't wait for the server's word of it, so it is asked
    // on the way out; a child has no streak to tell of.
    if (kids) sl<Celebrations>().lessonEnded(kids: true);
    final moments = await sl<Celebrations>().take();
    if (!context.mounted) return;
    if (moments.isNotEmpty) {
      await context.push<void>(AppRoutes.celebration, extra: moments);
      if (!context.mounted) return;
    }
    final storage = sl<SettingsStorageService>();
    if (!storage.notificationPromptShown) {
      await context.push<void>(AppRoutes.notificationPrompt, extra: kids);
      if (!context.mounted) return;
    }
  } finally {
    _leavingLesson = false;
  }
  then();
}

bool _leavingLesson = false;

/// A new account goes on to "preparing", or on the child path to the kids'
/// welcome that replaces it (S §4.5); either starts its session. `go`
/// leaves the sign-up screens behind for good.
void _accountCreated(
  BuildContext context,
  OnboardingPath path,
  AuthTokens? session, {
  String name = '',
}) => context.go(
  path.audience == TrackAudience.child
      ? AppRoutes.onboardingKidWelcome
      : AppRoutes.onboardingPreparing,
  extra: PreparingArgs(path: path, session: session, name: name),
);

/// Starts the session of [account], another account than the one in use.
/// A guest is asked first, as its progress never moves to an account that
/// exists (no merge, docs/api/auth.md; FR-A3-03): staying ends the account's
/// new session and goes home as the guest, and entering ends the guest's,
/// which the server then deletes at once rather than after its 90 days.
/// False when the guest stayed.
Future<bool> _enterAccount(BuildContext context, AuthTokens account) async {
  final session = sl<AppSessionController>();
  final same = account.userId != null && account.userId == session.userId;
  if (session.status != SessionStatus.guest || same) {
    await session.signIn(account);
    return true;
  }
  final guest = await sl<TokenStorage>().read();
  if (!context.mounted) return false;
  final choice = await showActionSheet(
    context,
    title: 'guest_leaves_title'.tr(),
    body: 'guest_leaves_body'.tr(),
    primaryLabel: 'guest_leaves_stay'.tr(),
    secondaryLabel: 'guest_leaves_go'.tr(),
    guide: MascotExpression.hopeful,
    primaryStays: true,
    destructiveSecondary: true,
  );
  final accounts = sl<AccountRepository>();
  if (choice != SheetAction.secondary) {
    unawaited(accounts.endSession(account.refreshToken));
    if (context.mounted) context.go(AppRoutes.home);
    return false;
  }
  // The guest's work is sent while its token still works, then it goes.
  await session.signIn(account);
  if (guest != null) unawaited(accounts.endSession(guest.refreshToken));
  return true;
}

/// Signed in by a code or Telegram's bot (N-33), [way] remembered for the
/// badge. As for Google: a new account, or one with no plan, took the
/// onboarding [path] and goes on to "preparing"; a guest's own account,
/// upgraded, keeps what the phone holds; any other goes home.
Future<void> _signedInWithoutPassword(
  BuildContext context,
  SocialSession account, {
  required String way,
  OnboardingPath? path,
  String name = '',
}) async {
  await sl<SettingsStorageService>().setLastSignInMethod(way);
  if (!context.mounted) return;
  final session = sl<AppSessionController>();
  if (account.keptGuest) {
    await session.upgrade(account.tokens);
  } else if (path != null && (account.isNewAccount || account.tookAnswers)) {
    return _accountCreated(context, path, account.tokens, name: name);
  } else if (!await _enterAccount(context, account.tokens)) {
    return;
  }
  // Pushed over home for a guest, which the guard leaves.
  if (context.mounted) context.go(AppRoutes.home);
}

/// The steps a track of its own kind asks, in onboarding and when another
/// track is joined.
Widget _childStep(BuildContext context, GoRouterState state) {
  final path = _pathOf(state);
  return BlocProvider(
    create: (_) => sl<ChildProfileCubit>(),
    child: ChildProfilePage(
      path: path,
      onContinue: (child) => _pushNextStep(
        context,
        OnboardingStep.childProfile,
        path.copyWith(childName: child.name.trim(), childAge: child.age),
      ),
      onBack: () => context.pop(),
    ),
  );
}

Widget _gradeStep(BuildContext context, GoRouterState state) {
  final path = _pathOf(state);
  return BlocProvider(
    create: (_) => sl<GradeCubit>(
      // Onboarding finds the school's track itself, unless the learner chose
      // one of several.
      param1: path.joining || path.asksTrack ? path.trackId : null,
    )..load(),
    child: GradePage(
      path: path,
      onContinue: (grade) => _pushNextStep(
        context,
        OnboardingStep.grade,
        path.copyWith(grade: grade),
      ),
      onBack: () => context.pop(),
    ),
  );
}

Widget _levelStep(BuildContext context, GoRouterState state) {
  final path = _pathOf(state);
  void next(TrackLevel? start) => _pushNextStep(
    context,
    OnboardingStep.level,
    path.copyWith(startLevel: start),
  );
  return BlocProvider(
    create: (_) => sl<LevelCubit>()..start(path.trackId),
    child: LevelPage(
      path: path,
      onStartFromBeginning: next,
      onTakeTest: () => _pushNextStep(
        context,
        OnboardingStep.level,
        path.copyWith(placementTest: true),
      ),
      onTestLater: next,
      onBack: () => context.pop(),
    ),
  );
}

/// Opens the step after [from] on the learner's path, if there is one,
/// handing the path on.
void _pushNextStep(
  BuildContext context,
  OnboardingStep from,
  OnboardingPath path,
) {
  final next = onboardingNextStep(from, path: path);
  if (path.joining) {
    unawaited(context.push(_joinRoute(next), extra: path));
    return;
  }
  if (next == null) return;
  // An account already signed in has no progress to save: its answers go
  // to it, and it carries on from there.
  if (next == OnboardingStep.saveProgress &&
      sl<AppSessionController>().hasSession) {
    return context.go(AppRoutes.onboardingFinishSetup, extra: path);
  }
  context.push(_onboardingRoute(next), extra: path);
}

/// «انضم»: the track's own questions, then the joining.
Future<void> _joinTrack(BuildContext context, LearningTrack track) {
  final path = OnboardingPath.joining(track);
  return context.push<void>(
    _joinRoute(onboardingStepsFor(path).firstOrNull),
    extra: path,
  );
}

/// With no question left, the joining itself.
String _joinRoute(OnboardingStep? step) => switch (step) {
  OnboardingStep.childProfile => AppRoutes.meJoinChild,
  OnboardingStep.grade => AppRoutes.meJoinGrade,
  OnboardingStep.level => AppRoutes.meJoinLevel,
  _ => AppRoutes.meJoin,
};

/// Signs the account out, as «تسجيل الخروج» does.
Future<void> _leaveAccount() async {
  final session = sl<AppSessionController>();
  await session.finishBeforeLeaving();
  await sl<AccountRepository>().logOut();
  await session.signOut();
}

/// Joining's pages are opened with the track's path alone.
String? _withoutJoining(BuildContext context, GoRouterState state) =>
    switch (state.extra) {
      OnboardingPath(joining: true) => null,
      _ => AppRoutes.home,
    };

/// The learner's path travels between steps as route `extra`; a step opened
/// without it (deep link, restored route) assumes the common adult path.
OnboardingPath _pathOf(GoRouterState state) => switch (state.extra) {
  final OnboardingPath path => path,
  _ => OnboardingPath.assumed,
};

String _onboardingRoute(OnboardingStep step) => switch (step) {
  OnboardingStep.language => AppRoutes.onboardingLanguage,
  OnboardingStep.audience => AppRoutes.onboardingAudience,
  OnboardingStep.track => AppRoutes.onboardingTrack,
  OnboardingStep.childProfile => AppRoutes.onboardingChildProfile,
  OnboardingStep.grade => AppRoutes.onboardingGrade,
  OnboardingStep.reason => AppRoutes.onboardingReason,
  OnboardingStep.goal => AppRoutes.onboardingGoal,
  OnboardingStep.challenge => AppRoutes.onboardingChallenge,
  OnboardingStep.level => AppRoutes.onboardingLevel,
  OnboardingStep.reminder => AppRoutes.onboardingReminder,
  OnboardingStep.saveProgress => AppRoutes.onboardingSaveProgress,
};

/// A legal page: the panel's own when it has one, else the app's.
Future<void> _openLegal(BuildContext context, {required bool privacy}) async {
  final links = switch (await sl<SettingsRepository>().getSupportLinks()) {
    Ok(:final value) => value,
    Err() => SupportLinks.none,
  };
  final page = privacy ? links.privacy : links.terms;
  if (page != null && await sl<ExternalLink>().open(page)) return;
  if (!context.mounted) return;
  await context.push<void>(
    privacy ? AppRoutes.legalPrivacy : AppRoutes.legalTerms,
  );
}

DownloadRequest _downloadOf(UnitPlan plan, UnitLesson lesson) =>
    DownloadRequest(
      lessonId: lesson.id,
      title: lesson.title,
      unitTitle: plan.title,
    );

/// «شارك التطبيق»: the store page, through the phone's own sheet.
Future<void> _shareApp(BuildContext context, Uri link, Rect origin) async {
  final shared = await sl<ShareSheet>().share(
    'settings_share_message'.tr(namedArgs: {'link': '$link'}),
    origin: origin,
  );
  if (shared || !context.mounted) return;
  showNoticeSnackBar(
    context,
    icon: AppIcon.infoCircle,
    text: 'settings_share_unavailable'.tr(),
    tone: context.colors.info,
  );
}

/// Support on WhatsApp: the panel's number, else the one the screen had.
Future<void> _openWhatsApp(String number) async {
  final support = switch (await sl<SettingsRepository>().getSupportLinks()) {
    Ok(value: SupportLinks(:final whatsapp?)) => whatsapp,
    _ => number,
  };
  await sl<ExternalLink>().open(
    Uri.https('wa.me', support.replaceAll(RegExp('[^0-9]'), '')),
  );
}

/// A message to support, in the phone's mail app.
Future<void> _openEmail(String address) =>
    sl<ExternalLink>().open(Uri(scheme: 'mailto', path: address));

/// A unit's page: the one the screen was opened from, else a new one in the
/// screen's place.
void _toUnit(BuildContext context, String unitId) {
  final location = AppRoutes.unitOf(unitId);
  final open = GoRouter.of(context).routerDelegate.currentConfiguration.matches;
  if (open.length > 1 && open[open.length - 2].matchedLocation == location) {
    context.pop();
  } else {
    context.pushReplacement(location);
  }
}

void _back(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(AppRoutes.home);

/// Telegram's screens to link a number or confirm a change: true once the
/// number was shared.
Future<bool?> _telegramFor(BuildContext context, TelegramAim aim) =>
    context.push<bool>(AppRoutes.meTelegram, extra: TelegramArgs(aim: aim));

/// Where a unit's lesson opens ([lessonPath]).
String _unitLessonPath(UnitLesson lesson, {required bool kids}) => lessonPath(
  id: lesson.id,
  kind: lesson.kind,
  scenarioId: lesson.scenarioId,
  kids: kids,
);

/// The «تعلّم» tab (S §6.1): home, under the tabs' bar or a child's one.
/// Its cubit, the email's and «أنا»'s (for the tracks sheet, started only
/// when it opens) live with the route; a dev page scenario ([restart])
/// starts it afresh. [pages] tells it when a lesson or a unit over it closes.
Widget _homeTab(
  GoRouterState state,
  RouteObserver<PageRoute<dynamic>> pages, {
  required HomeRestart? restart,
}) => KeyedSubtree(
  key: ObjectKey(restart),
  child: MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) {
          final home = sl<HomeCubit>();
          sl<PracticeDue>().follow(
            home.stream.map((s) => s.home == null ? null : s.badge),
          );
          return home..start();
        },
      ),
      BlocProvider(create: (_) => sl<VerifyEmailCubit>()..load()),
      BlocProvider(create: (_) => sl<MeCubit>()),
    ],
    child: VerifyEmailHost(
      sendLink: state.extra is SendEmailLinkRequest,
      child: Builder(
        builder: (context) {
          // Its cubit's key: the page stays when the bar becomes a child's.
          final page = HomePage(
            key: GlobalObjectKey(context.read<HomeCubit>()),
            pages: pages,
            openNextLesson: state.extra is OpenNextLesson ? state.extra : null,
            actions: HomeActions(
              openLesson: (lesson, {required kids}) =>
                  context.push<void>(_unitLessonPath(lesson, kids: kids)),
              openUnit: (unitId) =>
                  context.push<void>(AppRoutes.unitOf(unitId)),
              openReview: () {
                final home = context.read<HomeCubit>().state;
                // With concepts alone due, their list; the words' review else.
                final conceptsAlone = (home.home?.review?.wordsDue ?? 1) == 0;
                context.push<void>(switch ((home.kids, conceptsAlone)) {
                  (true, _) => AppRoutes.kidsReview,
                  (false, true) => AppRoutes.practiceConcepts,
                  (false, false) => AppRoutes.practiceReview,
                }, extra: true);
              },
              openPlacement: () =>
                  context.push<void>(AppRoutes.onboardingPlacement),
              openMe: () => context.go(AppRoutes.me),
              openLevelEnd: (end) => context.push<LevelEndChoice>(
                AppRoutes.levelComplete,
                extra: end,
              ),
              celebrateFreeze: (event, home) => context.push<void>(
                AppRoutes.celebration,
                extra: <Celebration>[
                  StreakFrozen(
                    days: event.streak,
                    left: event.freezesLeft ?? home.streak?.freezes ?? 0,
                    max: home.streak?.maxFreezes ?? 0,
                    week: home.week,
                  ),
                ],
              ),
              joinTrack: (track) => _joinTrack(context, track),
              openDev: AppConfig.isMock
                  ? () => context.push<void>(AppRoutes.foundation)
                  : null,
            ),
          );
          final shell = BlocSelector<HomeCubit, HomeState, bool>(
            selector: HomePage.isKids,
            builder: (context, kids) => kids
                ? KidTabShell(
                    current: KidTab.learn,
                    onSelect: (tab) => switch (tab) {
                      KidTab.learn => null,
                      KidTab.words => context.go(AppRoutes.kidsWords),
                      KidTab.me => context.go(AppRoutes.me),
                    },
                    child: page,
                  )
                : TabShell(
                    current: AppTab.learn,
                    due: sl<PracticeDue>(),
                    onSelect: (tab) => _openTab(context, tab),
                    child: page,
                  ),
          );
          // A newer version is offered once home has settled, never to a
          // child (design App Update 03).
          return BlocSelector<HomeCubit, HomeState, bool>(
            selector: _homeSettled,
            builder: (_, settled) => UpdateReminderHost(
              reminder: sl(),
              settled: settled,
              child: shell,
            ),
          );
        },
      ),
    ),
  ),
);

/// Home has its data and its opening and celebrations have played.
bool _homeSettled(HomeState state) =>
    state.home != null &&
    !HomePage.isKids(state) &&
    !state.openingDue &&
    state.moment == null &&
    !state.switching;

/// The tabs' bar.
void _openTab(BuildContext context, AppTab tab) => switch (tab) {
  AppTab.learn => context.go(AppRoutes.home),
  AppTab.practice => context.go(AppRoutes.practice),
  AppTab.talk => context.go(AppRoutes.talk),
  AppTab.me => context.go(AppRoutes.me),
};

/// Whether an account with no track joined is held in onboarding's steps
/// (ADR 23): not while it previews a lesson, as a panel account has no track.
/// The router runs its guard again as a preview opens and closes.
bool heldForSetup(bool needsSetup, {required LessonPreview? previewing}) =>
    needsSetup && previewing == null;
