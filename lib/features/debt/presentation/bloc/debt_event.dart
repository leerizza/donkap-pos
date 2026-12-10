part of 'debt_bloc.dart';

abstract class DebtEvent extends Equatable {
  const DebtEvent();
  @override
  List<Object> get props => [];
}

class LoadDebts extends DebtEvent {}

class AddDebt extends DebtEvent {
  final Debt debt;
  const AddDebt(this.debt);
  @override
  List<Object> get props => [debt];
}

class PayCustomerDebt extends DebtEvent {
  final String customerName;
  final double amount;
  final String note;
  const PayCustomerDebt(this.customerName, this.amount, {this.note = ''});
  @override
  List<Object> get props => [customerName, amount, note];
}

class DeleteDebt extends DebtEvent {
  final String id;
  const DeleteDebt(this.id);
  @override
  List<Object> get props => [id];
}

class RemoveDebtsOfTransaction extends DebtEvent {
  final String transactionId;
  const RemoveDebtsOfTransaction(this.transactionId);
  @override
  List<Object> get props => [transactionId];
}
