import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/guide_isle.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/sea_palette.dart';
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

/// What a question shows, big and in the middle of a card of sky and sea. It
/// takes the height it is given, and in what its content leaves the guide
/// stands on its island; with too little, there is only the sea.
// ASSUMPTION(design): the owner's reference of 2026-12-29, drawn with the
// app's own sea, island and guide.
class QuestionScene extends StatelessWidget {
  const QuestionScene({
    required this.child,
    this.face = MascotExpression.focused,
    super.key,
  });

  final Widget child;

  /// The guide's, while it says nothing.
  final MascotExpression face;

  /// The tallest a scene grows: past it a question's parts drift apart.
  static const maxHeight = 440.0;

  static const _side = AppSpacing.lg;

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
    final sea = SeaPalette.of(context);
    final guide = SceneGuideScope.maybeOf(context);
    final radius = BorderRadius.circular(AppRadius.xl);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: context.scheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [sea.haze, sea.general],
            ),
          ),
          child: _SceneLayout(
            guide: guide,
            sea: sea.deep,
            crest: sea.wave,
            cloud: sea.fog,
            direction: Directionality.of(context),
            content: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: _side),
              child: child,
            ),
            stand: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.md,
              ),
              child: _Stand(
                face: face,
                line: guide?.line,
                away: guide?.away ?? false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The guide on its island at the start, and what it says beside it.
class _Stand extends StatelessWidget {
  const _Stand({required this.face, required this.line, required this.away});

  final MascotExpression face;
  final String? line;
  final bool away;

  static const _widen = 1.2;
  static const _isle = .3;
  static const _feet = .1;
  static const _stir = .08;

  /// Below the card's edge, island and all.
  static const _down = 1.3;

  @override
  Widget build(BuildContext context) {
    final sea = SeaPalette.of(context);
    final land = sea.island;
    final line = this.line;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.maxHeight;
        final width = size * _widen;
        return AnimatedSlide(
          offset: Offset(0, away ? _down : 0),
          duration: AppMotion.resolve(context, AppMotion.fast),
          curve: AppMotion.inOut,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: width,
                  height: size,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: 0,
                        height: size * _isle,
                        child: CustomPaint(
                          painter: GuideIslePainter(
                            shore: sea.wave,
                            edge: land.sandEdge,
                            sand: land.sand,
                            grass: land.grass,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsetsDirectional.only(
                          bottom: size * _feet,
                        ),
                        child: Pulse(
                          trigger: line,
                          growth: line == null ? 0 : _stir,
                          alignment: Alignment.bottomCenter,
                          child: Mascot(
                            expression: line == null
                                ? face
                                : MascotExpression.encourage,
                            size: size * (1 - _feet),
                            sparkles: false,
                            shadow: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.resolve(context, AppMotion.bubbleIn),
                  switchInCurve: AppMotion.out,
                  child: line == null
                      ? const SizedBox.shrink()
                      : _Says(line, height: size, key: ValueKey(line)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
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
    required this.sea,
    required this.crest,
    required this.cloud,
    required this.direction,
  });

  final Widget content;
  final Widget stand;
  final SceneGuide? guide;
  final Color sea;
  final Color crest;
  final Color cloud;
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
    sea: sea,
    crest: crest,
    cloud: cloud,
    direction: direction,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderScene renderObject) =>
      renderObject
        ..guide = guide
        ..setLook(sea: sea, crest: crest, cloud: cloud, direction: direction);
}

/// Lays the content out, then the guide's stand in what is left, and draws
/// the clouds and the sea behind them.
class _RenderScene extends RenderBox
    with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  _RenderScene({
    required SceneGuide? guide,
    required Color sea,
    required Color crest,
    required Color cloud,
    required TextDirection direction,
  }) : _guide = guide,
       _sea = sea,
       _crest = crest,
       _cloud = cloud,
       _direction = direction;

  static const _top = 20.0;
  static const _water = 22.0;
  static const _overWater = 14.0;
  static const _feet = 6.0;
  static const _between = 12.0;
  static const _least = 84.0;
  static const _most = 132.0;

  SceneGuide? _guide;
  set guide(SceneGuide? value) {
    if (value == _guide) return;
    _guide = value;
    value?._shown = _standing;
  }

  Color _sea;
  Color _crest;
  Color _cloud;
  TextDirection _direction;

  void setLook({
    required Color sea,
    required Color crest,
    required Color cloud,
    required TextDirection direction,
  }) {
    if (sea == _sea &&
        crest == _crest &&
        cloud == _cloud &&
        direction == _direction) {
      return;
    }
    _sea = sea;
    _crest = crest;
    _cloud = cloud;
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
      math.max(constraints.minHeight, _top + content + _overWater + _water);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _content.getMinIntrinsicWidth(double.infinity);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _content.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _top + _content.getMinIntrinsicHeight(width) + _overWater + _water;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _top + _content.getMaxIntrinsicHeight(width) + _overWater + _water;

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
    final room = size.height - _feet - _between - _top - content.size.height;
    _standing = room >= _least;
    _guide?._shown = _standing;
    final tall = room.clamp(_least, _most);
    _stand.layout(BoxConstraints.tightFor(width: width, height: tall));
    final floor = _standing
        ? size.height - _feet - tall - _between
        : size.height - _water - _overWater;
    (content.parentData! as BoxParentData).offset = Offset(
      0,
      _top + math.max(0, floor - _top - content.size.height) / 2,
    );
    (_stand.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - _feet - tall,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    if (_standing) {
      _paintCloud(canvas, away: .8, up: 112, width: 58);
      _paintCloud(canvas, away: .58, up: 62, width: 40);
    }
    _paintSea(canvas);
    canvas.restore();
    context.paintChild(
      _content,
      offset + (_content.parentData! as BoxParentData).offset,
    );
    if (_standing) {
      context.paintChild(
        _stand,
        offset + (_stand.parentData! as BoxParentData).offset,
      );
    }
  }

  /// A cloud [away] across from the start and [up] from the card's edge.
  void _paintCloud(
    Canvas canvas, {
    required double away,
    required double up,
    required double width,
  }) {
    final x =
        size.width * (_direction == TextDirection.rtl ? 1 - away : away) -
        width / 2;
    final height = width * .3;
    final top = size.height - up;
    // Never behind what the question says.
    final said = (_content.parentData! as BoxParentData).offset.dy;
    if (top - height < said + _content.size.height) return;
    final shape = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, width, height),
          Radius.circular(height / 2),
        ),
      )
      ..addOval(
        Rect.fromLTWH(
          x + width * .22,
          top - height * .7,
          width * .4,
          width * .4,
        ),
      );
    canvas.drawPath(shape, Paint()..color = _cloud.withValues(alpha: .75));
  }

  void _paintSea(Canvas canvas) {
    const wave = 28.0;
    const rise = 4.0;
    final top = size.height - _water;
    final line = Path()..moveTo(0, top);
    for (var x = 0.0; x < size.width; x += wave) {
      line
        ..quadraticBezierTo(x + wave / 4, top - rise, x + wave / 2, top)
        ..quadraticBezierTo(x + wave * 3 / 4, top + rise, x + wave, top);
    }
    final water = Path.from(line)
      ..lineTo(size.width + wave, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(water, Paint()..color = _sea)
      ..drawPath(
        line,
        Paint()
          ..color = _crest
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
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
