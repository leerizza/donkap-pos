import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/debt.dart';
import '../repositories/debt_repository.dart';

class GetDebtsUseCase implements UseCase<List<Debt>, NoParams> {
  final DebtRepository repository;
  GetDebtsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Debt>>> call(NoParams params) =>
      repository.getDebts();
}

class AddDebtUseCase implements UseCase<void, Debt> {
  final DebtRepository repository;
  AddDebtUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(Debt params) => repository.addDebt(params);
}

class DebtPaymentParams extends Equatable {
  final String customerName;
  final double amount;
  final String note;
  const DebtPaymentParams(this.customerName, this.amount, {this.note = ''});

  @override
  List<Object> get props => [customerName, amount, note];
}

class PayDebtUseCase implements UseCase<void, DebtPaymentParams> {
  final DebtRepository repository;
  PayDebtUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(DebtPaymentParams p) =>
      repository.payCustomerDebt(p.customerName, p.amount,
          note: p.note, at: DateTime.now());
}

class CancelDebtUseCase implements UseCase<void, String> {
  final DebtRepository repository;
  CancelDebtUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String id) =>
      repository.cancelManualDebt(id, DateTime.now());
}
