import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

final class SettingsState extends Equatable {
  const SettingsState({
    this.themeMode = ThemeMode.system,
    this.soundEffects = true,
    this.vibration = true,
    this.cloudSpeech,
  });

  final ThemeMode themeMode;

  /// The app's own sounds (answers, stars); kept on this phone only.
  final bool soundEffects;

  /// The app's vibrations; kept on this phone only.
  final bool vibration;

  /// The account's answer to the cloud hearing its tries (privacy policy
  /// 3.4); null until the learner was asked, so there is nothing to change.
  final bool? cloudSpeech;

  SettingsState copyWith({
    ThemeMode? themeMode,
    bool? soundEffects,
    bool? vibration,
    bool? cloudSpeech,
  }) => SettingsState(
    themeMode: themeMode ?? this.themeMode,
    soundEffects: soundEffects ?? this.soundEffects,
    vibration: vibration ?? this.vibration,
    cloudSpeech: cloudSpeech ?? this.cloudSpeech,
  );

  @override
  List<Object?> get props => [themeMode, soundEffects, vibration, cloudSpeech];
}
