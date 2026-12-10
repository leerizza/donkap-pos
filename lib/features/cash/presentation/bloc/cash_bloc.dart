import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../data/repositories/cash_repository.dart';
import '../../domain/cash_session.dart';

sealed class CashEvent {}

class LoadCash extends CashEvent {}

class OpenShift extends CashEvent {
  final double openingBalance;
  OpenShift(this.openingBalance);
}

class AddCashEntry extends CashEvent {
  final CashEntry entry;
  AddCashEntry(this.entry);
}

class CloseShift extends CashEvent {
  final double counted;
  final CashSummary summary;
  final String note;
  CloseShift(this.counted, this.summary, this.note);
}

class CashState extends Equatable {
  final List<CashSession> sessions;
  final String? error;
  final bool busy;

  /// Changes on every successful write; screens use it to close dialogs.
  final int savedCount;

  const CashState(
      {this.sessions = const [],
      this.error,
      this.busy = false,
      this.savedCount = 0});

  CashSession? get open => sessions.where((s) => s.isOpen).firstOrNull;

  @override
  List<Object?> get props => [sessions, error, busy, savedCount];
}

class CashBloc extends Bloc<CashEvent, CashState> {
  final CashRepository repo;

  CashBloc(this.repo) : super(const CashState()) {
    on<LoadCash>((e, emit) =>
        emit(CashState(sessions: repo.all(), savedCount: state.savedCount)));
    on<OpenShift>((e, emit) =>
        _write(emit, () => repo.openShift(e.openingBalance, DateTime.now())));
    on<AddCashEntry>((e, emit) {
      final open = state.open;
      if (open == null) return null;
      return _write(emit, () => repo.addEntry(open.id, e.entry));
    });
    on<CloseShift>((e, emit) {
      final open = state.open;
      if (open == null) return null;
      return _write(
          emit,
          () => repo.closeShift(open.id,
              counted: e.counted,
              summary: e.summary,
              at: DateTime.now(),
              note: e.note));
    });
  }

  Future<void> _write(Emitter<CashState> emit,
      Future<Either<Failure, CashSession>> Function() action) async {
    emit(CashState(
        sessions: state.sessions, busy: true, savedCount: state.savedCount));
    final r = await action();
    r.fold(
      (f) => emit(CashState(
          sessions: state.sessions,
          error: f.message,
          savedCount: state.savedCount)),
      (_) => emit(
          CashState(sessions: repo.all(), savedCount: state.savedCount + 1)),
    );
  }
}
