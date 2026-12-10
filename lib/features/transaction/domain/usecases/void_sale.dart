import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/void_sale_repository.dart';

class VoidSaleParams extends Equatable {
  final String transactionId;
  final String reason;
  const VoidSaleParams(this.transactionId, this.reason);

  @override
  List<Object?> get props => [transactionId, reason];
}

class VoidSaleUseCase implements UseCase<VoidSaleResult, VoidSaleParams> {
  final VoidSaleRepository repository;
  VoidSaleUseCase(this.repository);

  @override
  Future<Either<Failure, VoidSaleResult>> call(VoidSaleParams params) {
    if (params.reason.trim().isEmpty) {
      return Future.value(
          const Left(ValidationFailure('Pilih alasan pembatalan.')));
    }
    return repository.voidSale(params.transactionId, params.reason.trim());
  }
}
