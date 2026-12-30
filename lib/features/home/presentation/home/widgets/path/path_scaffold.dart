import 'package:flutter/material.dart';

/// Home's three parts: the head, the path under it and the day's sheet at the
/// bottom, the path running [overlap] behind the round corners of both.
class PathScaffold extends StatelessWidget {
  const PathScaffold({
    required this.head,
    required this.path,
    required this.sheet,
    super.key,
  });

  final Widget head;
  final Widget path;
  final Widget sheet;

  static const overlap = 28.0;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
    delegate: _Layout(),
    children: [
      LayoutId(id: _Part.path, child: path),
      LayoutId(id: _Part.sheet, child: sheet),
      LayoutId(id: _Part.head, child: head),
    ],
  );
}

enum _Part { head, path, sheet }

class _Layout extends MultiChildLayoutDelegate {
  _Layout();

  @override
  void performLayout(Size size) {
    final wide = BoxConstraints.tightFor(width: size.width);
    final head = layoutChild(_Part.head, wide).height;
    final sheet = layoutChild(_Part.sheet, wide).height;
    final top = head - PathScaffold.overlap;
    final bottom = size.height - sheet + (sheet > 0 ? PathScaffold.overlap : 0);
    layoutChild(
      _Part.path,
      BoxConstraints.tight(
        Size(size.width, (bottom - top).clamp(0, double.infinity)),
      ),
    );
    positionChild(_Part.head, Offset.zero);
    positionChild(_Part.path, Offset(0, top));
    positionChild(_Part.sheet, Offset(0, size.height - sheet));
  }

  @override
  bool shouldRelayout(_Layout old) => false;
}
