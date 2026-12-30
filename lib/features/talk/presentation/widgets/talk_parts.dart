import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/widgets/ai_spark.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/media/kept_media.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:flutter/material.dart';

/// The character's picture, or its initial while there is none: violet for
/// an AI conversation, blue for a written one.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    required this.character,
    required this.size,
    required this.kind,
    super.key,
  });

  final TalkCharacter character;
  final double size;
  final TalkKind kind;

  /// The initial's size against the circle's (design).
  static const _initialRatio = .4;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = kind == TalkKind.ai ? colors.ai : colors.primary;
    final initial = Center(
      child: Text(
        character.name.characters.first.toUpperCase(),
        style: context.texts.title.copyWith(
          color: tone.text,
          fontSize: size * _initialRatio,
          height: 1,
        ),
      ),
    );
    final url = character.avatarUrl;
    final drawn = Drawing.ofAsset(url);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: tone.surface, shape: BoxShape.circle),
        child: switch (url) {
          null => initial,
          // A drawing is to the waist: the circle shows the face.
          _ when drawn != null => Transform.scale(
            scale: _face,
            alignment: Alignment.topCenter,
            child: DrawingView(drawn, alignment: Alignment.topCenter),
          ),
          _ => Image(
            image: KeptMedia.image(url),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => initial,
          ),
        },
      ),
    );
  }

  static const _face = 1.35;
}

/// The character where the conversation happens, filling its box. The server
/// has a picture of the person only, so one it sends stands in a plain room.
class CharacterScene extends StatelessWidget {
  const CharacterScene({
    required this.character,
    required this.kind,
    this.alignment = Alignment.center,
    super.key,
  });

  final TalkCharacter character;
  final TalkKind kind;
  final Alignment alignment;

  static const _person = .66;

  @override
  Widget build(BuildContext context) {
    final scene = Drawing.ofAsset(character.avatarUrl)?.scene;
    if (scene != null) {
      return DrawingView(scene, fit: BoxFit.cover, alignment: alignment);
    }
    final colors = context.colors;
    final tone = kind == TalkKind.ai ? colors.ai : colors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: heroGradient(tone)),
      child: LayoutBuilder(
        builder: (context, box) => Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: colors.onPrimaryStrong,
                width: AppSizes.cardEdge,
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSizes.cardEdge),
              child: CharacterAvatar(
                character: character,
                size: box.biggest.shortestSide * _person,
                kind: kind,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «✦ محادثة ذكية» or «محادثة مكتوبة», as a line of words.
class TalkKindLine extends StatelessWidget {
  const TalkKindLine({required this.kind, super.key});

  final TalkKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ai = kind == TalkKind.ai;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ai) ...[
          const AiSpark(size: AppSizes.iconSm),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            ai ? 'talk_kind_ai'.tr() : 'talk_kind_written'.tr(),
            style: context.texts.captionStrong.copyWith(
              color: ai ? colors.ai.text : colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Something said on a scene's corner: white, or [color]ed with white words.
class ScenePill extends StatelessWidget {
  const ScenePill({required this.child, this.color, super.key});

  final Widget child;
  final Color? color;

  static const height = 34.0;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: height, minWidth: height),
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: color ?? context.colors.surface,
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: child,
  );
}
