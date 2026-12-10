import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/repositories/void_sale_repository.dart';
import '../../domain/usecases/void_sale.dart';

class SubmitVoidSale {
  final String transactionId;
  final String reason;
  const SubmitVoidSale(this.transactionId, this.reason);
}

enum VoidSaleStatus { idle, submitting, success, failure }

class VoidSaleState extends Equatable {
  final VoidSaleStatus status;
  final VoidSaleResult? result;
  final String? error;

  const VoidSaleState(
      {this.status = VoidSaleStatus.idle, this.result, this.error});

  @override
  List<Object?> get props => [status, result, error];
}

class VoidSaleBloc extends Bloc<SubmitVoidSale, VoidSaleState> {
  final VoidSaleUseCase voidSale;

  VoidSaleBloc({required this.voidSale}) : super(const VoidSaleState()) {
    on<SubmitVoidSale>((event, emit) async {
      if (state.status == VoidSaleStatus.submitting) return;
      emit(const VoidSaleState(status: VoidSaleStatus.submitting));
      final result =
          await voidSale(VoidSaleParams(event.transactionId, event.reason));
      result.fold(
        (f) => emit(
            VoidSaleState(status: VoidSaleStatus.failure, error: f.message)),
        (r) => emit(VoidSaleState(status: VoidSaleStatus.success, result: r)),
      );
    });
  }
}
