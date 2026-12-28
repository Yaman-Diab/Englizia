import 'package:englizia/core/audio/app_sound.dart';

/// One sound's file and how it plays. Files live in `assets/sounds/` (where
/// `LICENSES.md` says where each came from); a kids' file in
/// `assets/sounds/kids/`.
final class SoundSpec {
  const SoundSpec(
    this.file, {
    this.kids,
    this.volume = 1,
    this.preload = false,
    this.minGap = defaultGap,
    this.steps = const [],
  });

  /// Under `assets/sounds/`.
  final String file;

  /// Under `assets/sounds/kids/`, played instead of [file] in kids mode.
  final String? kids;

  /// 0–1, to even the sounds out against each other: every file is
  /// normalized to the same peak, and a tap must stay quieter than a lesson's
  /// end.
  final double volume;

  /// Loaded when the app starts, for the sounds a touch waits on.
  final bool preload;

  /// The same sound again sooner than this is dropped: a fast double tap
  /// plays once, and a count can't tick faster.
  final Duration minGap;
  static const defaultGap = Duration(milliseconds: 40);

  /// Files under `assets/sounds/` played in turn by a step, [file] being the
  /// first: one note higher for each place a letter fills.
  final List<String> steps;

  static const folder = 'assets/sounds';

  String get asset => '$folder/$file';

  /// The file of [step]; past the last step, the last one.
  String assetAt(int step) => steps.isEmpty
      ? asset
      : '$folder/${steps[step.clamp(0, steps.length - 1)]}';

  /// Every file this sound may play.
  List<String> get assets => [
    asset,
    for (final step in steps.skip(1)) '$folder/$step',
    ?kidsAsset,
  ];

  String? get kidsAsset => switch (kids) {
    final kids? => '$folder/kids/$kids',
    null => null,
  };
}

/// Every effect the app plays: change a sound by changing its line, add one
/// with a value in [AppSound] and a line here. The volumes even out the
/// files' own loudness (the loudest 100 ms of each, as
/// `tool/sounds/synth.py` prints it), so each sits where it should against
/// [AppSound.correct]: a wrong answer 1.5 dB under it, a tap 7, the
/// microphone 5, a tick 10; a lesson's end and an achievement above it. The guide's recorded voice
/// ([AppSound.guideWelcome], [AppSound.hello], [AppSound.placementTrial],
/// [AppSound.guideRemind]) is
/// not an effect and has no line: it stays silent until its recordings come.
const soundCatalog = <AppSound, SoundSpec>{
  AppSound.correct: SoundSpec(
    'correct.wav',
    kids: 'correct.wav',
    volume: .7,
    preload: true,
  ),
  AppSound.incorrect: SoundSpec(
    'incorrect.wav',
    kids: 'incorrect.wav',
    volume: .55,
    preload: true,
  ),
  AppSound.tap: SoundSpec('tap.wav', volume: .75, preload: true),
  AppSound.lessonComplete: SoundSpec(
    'lesson_complete.wav',
    kids: 'lesson_complete.wav',
    volume: 1,
  ),
  AppSound.achievement: SoundSpec('achievement.wav'),
  AppSound.islandUnlock: SoundSpec('island_unlock.wav', volume: .9),
  AppSound.goalReached: SoundSpec('daily_goal.wav', volume: .7),
  AppSound.micOn: SoundSpec('mic_on.wav', volume: .32, preload: true),
  AppSound.micOff: SoundSpec('mic_off.wav', volume: .32),
  AppSound.saveWord: SoundSpec('save_word.wav', volume: .45),
  AppSound.remove: SoundSpec('remove.wav', volume: .35),
  AppSound.freeze: SoundSpec('freeze.wav', volume: .95),
  AppSound.streakRise: SoundSpec('streak_rise.wav', volume: .6),
  AppSound.streakLit: SoundSpec('streak_lit.wav', volume: .9),
  AppSound.streakPoke: SoundSpec('streak_poke.wav', volume: .5),
  AppSound.freezeRise: SoundSpec('freeze_rise.wav', volume: .6),
  AppSound.freezeSet: SoundSpec('freeze_set.wav', volume: .9),
  AppSound.freezePoke: SoundSpec('freeze_poke.wav', volume: .5),
  AppSound.medalRise: SoundSpec('medal_rise.wav', volume: .6),
  AppSound.medalWon: SoundSpec('medal_won.wav', volume: .95),
  AppSound.medalPoke: SoundSpec('medal_poke.wav', volume: .5),
  AppSound.weekCoin: SoundSpec('week_coin.wav', volume: .5),
  AppSound.notification: SoundSpec('notification.wav', volume: .8),
  AppSound.xpTick: SoundSpec(
    'xp_tick.wav',
    volume: .35,
    minGap: Duration(milliseconds: 70),
  ),
  AppSound.cardFlip: SoundSpec('card_flip.wav', volume: .65),
  AppSound.kidsStar: SoundSpec('kids/star.wav', volume: .6),
  AppSound.letterIn: SoundSpec(
    'letter_in_1.wav',
    volume: .6,
    preload: true,
    steps: [
      'letter_in_1.wav',
      'letter_in_2.wav',
      'letter_in_3.wav',
      'letter_in_4.wav',
      'letter_in_5.wav',
      'letter_in_6.wav',
      'letter_in_7.wav',
      'letter_in_8.wav',
      'letter_in_9.wav',
      'letter_in_10.wav',
    ],
  ),
  AppSound.letterOut: SoundSpec('letter_out.wav', volume: .7, preload: true),
  AppSound.bulbul: SoundSpec('kids/bulbul.wav', volume: .6),
};
