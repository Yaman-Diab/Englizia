import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/me/data/repositories/child_repository_impl.dart';
import 'package:englizia/features/me/domain/entities/child_details.dart';
import 'package:englizia/features/me/domain/repositories/child_repository.dart';
import 'package:englizia/features/me/presentation/child/cubit/child_details_cubit.dart';
import 'package:englizia/features/me/presentation/child/widgets/child_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

const _lian = ChildDetails(trackId: 'kids', name: 'ليان', age: 6);

final class _Children implements ChildRepository {
  _Children({this.saveResult = const Ok(null)});

  ChildDetails? child = _lian;
  Result<void> saveResult;
  final saved = <ChildDetails>[];

  @override
  Future<Result<ChildDetails?>> getChild() async => Ok(child);

  @override
  Future<Result<void>> saveChild(ChildDetails child) async {
    saved.add(child);
    return saveResult;
  }
}

void main() {
  setUpAll(initLocalizationForTests);

  group('the child of GET /app/enrollments', () {
    Map<String, Object?> enrollment(
      String id, {
      bool kids = false,
      bool active = false,
      Map<String, Object?>? child,
    }) => {
      'trackId': id,
      'track': {'id': id, 'kidsMode': kids},
      'isActive': active,
      'child': child,
    };

    test('the active kids track first, its name and age', () {
      expect(
        ChildRepositoryImpl.childOf([
          enrollment('general', active: true),
          enrollment('kids', kids: true, child: {'name': 'ليان', 'age': 6}),
        ]),
        _lian,
      );
    });

    test('a track made a kids one after joining has no child yet', () {
      expect(
        ChildRepositoryImpl.childOf([enrollment('kids', kids: true)]),
        const ChildDetails(trackId: 'kids'),
      );
    });

    test('no kids track, no child', () {
      expect(ChildRepositoryImpl.childOf([enrollment('general')]), isNull);
    });
  });

  group('ChildDetailsCubit', () {
    test('saves only a change, trimmed, with an age from 5 to 9', () async {
      final children = _Children();
      final cubit = ChildDetailsCubit(children);
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.canSave, isFalse);

      cubit.setName('  ليان  ');
      expect(cubit.state.canSave, isFalse, reason: 'the same name');
      cubit
        ..setName('  لين ')
        ..setAge(8);
      await cubit.save();

      expect(children.saved, [
        const ChildDetails(trackId: 'kids', name: 'لين', age: 8),
      ]);
      expect(cubit.state.done, isTrue);
    });

    test('a refusal is said and the answers stay', () async {
      final children = _Children(saveResult: const Err(NetworkFailure()));
      final cubit = ChildDetailsCubit(children);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.setAge(9);
      await cubit.save();

      expect(cubit.state.failure, const NetworkFailure());
      expect(cubit.state.age, 9);
      expect(cubit.state.done, isFalse);
    });
  });

  group('ChildSheet', () {
    Future<_Children> open(WidgetTester tester, {List<bool?>? closed}) async {
      final children = _Children();
      await tester.pumpLocalized(
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => closed?.add(
                await showChildSheet(
                  context,
                  cubit: ChildDetailsCubit(children),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return children;
    }

    testLayouts('lays out without overflow', (tester, layout) async {
      final children = _Children();
      await tester.pumpLocalized(
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showChildSheet(context, cubit: ChildDetailsCubit(children)),
            child: const Text('open'),
          ),
        ),
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('me_child_title'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the child and saves a new age', (tester) async {
      final closed = <bool?>[];
      final children = await open(tester, closed: closed);

      expect(find.text('ليان'), findsOneWidget);
      await tester.tap(find.text('7'));
      await tester.pump();
      await tester.tap(find.text('common_save'.tr()));
      await tester.pumpAndSettle();

      expect(children.saved.single.age, 7);
      expect(children.saved.single.name, 'ليان');
      expect(closed, [true]);
    });
  });
}
