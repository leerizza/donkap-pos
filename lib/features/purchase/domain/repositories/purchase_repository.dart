import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/purchase.dart';

abstract class PurchaseRepository {
  Future<Either<Failure, List<Purchase>>> getPurchases();

  /// Records the purchase and adds its quantities to stock in one journaled
  /// operation. Submitting the same purchase id again changes nothing.
  Future<Either<Failure, void>> commitPurchase(Purchase purchase);
}
