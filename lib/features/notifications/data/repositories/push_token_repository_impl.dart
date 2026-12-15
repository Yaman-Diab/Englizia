import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/notifications/data/datasources/push_token_remote_data_source.dart';
import 'package:englizia/features/notifications/domain/repositories/push_token_repository.dart';

final class PushTokenRepositoryImpl implements PushTokenRepository {
  const PushTokenRepositoryImpl(this._remote, {required this.deviceId});

  final PushTokenRemoteDataSource _remote;

  /// The id the server gave this phone with its session.
  final String? Function() deviceId;

  @override
  Future<Result<void>> register(String token) => guard(() async {
    final id = _device;
    try {
      await _remote.register(token: token, deviceId: id);
    } on ApiException catch (error) {
      // Another account was saving the same address at that moment: the
      // server asks for it again.
      if (error.code != ApiErrorCodes.contentDuplicate) rethrow;
      await _remote.register(token: token, deviceId: id);
    }
  });

  @override
  Future<Result<void>> unregister() =>
      guard(() => _remote.remove(deviceId: _device));

  String get _device =>
      deviceId() ?? (throw const FormatException('A session without a device'));
}
