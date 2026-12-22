import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/device_platform.dart';
import 'package:englizia/core/session/phone_time_zone.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/account/data/datasources/account_remote_data_source.dart';
import 'package:englizia/features/account/data/datasources/google_identity_source.dart';
import 'package:englizia/features/account/data/repositories/account_repository_impl.dart';
import 'package:englizia/features/account/domain/entities/password_link.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/account/cubit/account_cubit.dart';
import 'package:englizia/features/account/presentation/check_email/cubit/check_email_cubit.dart';
import 'package:englizia/features/account/presentation/email_code/cubit/email_code_cubit.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_args.dart';
import 'package:englizia/features/account/presentation/forgot_password/cubit/forgot_password_cubit.dart';
import 'package:englizia/features/account/presentation/new_password/cubit/new_password_cubit.dart';
import 'package:englizia/features/account/presentation/sign_in/cubit/sign_in_cubit.dart';
import 'package:englizia/features/account/presentation/sign_up/cubit/sign_up_cubit.dart';
import 'package:englizia/features/account/presentation/suspended/cubit/suspended_cubit.dart';
import 'package:englizia/features/account/presentation/telegram/cubit/telegram_cubit.dart';
import 'package:englizia/features/account/presentation/telegram/telegram_args.dart';
import 'package:englizia/features/account/presentation/trial_code/cubit/trial_code_cubit.dart';
import 'package:englizia/features/account/presentation/verify_email/cubit/email_link_cubit.dart';
import 'package:englizia/features/account/presentation/verify_email/cubit/verify_email_cubit.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:google_sign_in/google_sign_in.dart';

void registerAccountDependencies(GetIt sl) {
  sl
    ..registerLazySingleton<AccountRemoteDataSource>(
      () => AppConfig.isMock
          ? AccountFakeDataSource(rootBundle)
          : AccountRemoteDataSourceImpl(sl()),
    )
    ..registerLazySingleton<GoogleIdentitySource>(
      () => AppConfig.isMock
          ? const GoogleIdentityFake()
          : GoogleIdentitySourceImpl(
              GoogleSignIn.instance,
              serverClientId: AppConfig.googleServerClientId,
              clientId:
                  defaultTargetPlatform == TargetPlatform.iOS &&
                      AppConfig.googleIosClientId.isNotEmpty
                  ? AppConfig.googleIosClientId
                  : null,
            ),
    )
    ..registerFactoryParam<SignUpCubit, bool, OnboardingPath?>(
      (upgradesGuest, answers) => SignUpCubit(
        sl(),
        sl(),
        upgradesGuest: upgradesGuest,
        answers: answers,
      ),
    )
    ..registerFactory(() => AccountCubit(sl(), sl()))
    ..registerFactory(() {
      final suspension = sl<AccountSuspension>();
      return SuspendedCubit(
        sl<SettingsRepository>(),
        // Only a guest is still signed in to ask with: any request of the
        // account's own tells whether the server lets it in again.
        askAgain: suspension.raised
            ? () => suspension.askAgain(
                () async => await sl<AccountRepository>().getEmail() is Ok,
              )
            : null,
      );
    })
    ..registerFactoryParam<ForgotPasswordCubit, String, void>(
      (email, _) => ForgotPasswordCubit(sl(), email: email),
    )
    ..registerFactoryParam<NewPasswordCubit, PasswordLink, void>(
      (link, _) => NewPasswordCubit(sl(), link: link),
    )
    ..registerFactory(
      () => VerifyEmailCubit(
        sl(),
        sl(),
        sl(),
        isMember: () =>
            sl<AppSessionController>().status == SessionStatus.member,
      ),
    )
    ..registerFactoryParam<EmailLinkCubit, String, void>(
      (token, _) => EmailLinkCubit(sl(), token: token),
    )
    ..registerFactoryParam<CheckEmailCubit, String, void>(
      (email, _) => CheckEmailCubit(sl(), sl(), email: email),
    )
    ..registerFactoryParam<TrialCodeCubit, String, void>(
      (defaultName, _) => TrialCodeCubit(sl(), defaultName: defaultName),
    )
    ..registerFactoryParam<SignInCubit, String, bool>(
      (email, preferPassword) =>
          SignInCubit(sl(), sl(), email: email, preferPassword: preferPassword),
    )
    ..registerFactoryParam<EmailCodeCubit, EmailCodeArgs, void>(
      (args, _) => EmailCodeCubit(sl(), args),
    )
    ..registerFactoryParam<TelegramCubit, TelegramArgs, void>(
      (args, _) => TelegramCubit(sl(), args),
    )
    ..registerLazySingleton<AccountRepository>(
      () => AccountRepositoryImpl(
        sl(),
        tokens: sl(),
        // The app's language for a new account's onboarding answers.
        language: () => sl<CurrentLanguage>().code,
        timeZone: const PlatformPhoneTimeZone(),
        savedDeviceId: () => sl<SettingsStorageService>().deviceId,
        saveDeviceId: sl<SettingsStorageService>().setDeviceId,
        devicePlatform: devicePlatform(),
        google: sl(),
        defaultGoal: () async =>
            switch (await sl<SettingsRepository>().getSettings()) {
              Ok(:final value) => value.dailyGoal.defaultMinutes,
              Err() => null,
            },
      ),
    );
}
