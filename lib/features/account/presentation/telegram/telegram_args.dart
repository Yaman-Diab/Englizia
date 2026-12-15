import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:equatable/equatable.dart';

/// What Telegram's screens are opened with: for a new account, onboarding's
/// [answers] (none from sign-in).
final class TelegramArgs extends Equatable {
  const TelegramArgs({this.answers});

  final OnboardingPath? answers;

  @override
  List<Object?> get props => [answers];
}
