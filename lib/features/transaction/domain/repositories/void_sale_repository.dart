import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../entities/transaction.dart';

class VoidSaleResult extends Equatable {
  final Transaction transaction;

  /// Money the cashier must hand back: the full amount for paid sales, or
  /// what was already repaid for a kasbon sale.
  final double refundAmount;

  /// Units put back into stock, per product id.
  final Map<String, int> restoredStock;

  const VoidSaleResult(this.transaction, this.refundAmount, this.restoredStock);

  @override
  List<Object?> get props => [transaction, refundAmount, restoredStock];
}

abstract class VoidSaleRepository {
  /// Cancels a sale once: marks it voided, returns deducted stock, closes the
  /// linked kasbon while keeping its payment history.
  Future<Either<Failure, VoidSaleResult>> voidSale(
      String transactionId, String reason);
}
