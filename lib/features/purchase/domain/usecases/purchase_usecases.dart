import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/purchase.dart';
import '../repositories/purchase_repository.dart';

class GetPurchasesUseCase implements UseCase<List<Purchase>, NoParams> {
  final PurchaseRepository repository;
  GetPurchasesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Purchase>>> call(NoParams params) =>
      repository.getPurchases();
}

class SavePurchaseUseCase implements UseCase<void, Purchase> {
  final PurchaseRepository repository;
  SavePurchaseUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(Purchase params) {
    if (params.items.isEmpty || params.items.any((i) => i.quantity <= 0)) {
      return Future.value(
          const Left(ValidationFailure('Jumlah barang harus lebih dari 0.')));
    }
    return repository.commitPurchase(params);
  }
}
