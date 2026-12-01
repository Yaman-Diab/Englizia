import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:flutter/material.dart';

/// A word's note from the content team, in its grey box (design 6.04): under
/// the meaning and the kind, over the sentence. [example] follows the note,
/// as the reader's card has one.
class NoteBox extends StatelessWidget {
  const NoteBox({required this.note, this.example, super.key});

  /// In Arabic, as the team writes it.
  final String note;
  final Widget? example;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final example = this.example;
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            note,
            textDirection: TextDirection.rtl,
            style: context.texts.caption.copyWith(color: colors.textSecondary),
          ),
          ?example,
        ],
      ),
    );
  }
}
