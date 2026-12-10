import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../transaction/domain/entities/transaction.dart';
import '../entities/checkout_request.dart';
import '../repositories/checkout_repository.dart';

class CompleteCheckoutUseCase implements UseCase<Transaction, CheckoutRequest> {
  final CheckoutRepository repository;
  CompleteCheckoutUseCase(this.repository);

  /// Payment checks that do not need stored data; stock is checked by the
  /// repository against persisted products.
  static String? paymentProblem(CheckoutRequest r) {
    if (r.lines.isEmpty) return 'Keranjang kosong.';
    if (r.lines.any((l) => l.quantity <= 0))
      return 'Jumlah barang tidak valid.';
    if (r.discountAmount < 0) return 'Diskon tidak valid.';
    if (r.paymentMethod == PaymentMethod.cash && r.cashReceived < r.total) {
      return 'Uang diterima kurang.';
    }
    if (r.paymentMethod == PaymentMethod.kasbon &&
        r.customerName.trim().isEmpty) {
      return 'Isi nama pelanggan untuk kasbon.';
    }
    return null;
  }

  @override
  Future<Either<Failure, Transaction>> call(CheckoutRequest params) async {
    final problem = paymentProblem(params);
    if (problem != null) return Left(ValidationFailure(problem));
    return repository.commitSale(params);
  }
}
