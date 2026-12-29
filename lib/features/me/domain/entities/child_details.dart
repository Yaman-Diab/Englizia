import 'package:equatable/equatable.dart';

/// A kids' track's child, as onboarding or «انضم» took them: the parent
/// corrects the name and age at any time (FR-A2-06, the backend's N-26).
final class ChildDetails extends Equatable {
  const ChildDetails({required this.trackId, this.name = '', this.age});

  /// The kids' track the child learns in; the server names the enrollment
  /// by it.
  final String trackId;
  final String name;

  /// 5 to 9; null when the track became a kids' one after joining.
  final int? age;

  @override
  List<Object?> get props => [trackId, name, age];
}
