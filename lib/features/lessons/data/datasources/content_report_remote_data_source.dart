import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';

abstract interface class ContentReportRemoteDataSource {
  /// [request] from `contentReportToJson`. Sent twice, it is kept once.
  Future<void> send(Map<String, Object?> request);
}

final class ContentReportRemoteDataSourceImpl
    implements ContentReportRemoteDataSource {
  const ContentReportRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<void> send(Map<String, Object?> request) =>
      _client.post(ApiEndpoints.contentReports, data: request);
}

/// Mock mode (`env/mock.json`): takes every report, and keeps none (D-005).
final class ContentReportFakeDataSource
    implements ContentReportRemoteDataSource {
  const ContentReportFakeDataSource({
    this.latency = const Duration(milliseconds: 400),
  });

  final Duration latency;

  @override
  Future<void> send(Map<String, Object?> request) =>
      Future<void>.delayed(latency);
}
