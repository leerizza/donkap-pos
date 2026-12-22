import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/expense/domain/entities/expense.dart';
import 'package:billing_app/features/expense/domain/repositories/expense_repository.dart';
import 'package:billing_app/features/expense/domain/usecases/expense_usecases.dart';
import 'package:billing_app/features/expense/presentation/bloc/expense_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

class _Repo implements ExpenseRepository {
  final list = <Expense>[];
  bool fail = false;

  @override
  Future<Either<Failure, List<Expense>>> getExpenses() async =>
      Right(List.of(list));

  @override
  Future<Either<Failure, void>> saveExpense(Expense e) async {
    if (fail) return const Left(CacheFailure('disk penuh'));
    list.add(e);
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> deleteExpense(String id) async {
    list.removeWhere((e) => e.id == id);
    return const Right(null);
  }
}

ExpenseBloc _bloc(_Repo r) => ExpenseBloc(
    getExpensesUseCase: GetExpensesUseCase(r),
    saveExpenseUseCase: SaveExpenseUseCase(r),
    deleteExpenseUseCase: DeleteExpenseUseCase(r));

final _e = Expense(
    id: '1', category: 'Gaji', amount: 50000, date: DateTime(2026, 1, 1));

void main() {
  test('pesan tersimpan baru muncul setelah data tersimpan', () async {
    final repo = _Repo();
    final bloc = _bloc(repo)..add(SaveExpense(_e));
    final s = await bloc.stream.firstWhere((s) => s.message != null);
    expect(s.message, 'Pengeluaran tersimpan');
    expect(s.expenses.single.id, '1');
    await bloc.close();
  });

  test('gagal simpan memberi pesan error, bukan tersimpan', () async {
    final repo = _Repo()..fail = true;
    final bloc = _bloc(repo)..add(SaveExpense(_e));
    final s = await bloc.stream.first;
    expect(s.error, contains('disk penuh'));
    expect(s.message, isNull);
    await bloc.close();
  });

  test('setiap simpan dan hapus memberi pesannya sendiri', () async {
    final repo = _Repo();
    final bloc = _bloc(repo);
    final seqs = <int>[];
    final sub = bloc.stream
        .where((s) => s.message != null)
        .listen((s) => seqs.add(s.seq));
    bloc
      ..add(SaveExpense(_e))
      ..add(const DeleteExpense('1'));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(seqs.length, 2);
    expect(seqs.toSet().length, 2);
    await sub.cancel();
    await bloc.close();
  });
}
