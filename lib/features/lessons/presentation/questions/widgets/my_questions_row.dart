import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/features/lessons/presentation/grammar/widgets/question_card.dart';
import 'package:englizia/features/lessons/presentation/questions/cubit/my_questions_cubit.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «أسئلتي للمدرس» among the rows of «أنا», with a word when a reply waits.
class MyQuestionsRow extends StatelessWidget {
  const MyQuestionsRow({required this.onOpen, super.key});

  /// Done when the learner comes back from the list.
  final Future<void> Function() onOpen;

  Future<void> _open(BuildContext context) async {
    final cubit = context.read<MyQuestionsCubit>();
    await onOpen();
    if (!cubit.isClosed) await cubit.load();
  }

  @override
  Widget build(BuildContext context) => MeMenuRow(
    icon: Icons.question_answer_outlined,
    label: 'my_questions_title'.tr(),
    tile: context.colors.tiles.blue,
    badge:
        context.select<MyQuestionsCubit, bool>(
          (cubit) => cubit.state.questions.unread > 0,
        )
        ? const NewReplyBadge()
        : null,
    onPressed: () => unawaited(_open(context)),
  );
}
