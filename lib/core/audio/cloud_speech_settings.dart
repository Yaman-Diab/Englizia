import 'package:englizia/core/audio/cloud_speech_consent.dart';
import 'package:englizia/core/audio/cloud_speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/learner_audience.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';

/// Whether this learner's tries go to the cloud now: `system/config`'s
/// `speechToText` (read once a run, again after a failure), a full account
/// that isn't a trial, a grown learner, and their own yes (privacy policy
/// 3.4). Every server says `device` today (the backend's decision,
/// 2026-12-08), so the phone hears them all.
final class CloudSpeechSettings implements CloudSpeechConsent {
  CloudSpeechSettings(
    this._client,
    this._session,
    this._audience,
    this._storage,
  );

  final ApiClient _client;
  final AppSessionController _session;
  final LearnerAudience _audience;
  final SettingsStorageService _storage;
  Future<Map<String, Object?>?>? _config;

  bool get _allowed =>
      _session.status == SessionStatus.member &&
      !_session.isTrial &&
      !_audience.kids.value;

  Future<Map<String, Object?>?> _speech() async =>
      (await (_config ??= _fetch()))?.readMap('speechToText');

  Future<CloudSpeech> read() async {
    if (!_allowed || _storage.cloudSpeechConsent != true) {
      return const CloudSpeech();
    }
    final speech = await _speech();
    return CloudSpeech(
      on: speech?.readString('mode') == 'cloud',
      fallbackToDevice: speech?.readBool('cloudFallbackToDevice') ?? true,
    );
  }

  @override
  Future<bool> needed(SpeechTarget? target) async {
    if (target == null || target.kids || !_allowed) return false;
    if (_storage.cloudSpeechConsent != null) return false;
    return (await _speech())?.readString('mode') == 'cloud';
  }

  @override
  Future<void> answer({required bool yes}) =>
      _storage.setCloudSpeechConsent(on: yes);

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
