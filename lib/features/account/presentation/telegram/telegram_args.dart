import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:equatable/equatable.dart';

/// What Telegram's screens are opened with: what the request is for, and
/// for a new account, onboarding's [answers] (none from sign-in).
final class TelegramArgs extends Equatable {
  const TelegramArgs({this.answers, this.aim = TelegramAim.account});

  final OnboardingPath? answers;
  final TelegramAim aim;

  @override
  List<Object?> get props => [answers, aim];
}
