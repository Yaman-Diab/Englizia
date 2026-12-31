import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/speech_bubble.dart';
import 'package:englizia/core/design_system/widgets/spoken_line.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What the guide standing in a question's scene does, told from outside the
/// question: a page gives one to [SceneGuideScope], and the scene under it
/// follows.
class SceneGuide extends ChangeNotifier {
  /// The scene had room for the guide the last time it was laid out.
  bool get shown => _shown;
  bool _shown = false;

  /// What it says, in a bubble; null keeps it quiet.
  String? get line => _line;
  String? _line;

  /// It has gone down behind the scene's edge, as when it answers from the
  /// feedback's sheet instead: there is one guide on the screen.
  bool get away => _away;
  bool _away = false;

  void say(String line) {
    if (line == _line) return;
    _line = line;
    notifyListeners();
  }

  void quiet() {
    if (_line == null) return;
    _line = null;
    notifyListeners();
  }

  void setAway({required bool away}) {
    if (away == _away) return;
    _away = away;
    notifyListeners();
  }
}

/// Gives the scenes under it their [SceneGuide].
class SceneGuideScope extends InheritedNotifier<SceneGuide> {
  const SceneGuideScope({
    required SceneGuide guide,
    required super.child,
    super.key,
  }) : super(notifier: guide);

  static SceneGuide? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SceneGuideScope>()?.notifier;
}

/// A [SceneGuide] for a page that only sends it away.
class SceneGuideHost extends StatefulWidget {
  const SceneGuideHost({required this.away, required this.child, super.key});

  /// See [SceneGuide.away].
  final bool away;
  final Widget child;

  @override
  State<SceneGuideHost> createState() => _SceneGuideHostState();
}

class _SceneGuideHostState extends State<SceneGuideHost> {
  late final SceneGuide _guide;

  @override
  void initState() {
    super.initState();
    _guide = SceneGuide()..setAway(away: widget.away);
  }

  @override
  void didUpdateWidget(SceneGuideHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _guide.setAway(away: widget.away);
  }

  @override
  void dispose() {
    _guide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SceneGuideScope(guide: _guide, child: widget.child);
}

/// Behind a page with a [QuestionScene]: the sky, up to the window's top. The
/// scene brings the hills, and the sheet its answers are on. Off, it is the
/// page's own background.
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({required this.on, required this.child, super.key});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final land = LandPalette.of(context);
    final page = context.colors.background;
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.fast),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: on ? [land.skyTop, land.skyLow] : [page, page],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The answers' sheet goes on under the phone's own bar.
          Align(
            alignment: Alignment.bottomCenter,
            child: ColoredBox(
              color: page,
              child: SizedBox(
                width: double.infinity,
                height: MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// What a question shows, big in a bubble under the sky, over hills as wide
/// as the window that end at the sheet its answers are on. It takes the
/// height it is given, and in what the bubble leaves the guide stands on the
/// grass; with too little, there is only the grass. On a [SceneBackdrop].
// ASSUMPTION(design): the pictures the owner approved on 2026-12-30.
class QuestionScene extends StatelessWidget {
  const QuestionScene({
    required this.child,
    this.face = MascotExpression.focused,
    super.key,
  }) : _bubble = true;

  /// With a card of its own, which the guide doesn't say.
  const QuestionScene.card({
    required this.child,
    this.face = MascotExpression.focused,
    super.key,
  }) : _bubble = false;

  final Widget child;
  final bool _bubble;

  /// The guide's, while it says nothing.
  final MascotExpression face;

  /// The tallest a scene grows: past it a question's parts drift apart.
  static const maxHeight = 460.0;

  /// Between a scene and the answers under it, on the sheet.
  static const gap = AppSpacing.xl;

  static const _shadow = .1;

  static const _large = (size: 28.0, line: 42.0);
  static const _medium = (size: 24.0, line: 38.0);
  static const _small = (size: 20.0, line: 34.0);

  /// Letters up to which a sentence is [_large], then [_medium].
  static const _short = 44;
  static const _long = 90;

  /// The letters of a scene's sentence: the longer [text], the smaller, so
  /// the answers under it stay on the screen.
  static TextStyle sentence(BuildContext context, String text) {
    final size = switch (text.length) {
      <= _short => _large,
      <= _long => _medium,
      _ => _small,
    };
    final texts = context.texts;
    return texts
        .sized(texts.reading, size: size.size, line: size.line)
        .copyWith(color: context.colors.textPrimary);
  }

  @override
  Widget build(BuildContext context) {
    final land = LandPalette.of(context);
    final colors = context.colors;
    final guide = SceneGuideScope.maybeOf(context);
    return _SceneLayout(
      guide: guide,
      window: MediaQuery.sizeOf(context).width,
      hills: land.hills,
      sheet: colors.background,
      bubble: _bubble ? colors.surface : null,
      direction: Directionality.of(context),
      content: !_bubble
          ? child
          : DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                boxShadow: [
                  BoxShadow(
                    color: context.scheme.shadow.withValues(alpha: _shadow),
                    offset: const Offset(0, AppSpacing.sm),
                    blurRadius: AppSpacing.xl,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: child,
              ),
            ),
      stand: _Stand(face: face, line: guide?.line, away: guide?.away ?? false),
    );
  }
}

/// The guide on the grass at the start, and beside it what it says, or a
/// barn and its trees.
class _Stand extends StatelessWidget {
  const _Stand({required this.face, required this.line, required this.away});

  final MascotExpression face;
  final String? line;
  final bool away;

  static const _widen = 1.2;
  static const _stir = .08;

  /// Behind the answers' sheet.
  static const _down = 1.3;

  @override
  Widget build(BuildContext context) {
    final line = this.line;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.maxHeight;
        final width = size * _widen;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ExcludeSemantics(
              child: AnimatedSlide(
                offset: Offset(0, away ? _down : 0),
                duration: AppMotion.resolve(context, AppMotion.fast),
                curve: AppMotion.inOut,
                child: SizedBox(
                  width: width,
                  child: Pulse(
                    trigger: line,
                    growth: line == null ? 0 : _stir,
                    alignment: Alignment.bottomCenter,
                    child: Mascot(
                      expression: line == null
                          ? face
                          : MascotExpression.encourage,
                      size: size,
                      sparkles: false,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: AppMotion.resolve(context, AppMotion.bubbleIn),
                switchInCurve: AppMotion.out,
                child: line == null
                    ? _Farm(height: size)
                    : _Says(line, height: size, key: ValueKey(line)),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// What stands behind the guide, away from it.
class _Farm extends StatelessWidget {
  const _Farm({required this.height});

  final double height;

  static const _barn = .4;
  static const _tree = .36;
  static const _fence = .18;
  static const _flower = .14;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: ClipRect(
      child: Stack(
        children: [
          PositionedDirectional(
            end: height * .3,
            bottom: height * .24,
            child: DrawingView(Drawing.tree, height: height * _tree),
          ),
          PositionedDirectional(
            end: 0,
            bottom: height * .3,
            child: DrawingView(Drawing.barn, height: height * _barn),
          ),
          PositionedDirectional(
            end: height * .62,
            bottom: height * .06,
            child: DrawingView(Drawing.fence, height: height * _fence),
          ),
          PositionedDirectional(
            end: height * .08,
            bottom: height * .04,
            child: DrawingView(Drawing.flowerCoral, height: height * _flower),
          ),
        ],
      ),
    ),
  );
}

class _Says extends StatelessWidget {
  const _Says(this.line, {required this.height, super.key});

  final String line;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Align(
      alignment: AlignmentDirectional.bottomStart,
      child: SizedBox(
        height: height,
        // Large text makes it smaller, never taller than the guide's place.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth),
            child: BubbleShell(child: SpokenLine(line)),
          ),
        ),
      ),
    ),
  );
}

enum _Part { content, stand }

class _SceneLayout
    extends SlottedMultiChildRenderObjectWidget<_Part, RenderBox> {
  const _SceneLayout({
    required this.content,
    required this.stand,
    required this.guide,
    required this.window,
    required this.hills,
    required this.sheet,
    required this.bubble,
    required this.direction,
  });

  final Widget content;
  final Widget stand;
  final SceneGuide? guide;
  final double window;
  final (Color, Color) hills;
  final Color sheet;

  /// The bubble's own colour, for its tail; null with no bubble.
  final Color? bubble;
  final TextDirection direction;

  @override
  Iterable<_Part> get slots => _Part.values;

  @override
  Widget childForSlot(_Part slot) => switch (slot) {
    _Part.content => content,
    _Part.stand => stand,
  };

  @override
  _RenderScene createRenderObject(BuildContext context) => _RenderScene(
    guide: guide,
    window: window,
    hills: hills,
    sheet: sheet,
    bubble: bubble,
    direction: direction,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderScene renderObject) =>
      renderObject
        ..guide = guide
        ..setLook(
          window: window,
          hills: hills,
          sheet: sheet,
          bubble: bubble,
          direction: direction,
        );
}

/// Lays the content out, then the guide's stand in what is left, and draws
/// the hills behind them and the answers' sheet under them.
class _RenderScene extends RenderBox
    with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  _RenderScene({
    required SceneGuide? guide,
    required double window,
    required (Color, Color) hills,
    required Color sheet,
    required Color? bubble,
    required TextDirection direction,
  }) : _guide = guide,
       _window = window,
       _hills = hills,
       _sheet = sheet,
       _bubble = bubble,
       _direction = direction;

  static const _grass = 32.0;
  static const _between = 20.0;
  static const _least = 84.0;
  static const _most = 150.0;

  /// The bubble's tail: half its side, and how far it comes out.
  static const _tail = 11.0;

  SceneGuide? _guide;
  set guide(SceneGuide? value) {
    if (value == _guide) return;
    _guide = value;
    value?._shown = _standing;
  }

  double _window;
  (Color, Color) _hills;
  Color _sheet;
  Color? _bubble;
  TextDirection _direction;

  void setLook({
    required double window,
    required (Color, Color) hills,
    required Color sheet,
    required Color? bubble,
    required TextDirection direction,
  }) {
    if (window == _window &&
        hills == _hills &&
        sheet == _sheet &&
        bubble == _bubble &&
        direction == _direction) {
      return;
    }
    _window = window;
    _hills = hills;
    _sheet = sheet;
    _bubble = bubble;
    _direction = direction;
    markNeedsPaint();
  }

  /// There is room for the guide.
  bool _standing = false;

  RenderBox get _content => childForSlot(_Part.content)!;
  RenderBox get _stand => childForSlot(_Part.stand)!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  static double _height(BoxConstraints constraints, double content) =>
      math.max(constraints.minHeight, content + _grass);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _content.getMinIntrinsicWidth(double.infinity);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _content.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _content.getMinIntrinsicHeight(width) + _grass;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _content.getMaxIntrinsicHeight(width) + _grass;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final content = _content.getDryLayout(
      BoxConstraints.tightFor(width: constraints.maxWidth),
    );
    return constraints.constrain(
      Size(constraints.maxWidth, _height(constraints, content.height)),
    );
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final content = _content
      ..layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    size = constraints.constrain(
      Size(width, _height(constraints, content.size.height)),
    );
    final room = size.height - _between - content.size.height;
    _standing = room >= _least;
    _guide?._shown = _standing;
    final tall = room.clamp(_least, _most);
    _stand.layout(BoxConstraints.tightFor(width: width, height: tall));
    final floor = size.height - (_standing ? tall + _between : _grass);
    (content.parentData! as BoxParentData).offset = Offset(
      0,
      math.max(0, floor - content.size.height) / 2,
    );
    (_stand.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - tall,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _paintHills(context.canvas);
    context.canvas.restore();
    if (_standing) {
      context.paintChild(
        _stand,
        offset + (_stand.parentData! as BoxParentData).offset,
      );
    }
    // A child may have moved the painting on to another canvas.
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _paintSheet(context.canvas);
    context.canvas.restore();
    context.paintChild(
      _content,
      offset + (_content.parentData! as BoxParentData).offset,
    );
    final bubble = _bubble;
    if (!_standing || bubble == null) return;
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _paintTail(context.canvas, bubble);
    context.canvas.restore();
  }

  /// The hills go on to the window's sides, past the page's own margins.
  double get _bleed => math.max(0, (_window - size.width) / 2);

  void _paintHills(Canvas canvas) {
    final left = -_bleed;
    final wide = size.width + _bleed * 2;
    final tall = _standing ? _stand.size.height : _grass;
    final bottom = size.height + AppRadius.sheet;
    final (far, near) = _hills;
    Path hill(double top, double first, double second) => Path()
      ..moveTo(left, top)
      ..cubicTo(
        left + wide * .3,
        top - tall * first,
        left + wide * .62,
        top + tall * second,
        left + wide,
        top - tall * first * .4,
      )
      ..lineTo(left + wide, bottom)
      ..lineTo(left, bottom)
      ..close();
    canvas
      ..drawPath(hill(size.height - tall * .62, .42, .2), Paint()..color = far)
      ..drawPath(
        hill(size.height - tall * .3, .18, .06),
        Paint()..color = near,
      );
  }

  /// Where the answers are, down past the end of the page.
  void _paintSheet(Canvas canvas) => canvas.drawRRect(
    RRect.fromRectAndCorners(
      Rect.fromLTRB(
        -_bleed,
        size.height,
        size.width + _bleed,
        size.height + _window * 4,
      ),
      topLeft: const Radius.circular(AppRadius.sheet),
      topRight: const Radius.circular(AppRadius.sheet),
    ),
    Paint()..color = _sheet,
  );

  /// From the bubble down to the guide's head.
  void _paintTail(Canvas canvas, Color bubble) {
    final content = (_content.parentData! as BoxParentData).offset;
    final guide = _stand.size.height * _Stand._widen / 2;
    canvas
      ..save()
      ..translate(
        _direction == TextDirection.rtl ? size.width - guide : guide,
        content.dy + _content.size.height - 2,
      )
      ..rotate(math.pi / 4)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: Offset.zero, radius: _tail),
          const Radius.circular(4),
        ),
        Paint()..color = bubble,
      )
      ..restore();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    visitor(_content);
    if (_standing) visitor(_stand);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: (_content.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, position) =>
            _content.hitTest(result, position: position),
      );
}

/// The buttons at the foot of a page on the sky ([SceneBackdrop]), on the
/// page's own ground.
class SceneFoot extends StatelessWidget {
  const SceneFoot({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.background,
    child: Padding(
      padding: context.contentPadding(
        const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xl - AppSpacing.xs,
          vertical: AppSpacing.lg,
        ),
      ),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}
