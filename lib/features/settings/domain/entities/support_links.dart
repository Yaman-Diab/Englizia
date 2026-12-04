import 'package:equatable/equatable.dart';

/// Support's WhatsApp number and email, and the legal pages, set in the
/// control panel (`system/config`). Each is null until the panel has one.
final class SupportLinks extends Equatable {
  const SupportLinks({this.whatsapp, this.email, this.privacy, this.terms});

  static const none = SupportLinks();

  final String? whatsapp;
  final String? email;
  final Uri? privacy;
  final Uri? terms;

  @override
  List<Object?> get props => [whatsapp, email, privacy, terms];
}
