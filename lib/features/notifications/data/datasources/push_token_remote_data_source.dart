import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';

abstract interface class PushTokenRemoteDataSource {
  /// Tells the server where to send this account's notifications on this
  /// phone. Sent again when the token changes or another account signs in.
  Future<void> register({required String token, required String deviceId});

  /// Takes the address back: nothing is sent to this phone any more.
  Future<void> remove({required String deviceId});
}

final class PushTokenRemoteDataSourceImpl implements PushTokenRemoteDataSource {
  const PushTokenRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<void> register({required String token, required String deviceId}) =>
      _client.put(ApiEndpoints.pushToken(deviceId), data: {'fcmToken': token});

  @override
  Future<void> remove({required String deviceId}) =>
      _client.delete(ApiEndpoints.pushToken(deviceId));
}

/// Mock mode (`env/mock.json`): kept, never sent.
final class PushTokenFakeDataSource implements PushTokenRemoteDataSource {
  String? registered;

  @override
  Future<void> register({
    required String token,
    required String deviceId,
  }) async => registered = token;

  @override
  Future<void> remove({required String deviceId}) async => registered = null;
}
