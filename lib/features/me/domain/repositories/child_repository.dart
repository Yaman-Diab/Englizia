import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/me/domain/entities/child_details.dart';

abstract interface class ChildRepository {
  /// The child of the account's kids' track (the active one first); null
  /// when the account has none.
  Future<Result<ChildDetails?>> getChild();

  /// Saves [child]'s name and age; the level and progress stay.
  Future<Result<void>> saveChild(ChildDetails child);
}
