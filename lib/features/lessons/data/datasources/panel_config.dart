import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';

/// What the panel sets in `system/config` that a screen's own answers don't
/// carry: the assistant's conversations' switch, which a level's map doesn't
/// follow, and how long before the day ends the streak is at risk.
final class PanelConfig {
  PanelConfig(this._client);

  final ApiClient _client;

  /// Asked once a run: a change in the panel arrives at the next open.
  Future<Map<String, Object?>?>? _config;

  /// Null when it can't be read, and asked again the next time: no screen
  /// waits on it or fails for it.
  Future<Map<String, Object?>?> _read() => _config ??= _fetch();

  Future<Map<String, Object?>?> _fetch() async {
    try {
      return asJsonMap(await _client.get(ApiEndpoints.systemConfig));
    } on Exception catch (error) {
      AppLogger.warning("The panel's settings couldn't be read: $error");
      _config = null;
      return null;
    }
  }

  /// `aiEnabled.conversation`; null when it isn't known.
  Future<bool?> conversationsOn() async =>
      (await _read())?.readMap('aiEnabled')?.readBool('conversation');

  /// `conversation.voice` (N-39): the server makes the characters' voices.
  /// False when it isn't known, as on a server without them.
  Future<bool> conversationVoices() async =>
      (await _read())?.readMap('conversation')?.readBool('voice') ?? false;

  /// `notifications.streakRisk.hoursBefore`; null when it isn't known.
  Future<int?> streakRiskHours() async => (await _read())
      ?.readMap('notifications')
      ?.readMap('streakRisk')
      ?.readInt('hoursBefore');
}
