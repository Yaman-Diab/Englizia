import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/effects_painter.dart';
import 'package:englizia/features/celebrations/presentation/celebration/widgets/celebration_number.dart';
import 'package:englizia/features/celebrations/presentation/celebration/widgets/celebration_subject.dart';
import 'package:englizia/features/celebrations/presentation/celebration/widgets/celebration_week.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_medals.dart';
import 'package:flutter/material.dart';

/// Whole-screen moments, one after another: a streak one day longer, a streak
/// kept by a freeze, a new medal (ADR 29). A touch anywhere hurries one to
/// its end; a touch on its subject then plays with it.
// ASSUMPTION(design): no design of ours has these screens; the choreography
// follows the owner's reference video, the drawing is our own.
class CelebrationPage extends StatefulWidget {
  const CelebrationPage({
    required this.celebrations,
    required this.onDone,
    super.key,
  }) : assert(celebrations.length > 0, 'Nothing to celebrate');

  final List<Celebration> celebrations;
  final VoidCallback onDone;

  @override
  State<CelebrationPage> createState() => _CelebrationPageState();
}

class _CelebrationPageState extends State<CelebrationPage> {
  int _index = 0;

  void _next() {
    if (_index + 1 < widget.celebrations.length) {
      setState(() => _index++);
    } else {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final celebration = widget.celebrations[_index];
    return Scaffold(
      backgroundColor: colors.background,
      // A light of the moment's own colour from above.
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .7],
            colors: [_toneOf(context, celebration).surface, colors.background],
          ),
        ),
        child: SafeArea(
          child: _Moment(
            key: ValueKey(_index),
            celebration: celebration,
            onDone: _next,
          ),
        ),
      ),
    );
  }
}

ToneColors _toneOf(BuildContext context, Celebration celebration) =>
    switch (celebration) {
      StreakGrew() => context.colors.streak,
      StreakFrozen() => context.colors.ice,
      MedalWon(:final line) => medalTone(context, line.kind),
    };

class _Moment extends StatefulWidget {
  const _Moment({required this.celebration, required this.onDone, super.key});

  final Celebration celebration;
  final VoidCallback onDone;

  @override
  State<_Moment> createState() => _MomentState();
}

class _MomentState extends State<_Moment> with TickerProviderStateMixin {
  late final _play = AnimationController(vsync: this, duration: Beat.total)
    ..addListener(_cue);
  late final _idle = AnimationController(vsync: this, duration: Beat.idle);
  late final _poke = AnimationController(vsync: this, duration: Beat.poke);
  late final _leave = AnimationController(vsync: this, duration: Beat.leave);
  late final _all = Listenable.merge([_play, _idle, _poke, _leave]);
  bool _started = false;
  bool _hurried = false;
  bool _left = false;
  int _cues = 0;

  double get _ms => _play.value * Beat.end;
  bool get _settled => _ms >= Beat.rest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduceMotion(context)) {
      _hurried = true;
      // After the first frame: a sound isn't started while building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _play.value = 1;
      });
    } else {
      _play.forward();
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _play.dispose();
    _idle.dispose();
    _poke.dispose();
    _leave.dispose();
    super.dispose();
  }

  ({AppSound rise, AppSound land, AppSound poke}) get _sounds =>
      switch (widget.celebration) {
        StreakGrew() => (
          rise: AppSound.streakRise,
          land: AppSound.streakLit,
          poke: AppSound.streakPoke,
        ),
        StreakFrozen() => (
          rise: AppSound.freezeRise,
          land: AppSound.freezeSet,
          poke: AppSound.freezePoke,
        ),
        MedalWon() => (
          rise: AppSound.medalRise,
          land: AppSound.medalWon,
          poke: AppSound.medalPoke,
        ),
      };

  /// What is heard and felt, each once as its moment passes.
  void _cue() {
    final cues = <(double, VoidCallback)>[
      (
        Beat.squash,
        () {
          if (!_hurried) playSound(_sounds.rise);
        },
      ),
      (
        Beat.land,
        () {
          playSound(_sounds.land);
          AppHaptics.mediumImpact();
        },
      ),
      (
        Beat.coinLands,
        () {
          if (_told < 0 || _hurried) return;
          playSound(AppSound.weekCoin);
          AppHaptics.lightImpact();
        },
      ),
    ];
    while (_cues < cues.length && _ms >= cues[_cues].$1) {
      cues[_cues++].$2();
    }
  }

  void _touched() {
    if (_settled || _hurried || _left) return;
    _hurried = true;
    _play.animateTo(1, duration: AppMotion.verySlow);
  }

  void _poked() {
    if (!_settled) return _touched();
    if (_left) return;
    playSound(_sounds.poke);
    AppHaptics.lightImpact();
    if (AppMotion.reduceMotion(context)) return;
    _poke.forward(from: 0).whenComplete(() {
      if (mounted) _poke.value = 0;
    });
  }

  Future<void> _done() async {
    if (_left) return;
    _left = true;
    if (!AppMotion.reduceMotion(context)) {
      _play.value = 1;
      await _leave.forward().orCancel.catchError((_) {});
      if (!mounted) return;
    }
    widget.onDone();
  }

  // What each kind says.

  Color get _tone => _toneOf(context, widget.celebration).text;

  ({int from, int to}) get _number => switch (widget.celebration) {
    StreakGrew(:final from, :final to) => (from: from, to: to),
    StreakFrozen(:final days) => (from: days, to: days),
    MedalWon(:final line, :final step) => (
      from: line.steps.where((s) => s < step).lastOrNull ?? 0,
      to: step,
    ),
  };

  String get _label => switch (widget.celebration) {
    StreakGrew(:final to) => 'me_streak_label'.plural(to),
    StreakFrozen(:final days) => 'me_streak_label'.plural(days),
    MedalWon() => 'celebration_medal'.tr(),
  };

  String get _said => switch (widget.celebration) {
    StreakGrew(:final to) => 'me_streak_count'.plural(to),
    StreakFrozen(:final days) => 'me_streak_count'.plural(days),
    MedalWon() => _label,
  };

  String get _message => switch (widget.celebration) {
    StreakGrew(:final week?) when CelebrationWeek.whole(week, _told) =>
      'celebration_streak_week'.tr(),
    StreakGrew(to: 1) => 'celebration_streak_first'.tr(),
    StreakGrew() => 'celebration_streak_body'.tr(),
    StreakFrozen(:final left, :final max) => 'celebration_freeze_body'.tr(
      namedArgs: {
        'left': 'home_freeze_left'.plural(left, namedArgs: {'max': '$max'}),
      },
    ),
    MedalWon(:final line, :final step, :final kids) =>
      '${medalSaid(line.kind, step, kids: kids)}\n'
          '${medalNextSaid(line, kids: kids)}',
  };

  StudyWeek? get _week {
    final week = switch (widget.celebration) {
      StreakGrew(:final week) => week,
      StreakFrozen(:final week) => week,
      MedalWon() => null,
    };
    return week == null || week.days.isEmpty ? null : week;
  }

  int get _told => switch ((widget.celebration, _week)) {
    (StreakGrew(), final week?) =>
      week.today < week.days.length ? week.today : -1,
    (StreakFrozen(), final week?) => CelebrationWeek.frozenIn(week),
    _ => -1,
  };

  /// Fades in from [from] and out as the screen leaves.
  Widget _appears(double from, Widget child) => AnimatedBuilder(
    animation: _all,
    child: child,
    builder: (context, child) {
      final shown = Beat.at(_ms, from, from + 260, AppMotion.out);
      return Opacity(
        opacity: shown * (1 - Beat.at(_leave.value, 0, .3)),
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - shown)),
          child: child,
        ),
      );
    },
  );

  /// The subject and its number start in the middle of the screen, and rise
  /// to make room for the words.
  Widget _rises(Widget child) => AnimatedBuilder(
    animation: _play,
    child: child,
    builder: (context, child) => Transform.translate(
      offset: Offset(
        0,
        64 * (1 - Beat.at(_ms, Beat.rise, Beat.rise + 420, AppMotion.inOut)),
      ),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final number = _number;
    final week = _week;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _touched,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, room) => SingleChildScrollView(
                  padding: context.contentPadding(
                    const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: room.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _rises(
                          ExcludeSemantics(
                            child: Column(
                              children: [
                                _subject(box.maxHeight),
                                AnimatedBuilder(
                                  animation: _all,
                                  builder: (context, _) => Opacity(
                                    opacity: 1 - Beat.at(_leave.value, 0, .3),
                                    child: CelebrationNumber(
                                      from: number.from,
                                      to: number.to,
                                      ms: _ms,
                                      color: _tone,
                                    ),
                                  ),
                                ),
                                _appears(
                                  Beat.label,
                                  Text(
                                    _label,
                                    textAlign: TextAlign.center,
                                    style: texts.title.copyWith(color: _tone),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _appears(
                          Beat.message,
                          Semantics(
                            liveRegion: true,
                            header: true,
                            label: '$_said. $_message',
                            excludeSemantics: true,
                            child: Text(
                              _message,
                              textAlign: TextAlign.center,
                              style: texts.body.copyWith(
                                color: context.colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        if (week != null) ...[
                          const SizedBox(height: AppSpacing.xl),
                          ExcludeSemantics(
                            child: _appears(
                              Beat.week,
                              AnimatedBuilder(
                                animation: _play,
                                builder: (context, _) => CelebrationWeek(
                                  week: week,
                                  told: _told,
                                  ms: _ms,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: context.contentPadding(
                const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.lg,
                ),
              ),
              child: _appears(
                Beat.button,
                AppButton(
                  label: 'common_continue'.tr(),
                  size: AppButtonSize.large,
                  onPressed: _done,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _subject(double height) => GestureDetector(
    excludeFromSemantics: true,
    onTap: _poked,
    child: RepaintBoundary(
      child: SizedBox(
        // Smaller on a short phone, never over the words.
        height: math.min(SubjectBox.height, height * .42),
        child: FittedBox(
          clipBehavior: Clip.none,
          child: AnimatedBuilder(
            animation: _all,
            builder: (context, _) => CelebrationSubject(
              celebration: widget.celebration,
              ms: _ms,
              idle: _idle.value,
              poke: _poke.value,
              leaving: _leave.value,
            ),
          ),
        ),
      ),
    ),
  );
}
