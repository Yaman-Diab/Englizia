import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/shake.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A one-time code in [length] boxes (design «أدخل الرمز»): one field under
/// the boxes takes the digits, so the keyboard, pasting and the phone's
/// offer of a code it received all work, and the boxes draw them, left to
/// right in either language. The next box to fill is marked while focused;
/// an error marks every box, shows [message] under them and
/// [shakeTrigger] shakes them.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes({
    required this.controller,
    required this.label,
    required this.length,
    this.focusNode,
    this.message,
    this.readOnly = false,
    this.autofocus = false,
    this.shakeTrigger,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;

  /// What the code is, for screen readers.
  final String label;
  final int length;
  final FocusNode? focusNode;
  final FieldMessage? message;
  final bool readOnly;
  final bool autofocus;
  final Object? shakeTrigger;
  final ValueChanged<String>? onChanged;

  static const _height = 56.0;
  static const _maxBoxWidth = 52.0;
  static const _halo = 4.0;
  static const _readOnlyOpacity = .55;

  @override
  State<CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<CodeBoxes> {
  FocusNode? _ownFocus;

  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(CodeBoxes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    super.dispose();
  }

  void _onFocus() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(context, AppMotion.quick);
    final error = widget.message?.tone == FieldMessageTone.error;
    // The field lies under the boxes, its text unseen: a tap anywhere on
    // them focuses it, and a long press offers to paste.
    final field = TextSelectionTheme(
      data: const TextSelectionThemeData(
        selectionColor: Colors.transparent,
        selectionHandleColor: Colors.transparent,
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        readOnly: widget.readOnly,
        autofocus: widget.autofocus,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: widget.readOnly
            ? null
            : const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(widget.length),
        ],
        autocorrect: false,
        enableSuggestions: false,
        showCursor: false,
        onChanged: widget.onChanged,
        style: context.texts.body.copyWith(color: Colors.transparent),
        // The theme's borders would show between the boxes.
        decoration: const InputDecoration(
          isCollapsed: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Shake(
          trigger: widget.shakeTrigger,
          child: AnimatedOpacity(
            duration: duration,
            opacity: widget.readOnly ? CodeBoxes._readOnlyOpacity : 1,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      CodeBoxes._maxBoxWidth * widget.length +
                      AppSpacing.sm * (widget.length - 1),
                ),
                child: SizedBox(
                  height: CodeBoxes._height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Semantics(label: widget.label, child: field),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: ListenableBuilder(
                              listenable: widget.controller,
                              builder: (context, _) =>
                                  _boxes(context, error: error),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.message case final message?) ...[
          const SizedBox(height: AppSpacing.sm),
          FieldMessageLine(message: message, duration: duration),
        ],
      ],
    );
  }

  Widget _boxes(BuildContext context, {required bool error}) {
    final colors = context.colors;
    final texts = context.texts;
    final code = widget.controller.text;
    final focused = _focus.hasFocus && !widget.readOnly;
    final next = code.length.clamp(0, widget.length - 1);
    final duration = AppMotion.resolve(context, AppMotion.fast);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          for (var i = 0; i < widget.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Builder(
                builder: (context) {
                  final active = focused && i == next && !error;
                  final (Color border, Color halo) = switch ((error, active)) {
                    (true, _) => (colors.error.fill, colors.error.surface),
                    (_, true) => (colors.primaryStrong, colors.primary.surface),
                    _ => (context.scheme.outline, Colors.transparent),
                  };
                  return AnimatedContainer(
                    duration: duration,
                    curve: AppMotion.out,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: border,
                        width: error || active ? 2 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(color: halo, spreadRadius: CodeBoxes._halo),
                      ],
                    ),
                    child: Text(
                      i < code.length ? code[i] : '',
                      style: texts.title.copyWith(color: colors.textPrimary),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
