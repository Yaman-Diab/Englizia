import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/celebrations/domain/repositories/told_medals.dart';

final class ToldMedalsImpl implements ToldMedals {
  const ToldMedalsImpl(this._settings);

  final SettingsStorageService _settings;

  @override
  Map<String, int>? get told => _settings.medalsTold;

  @override
  Future<void> keep(Map<String, int> told) async {
    try {
      await _settings.setMedalsTold(told);
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the told medals failed');
    }
  }
}
