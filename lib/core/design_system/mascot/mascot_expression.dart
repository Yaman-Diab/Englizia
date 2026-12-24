import 'dart:ui' show Offset;

import 'package:englizia/core/design_system/mascot/mascot_motion.dart';
import 'package:englizia/core/design_system/mascot/mascot_pose.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';

/// The guide's expressions (requirements v3.0 §22), one pose and one idle
/// style each. To add one: append a value with its [MascotPose] and give it
/// an [idle]; nothing else changes.
enum MascotExpression {
  welcome(
    MascotPose(
      rightArm: MascotArm(Offset(126, 112), Offset(144, 98), Offset(150, 76)),
      rightHand: MascotHand.wave,
      brows: MascotBrows.up,
      mouth: MascotMouth.grin,
      cheeks: .6,
    ),
  ),
  curious(
    MascotPose(
      tilt: -7,
      leftArm: MascotArm(
        Offset(49, 134),
        Offset(46, 116),
        Offset(65, 107),
        inFront: true,
      ),
      leftHand: MascotHand.fist,
      eyes: MascotEyes.look,
      brows: MascotBrows.raise,
      mouth: MascotMouth.hmm,
      bubble: MascotBubble.question,
    ),
  ),
  focused(
    MascotPose(
      eyes: MascotEyes.look,
      brows: MascotBrows.raise,
      mouth: MascotMouth.small,
    ),
  ),
  happy(
    MascotPose(
      leftArm: MascotArm(Offset(54, 112), Offset(37, 98), Offset(30, 78)),
      rightArm: MascotArm(Offset(126, 112), Offset(143, 98), Offset(150, 78)),
      leftHand: MascotHand.open,
      rightHand: MascotHand.open,
      eyes: MascotEyes.closed,
      brows: MascotBrows.up,
      mouth: MascotMouth.grin,
      cheeks: 1,
      sparkles: true,
    ),
  ),
  encourage(
    MascotPose(
      rightArm: MascotArm(Offset(126, 112), Offset(142, 104), Offset(148, 88)),
      rightHand: MascotHand.fist,
      brows: MascotBrows.up,
      mouth: MascotMouth.calm,
      cheeks: .5,
    ),
  ),
  listen(
    MascotPose(
      tilt: 6,
      rightArm: MascotArm(Offset(126, 108), Offset(146, 94), Offset(146, 72)),
      rightHand: MascotHand.cup,
      eyes: MascotEyes.wide,
      brows: MascotBrows.up,
      mouth: MascotMouth.o,
    ),
  ),
  talk(
    MascotPose(
      rightArm: MascotArm(Offset(126, 114), Offset(140, 116), Offset(150, 104)),
      rightHand: MascotHand.palm,
      brows: MascotBrows.up,
      mouth: MascotMouth.bigO,
      bubble: MascotBubble.dots,
      cheeks: .4,
    ),
  ),
  understand(
    MascotPose(
      tilt: -5,
      rightArm: MascotArm(Offset(126, 118), Offset(138, 126), Offset(152, 124)),
      rightHand: MascotHand.palm,
      eyes: MascotEyes.soft,
      mouth: MascotMouth.soft,
      cheeks: .4,
    ),
  ),
  sleep(
    MascotPose(
      tilt: 6,
      eyes: MascotEyes.sleep,
      brows: MascotBrows.none,
      mouth: MascotMouth.tiny,
      bubble: MascotBubble.sleep,
    ),
  ),

  /// Holds the phone out to the parent (kids' welcome).
  handoff(
    MascotPose(
      leftArm: MascotArm(
        Offset(52, 122),
        Offset(42, 142),
        Offset(70, 146),
        inFront: true,
      ),
      rightArm: MascotArm(
        Offset(128, 122),
        Offset(138, 142),
        Offset(110, 146),
        inFront: true,
      ),
      leftHand: MascotHand.open,
      rightHand: MascotHand.open,
      brows: MascotBrows.up,
      mouth: MascotMouth.grin,
      cheeks: .6,
      phone: true,
    ),
  ),

  /// Covers its eyes (e.g. while a password is typed).
  cover(
    MascotPose(
      leftArm: MascotArm(
        Offset(54, 122),
        Offset(58, 104),
        Offset(76, 82),
        inFront: true,
      ),
      rightArm: MascotArm(
        Offset(126, 122),
        Offset(122, 104),
        Offset(104, 82),
        inFront: true,
      ),
      leftHand: MascotHand.cover,
      rightHand: MascotHand.cover,
      eyes: MascotEyes.closed,
      brows: MascotBrows.up,
      cheeks: .9,
    ),
  ),

  /// Peeks over one hand (e.g. when the password is shown).
  peek(
    MascotPose(
      leftArm: MascotArm(
        Offset(53, 134),
        Offset(48, 118),
        Offset(67, 104),
        inFront: true,
      ),
      rightArm: MascotArm(
        Offset(126, 122),
        Offset(122, 104),
        Offset(104, 82),
        inFront: true,
      ),
      leftHand: MascotHand.cover,
      rightHand: MascotHand.cover,
      eyes: MascotEyes.wide,
      brows: MascotBrows.raise,
      cheeks: .6,
    ),
  ),

  /// At ease: arms down, a soft smile. For a gentle choice ("comfortable").
  calm(MascotPose(cheeks: .25)),

  /// Both arms up and eyes shut in a grin: a high-spirited choice.
  excited(
    MascotPose(
      leftArm: MascotArm(Offset(54, 112), Offset(38, 98), Offset(32, 78)),
      rightArm: MascotArm(Offset(126, 112), Offset(142, 98), Offset(148, 78)),
      leftHand: MascotHand.open,
      rightHand: MascotHand.open,
      eyes: MascotEyes.closed,
      brows: MascotBrows.none,
      mouth: MascotMouth.grin,
      cheeks: .45,
      sparkles: true,
    ),
  ),

  /// The most thrilled: a raised fist, a wide laugh and sparkles all round.
  // ASSUMPTION(design): from the Daily Goal design's "ecstatic" mood.
  ecstatic(
    MascotPose(
      leftArm: MascotArm(Offset(54, 112), Offset(38, 98), Offset(32, 78)),
      rightArm: MascotArm(Offset(126, 108), Offset(147, 90), Offset(154, 58)),
      leftHand: MascotHand.open,
      rightHand: MascotHand.fist,
      eyes: MascotEyes.closed,
      brows: MascotBrows.none,
      mouth: MascotMouth.laugh,
      cheeks: .45,
      sparkles: true,
    ),
  ),

  /// Thumbs up with the other hand on the hip: sure the learner can do it.
  /// Drawn in the character sheet's style (the sheet has none) and approved
  /// by the owner.
  confident(
    MascotPose(
      leftArm: MascotArm(Offset(56, 116), Offset(2, 134), Offset(62, 148)),
      rightArm: MascotArm(Offset(126, 112), Offset(144, 102), Offset(148, 84)),
      leftHand: MascotHand.open,
      rightHand: MascotHand.thumbsUp,
      brows: MascotBrows.confident,
      mouth: MascotMouth.proud,
      cheeks: .3,
      glint: true,
    ),
  ),

  /// Wishes the learner would stay, a hand held out: before leaving a lesson.
  /// Never sad, so nobody is made to feel guilty. Approved by the owner, as
  /// [farewell] is.
  hopeful(
    MascotPose(
      tilt: -4,
      rightArm: MascotArm(Offset(126, 118), Offset(138, 126), Offset(152, 124)),
      rightHand: MascotHand.palm,
      brows: MascotBrows.hopeful,
      mouth: MascotMouth.soft,
      cheeks: .4,
    ),
  ),

  /// [hopeful] with a wave: before signing out.
  farewell(
    MascotPose(
      tilt: -4,
      rightArm: MascotArm(Offset(126, 112), Offset(144, 98), Offset(150, 76)),
      rightHand: MascotHand.wave,
      brows: MascotBrows.hopeful,
      mouth: MascotMouth.soft,
      cheeks: .4,
    ),
  );

  const MascotExpression(this.pose);

  final MascotPose pose;

  /// How the expression moves while it rests, after the onboarding designs'
  /// moods: calm ones drift slowly, lively ones bounce, gestures repeat.
  MascotIdle get idle => switch (this) {
    welcome => MascotIdle.standard,
    curious => const MascotIdle(lift: 3, sway: 1.5),
    focused => const MascotIdle(lift: 3, period: AppMotion.characterFloatCalm),
    happy => const MascotIdle(
      lift: 7,
      period: AppMotion.characterFloatLively,
      stretch: .02,
    ),
    encourage => const MascotIdle(
      lift: 6,
      period: AppMotion.characterFloatLively,
      swing: -8,
      stretch: .018,
    ),
    listen => const MascotIdle(lift: 4, sway: 2),
    talk => const MascotIdle(lift: 4, swing: -6),
    understand || hopeful || farewell => const MascotIdle(
      lift: 3,
      period: AppMotion.characterFloatCalm,
      sway: 1.5,
    ),
    sleep => const MascotIdle(
      lift: 2,
      period: AppMotion.characterFloatCalm,
      stretch: .02,
    ),
    handoff || cover => const MascotIdle(lift: 3),
    peek => const MascotIdle(lift: 3, sway: 1),
    confident => const MascotIdle(
      period: AppMotion.characterFloatBrisk,
      swing: -7,
    ),
    calm => const MascotIdle(lift: 3, period: AppMotion.characterFloatCalm),
    excited => const MascotIdle(
      lift: 10,
      period: AppMotion.characterPulse,
      sway: 1.5,
      swing: -6,
      stretch: .025,
    ),
    ecstatic => const MascotIdle(
      lift: 16,
      period: AppMotion.characterFloatQuick,
      sway: 2,
      swing: -10,
      stretch: .035,
    ),
  };
}

/// Something the guide holds or wears, on top of any expression.
enum MascotProp {
  none,

  /// Holds a key in the raised right hand (forgot-password screens).
  key,

  /// Wears headphones (placement test).
  headphones,

  /// Round glasses: the adult learner on "who will learn".
  // ASSUMPTION(design): glasses, beanie and graduation cap are proposals for
  // the "who will learn" avatars, not yet in the approved drawing.
  glasses,

  /// A kid's cap with a little propeller: the child learner.
  beanie,

  /// A graduation cap with a tassel: the school student.
  gradCap;

  /// Hats replace the speech tuft, which would poke through them.
  bool get isHat => this == beanie || this == gradCap;
}

/// How much of the guide is shown.
enum MascotFraming {
  /// The whole figure with its ground shadow.
  full,

  /// Head and shoulders, for avatars; arms, tilt and effects are dropped.
  head,
}
