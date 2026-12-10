import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../transaction/domain/entities/transaction.dart';
import '../entities/checkout_request.dart';

abstract class CheckoutRepository {
  /// Durably records the sale, its stock movements, the kasbon entry and the
  /// invoice number. Re-submitting the same operation returns the recorded
  /// sale without applying anything twice.
  Future<Either<Failure, Transaction>> commitSale(CheckoutRequest request);
}
