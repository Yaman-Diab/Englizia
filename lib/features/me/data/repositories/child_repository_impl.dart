import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/me/domain/entities/child_details.dart';
import 'package:englizia/features/me/domain/repositories/child_repository.dart';
import 'package:englizia/features/tracks/data/datasources/enrollments_reader.dart';

/// `GET /app/enrollments` for the child, `PUT /app/enrollments/{trackId}/child`
/// to correct them (docs/api-contract.md §5.12 (13)).
final class ChildRepositoryImpl implements ChildRepository {
  ChildRepositoryImpl(this._client) : _enrollments = EnrollmentsReader(_client);

  final ApiClient _client;
  final EnrollmentsReader _enrollments;

  @override
  Future<Result<ChildDetails?>> getChild() =>
      guard(() async => childOf(await _enrollments.all()));

  @override
  Future<Result<void>> saveChild(ChildDetails child) => guard(
    () => _client.put(
      ApiEndpoints.enrollmentChild(child.trackId),
      data: {'name': child.name.trim(), 'age': child.age},
    ),
  );

  /// The active enrollment when it is a kids' track, else the first that is.
  static ChildDetails? childOf(List<Map<String, Object?>> enrollments) {
    bool kids(Map<String, Object?> enrollment) =>
        (enrollment.readMap('track')?.readBool('kidsMode') ?? false) ||
        enrollment.readMap('child') != null;
    final kidsOnes = enrollments.where(kids).toList();
    final chosen = EnrollmentsReader.activeOf(kidsOnes);
    if (chosen == null) return null;
    final trackId =
        chosen.readString('trackId') ??
        chosen.readMap('track')?.readString('id');
    if (trackId == null) return null;
    final child = chosen.readMap('child');
    return ChildDetails(
      trackId: trackId,
      name: child?.readString('name') ?? '',
      age: child?.readInt('age'),
    );
  }
}

/// Mock mode: the kids' mock account's child, kept in memory.
final class ChildMemoryRepository implements ChildRepository {
  ChildMemoryRepository({ChildDetails? child, this.load}) : _child = child;

  ChildDetails? _child;

  /// The mock's child, read once when nothing was given.
  final Future<ChildDetails?> Function()? load;
  var _loaded = false;

  @override
  Future<Result<ChildDetails?>> getChild() async {
    if (!_loaded && _child == null && load != null) _child = await load!();
    _loaded = true;
    return Ok(_child);
  }

  @override
  Future<Result<void>> saveChild(ChildDetails child) async {
    _child = child;
    return const Ok(null);
  }
}
