import 'package:englizia/features/lessons/data/datasources/content_report_remote_data_source.dart';

/// The server's side of «أبلغ عن مشكلة»: what it was sent, in order, and what
/// it throws at the next ones.
class FakeReportsRemote implements ContentReportRemoteDataSource {
  final sent = <Map<String, Object?>>[];
  var tries = 0;
  Exception? refuses;

  @override
  Future<void> send(Map<String, Object?> request) async {
    tries++;
    if (refuses case final error?) throw error;
    sent.add(request);
  }
}
