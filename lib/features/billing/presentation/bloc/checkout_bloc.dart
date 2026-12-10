import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../transaction/domain/entities/transaction.dart';
import '../../domain/entities/checkout_request.dart';
import '../../domain/usecases/complete_checkout.dart';

class SubmitCheckout {
  final CheckoutRequest request;
  const SubmitCheckout(this.request);
}

enum CheckoutStatus { idle, submitting, success, failure }

class CheckoutState extends Equatable {
  final CheckoutStatus status;
  final Transaction? transaction;
  final String? error;

  const CheckoutState(
      {this.status = CheckoutStatus.idle, this.transaction, this.error});

  @override
  List<Object?> get props => [status, transaction, error];
}

/// Runs one checkout. Success is emitted only after the sale is stored.
class CheckoutBloc extends Bloc<SubmitCheckout, CheckoutState> {
  final CompleteCheckoutUseCase completeCheckout;

  CheckoutBloc({required this.completeCheckout})
      : super(const CheckoutState()) {
    on<SubmitCheckout>((event, emit) async {
      if (state.status == CheckoutStatus.submitting ||
          state.status == CheckoutStatus.success) {
        return;
      }
      emit(const CheckoutState(status: CheckoutStatus.submitting));
      final result = await completeCheckout(event.request);
      result.fold(
        (f) => emit(
            CheckoutState(status: CheckoutStatus.failure, error: f.message)),
        (tx) => emit(
            CheckoutState(status: CheckoutStatus.success, transaction: tx)),
      );
    });
  }
}
