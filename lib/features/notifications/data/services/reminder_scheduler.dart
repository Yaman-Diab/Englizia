import 'dart:async';

import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/notifications/domain/services/reminder_plan.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:flutter/foundation.dart';

/// Keeps the phone's reminders as [ReminderPlan] says: made again on every
/// open, when the server says the learner's day has moved, and when the
/// settings or the language change. An account that leaves takes its own
/// with it; a trial account has none (the backend's R528).
final class ReminderScheduler {
  ReminderScheduler(
    this._notifications,
    this._profiles,
    this._settings,
    this._session,
    this._day,
    this._language, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final LocalNotifications _notifications;
  final ProfileRepository _profiles;
  final SettingsRepository _settings;
  final AppSessionController _session;
  final LearnerDay _day;
  final CurrentLanguage _language;
  final DateTime Function() _now;

  static const _kinds = {PushKind.dailyGoal, PushKind.streak};

  /// Read once for an account, then followed as the settings save them.
  Preferences? _preferences;
  String? _account;

  /// The goal as last heard: the day's, which is a child's own in a kids'
  /// track, or one just chosen, until the server's next word of the day.
  int? _goalMinutes;

  List<PlannedReminder>? _goal;
  List<PlannedReminder>? _streak;

  var _started = false;
  var _again = false;
  Future<void>? _running;

  void start() {
    if (_started) return;
    _started = true;
    _session.addListener(_onChange);
    _day.addListener(_onDay);
    _onDay();
  }

  void dispose() {
    _session.removeListener(_onChange);
    _day.removeListener(_onDay);
  }

  void _onChange() => unawaited(sync());

  void _onDay() {
    _goalMinutes = _day.today?.goalMinutes ?? _goalMinutes;
    _onChange();
  }

  /// The learner's preferences as just saved on the server.
  void preferencesSaved(Preferences preferences) {
    if (preferences.dailyGoalMinutes != _preferences?.dailyGoalMinutes) {
      _goalMinutes = preferences.dailyGoalMinutes;
    }
    _preferences = preferences;
    _account = _session.userId;
    _onChange();
  }

  /// One at a time; asked for while it runs, it runs once more after.
  Future<void> sync() {
    if (!_started) return Future.value();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _untilSettled().whenComplete(() => _running = null);
  }

  Future<void> _untilSettled() async {
    do {
      _again = false;
      try {
        await _sync();
      } catch (error, stackTrace) {
        AppLogger.error(error, stackTrace, 'Planning the reminders failed');
      }
    } while (_again);
  }

  Future<void> _sync() async {
    if (_session.status == SessionStatus.unknown) return;
    if (!_session.hasSession || _session.isTrial) {
      _forget();
      return _clear();
    }
    final account = _session.userId;
    if (_account != account) _forget();
    _account = account;
    final preferences = _preferences ?? await _ask();
    // Not known now, what is scheduled stands.
    if (preferences == null || _session.userId != account) return;
    _preferences ??= preferences;
    if (!preferences.notifications) return _clear();
    final rules = switch (await _settings.getReminderRules()) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (rules == null || _session.userId != account) return;

    final english = _language.code == 'en';
    final now = _now();
    final today = _day.today;
    final goal = ReminderPlan.goal(
      rules: rules,
      hour: preferences.reminderHour,
      minute: preferences.reminderMinute,
      goalMinutes: _goalMinutes ?? preferences.dailyGoalMinutes,
      today: today,
      english: english,
      now: now,
    );
    if (!listEquals(goal, _goal)) {
      await _notifications.replace({PushKind.dailyGoal}, goal);
      _goal = goal;
    }
    // Before the server's word of the day, the one scheduled stands.
    if (today == null) return;
    final streak = ReminderPlan.streak(
      rules: rules,
      today: today,
      current: _day.streak?.readInt('current') ?? 0,
      english: english,
      now: now,
    );
    if (!listEquals(streak, _streak)) {
      await _notifications.replace({PushKind.streak}, streak);
      _streak = streak;
    }
  }

  Future<Preferences?> _ask() async =>
      switch (await _profiles.getPreferences()) {
        Ok(:final value) => value,
        Err() => null,
      };

  Future<void> _clear() async {
    if ((_goal?.isEmpty ?? false) && (_streak?.isEmpty ?? false)) return;
    await _notifications.replace(_kinds, const []);
    _goal = const [];
    _streak = const [];
  }

  void _forget() {
    _preferences = null;
    _account = null;
    _goalMinutes = _day.today?.goalMinutes;
  }
}
