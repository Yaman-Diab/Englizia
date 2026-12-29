import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/features/me/presentation/legal/widgets/legal_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Which of the legal pages.
enum LegalDocument { privacy, terms }

/// The app's own copy of a legal page (`docs/legal/publish/`, the text the
/// website shows): opened when the panel's page can't be, with no connection
/// or no browser, or when the panel names none.
class LegalPage extends StatelessWidget {
  const LegalPage({required this.document, this.bundle, super.key});

  final LegalDocument document;

  /// Where the text is read from; the app's own assets by default.
  final AssetBundle? bundle;

  static String assetOf(LegalDocument document, String languageCode) {
    final language = languageCode == 'ar' ? 'ar' : 'en';
    return 'docs/legal/publish/${document.name}.$language.md';
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (document) {
      LegalDocument.privacy => 'onboarding_save_privacy'.tr(),
      LegalDocument.terms => 'onboarding_save_terms'.tr(),
    };
    final asset = assetOf(document, context.locale.languageCode);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder<String>(
        future: (bundle ?? rootBundle).loadString(asset),
        builder: (context, snapshot) {
          final text = snapshot.data;
          if (text == null) return const SizedBox.shrink();
          final blocks = parseLegalText(text);
          return Directionality(
            // English pages stay left to right in the Arabic interface.
            textDirection: asset.contains('.ar.')
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: ListView.builder(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.screenGutter,
                vertical: AppSpacing.lg,
              ),
              itemCount: blocks.length,
              itemBuilder: (context, i) =>
                  ContentWidth(child: _LegalBlockView(blocks[i])),
            ),
          );
        },
      ),
    );
  }
}

class _LegalBlockView extends StatelessWidget {
  const _LegalBlockView(this.block);

  final LegalBlock block;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final colors = context.colors;
    return switch (block) {
      LegalTitle(:final text) => Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
        child: Semantics(
          header: true,
          child: _Runs(text, style: texts.display),
        ),
      ),
      LegalHeading(:final text, :final minor) => Padding(
        padding: const EdgeInsetsDirectional.only(
          top: AppSpacing.lg,
          bottom: AppSpacing.sm,
        ),
        child: Semantics(
          header: true,
          child: _Runs(text, style: minor ? texts.bodyStrong : texts.title),
        ),
      ),
      LegalItem(:final text, :final mark) => Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: AppSpacing.lg,
              child: Text(
                mark,
                style: texts.body.copyWith(color: colors.textSecondary),
              ),
            ),
            Expanded(child: _Runs(text, style: texts.body)),
          ],
        ),
      ),
      LegalParagraph(:final text) => Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
        child: _Runs(text, style: texts.body),
      ),
    };
  }
}

class _Runs extends StatelessWidget {
  const _Runs(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final strong = style == context.texts.body
        ? context.texts.bodyStrong
        : style;
    return Text.rich(
      TextSpan(
        children: [
          for (final run in legalRuns(text))
            TextSpan(text: run.text, style: run.bold ? strong : style),
        ],
      ),
      style: style.copyWith(color: context.colors.textPrimary),
    );
  }
}
