import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/me/presentation/child/cubit/child_details_cubit.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/widgets/child_age_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «اسم الطفل وعمره» (FR-A2-06): the parent corrects what onboarding took.
/// True once saved.
///
/// ASSUMPTION(design): 15.21 is not drawn yet (docs/STATUS.md D-150); this is
/// «أنا»'s own sheet with onboarding's name field and age pills.
Future<bool?> showChildSheet(
  BuildContext context, {
  ChildDetailsCubit? cubit,
}) => showMeSheet<bool>(
  context,
  (_) => BlocProvider(
    create: (_) => (cubit ?? sl<ChildDetailsCubit>())..load(),
    child: const ChildSheet(),
  ),
);

class ChildSheet extends StatefulWidget {
  const ChildSheet({super.key});

  @override
  State<ChildSheet> createState() => _ChildSheetState();
}

class _ChildSheetState extends State<ChildSheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final colors = context.colors;
    return BlocConsumer<ChildDetailsCubit, ChildDetailsState>(
      listenWhen: (before, now) =>
          before.saved != now.saved || before.done != now.done,
      listener: (context, state) {
        if (state.done) {
          Navigator.of(context).pop(true);
        } else if (_name.text.isEmpty && state.name.isNotEmpty) {
          _name.text = state.name;
        }
      },
      builder: (context, state) {
        final cubit = context.read<ChildDetailsCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MeSheetHeading(title: 'me_child_title'.tr()),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'me_child_body'.tr(),
              style: texts.body.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (state.status == LoadStatus.loading)
              const SizedBox(height: 160, child: AppStateView.loading())
            else if (state.status == LoadStatus.failure)
              AppStateView.error(
                message: state.failure.messageOrUnknown,
                onRetry: cubit.load,
              )
            else ...[
              Text(
                'onboarding_child_name_label'.tr(),
                style: texts.captionStrong.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _name,
                onChanged: cubit.setName,
                enabled: !state.saving,
                maxLength: childNameMaxLength,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(counterText: ''),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'onboarding_child_age_question'.tr(),
                style: texts.bodyStrong,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  for (final (i, age) in childAges.indexed) ...[
                    if (i > 0) const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChildAgePill(
                        age: age,
                        selected: state.age == age,
                        onTap: () {
                          if (!state.saving) cubit.setAge(age);
                        },
                      ),
                    ),
                  ],
                ],
              ),
              if (state.failure case final failure?) ...[
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    failure.localizedMessage,
                    style: texts.caption.copyWith(color: context.scheme.error),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'common_save'.tr(),
                isLoading: state.saving,
                onPressed: state.canSave ? cubit.save : null,
              ),
            ],
          ],
        );
      },
    );
  }
}
