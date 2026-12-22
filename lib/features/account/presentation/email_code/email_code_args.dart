import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:equatable/equatable.dart';

/// What «أدخل الرمز» is opened with: the code just sent to [email], and
/// for a new account its [name] and onboarding's [answers] (none from
/// sign-in, nor for a guest, whose answers the server has).
final class EmailCodeArgs extends Equatable {
  const EmailCodeArgs({
    required this.email,
    required this.sent,
    this.name,
    this.answers,
  });

  final String email;
  final EmailCodeSent sent;
  final String? name;
  final OnboardingPath? answers;

  @override
  List<Object?> get props => [email, sent, name, answers];
}
