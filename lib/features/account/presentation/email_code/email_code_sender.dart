import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';

/// Why an email can't take a code, said under its field.
enum EmailRefusal {
  /// Not an address.
  invalid,

  /// Its domain takes no mail.
  unreachable,

  /// Today's codes for it are used.
  dailyLimit;

  /// The refusal [failure] names, if it is one of the email's.
  static EmailRefusal? of(Failure failure) => switch (failure) {
    RateLimitFailure(code: ApiErrorCodes.codeDailyLimit) => dailyLimit,
    ValidationFailure(code: ApiErrorCodes.emailDomainInvalid) => unreachable,
    ValidationFailure(:final fieldCodes, :final fieldErrors)
        when fieldCodes.containsKey('email') ||
            fieldErrors.containsKey('email') =>
      invalid,
    _ => null,
  };

  // ASSUMPTION(design): the words for an address mail can't reach, and
  // today's codes under the email field (STATUS D-153).
  String get message => switch (this) {
    invalid => 'account_email_invalid'.tr(),
    unreachable => 'account_email_unreachable'.tr(),
    dailyLimit => 'email_code_daily_limit'.tr(),
  };
}

/// Sends a code to an email: to sign in, for a screen that then opens «أدخل
/// الرمز», or [toConfirm] a change to the account signed in. Asked again
/// too soon, it hands on the code already sent, which the email holds: its
/// end as this sender had it, else the note's fifteen minutes.
final class EmailCodeSender {
  EmailCodeSender(
    this._accounts, {
    DateTime Function()? now,
    this.toConfirm = false,
  }) : _now = now ?? DateTime.now;

  final AccountRepository _accounts;
  final bool toConfirm;
  final DateTime Function() _now;
  final _sent = <String, EmailCodeSent>{};

  // ASSUMPTION(api): the note N-33's fifteen minutes; only for a code this
  // sender didn't send, when the server refuses another too soon.
  static const codeLife = Duration(minutes: 15);

  /// When the server asks to wait for a new code but doesn't say how long.
  static const defaultWait = Duration(minutes: 1);

  Future<Result<EmailCodeSent>> send(String email) async {
    final result = toConfirm
        ? await _accounts.sendConfirmCode(email)
        : await _accounts.sendEmailCode(email);
    final now = _now();
    final sent = switch (result) {
      Ok(:final value) => value,
      Err(
        failure: RateLimitFailure(
          code: ApiErrorCodes.resendTooSoon,
          :final retryAfter,
        ),
      ) =>
        EmailCodeSent(
          resendAt: now.add(retryAfter ?? defaultWait),
          expiresAt: _sent[email]?.expiresAt ?? now.add(codeLife),
        ),
      Err() => null,
    };
    if (sent == null) return result;
    _sent[email] = sent;
    return Ok(sent);
  }
}
