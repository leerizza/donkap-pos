import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/purchase.dart';

abstract class PurchaseRepository {
  Future<Either<Failure, List<Purchase>>> getPurchases();
  Future<Either<Failure, void>> savePurchase(Purchase purchase);
}
