import 'package:fpdart/fpdart.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/purchase.dart';
import '../../domain/repositories/purchase_repository.dart';
import '../models/purchase_model.dart';

class PurchaseRepositoryImpl implements PurchaseRepository {
  @override
  Future<Either<Failure, List<Purchase>>> getPurchases() async {
    try {
      final list = HiveDatabase.purchaseBox.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      return Right(list);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> savePurchase(Purchase purchase) async {
    try {
      await HiveDatabase.purchaseBox
          .put(purchase.id, PurchaseModel.fromEntity(purchase));
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }
}
