part of 'debt_bloc.dart';

enum DebtStatus { initial, loaded, error }

class DebtState extends Equatable {
  final DebtStatus status;
  final List<Debt> debts;

  /// One-shot feedback for snackbars; cleared on the next emit.
  final String? message;

  const DebtState({
    this.status = DebtStatus.initial,
    this.debts = const [],
    this.message,
  });

  List<CustomerDebt> get customers => CustomerDebt.group(debts);
  double get totalRemaining => debts.fold(0.0, (s, d) => s + d.remaining);

  DebtState copyWith(
      {DebtStatus? status, List<Debt>? debts, String? message}) {
    return DebtState(
      status: status ?? this.status,
      debts: debts ?? this.debts,
      message: message,
    );
  }

  @override
  List<Object?> get props => [status, debts, message];
}
