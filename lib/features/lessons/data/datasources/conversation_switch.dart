import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';

/// The panel's own switch of the assistant's conversations
/// (`system/config`'s `aiEnabled.conversation`), which a level's map doesn't
/// follow.
final class ConversationSwitch {
  ConversationSwitch(this._client);

  final ApiClient _client;

  /// Asked once a run: a change in the panel arrives at the next open.
  bool? _on;

  /// Null when it isn't known, and it is asked again the next time: no
  /// screen waits on it or fails for it.
  Future<bool?> read() async {
    if (_on case final known?) return known;
    try {
      final config = asJsonMap(await _client.get(ApiEndpoints.systemConfig));
      return _on = config.readMap('aiEnabled')?.readBool('conversation');
    } on Exception catch (error) {
      AppLogger.warning('The conversations came without their switch: $error');
      return null;
    }
  }
}
