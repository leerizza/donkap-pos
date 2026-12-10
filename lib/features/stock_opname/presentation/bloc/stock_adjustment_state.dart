part of 'stock_adjustment_bloc.dart';

enum StockAdjustmentStatus {
  initial,
  loading,
  loaded,
  submitting,
  error,
  success
}

class StockAdjustmentState extends Equatable {
  final StockAdjustmentStatus status;
  final List<StockAdjustment> adjustments;
  final String? message;

  /// The submission the current status belongs to, so only the screen that
  /// sent it reacts.
  final String? operationId;
  final StockAdjustment? last;

  const StockAdjustmentState({
    this.status = StockAdjustmentStatus.initial,
    this.adjustments = const [],
    this.message,
    this.operationId,
    this.last,
  });

  StockAdjustmentState copyWith({
    StockAdjustmentStatus? status,
    List<StockAdjustment>? adjustments,
    String? message,
    String? operationId,
    StockAdjustment? last,
  }) {
    return StockAdjustmentState(
      status: status ?? this.status,
      adjustments: adjustments ?? this.adjustments,
      message: message,
      operationId: operationId ?? this.operationId,
      last: last ?? this.last,
    );
  }

  @override
  List<Object?> get props => [status, adjustments, message, operationId, last];
}
