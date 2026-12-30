import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/play_sound.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/content_app_bar.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/downloads/domain/entities/lesson_download.dart';
import 'package:englizia/features/downloads/presentation/downloads/cubit/downloads_cubit.dart';
import 'package:englizia/features/downloads/presentation/downloads/widgets/download_parts.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/me/presentation/settings/widgets/settings_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «التنزيلات»: the room the kept lessons take and the phone's own left, Wi-Fi
/// only or not, the quality of their videos, and each lesson, to pause, carry
/// on or remove.
// ASSUMPTION(design): no design yet; the settings' own groups and rows
// (docs/STATUS.md D-119).
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  late final _cubit = context.read<DownloadsCubit>();

  @override
  void initState() {
    super.initState();
    _cubit.loadUsage();
  }

  Future<void> _press(LessonDownload lesson) async {
    switch (lesson.status) {
      case DownloadStatus.queued || DownloadStatus.downloading:
        await _cubit.pause(lesson.lessonId);
      case DownloadStatus.paused || DownloadStatus.failed:
        await resumeOrRemoveDownload(context, lesson);
      case DownloadStatus.done:
        if (!await confirmRemoveDownload(context)) return;
        playSound(AppSound.remove);
        await _cubit.remove(lesson.lessonId);
    }
  }

  Future<void> _quality(VideoQuality current) async {
    final quality = await showQualitySheet(
      context,
      current,
      title: 'downloads_quality'.tr(),
      among: const [VideoQuality.low, VideoQuality.medium, VideoQuality.high],
    );
    if (quality != null) await _cubit.setQuality(quality);
  }

  Future<void> _removeAll() async {
    if (await confirmRemoveDownload(context, all: true)) {
      playSound(AppSound.remove);
      await _cubit.removeAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.soft,
      appBar: ContentAppBar(
        title: 'downloads_title'.tr(),
        onBack: widget.onBack,
      ),
      body: BlocConsumer<DownloadsCubit, DownloadsState>(
        // A lesson finished or removed changes the room taken.
        listenWhen: (before, after) =>
            before.keptOf(before.lessons.keys) !=
            after.keptOf(after.lessons.keys),
        listener: (_, _) => _cubit.loadUsage(),
        builder: (context, state) {
          final lessons = state.lessons.values.toList();
          return ListView(
            padding: context.contentPadding(
              const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl - AppSpacing.xs,
                AppSpacing.sm,
                AppSpacing.xl - AppSpacing.xs,
                AppSpacing.xl,
              ),
            ),
            children: [
              if (state.usage case final usage?) _Usage(usage: usage),
              SettingsGroup(
                title: 'downloads_options'.tr(),
                rows: [
                  SettingsSwitchRow(
                    label: 'downloads_wifi_only'.tr(),
                    icon: Icons.wifi_rounded,
                    tile: colors.tiles.blue,
                    subtitle: 'downloads_wifi_only_hint'.tr(),
                    on: state.wifiOnly,
                    onChanged: (on) => _cubit.setWifiOnly(on: on),
                  ),
                  SettingsRow(
                    label: 'downloads_quality'.tr(),
                    icon: Icons.high_quality_outlined,
                    tile: colors.tiles.sky,
                    subtitle: 'downloads_quality_hint'.tr(),
                    value: qualityName(state.quality),
                    onPressed: () => _quality(state.quality),
                  ),
                ],
              ),
              if (lessons.isEmpty)
                const _Empty()
              else
                SettingsGroup(
                  title: 'downloads_lessons_title'.tr(),
                  rows: [
                    for (final lesson in lessons)
                      SettingsRow(
                        label: contentText(lesson.title),
                        icon: Icons.play_lesson_outlined,
                        tile: colors.tiles.green,
                        subtitle: [
                          if (lesson.unitTitle.isNotEmpty)
                            contentText(lesson.unitTitle),
                          downloadStatusText(lesson),
                          if (lesson.bytes > 0) downloadSize(lesson.bytes),
                        ].join('downloads_separator'.tr()),
                        chevron: false,
                        onPressed: () => _press(lesson),
                      ),
                    SettingsRow(
                      label: 'downloads_remove_all'.tr(),
                      icon: Icons.delete_outline_rounded,
                      chevron: false,
                      danger: true,
                      onPressed: _removeAll,
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'downloads_note'.tr(),
                textAlign: TextAlign.center,
                style: context.texts.caption.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The lessons kept, the room they take and the phone's own left.
class _Usage extends StatelessWidget {
  const _Usage({required this.usage});

  final DownloadUsage usage;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final free = usage.freeBytes;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        top: AppSpacing.md,
        bottom: AppSpacing.sm,
      ),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                'downloads_lessons'.plural(usage.lessons),
                if (usage.lessons > 0) downloadSize(usage.usedBytes),
              ].join('downloads_separator'.tr()),
              style: texts.bodyStrong,
            ),
            if (free != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'downloads_confirm_free'.tr(
                  namedArgs: {'free': downloadSize(free)},
                ),
                style: texts.caption.copyWith(color: colors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          AppIconView(AppIcon.download, size: 32, color: colors.textSecondary),
          const SizedBox(height: AppSpacing.md),
          Text(
            'downloads_empty_title'.tr(),
            textAlign: TextAlign.center,
            style: context.texts.title,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'downloads_empty_body'.tr(),
            textAlign: TextAlign.center,
            style: context.texts.body.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
