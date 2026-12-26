# Motion system: a guide to carry to any Flutter app

How this app animates, written so it can be applied to another project. It
covers page transitions, screen entrances, small reactions to the finger,
whole choreographed scenes, reduced motion, sound and haptics, and how to
test all of it. The examples come from this project's
`lib/core/design_system/motion/`; the names are generic enough to reuse.

The last section is for Claude: how to read a new project and propose what
motion it should have.

---

## 1. Principles

1. **Motion explains a change.** Every animation says something: where a
   page came from, what an answer earned, what a tap did. Motion with no
   meaning is cut.
2. **One source for every value.** Durations, curves, distances and scales
   live in one tokens class. A widget never writes `Duration(milliseconds:
   300)` or `Curves.easeOut` itself.
3. **The phone's "remove animations" setting is obeyed everywhere.** The
   state still changes; only the movement goes. Decorative motion skips
   itself entirely.
4. **Essential motion is not decorative.** A spinner says "working", so it
   keeps turning under reduced motion. A celebration doesn't.
5. **State is never told by motion alone.** A wrong answer shakes, *and* it
   has a red border, an icon and a text. Without the shake nothing is lost.
6. **Page transitions come from the theme, never from a route.** One place
   decides how every page arrives and leaves.
7. **Entrances are choreographed per screen family.** When each element of a
   screen arrives is written once, in one file, for all screens of that kind.
8. **Nothing is left pending.** Delays run on the animation's own timeline,
   not on a `Timer`, so leaving a screen early leaves no callback behind.
9. **Triggered motion never plays on the first build.** A pulse when a count
   changes doesn't play when the screen opens with that count.
10. **Motion waits to be seen.** A one-shot motion below the fold plays when
    it scrolls into view, not while nobody is looking.
11. **Cheap on low-end phones.** No blur, few layers animating at once, a cap
    on ambient loops, repaint only what moves.
12. **Right to left is a direction, not an afterthought.** "From the end
    side" flips with the text direction; a shake's first move is toward the
    start.
13. **Long scenes can be skipped.** A celebration over about a second gets a
    tap-anywhere skip, announced to screen readers.
14. **Sound and haptics follow the same moments, through one player.** A
    setting turns sounds off; the microphone and video keep them quiet.

---

## 2. The layers

```
tokens (AppMotion)            durations · curves · distances · scales · reduceMotion/resolve
  ├─ page transitions         one PageTransitionsBuilder per platform, in the theme
  ├─ sheets                   one AnimationStyle for every bottom sheet
  ├─ entrances                Entrance widget + a choreography file (when each element starts)
  ├─ primitives               PressScale · PressDown · Burst · Shake · Pulse · Settle · Swap · SlideSwap · SmoothSize
  │                           CountUp · RollingNumber · TimedValue · HopOnce · WhenSeen · loops
  └─ scenes                   a choreographer for a screen whose motions interlock (home's map)
sound & haptics               one SoundPlayer, beside the motion, never inside it
tests                         tokens pinned · transitions · entrances · reduced motion
```

Everything above lives in `core/design_system/motion/`, except a scene's own
choreographer, which stays in its feature (`features/home/.../motion/`).

---

## 3. Layer 1: tokens

One `abstract final class` of constants, read like spacing tokens.

### The general scale

| Token | Value | For |
|---|---|---|
| `stagger` | 40 ms | Offset between items of a list arriving |
| `micro` | 80 ms | Short delays, a press, a shake's segment |
| `quick` | 150 ms | Closing a sheet or menu, swapping text, a tooltip |
| `fast` | 250 ms | Opening a sheet or menu, an icon swap, tabs, the page slide |
| `medium` | 350 ms | Closing a panel or a toast |
| `slow` | 400 ms | Opening a panel, revealing loaded content |
| `verySlow` | 500 ms | Emphasis: a success check, a badge appearing |
| `entrance` | 600 ms | One element of a staggered screen entrance |

| Curve | Value | For |
|---|---|---|
| `smoothOut` | `Cubic(0.22, 1, 0.36, 1)` | The default: anything that opens, closes or moves |
| `inOut` | `Curves.easeInOut` | Cross-fades in place |
| `out` | `Curves.easeOut` | Tooltips |
| `easeIn` | `Curves.easeIn` | Things leaving |
| `linear` | `Curves.linear` | Loops: shimmer, skeleton, spinner |
| `bounce` | `Cubic(0.34, 1.36, 0.64, 1)` | A small overshoot for what pops in |
| `float` | `Cubic(0.45, 0, 0.55, 1)` | Slow floating loops |

| Distance | Value | | Scale | Value |
|---|---|---|---|---|
| `distanceMicro` | 4 | | `scaleLarge` | 0.96 |
| `distanceSmall` | 6 | | `scaleMedium` | 0.97 (a pressed card) |
| `distanceBase` | 8 | | `scaleSmall` | 0.98 |
| `distanceMedium` | 12 (an entrance's rise) | | `scaleTiny` | 0.99 |
| `distanceLarge` | 30 (the page slide) | | `scaleMark` | 0.8 (a check growing in) |

The scale was adapted from transitions.dev's motion tokens (their license
allows use in products), with CSS easings mapped one to one:
`cubic-bezier(a, b, c, d)` becomes `Cubic(a, b, c, d)`. Blur tokens were left
out on purpose.

### Feature tokens

A design with its own motion notes gets its own block of tokens in the same
class, named by the feature and commented with the design's note:

```dart
/// A bottom sheet coming up, and going down a little faster.
static const sheetIn = Duration(milliseconds: 300);
static const sheetOut = Duration(milliseconds: 220);

/// A locked island tapped (M9): it shakes by these offsets.
static const homeIslandShakeOffsets = [0.0, -4.0, 4.0, -4.0, 4.0, -4.0, 4.0, 0.0];
```

When a design gives an exact easing Flutter has no constant for
(`easeInOutCubic`, `easeOutCubic` as the web defines them), write a small
`Curve` instead of a near match:

```dart
final class _PowerInOut extends Curve {
  const _PowerInOut(this.power);
  final int power;

  @override
  double transformInternal(double t) => t < .5
      ? (math.pow(2, power - 1) * math.pow(t, power)).toDouble()
      : 1.0 - math.pow(-2 * t + 2, power) / 2;
}
```

### Reduced motion, in the tokens class

```dart
/// Android's "Remove animations", iOS's "Reduce Motion".
static bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// The duration, or zero under reduced motion: the state still changes.
static Duration resolve(BuildContext context, Duration duration) =>
    reduceMotion(context) ? Duration.zero : duration;
```

Two rules decide which one to use:

- **The change matters** (a panel opens, a value swaps): `resolve` it. It
  happens at once.
- **The motion is decoration** (a shake, a bounce, a loop): check
  `reduceMotion` and don't run it. Return the child as it is.

---

## 4. Layer 2: page transitions

Set once in the theme. No route ever passes its own transition.

```dart
static const pageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: AppPageTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    // Listed on purpose: left out, Flutter gives macOS a Zoom transition.
    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
  },
);
```

**Android:** the incoming page fades in while sliding 30 px in from the end
side (right in LTR, left in RTL) over `fast` (250 ms), with `smoothOut` and
its flip on the way back, so a pop also starts fast. The page underneath
stays still: one layer animates, no window background shows through.

```dart
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Duration get transitionDuration => AppMotion.fast; // also the pop's

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondaryAnimation,
      Widget child) {
    if (AppMotion.reduceMotion(context)) return child;
    return _AppPageTransition(animation: animation, child: child);
  }
}

// In the State of _AppPageTransition: the curve is made once, and again only
// when the route's animation changes.
CurvedAnimation _curve(Animation<double> parent) => CurvedAnimation(
  parent: parent,
  curve: AppMotion.smoothOut,
  reverseCurve: AppMotion.smoothOut.flipped,
);

@override
Widget build(BuildContext context) {
  final fromEnd = Directionality.of(context) == TextDirection.rtl
      ? -AppMotion.distanceLarge
      : AppMotion.distanceLarge;
  return FadeTransition(
    opacity: _progress,
    child: AnimatedBuilder(
      animation: _progress,
      builder: (context, child) => Transform.translate(
        offset: Offset(fromEnd * (1 - _progress.value), 0),
        child: child,
      ),
      child: widget.child,
    ),
  );
}
```

**iOS and macOS:** the native Cupertino slide, which keeps the edge swipe to
go back.

**Predictive back (Android 14+):** only Flutter's
`PredictiveBackPageTransitionsBuilder` lets the page follow the back gesture.
A custom builder like the one above gives that up: the gesture completes,
then the page pops. Switching back is one line in the theme plus the
manifest's `android:enableOnBackInvokedCallback`. Decide it per project and
write the trade-off down.

**A transition a route can't give** (a card growing into the next page, a
"container transform"): draw it as an overlay above the current page, push
the route under it with the theme's normal transition, then fade the overlay
away. This app's «تابع» button does this (`container_reveal.dart`): the
bubble's rect grows to the screen under a coloured cover, the lesson is
pushed once the card fills the screen, and the cover clears after the push's
own transition has run.

---

## 5. Layer 3: sheets and banners

Every bottom sheet comes up and goes down the same way, through one
function:

```dart
AnimationStyle sheetAnimation(BuildContext context) =>
    AppMotion.reduceMotion(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: AppMotion.sheetIn,
            reverseDuration: AppMotion.sheetOut,
            curve: AppMotion.smoothOut,
          );

showModalBottomSheet<T>(
  context: context,
  sheetAnimationStyle: sheetAnimation(context),
  builder: ...,
);
```

An in-app banner drops in (`fast`), holds (4 s), and rises away
(`closeUp`, with an ease-in curve); a newer one replaces it with a short
fade. Under reduced motion it fades in and out without moving.

---

## 6. Layer 4: screen entrances

Two pieces: a widget that plays one element's arrival, and a file that says
*when* each element of a screen family starts.

### The widget

```dart
enum EntranceMotion { up, down, pop } // every one also fades in

class Entrance extends StatelessWidget {
  const Entrance({required this.motion, required this.delay,
      required this.child, this.duration = AppMotion.entrance,
      this.distance = AppMotion.distanceMedium, super.key});

  final EntranceMotion motion;
  final Duration delay;
  final Widget child;
  final Duration duration;
  final double distance;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduceMotion(context)) return child;
    // The delay is on the effect's own timeline, not Animate.delay (a timer).
    final arrival = child.animate().fadeIn(
        delay: delay, duration: duration, curve: AppMotion.smoothOut);
    return switch (motion) {
      EntranceMotion.up => arrival.moveY(begin: distance, end: 0),
      EntranceMotion.down => arrival.moveY(begin: -distance, end: 0),
      EntranceMotion.pop =>
        arrival.scaleXY(begin: .82, end: 1, curve: AppMotion.bounce),
    };
  }
}
```

It is built on `flutter_animate`. Any animation package works if it lets a
delay live on the animation's timeline.

### The choreography file

One class per screen family, its start times measured from the screen's
first frame, plus a `settled` time for tests and for what must wait until the
screen has arrived:

```dart
/// Onboarding questions: guide and bubble pop, answers rise one by one,
/// then the helper and the continue button.
abstract final class QuestionEntrance {
  static const mascot = Duration(milliseconds: 120);
  static const bubble = Duration(milliseconds: 240);
  static const firstAnswer = Duration(milliseconds: 340);
  static const answerStagger = Duration(milliseconds: 60);
  static const action = Duration(milliseconds: 600);

  static Duration answer(int index) => firstAnswer + answerStagger * index;
  static Duration get settled => action + AppMotion.entrance;
}
```

```dart
Entrance(motion: EntranceMotion.pop, delay: QuestionEntrance.mascot, child: guide),
for (final (i, option) in options.indexed)
  Entrance(motion: EntranceMotion.up, delay: QuestionEntrance.answer(i), child: option),
```

Families this app has: hero screens (welcome), the splash, onboarding
questions, forms, success moments (password changed, email confirmed), a
result ladder, a feedback sheet's verdict, dialogue lines, the lesson's end,
and home's daily opening. Changing a family's rhythm is one edit, and every
screen of it follows.

When a later part of a screen depends on data (the server's points at a
lesson's end), it starts at its slot or when the data arrives, whichever is
later, and counts its own steps from there (`ringAfterData`,
`goalAfterData`, ...).

Keep a whole entrance under about 1.5 to 2 seconds: the learner came to do
something.

---

## 7. Layer 5: primitives

Small widgets, each with one job, each obeying reduced motion. Screens use
these instead of hand-rolled controllers.

| Primitive | What it does | Plays when | Under reduced motion |
|---|---|---|---|
| `PressScale` | Shrinks a card to 0.97 while pressed | The finger is down | Stays still |
| `PressDown` | A card on a thick bottom edge goes down over it, as a key does; `down` keeps it there | The finger is down | Stays still; `down` still holds |
| `Burst` | A few small sparks leave the edges and fade | `on` turns true, never on first build | Skipped |
| `Shake` | Short sideways shake (offsets mirrored in RTL) | `trigger` changes, never on first build | Doesn't shake; the error's border, icon and text still show |
| `Pulse` | One beat: grows a little and back | `trigger` changes | Skipped |
| `Settle` | A little smaller and faded, then back | `trigger` changes, to draw the eye to what an update changed | Skipped |
| `Swap` | Fade and a 6 px rise between two contents (`AnimatedSwitcher`) | The child's key changes | Instant |
| `SlideSwap` | Old step slides out toward the start, new one in from the end | The child's key changes (the steps of a flow) | A plain fade |
| `SmoothSize` | Eases its size so what arrives opens its place | The child's size changes | Not there at all |
| `CountUp` | A number counting to its value, from what it shows now | Value changes | The number is just there |
| `RollingNumber` | One number rolling into the next (a streak) | Value changes | Still; only the new number reaches a screen reader |
| `TimedValue` | Gives a builder 0 to 1 once, after a delay (a ring filling, a line growing) | First build | The value is 1 at once |
| `HopOnce` | The guide hops once after a delay | First build | Still |
| `WhenSeen` | Holds a one-shot motion until a third of it is on screen | Scrolled into view | Passes through |
| `Breathing`, `ListeningWaves`, `ListeningNod` | Loops while `active` (a halo waiting, waves while recording) | While active | Still |

Patterns behind them:

```dart
// A triggered motion: remember the last trigger, never play on first build.
@override
void didUpdateWidget(Pulse old) {
  super.didUpdateWidget(old);
  if (old.trigger != widget.trigger && !AppMotion.reduceMotion(context)) {
    _controller.forward(from: 0);
  }
}
```

```dart
// A swap: the child's key is the content.
Swap(child: Text(line, key: ValueKey(line)));
```

```dart
// Below the fold: count once it is seen, show zero until then.
WhenSeen(
  builder: (context, seen) => seen
      ? CountUp(value: total, builder: (context, shown) => Text('$shown'))
      : const Text('0'),
);

// What a fade or a scale can't draw: a ring filling, once.
TimedValue(
  delay: AppMotion.micro,
  duration: AppMotion.slow,
  builder: (context, t) => GoalRing(fraction: goal * t),
);
```

Numbers that count are labelled with their final value for screen readers,
never each step.

**Skipping an arrival.** A tap that skips a long arrival doesn't tell each
piece to jump to its end. It wraps the subtree in
`MediaQuery(data: ...copyWith(disableAnimations: true))`, so every piece
only ever has to know one extra state: simply being there, the same as
under reduced motion.

**`AnimatedSize` only through `SmoothSize`.** Given zero time under reduced
motion, `AnimatedSize` marks itself dirty during its own layout. The
wrapper leaves it out entirely then, and an architecture test fails on any
`AnimatedSize(` outside the wrapper.

---

## 8. Layer 6: a choreographed scene

When a screen's motions interlock (a character flies to a stone, the stone
pops, sparks burst, the camera moves, a bridge draws), separate widgets with
their own controllers drift apart. This app's home map uses one
choreographer instead (`features/home/presentation/home/motion/`):

- **One clock.** A `MotionClock` ticks on the page's vsync only while
  something moves, and stops otherwise: an idle screen costs nothing.
- **Tracks.** Each motion is a track: its length, an optional delay, an
  `onFrame(t)` that writes the scene, cues that fire once at given times
  (a haptic, a sound, the next step), and where a tap skips it to.
- **A timeline of overrides.** The choreographer doesn't draw. It writes
  "how the scene looks now" (an island's rise 0 to 1, where the guide is, its
  face), and the page draws from that each frame. Where the drawing widget
  knows the curve, the override carries linear progress; otherwise it
  carries the eased value.
- **Pure functions of time.** A flight's path (a V through a point above the
  higher end) and a burst of sparks are functions of `t`, so they can be
  tested without frames.
- **A budget for ambient loops.** At most three idle loops run at once, by
  priority (the at-risk streak flame first, then what is on screen).
- **Skippable.** During a long celebration a full-screen layer takes a tap
  as "skip to the end", read by a screen reader as one button.
- **Reduced motion** ends every motion on its last frame at once, with a
  short fade where content swaps; the haptics still fire.

Reach for this only when a screen truly needs it. Most screens are entrances
plus primitives.

---

## 9. Sound and haptics

They mark the same moments as motion, but live in their own module:

- One `SoundPlayer`, the only way to play a sound. Sounds are named by
  meaning (`AppSound.correct`, `AppSound.xpTick`), and one catalog maps each
  name to a file,
  a volume and the shortest gap before it may play again.
- A setting turns all sounds off. The microphone while it records and a
  video while it plays hold sounds quiet. A sound that fails is never seen.
- Haptics: light when right, firmer when wrong, all through one
  `AppHaptics` class whose single switch (a setting) silences every
  vibration.
- Some moments stay silent on purpose (a streak broken, a test failed),
  because a sound there feels like a penalty. Write that list down.

---

## 10. Tests

- **Pin the tokens.** One test lists every token's value, so a change is a
  deliberate edit of the test too. The same test checks that `resolve` gives
  zero under reduced motion.
- **Page transitions.** Duration, direction in LTR and RTL on push and pop,
  the distance, reduced motion, iOS's edge swipe, and the theme's wiring.
  Re-run them after a Flutter upgrade.
- **Entrances.** `flutter_animate` starts from a zero-length timer and counts
  from the next frame, so a helper plays an entrance to its end:

  ```dart
  Future<void> settleEntrance(Duration settled) async {
    const tick = Duration(milliseconds: 1);
    await pump(tick);    // fires the start timers
    await pump(tick);    // first animation frame
    await pump(settled); // the choreography's settled time
    await pump(tick);    // timers of anything built meanwhile
  }
  ```

- **Never `pumpAndSettle`** on a screen with a loop (a spinner, a shimmer):
  it never settles. Pump known durations.
- **Each primitive:** doesn't play on first build, plays when its trigger
  changes, and does nothing under reduced motion
  (`MediaQuery(data: MediaQueryData(disableAnimations: true), ...)`).
- **Nothing pending:** a test that leaves a screen mid-entrance must end with
  no timer left. That is why delays live on the timeline.

---

## 11. Performance rules

- No `BackdropFilter` blur, on low-end Android especially.
- Animate `Transform` and `Opacity` (or `FadeTransition`), not layout.
- Keep what changes each frame small: put the moving part under an
  `AnimatedBuilder` with a `child`, so the rest isn't rebuilt. A voice level
  goes on a stream to the rings only, never through the screen's state.
- One clock per scene, stopped when nothing moves.
- Cap ambient loops; stop loops that are off screen.
- `RepaintBoundary` around a large thing that animates alone.

---

## 12. Adopting it in a new project

1. Create `core/design_system/motion/` with the tokens class (the scale in
   §3 is a good start) and `reduceMotion` / `resolve`.
2. Wire page transitions in the theme (§4). Decide predictive back on
   Android and write it in an ADR.
3. Add `sheetAnimation` and use it for every sheet (§5).
4. Add `Entrance` and the choreography file. Start with one family per kind
   of screen you have.
5. Add primitives as screens need them, not before. Each with its
   reduced-motion behaviour and its test.
6. Add the tests of §10, and a review rule (or an architecture test where
   it can be told apart): no animation's duration or curve written outside
   the tokens, and no `AnimatedSize(` outside its wrapper (tested here).
7. Write the rules into the project's agent guide (`CLAUDE.md` or the like):
   "durations and curves only from the tokens; wrap them in `resolve`; page
   transitions only from the theme; entrances use `Entrance` with times from
   the choreography file".
8. Sounds and haptics behind one player, if the product has them (§9).

---

## 13. For Claude: proposing motion for a project

When a user asks what motion their project should have, or points to this
guide in a new project, work through these steps and answer with a proposal,
not code, until they agree.

**1. Read before proposing.**
- The product: who uses it (children, adults, professionals), on what
  phones (low-end Android means less motion), in which languages (RTL?).
- The designs and design notes: motion they already specify is the
  project's, not yours to change. Third-party design or UX skills are
  reference only and never override the project's own identity.
- The code: an existing tokens class, theme transitions, animation
  packages, sheets, how screens are built. Reuse what exists.
- The project's rules about packages: propose a new one only with its
  numbers (pub points, likes, downloads, publisher, last release) and
  alternatives, and wait for a yes.

**2. Classify the screens into families**, each getting one entrance rhythm:
hero/welcome, forms, lists, details, results/success, flows of steps,
sessions (quiz, player), empty and error states, a home or dashboard.

**3. Find the moments that deserve motion,** in this order of value:
1. Feedback on the learner's or user's own action: a press, a right or wrong
   answer, a saved item, a refused field.
2. Change of place: pages, sheets, the steps of a flow, tabs.
3. Arrival: a screen's entrance, loaded content replacing a skeleton.
4. Progress and reward: a count up, a bar filling, a streak turning over.
5. Character and ambience: a mascot's idle loop, a breathing halo. Last,
   capped, and first to go on low-end phones.

**4. Map each moment to a primitive and tokens.** Prefer an existing
primitive; a new one is proposed with its trigger and reduced-motion
behaviour. A scene choreographer only when several motions must interlock.

**5. Answer with a table** like this, per screen or family:

| Screen / family | Moment | Primitive | Tokens | Reduced motion | Sound / haptic |
|---|---|---|---|---|---|
| Login form | Field refused | `Shake` | `shake` (400 ms) | No shake; error text shows | Haptic: firm |
| Lesson end | Points arrive | `CountUp` | `countUp` 600 ms, `easeOutCubic` | Number at once | `xpTick` |
| Settings | Sheet opens | `sheetAnimation` | `sheetIn` 300 / `sheetOut` 220 | No animation | None |

Then list: what you would leave without motion and why, the new tokens you
would add, any package you would need (with numbers), and the open
questions for the designer.

**6. Avoid:**
- Hardcoded durations or curves in widgets; per-route transitions.
- Motion as the only sign of a state.
- Motion that plays on first build for something that only changed later.
- Long entrances (over ~2 s) on screens people use every day; unskippable
  celebrations.
- Blur, many layers animating together, loops nobody sees.
- Animating every list item on every rebuild: stagger an entrance once.
- Copying another product's signature animation: design the project's own.

---

## In this project

- Tokens: `lib/core/design_system/motion/app_motion.dart`.
- Page transitions: `app_page_transitions.dart`, wired in
  `lib/core/design_system/app_theme.dart`.
- Entrances: `entrance.dart`, `entrance_choreography.dart`.
- Primitives: the rest of `lib/core/design_system/motion/`.
- Sheets: `sheetAnimation` in `lib/core/design_system/widgets/action_sheet.dart`.
- Home's scene: `lib/features/home/presentation/home/motion/`.
- Sounds: `lib/core/audio/` (ADR 9).
- Decisions: ADR 7 (tokens, page transitions, flutter_animate), ADR 9
  (sounds).
- Tests: `test/core/design_system/motion/`, and `settleEntrance` in
  `test/helpers/pump_app.dart`.
