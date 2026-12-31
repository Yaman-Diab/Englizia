import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:englizia/features/settings/domain/entities/reminder_rules.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';
import 'package:englizia/features/settings/domain/entities/version_policy.dart';

abstract interface class SettingsRepository {
  /// The effective settings. Read once per app session and kept: a change
  /// in the control panel arrives at the next open (server doc §17.1).
  Future<Result<EffectiveSettings>> getSettings();

  /// This phone's versions from the same settings, else the last ones kept
  /// on the phone (an open without a connection); an error when neither.
  /// [keptOnly] reads the kept ones without asking the server.
  Future<Result<VersionPolicy>> getVersionPolicy({bool keptOnly = false});

  /// Support's number and the legal pages, from the same settings as the
  /// versions, fetched once a session.
  Future<Result<SupportLinks>> getSupportLinks();

  /// The reminders the phone schedules, as the panel words them, from the
  /// same settings.
  Future<Result<ReminderRules>> getReminderRules();

  /// How long a downloaded lesson opens with no connection before the server
  /// must be asked again, from the same settings.
  Future<Result<Duration>> getDownloadPeriod();

  /// How many days a deleted account can still come back, from the same
  /// settings.
  Future<Result<int>> getDeletionDays();

  /// The ways into an account the panel has on, from the same settings;
  /// [fresh] asks the server again, after it refused a way as off.
  Future<Result<SignInWays>> getSignInWays({bool fresh = false});
}
