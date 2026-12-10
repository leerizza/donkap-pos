import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/stock_adjustment.dart';

abstract class StockAdjustmentRepository {
  Future<Either<Failure, List<StockAdjustment>>> getAdjustments();

  /// Journaled: adjustment record, product stock and ledger entry together.
  Future<Either<Failure, StockAdjustment>> commitStockChange(
      StockChangeRequest request);
}
