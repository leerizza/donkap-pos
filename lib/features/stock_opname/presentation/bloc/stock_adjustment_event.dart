part of 'stock_adjustment_bloc.dart';

abstract class StockAdjustmentEvent extends Equatable {
  const StockAdjustmentEvent();

  @override
  List<Object> get props => [];
}

class LoadStockAdjustments extends StockAdjustmentEvent {}

class CommitStockChange extends StockAdjustmentEvent {
  final StockChangeRequest request;
  const CommitStockChange(this.request);
  @override
  List<Object> get props => [request];
}
