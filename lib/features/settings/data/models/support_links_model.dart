import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/settings/data/models/version_policy_model.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';

/// `supportWhatsapp`, `supportEmail`, `privacyUrl` and `termsUrl` of
/// `SystemConfigDto` (docs/api/openapi.json); a page that isn't `https` and
/// an email that isn't an address are left out.
final class SupportLinksModel {
  const SupportLinksModel._();

  static SupportLinks fromJson(Map<String, Object?> json) => SupportLinks(
    whatsapp: json.readString('supportWhatsapp'),
    email: _address(json.readString('supportEmail')),
    privacy: VersionPolicyModel.webPage(json.readString('privacyUrl')),
    terms: VersionPolicyModel.webPage(json.readString('termsUrl')),
  );

  /// What a mail app can be opened with: one address, nothing else.
  static String? _address(String? text) {
    final address = text?.trim() ?? '';
    return RegExp(r'^[^\s@?&]+@[^\s@?&]+$').hasMatch(address) ? address : null;
  }
}
