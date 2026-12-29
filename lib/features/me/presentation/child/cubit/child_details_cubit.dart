import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/me/domain/entities/child_details.dart';
import 'package:englizia/features/me/domain/repositories/child_repository.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class ChildDetailsState extends Equatable {
  const ChildDetailsState({
    this.status = LoadStatus.loading,
    this.saved,
    this.name = '',
    this.age,
    this.saving = false,
    this.done = false,
    this.failure,
  });

  final LoadStatus status;

  /// As the server has them; null before they are read, or with no child.
  final ChildDetails? saved;
  final String name;
  final int? age;
  final bool saving;

  /// Saved: the sheet closes.
  final bool done;
  final Failure? failure;

  bool get changed =>
      saved != null && (name.trim() != saved!.name || age != saved!.age);

  bool get canSave =>
      status == LoadStatus.ready &&
      !saving &&
      changed &&
      name.trim().isNotEmpty &&
      age != null &&
      childAges.contains(age);

  ChildDetailsState copyWith({
    LoadStatus? status,
    ChildDetails? saved,
    String? name,
    int? age,
    bool? saving,
    bool? done,
    Failure? Function()? failure,
  }) => ChildDetailsState(
    status: status ?? this.status,
    saved: saved ?? this.saved,
    name: name ?? this.name,
    age: age ?? this.age,
    saving: saving ?? this.saving,
    done: done ?? this.done,
    failure: failure != null ? failure() : this.failure,
  );

  @override
  List<Object?> get props => [status, saved, name, age, saving, done, failure];
}

/// «اسم الطفل وعمره» behind the parent's number (FR-A2-06): the name and
/// age onboarding took, corrected. Nothing else of the child changes.
class ChildDetailsCubit extends Cubit<ChildDetailsState> {
  ChildDetailsCubit(this._children) : super(const ChildDetailsState());

  final ChildRepository _children;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading, failure: () => null));
    final result = await _children.getChild();
    if (isClosed) return;
    switch (result) {
      case Ok(value: final child?):
        emit(
          ChildDetailsState(
            status: LoadStatus.ready,
            saved: child,
            name: child.name,
            age: child.age,
          ),
        );
      case Ok():
        emit(
          state.copyWith(
            status: LoadStatus.failure,
            failure: () => const NotFoundFailure(),
          ),
        );
      case Err(:final failure):
        emit(
          state.copyWith(status: LoadStatus.failure, failure: () => failure),
        );
    }
  }

  void setName(String name) =>
      emit(state.copyWith(name: name, failure: () => null));

  void setAge(int age) => emit(state.copyWith(age: age, failure: () => null));

  Future<void> save() async {
    if (!state.canSave) return;
    final child = ChildDetails(
      trackId: state.saved!.trackId,
      name: state.name.trim(),
      age: state.age,
    );
    emit(state.copyWith(saving: true, failure: () => null));
    final result = await _children.saveChild(child);
    if (isClosed) return;
    switch (result) {
      case Ok():
        emit(state.copyWith(saving: false, saved: child, done: true));
      case Err(:final failure):
        emit(state.copyWith(saving: false, failure: () => failure));
    }
  }
}
