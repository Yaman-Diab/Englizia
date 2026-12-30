import 'package:englizia/core/audio/cloud_speech_consent.dart';
import 'package:englizia/core/audio/cloud_speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/learner_audience.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';

/// Whether this learner's tries go to the cloud now: `system/config`'s
/// `speechToText`, a full account
/// that isn't a trial, a grown learner, and their own yes (privacy policy
/// 3.4). The dev server says `cloud` since 2026-12-30; the others say
/// `device`, so the phone hears them all there.
final class CloudSpeechSettings implements CloudSpeechConsent {
  CloudSpeechSettings(
    ApiClient client,
    this._session,
    this._audience,
    this._storage, {
    SystemConfig? config,
  }) : _config = config ?? SystemConfig(client);

  final AppSessionController _session;
  final LearnerAudience _audience;
  final SettingsStorageService _storage;
  final SystemConfig _config;

  bool get _allowed =>
      _session.status == SessionStatus.member &&
      !_session.isTrial &&
      !_audience.kids.value;

  Future<CloudSpeech> read() async {
    if (!_allowed || _storage.cloudSpeechConsent != true) {
      return const CloudSpeech();
    }
    final config = await _read();
    final speech = config?.readMap('speechToText');
    final conversation = config?.readMap('conversation');
    return CloudSpeech(
      on: speech?.readString('mode') == 'cloud',
      fallbackToDevice: speech?.readBool('cloudFallbackToDevice') ?? true,
      conversations: conversation != null,
      live: conversation?.readBool('liveTranscription') ?? false,
    );
  }

  @override
  Future<bool> needed(SpeechTarget? target) async {
    if (target == null || target.kids || !_allowed) return false;
    if (_storage.cloudSpeechConsent != null) return false;
    final config = await _read();
    if (target.conversationId != null &&
        config?.readMap('conversation') == null) {
      return false;
    }
    return config?.readMap('speechToText')?.readString('mode') == 'cloud';
  }

  @override
  Future<void> answer({required bool yes}) =>
      _storage.setCloudSpeechConsent(on: yes);

  Future<Map<String, Object?>?> _read() async {
    try {
      return await _config.read();
    } on Exception catch (error) {
      AppLogger.warning('Speech settings could not be read: $error');
      return null;
    }
  }
}
