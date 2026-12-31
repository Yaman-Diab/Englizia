import 'dart:convert';
import 'dart:math';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-sensitive preferences only. Tokens and personal data never go here.
final class SettingsStorageService {
  SettingsStorageService(this._prefs);

  static const _themeModeKey = 'settings.theme_mode';
  static const _hasLaunchedKey = 'app.has_launched';
  static const _accountDataOwnerKey = 'app.account_data_owner';
  static const _installationIdKey = 'app.installation_id';
  static const _lastSignInKey = 'account.last_sign_in';
  static const _deviceIdKey = 'account.device_id';
  static const _placementStatusKey = 'account.placement_status';
  static const _placementProgressKey = 'account.placement_progress';
  static const _emailReminderKey = 'account.email_reminder_hidden_until';
  static const _lessonProgressKey = 'account.lesson_progress';
  static const _answerQueueKey = 'app.answer_queue';
  static const _lessonCacheKey = 'account.lesson_cache';
  static const _videoWatchKey = 'account.video_watch';
  static const _stopPlacesKey = 'account.stop_places';
  static const _videoQualityKey = 'settings.video_quality';
  static const _readerPrefsKey = 'settings.reader_prefs';
  static const _cardsGuessKey = 'settings.cards_guess_first';
  static const _cardsSlowKey = 'settings.cards_slow';
  static const _readerTipKey = 'settings.reader_tip_seen';
  static const _soundEffectsKey = 'settings.sound_effects';
  static const _vibrationKey = 'settings.vibration';
  static const _downloadsWifiOnlyKey = 'settings.downloads_wifi_only';
  static const _downloadsQualityKey = 'settings.downloads_quality';
  static const _savedWordsKey = 'account.saved_words';
  static const _wordBankKey = 'account.word_bank';
  static const _wordBankSourcesKey = 'account.word_bank_sources';
  static const _wordBankOutboxKey = 'account.word_bank_outbox';
  static const _conceptsKey = 'account.concepts';
  static const _conceptsOutboxKey = 'account.concepts_outbox';
  static const _learningTimeOutboxKey = 'account.learning_time_outbox';
  static const _talkKey = 'account.talk';
  static const _talkOutboxKey = 'account.talk_outbox';
  static const _reportsOutboxKey = 'account.reports_outbox';
  static const _unitsKey = 'account.units';
  static const _unitsSeenKey = 'account.units_seen';
  static const _levelMapsKey = 'account.level_maps';
  static const _profileKey = 'account.profile';
  static const _meSeenKey = 'account.me_seen_day';
  static const _homeKey = 'account.home';
  static const _versionPolicyKey = 'app.version_policy';
  static const _systemConfigKey = 'app.system_config';
  static const _updateReminderDayKey = 'app.update_reminder_day';
  static const _homeOpeningDayKey = 'account.home_opening_day';
  static const _homeSeenEventsKey = 'account.home_seen_events';
  static const _medalsToldKey = 'account.medals_told';
  static const _pushTokenSentKey = 'account.push_token_sent';
  static const _meDotKey = 'account.me_dot';
  static const _goalBannerOffKey = 'account.goal_banner_off_day';
  static const _notifPromptShownKey = 'app.notification_prompt_shown';
  static const _notifPromptSkipsKey = 'app.notification_prompt_skips';

  /// `_2`: a yes given before conversations were heard too isn't one to them.
  static const _cloudSpeechKey = 'account.cloud_speech_consent_2';

  final SharedPreferences _prefs;

  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[_prefs.getString(_themeModeKey)] ??
      ThemeMode.system;

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeModeKey, mode.name);
  }

  bool get hasLaunchedBefore => _prefs.getBool(_hasLaunchedKey) ?? false;

  /// Whose the account's data on this phone is (`user.id`): the account in
  /// use, or one whose session ended and whose data waits for it.
  String? get accountDataOwner => _prefs.getString(_accountDataOwnerKey);

  Future<void> setAccountDataOwner(String? userId) async {
    if (userId == null) {
      await _prefs.remove(_accountDataOwnerKey);
    } else {
      await _prefs.setString(_accountDataOwnerKey, userId);
    }
  }

  Future<void> markLaunched() async {
    await _prefs.setBool(_hasLaunchedKey, true);
  }

  /// The way used for the last sign-in (`google`, `apple`, `email`), for the
  /// «آخر دخول لك» badge on Google's or Apple's button. Kept on the phone only
  /// (S §5.1), and through a sign-out.
  String? get lastSignInMethod => _prefs.getString(_lastSignInKey);

  Future<void> setLastSignInMethod(String method) async {
    await _prefs.setString(_lastSignInKey, method);
  }

  /// The id the server gave this phone. Sent back so that signing in again
  /// is not a new device; a sign-out keeps it.
  String? get deviceId => _prefs.getString(_deviceIdKey);

  Future<void> setDeviceId(String id) async {
    await _prefs.setString(_deviceIdKey, id);
  }

  /// The last placement status the server sent, as JSON, for the test's
  /// intro while offline. A level and some counts: nothing that names anyone.
  String? get placementStatus => _prefs.getString(_placementStatusKey);

  Future<void> setPlacementStatus(String json) async {
    await _prefs.setString(_placementStatusKey, json);
  }

  Future<void> clearPlacementStatus() async {
    await _prefs.remove(_placementStatusKey);
  }

  /// The answers of the placement test not on the server yet and how often
  /// each clip was played, as JSON, so an answer given is never lost.
  String? get placementProgress => _prefs.getString(_placementProgressKey);

  Future<void> setPlacementProgress(String json) async {
    await _prefs.setString(_placementProgressKey, json);
  }

  Future<void> clearPlacementProgress() async {
    await _prefs.remove(_placementProgressKey);
  }

  /// Where each lesson's exercises stand on this phone and the answers not on
  /// the server yet, as JSON, so nothing is lost offline.
  String? get lessonProgress => _prefs.getString(_lessonProgressKey);

  Future<void> setLessonProgress(String json) async {
    await _prefs.setString(_lessonProgressKey, json);
  }

  /// The answers not on the server yet, each under its account's id, as
  /// JSON. Not the account's data: they outlive a sign-out, so that each goes
  /// when its learner signs in again (B-28).
  String? get answerQueue => _prefs.getString(_answerQueueKey);

  Future<void> setAnswerQueue(String json) async {
    await _prefs.setString(_answerQueueKey, json);
  }

  /// The lessons last opened as they came, as JSON, to open again offline.
  String? get lessonCache => _prefs.getString(_lessonCacheKey);

  Future<void> setLessonCache(String json) async {
    await _prefs.setString(_lessonCacheKey, json);
  }

  /// Until when the reminder to confirm the email stays hidden.
  DateTime? get emailReminderHiddenUntil =>
      DateTime.tryParse(_prefs.getString(_emailReminderKey) ?? '');

  Future<void> setEmailReminderHiddenUntil(DateTime until) async {
    await _prefs.setString(_emailReminderKey, until.toUtc().toIso8601String());
  }

  /// How far each lesson's video was watched on this phone, as JSON.
  String? get videoWatch => _prefs.getString(_videoWatchKey);

  Future<void> setVideoWatch(String json) async {
    await _prefs.setString(_videoWatchKey, json);
  }

  /// Where lessons and conversations were left half done.
  String? get stopPlaces => _prefs.getString(_stopPlacesKey);

  Future<void> setStopPlaces(String json) async {
    await _prefs.setString(_stopPlacesKey, json);
  }

  /// The quality the learner chose, for every video (S §8.1).
  String? get videoQuality => _prefs.getString(_videoQualityKey);

  Future<void> setVideoQuality(String name) async {
    await _prefs.setString(_videoQualityKey, name);
  }

  /// How the reader shows its text, as JSON, for this phone (S §8.2).
  String? get readerPrefs => _prefs.getString(_readerPrefsKey);

  Future<void> setReaderPrefs(String json) async {
    await _prefs.setString(_readerPrefsKey, json);
  }

  /// How a vocabulary lesson's cards show and are said, for this phone.
  bool get cardsGuessFirst => _prefs.getBool(_cardsGuessKey) ?? false;

  bool get cardsSlow => _prefs.getBool(_cardsSlowKey) ?? false;

  Future<void> setCardPrefs({
    required bool guessFirst,
    required bool slow,
  }) async {
    await _prefs.setBool(_cardsGuessKey, guessFirst);
    await _prefs.setBool(_cardsSlowKey, slow);
  }

  /// The reader's first-time tip has been seen.
  bool get soundEffects => _prefs.getBool(_soundEffectsKey) ?? true;

  Future<void> setSoundEffects({required bool on}) async {
    await _prefs.setBool(_soundEffectsKey, on);
  }

  /// The learner's answer to «نسمعك عبر خادمنا؟» (privacy policy 3.4):
  /// null until asked. Belongs to the account in use.
  bool? get cloudSpeechConsent => _prefs.getBool(_cloudSpeechKey);

  Future<void> setCloudSpeechConsent({required bool on}) async {
    await _prefs.setBool(_cloudSpeechKey, on);
  }

  bool get vibration => _prefs.getBool(_vibrationKey) ?? true;

  Future<void> setVibration({required bool on}) async {
    await _prefs.setBool(_vibrationKey, on);
  }

  /// «عبر Wi-Fi فقط»: lessons download on Wi-Fi alone unless turned off.
  bool get downloadsWifiOnly => _prefs.getBool(_downloadsWifiOnlyKey) ?? true;

  Future<void> setDownloadsWifiOnly({required bool on}) async {
    await _prefs.setBool(_downloadsWifiOnlyKey, on);
  }

  String? get downloadsQuality => _prefs.getString(_downloadsQualityKey);

  Future<void> setDownloadsQuality(String name) async {
    await _prefs.setString(_downloadsQualityKey, name);
  }

  bool get readerTipSeen => _prefs.getBool(_readerTipKey) ?? false;

  Future<void> setReaderTipSeen() async {
    await _prefs.setBool(_readerTipKey, true);
  }

  /// The spans saved from each lesson, as JSON, so a star shows without a request.
  String? get savedWords => _prefs.getString(_savedWordsKey);

  Future<void> setSavedWords(String json) async {
    await _prefs.setString(_savedWordsKey, json);
  }

  /// The learner's word bank as last seen, so «تدرّب» opens offline.
  String? get wordBank => _prefs.getString(_wordBankKey);

  Future<void> setWordBank(String json) async {
    await _prefs.setString(_wordBankKey, json);
  }

  /// Where the bank's words were saved from, as the server last gave them:
  /// each lesson's items, as JSON. A lesson's stars are read from it.
  String? get wordBankSources => _prefs.getString(_wordBankSourcesKey);

  Future<void> setWordBankSources(String json) async {
    await _prefs.setString(_wordBankSourcesKey, json);
  }

  /// Reviews and deletions not yet sent, oldest first, as JSON.
  String? get wordBankOutbox => _prefs.getString(_wordBankOutboxKey);

  Future<void> setWordBankOutbox(String json) async {
    await _prefs.setString(_wordBankOutboxKey, json);
  }

  /// Concepts to strengthen as last received, with today's questions.
  String? get concepts => _prefs.getString(_conceptsKey);

  Future<void> setConcepts(String json) async {
    await _prefs.setString(_conceptsKey, json);
  }

  /// Concept answers and reports not yet sent, oldest first, as JSON.
  String? get conceptsOutbox => _prefs.getString(_conceptsOutboxKey);

  Future<void> setConceptsOutbox(String json) async {
    await _prefs.setString(_conceptsOutboxKey, json);
  }

  /// Stretches of learning time not yet sent, oldest first, as JSON.
  String? get learningTimeOutbox => _prefs.getString(_learningTimeOutboxKey);

  Future<void> setLearningTimeOutbox(String json) async {
    await _prefs.setString(_learningTimeOutboxKey, json);
  }

  /// Written conversations' runs still to reach the server, as JSON.
  String? get talkOutbox => _prefs.getString(_talkOutboxKey);

  Future<void> setTalkOutbox(String json) async {
    await _prefs.setString(_talkOutboxKey, json);
  }

  /// Reports on questions still to reach the server, as JSON.
  String? get reportsOutbox => _prefs.getString(_reportsOutboxKey);

  Future<void> setReportsOutbox(String json) async {
    await _prefs.setString(_reportsOutboxKey, json);
  }

  /// «تحدّث»'s scenarios as last received, so the tab shows offline.
  String? get talk => _prefs.getString(_talkKey);

  Future<void> setTalk(String json) async {
    await _prefs.setString(_talkKey, json);
  }

  /// The units last opened, as JSON, to show offline.
  String? get units => _prefs.getString(_unitsKey);

  Future<void> setUnits(String json) async {
    await _prefs.setString(_unitsKey, json);
  }

  /// The last map of each level the learner was in, by the level's id.
  String? get levelMaps => _prefs.getString(_levelMapsKey);

  Future<void> setLevelMaps(String json) async {
    await _prefs.setString(_levelMapsKey, json);
  }

  /// Units whose goals were shown open once.
  List<String> get unitsSeen => _prefs.getStringList(_unitsSeenKey) ?? const [];

  Future<void> setUnitsSeen(List<String> ids) async {
    await _prefs.setStringList(_unitsSeenKey, ids);
  }

  /// The learner's profile («أنا») as JSON, to show at once and offline.
  String? get profile => _prefs.getString(_profileKey);

  Future<void> setProfile(String json) async {
    await _prefs.setString(_profileKey, json);
  }

  /// The last day «أنا» was seen, as `yyyy-mm-dd`.
  String? get meSeenDay => _prefs.getString(_meSeenKey);

  Future<void> setMeSeenDay(String day) async {
    await _prefs.setString(_meSeenKey, day);
  }

  /// `system/config` as last received: the same for every learner.
  String? get systemConfig => _prefs.getString(_systemConfigKey);

  Future<void> setSystemConfig(String json) async {
    await _prefs.setString(_systemConfigKey, json);
  }

  /// Home («تعلّم») as last received, as JSON, to show at once and offline.
  /// The last versions the server sent for this phone, so an open without a
  /// connection still stops an app too old to run. Not account data.
  String? get versionPolicy => _prefs.getString(_versionPolicyKey);

  Future<void> setVersionPolicy(String json) async {
    await _prefs.setString(_versionPolicyKey, json);
  }

  /// The notification address last sent to the server for this account.
  String? get pushTokenSent => _prefs.getString(_pushTokenSentKey);

  Future<void> setPushTokenSent(String token) async {
    await _prefs.setString(_pushTokenSentKey, token);
  }

  Future<void> clearPushTokenSent() async {
    await _prefs.remove(_pushTokenSentKey);
  }

  /// A teacher's reply came during a lesson: «أنا» carries a dot.
  bool get meDot => _prefs.getBool(_meDotKey) ?? false;

  Future<void> setMeDot({required bool on}) async {
    await _prefs.setBool(_meDotKey, on);
  }

  /// The day ("yyyy-MM-dd") «لاحقًا» put the goal's banner off.
  String? get goalBannerOffDay => _prefs.getString(_goalBannerOffKey);

  Future<void> setGoalBannerOffDay(String day) async {
    await _prefs.setString(_goalBannerOffKey, day);
  }

  /// The reminders' prompt showed after the first lesson; it shows once.
  bool get notificationPromptShown =>
      _prefs.getBool(_notifPromptShownKey) ?? false;

  Future<void> setNotificationPromptShown() async {
    await _prefs.setBool(_notifPromptShownKey, true);
  }

  /// How often «ليس الآن» put the reminders off.
  int get notificationPromptSkips => _prefs.getInt(_notifPromptSkipsKey) ?? 0;

  Future<void> setNotificationPromptSkips(int count) async {
    await _prefs.setInt(_notifPromptSkipsKey, count);
  }

  /// The day the update reminder last showed, and the version it was about.
  String? get updateReminderDay => _prefs.getString(_updateReminderDayKey);

  Future<void> setUpdateReminderDay(String day) async {
    await _prefs.setString(_updateReminderDayKey, day);
  }

  String? get home => _prefs.getString(_homeKey);

  Future<void> setHome(String json) async {
    await _prefs.setString(_homeKey, json);
  }

  Future<void> removeHome() async {
    await _prefs.remove(_homeKey);
  }

  /// The learner's day (`yyyy-mm-dd`) home last played its opening on.
  String? get homeOpeningDay => _prefs.getString(_homeOpeningDayKey);

  /// Null forgets it, so the opening plays again.
  Future<void> setHomeOpeningDay(String? day) async {
    if (day == null) {
      await _prefs.remove(_homeOpeningDayKey);
    } else {
      await _prefs.setString(_homeOpeningDayKey, day);
    }
  }

  /// The one-time notices (a freeze used, a streak ended) already shown, as a
  /// JSON list of their ids, oldest first.
  List<String> get homeSeenEvents {
    final saved = _prefs.getString(_homeSeenEventsKey);
    if (saved == null) return const [];
    try {
      final ids = jsonDecode(saved);
      return ids is List
          ? [for (final id in ids) ?(id is String ? id : null)]
          : const [];
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Seen home notices unreadable');
      return const [];
    }
  }

  Future<void> setHomeSeenEvents(List<String> ids) async {
    await _prefs.setString(_homeSeenEventsKey, jsonEncode(ids));
  }

  /// The highest medal of each kind already celebrated, by the kind's key;
  /// null when none has been looked for yet.
  Map<String, int>? get medalsTold {
    final saved = _prefs.getString(_medalsToldKey);
    if (saved == null) return null;
    try {
      final told = jsonDecode(saved);
      return told is Map
          ? {
              for (final MapEntry(:key, :value) in told.entries)
                if (value is int) '$key': value,
            }
          : null;
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Told medals unreadable');
      return null;
    }
  }

  Future<void> setMedalsTold(Map<String, int> told) async {
    await _prefs.setString(_medalsToldKey, jsonEncode(told));
  }

  /// Forgets what belongs to the account in use, when another may follow.
  /// Never fails its caller: starting or ending a session must go on.
  Future<void> clearAccountData() async {
    try {
      await clearPlacementStatus();
      await clearPlacementProgress();
      await _prefs.remove(_emailReminderKey);
      await _prefs.remove(_lessonProgressKey);
      await _prefs.remove(_lessonCacheKey);
      await _prefs.remove(_videoWatchKey);
      await _prefs.remove(_stopPlacesKey);
      await _prefs.remove(_savedWordsKey);
      await _prefs.remove(_wordBankKey);
      await _prefs.remove(_wordBankSourcesKey);
      await _prefs.remove(_wordBankOutboxKey);
      await _prefs.remove(_conceptsKey);
      await _prefs.remove(_conceptsOutboxKey);
      await _prefs.remove(_learningTimeOutboxKey);
      await _prefs.remove(_talkKey);
      await _prefs.remove(_talkOutboxKey);
      await _prefs.remove(_reportsOutboxKey);
      await _prefs.remove(_unitsKey);
      await _prefs.remove(_unitsSeenKey);
      await _prefs.remove(_levelMapsKey);
      await _prefs.remove(_profileKey);
      await _prefs.remove(_meSeenKey);
      await _prefs.remove(_homeKey);
      await _prefs.remove(_homeOpeningDayKey);
      await _prefs.remove(_homeSeenEventsKey);
      await _prefs.remove(_medalsToldKey);
      await _prefs.remove(_pushTokenSentKey);
      await _prefs.remove(_meDotKey);
      await _prefs.remove(_goalBannerOffKey);
      await _prefs.remove(_cloudSpeechKey);
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Clearing account data failed');
    }
  }

  /// A random id for this install, made on first use. Not personal: the
  /// guest account is tied to it, and a retried request reuses it (ADR 10).
  Future<String> installationId() async {
    if (_prefs.getString(_installationIdKey) case final saved?) return saved;
    final id = randomId();
    await _prefs.setString(_installationIdKey, id);
    return id;
  }

  /// 128 random bits as a version-4 UUID.
  static String randomId() {
    final random = Random.secure();
    final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = [
      for (final b in bytes) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
