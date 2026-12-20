import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/settings/domain/entities/reminder_rules.dart';

/// `system/config`'s `notifications` (`goalReminder`, `streakRisk`,
/// `quietHours`).
abstract final class ReminderRulesModel {
  static ReminderRules fromJson(Map<String, Object?> config) {
    final json = config.readMap('notifications');
    final streak = json?.readMap('streakRisk');
    final hours = streak?.readInt('hoursBefore');
    return ReminderRules(
      goal: _words(json?.readMap('goalReminder')),
      streak: hours == null ? null : _words(streak),
      streakHoursBefore: hours ?? 0,
      quiet: _quiet(json?.readMap('quietHours')),
    );
  }

  /// The Arabic texts' places, by the English ones' names.
  static const _places = {
    // الدقائق
    '\u0627\u0644\u062f\u0642\u0627\u0626\u0642': 'minutes',
    // الساعات
    '\u0627\u0644\u0633\u0627\u0639\u0627\u062a': 'hours',
    // الأيام
    '\u0627\u0644\u0623\u064a\u0627\u0645': 'days',
  };

  static String? _arabic(String? text) => text == null
      ? null
      : _places.entries.fold<String>(
          text,
          (said, place) =>
              said.replaceAll('{${place.key}}', '{${place.value}}'),
        );

  static bool _on(Map<String, Object?>? json) =>
      json?.readBool('enabled') ?? false;

  static ReminderWords? _words(Map<String, Object?>? json) {
    final titleAr = _arabic(json?.readString('titleAr'));
    final bodyAr = _arabic(json?.readString('bodyAr'));
    if (!_on(json) || titleAr == null || bodyAr == null) return null;
    return ReminderWords(
      titleAr: titleAr,
      bodyAr: bodyAr,
      titleEn: json?.readString('titleEn') ?? titleAr,
      bodyEn: json?.readString('bodyEn') ?? bodyAr,
    );
  }

  static QuietHours? _quiet(Map<String, Object?>? json) {
    final from = _minute(json?.readString('from'));
    final to = _minute(json?.readString('to'));
    if (!_on(json) || from == null || to == null) return null;
    return QuietHours(from: from, to: to);
  }

  /// "22:00:00" as minutes from midnight.
  static int? _minute(String? time) {
    final parts = time?.split(':');
    if (parts == null || parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    return hour == null || minute == null
        ? null
        : hour * Duration.minutesPerHour + minute;
  }
}
