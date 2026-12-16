import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';

/// A screen's failed state may be reached with no failure named (a state
/// built by hand, a path nobody foresaw). It still has to say something:
/// forcing the failure there stops the whole screen with a red error.
extension MaybeFailureL10n on Failure? {
  String get messageOrUnknown =>
      (this ?? const UnknownFailure()).localizedMessage;
}

/// User-facing text for a [Failure]. Every failure type has a translated
/// message, so raw backend text never reaches the screen.
extension FailureL10n on Failure {
  // ASSUMPTION(design): the texts for a disabled account, an email or a
  // Google account that can't be joined, and a provider failing are not in
  // the designs (STATUS D-112); nor a way the panel turned off (D-153), nor
  // a ways-in change refused (D-155).
  String get localizedMessage => switch (this) {
    NetworkFailure() => 'error_network'.tr(),
    StorageFailure() => 'error_storage'.tr(),
    UnauthorizedFailure() => 'error_unauthorized'.tr(),
    ForbiddenFailure(code: ApiErrorCodes.accountDisabled) =>
      'error_account_disabled'.tr(),
    ForbiddenFailure(code: ApiErrorCodes.deletionNotAllowed) =>
      'error_deletion_not_allowed'.tr(),
    ForbiddenFailure(code: ApiErrorCodes.accountNotAllowed) =>
      'error_account_not_allowed'.tr(),
    ForbiddenFailure() => 'error_forbidden'.tr(),
    NotFoundFailure() => 'error_not_found'.tr(),
    ConflictFailure(code: ApiErrorCodes.emailTaken) => 'error_email_taken'.tr(),
    ConflictFailure(code: ApiErrorCodes.externalLoginConflict) =>
      'error_login_conflict'.tr(),
    ConflictFailure(code: ApiErrorCodes.passwordExists) =>
      'error_password_exists'.tr(),
    ConflictFailure() => 'error_conflict'.tr(),
    LinkExpiredFailure() => 'error_link_expired'.tr(),
    ValidationFailure(code: ApiErrorCodes.reauthInvalid) =>
      'error_reauth_invalid'.tr(),
    ValidationFailure(code: ApiErrorCodes.reauthRequired) =>
      'error_reauth_required'.tr(),
    ValidationFailure(code: ApiErrorCodes.signInMethodOff) =>
      'error_sign_in_method_off'.tr(),
    ValidationFailure(code: ApiErrorCodes.lastSignInMethod) =>
      'error_last_sign_in_method'.tr(),
    ValidationFailure(code: ApiErrorCodes.noEmail) => 'error_no_email'.tr(),
    ValidationFailure() => 'error_validation'.tr(),
    RateLimitFailure() => 'error_rate_limit'.tr(),
    ServerFailure() => 'error_server'.tr(),
    ProviderFailure() => 'error_provider'.tr(),
    UnknownFailure() => 'error_unknown'.tr(),
  };
}
