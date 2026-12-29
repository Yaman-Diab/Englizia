import 'package:englizia/core/audio/cloud_speech_listener.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/learner_audience.dart';

/// Whether this learner's tries go to the cloud now: `system/config`'s
/// `speechToText` (read once a run, again after a failure), a full account
/// that isn't a trial, and a grown learner. Every server says `device` today
/// (the backend's decision, 2026-12-08), so the phone hears them all.
final class CloudSpeechSettings {
  CloudSpeechSettings(this._client, this._session, this._audience);

  final ApiClient _client;
  final AppSessionController _session;
  final LearnerAudience _audience;
  Future<Map<String, Object?>?>? _config;

  Future<CloudSpeech> read() async {
    if (_session.status != SessionStatus.member ||
        _session.isTrial ||
        _audience.kids.value) {
      return const CloudSpeech();
    }
    final speech = (await (_config ??= _fetch()))?.readMap('speechToText');
    return CloudSpeech(
      on: speech?.readString('mode') == 'cloud',
      fallbackToDevice: speech?.readBool('cloudFallbackToDevice') ?? true,
    );
  }

  Future<Map<String, Object?>?> _fetch() async {
    try {
      return asJsonMap(await _client.get(ApiEndpoints.systemConfig));
    } on Exception catch (error) {
      AppLogger.warning('Speech settings could not be read: $error');
      _config = null;
      return null;
    }
  }
}
