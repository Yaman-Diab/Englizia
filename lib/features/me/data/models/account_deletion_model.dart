import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/data/models/account_ways_model.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';

/// `POST /api/v1/app/me/deletion` (docs/api/me.md): its request and its
/// answer. The ways to confirm it are the account's (`AccountWaysModel`).
abstract final class AccountDeletionModel {
  /// `DeleteAccountRequest`: one way, or an empty body for a guest.
  static Map<String, Object?> request(AccountProof proof) =>
      AccountProofModel.toJson(proof);

  /// `AccountDeletionDto`: `deletesAt` is null for a guest, deleted at once.
  static AccountDeletion fromJson(Map<String, Object?> json) =>
      AccountDeletion(deletesAt: json.readDateTime('deletesAt'));
}
