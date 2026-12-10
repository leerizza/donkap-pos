import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../debt/presentation/bloc/debt_bloc.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../transaction/domain/entities/transaction.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../domain/entities/checkout_request.dart';
import '../bloc/billing_bloc.dart';
import '../bloc/checkout_bloc.dart';
import 'receipt_page.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  PaymentMethod _method = PaymentMethod.cash;
  final _cashCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  final _customerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  double _cash = 0;
  bool _showDiscount = false;
  bool _showItems = false;
  Transaction? _completed;

  /// One id per checkout screen: a retry after a failure re-submits the same
  /// sale instead of creating a second one.
  final String _operationId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    final billing = context.read<BillingBloc>().state;
    if (billing.discountInput > 0) {
      _showDiscount = true;
      _discountCtrl.text = billing.discountType == DiscountType.nominal
          ? AppFormatters.number(billing.discountInput)
          : billing.discountInput.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _discountCtrl.dispose();
    _customerCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String? _blockReason(BillingState billing) {
    if (billing.cartItems.isEmpty) return 'Keranjang kosong';
    if (_method == PaymentMethod.cash && _cash < billing.totalAmount) {
      return _cash == 0 ? 'Isi uang diterima' : 'Uang diterima kurang';
    }
    if (_method == PaymentMethod.kasbon && _customerCtrl.text.trim().isEmpty) {
      return 'Isi nama pelanggan';
    }
    return null;
  }

  void _setCash(double value) {
    setState(() => _cash = value);
    _cashCtrl.text = value == 0 ? '' : AppFormatters.number(value);
  }

  void _applyDiscount(DiscountType type) {
    final raw = type == DiscountType.nominal
        ? AppFormatters.parseMoney(_discountCtrl.text)
        : (double.tryParse(_discountCtrl.text) ?? 0).clamp(0, 100).toDouble();
    context.read<BillingBloc>().add(ApplyDiscountEvent(raw, type));
  }

  void _submit(BillingState billing) {
    context.read<CheckoutBloc>().add(SubmitCheckout(CheckoutRequest(
          operationId: _operationId,
          lines: [
            for (final c in billing.cartItems)
              CheckoutLine(
                productId: c.product.id,
                productName: c.product.name,
                quantity: c.quantity,
                unitPrice: c.unitPrice,
              ),
          ],
          discountAmount: billing.discountAmount,
          paymentMethod: _method,
          cashReceived: _method == PaymentMethod.cash ? _cash : 0,
          customerName: _customerCtrl.text.trim(),
          customerPhone: _phoneCtrl.text.trim(),
          createdAt: DateTime.now(),
        )));
  }

  /// Called only after the sale is stored: now the cart may be cleared.
  void _onCommitted(Transaction tx) {
    context.read<BillingBloc>().add(ClearCartEvent());
    context.read<ProductBloc>().add(LoadProducts());
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    if (tx.paymentMethod == PaymentMethod.kasbon) {
      context.read<DebtBloc>().add(LoadDebts());
    }
    HapticFeedback.mediumImpact();
    setState(() => _completed = tx);
  }

  @override
  Widget build(BuildContext context) {
    if (_completed != null) {
      return ReceiptSuccessView(transaction: _completed!);
    }

    return BlocListener<CheckoutBloc, CheckoutState>(
      listener: (context, state) {
        if (state.status == CheckoutStatus.success) {
          _onCommitted(state.transaction!);
        } else if (state.status == CheckoutStatus.failure) {
          showAppSnack(context, state.error!, tone: Tone.danger);
        }
      },
      child: BlocBuilder<BillingBloc, BillingState>(
        builder: (context, billing) {
          final block = _blockReason(billing);
          final submitting = context.watch<CheckoutBloc>().state.status ==
              CheckoutStatus.submitting;
          return Scaffold(
            appBar: AppBar(title: const Text('Pembayaran')),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _totalCard(billing),
                const SizedBox(height: 12),
                _itemsCard(billing),
                const SizedBox(height: 12),
                _discountCard(billing),
                const SizedBox(height: 20),
                const SectionTitle('Metode pembayaran'),
                _methodGrid(),
                const SizedBox(height: 12),
                _methodDetail(billing),
              ],
            ),
            bottomNavigationBar: BottomActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (block != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(block,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted)),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: block == null && !submitting
                          ? () => _submit(billing)
                          : null,
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 56)),
                      icon: submitting
                          ? SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color:
                                      Theme.of(context).colorScheme.onPrimary))
                          : const Icon(Icons.check_circle_rounded),
                      label: Text(submitting
                          ? 'Menyimpan…'
                          : _method == PaymentMethod.kasbon
                              ? 'Catat sebagai Kasbon'
                              : 'Selesaikan Pembayaran'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _totalCard(BillingState billing) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total bayar · ${billing.itemCount} barang',
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(AppFormatters.rupiah(billing.totalAmount),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5)),
          ),
          if (billing.discountAmount > 0) ...[
            const SizedBox(height: 6),
            Row(children: [
              Text(AppFormatters.rupiah(billing.subtotal),
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      decoration: TextDecoration.lineThrough,
                      decorationColor: Colors.white70)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                    'Hemat ${AppFormatters.rupiah(billing.discountAmount)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _itemsCard(BillingState billing) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _showItems = !_showItems),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                const IconBox(Icons.receipt_long_rounded, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Rincian belanja (${billing.cartItems.length})',
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w700)),
                ),
                AnimatedRotation(
                  turns: _showItems ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded,
                      color: AppColors.muted),
                ),
              ]),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: _showItems
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Column(
              children: [
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  child: Column(
                    children: [
                      for (final c in billing.cartItems)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 32,
                                child: Text('${c.quantity}×',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.muted)),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.product.name,
                                        style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ink)),
                                    Text(
                                        '${AppFormatters.rupiah(c.unitPrice)}${c.isWholesale ? ' · harga grosir' : ''}',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: c.isWholesale
                                                ? AppColors.success
                                                : AppColors.muted)),
                                  ],
                                ),
                              ),
                              Text(AppFormatters.rupiah(c.total),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _discountCard(BillingState billing) {
    if (!_showDiscount) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _showDiscount = true),
          icon: const Icon(Icons.local_offer_outlined, size: 18),
          label: const Text('Tambah diskon'),
        ),
      );
    }
    final isPercent = billing.discountType == DiscountType.percent;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
              child: Text('Diskon',
                  style:
                      TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Hapus diskon',
              onPressed: () {
                _discountCtrl.clear();
                context
                    .read<BillingBloc>()
                    .add(const ApplyDiscountEvent(0, DiscountType.nominal));
                setState(() => _showDiscount = false);
              },
              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
            ),
          ]),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _discountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    if (isPercent)
                      FilteringTextInputFormatter.digitsOnly
                    else
                      ThousandsInputFormatter()
                  ],
                  decoration: InputDecoration(
                    hintText: '0',
                    prefixText: isPercent ? null : 'Rp ',
                    suffixText: isPercent ? '%' : null,
                  ),
                  onChanged: (_) => _applyDiscount(billing.discountType),
                ),
              ),
              const SizedBox(width: 10),
              SegmentedButton<DiscountType>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                segments: const [
                  ButtonSegment(value: DiscountType.nominal, label: Text('Rp')),
                  ButtonSegment(value: DiscountType.percent, label: Text('%')),
                ],
                selected: {billing.discountType},
                onSelectionChanged: (s) {
                  _discountCtrl.clear();
                  context
                      .read<BillingBloc>()
                      .add(ApplyDiscountEvent(0, s.first));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _methodGrid() {
    const methods = [
      (PaymentMethod.cash, Icons.payments_rounded),
      (PaymentMethod.qris, Icons.qr_code_2_rounded),
      (PaymentMethod.transfer, Icons.account_balance_rounded),
      (PaymentMethod.kasbon, Icons.menu_book_rounded),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.9,
      children: [
        for (final (m, icon) in methods)
          _MethodTile(
            label: m.label,
            icon: icon,
            selected: _method == m,
            onTap: () => setState(() => _method = m),
          ),
      ],
    );
  }

  Widget _methodDetail(BillingState billing) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: switch (_method) {
        PaymentMethod.cash => _cashSection(billing),
        PaymentMethod.qris => _qrisSection(billing),
        PaymentMethod.transfer => const InfoBanner(
            key: ValueKey('transfer'),
            icon: Icons.info_outline_rounded,
            tone: Tone.info,
            message:
                'Pastikan uang transfer sudah masuk ke rekening sebelum menyelesaikan.',
          ),
        PaymentMethod.kasbon => _kasbonSection(),
      },
    );
  }

  List<double> _quickCash(double total) {
    final options = <double>{total};
    for (final d in [5000, 10000, 20000, 50000, 100000]) {
      final v = (total / d).ceil() * d.toDouble();
      if (v > total) options.add(v);
    }
    return options.take(5).toList();
  }

  Widget _cashSection(BillingState billing) {
    final total = billing.totalAmount;
    final diff = _cash - total;
    return Column(
      key: const ValueKey('cash'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _cashCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [ThousandsInputFormatter()],
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(
            labelText: 'Uang diterima',
            prefixText: 'Rp ',
            prefixStyle: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.ink),
          ),
          onChanged: (v) => setState(() => _cash = AppFormatters.parseMoney(v)),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, v) in _quickCash(total).indexed)
              ActionChip(
                label: Text(i == 0 ? 'Uang pas' : AppFormatters.rupiah(v)),
                onPressed: () => _setCash(v),
                backgroundColor:
                    _cash == v ? AppColors.primarySoft : AppColors.surface,
                side: BorderSide(
                    color: _cash == v ? AppColors.primary : AppColors.border),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_cash > 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: diff >= 0 ? AppColors.successSoft : AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(
                    diff >= 0
                        ? Icons.check_circle_rounded
                        : Icons.error_rounded,
                    color: diff >= 0 ? AppColors.success : AppColors.danger),
                const SizedBox(width: 10),
                Text(diff >= 0 ? 'Kembalian' : 'Kurang',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color:
                            diff >= 0 ? AppColors.success : AppColors.danger)),
                const Spacer(),
                Text(AppFormatters.rupiah(diff.abs()),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color:
                            diff >= 0 ? AppColors.success : AppColors.danger)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _qrisSection(BillingState billing) {
    return BlocBuilder<ShopBloc, ShopState>(
      key: const ValueKey('qris'),
      builder: (context, state) {
        final qris = state is ShopLoaded ? state.shop.upiId : '';
        if (qris.isEmpty) {
          return const InfoBanner(
            icon: Icons.qr_code_2_rounded,
            tone: Tone.warning,
            message:
                'Kode QRIS toko belum diatur. Atur di Lainnya → Info Toko agar QR muncul di sini.',
          );
        }
        return AppCard(
          child: Column(
            children: [
              const Text('Minta pelanggan scan QRIS ini',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: SizedBox(
                    width: 180,
                    height: 180,
                    child: PrettyQrView.data(data: qris)),
              ),
              const SizedBox(height: 10),
              Text('Nominal: ${AppFormatters.rupiah(billing.totalAmount)}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              const Text('Pelanggan memasukkan nominal di aplikasinya',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
        );
      },
    );
  }

  Widget _kasbonSection() {
    final customers = context
        .read<DebtBloc>()
        .state
        .customers
        .map((c) => (c.name, c.phone))
        .toList();
    return Column(
      key: const ValueKey('kasbon'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Autocomplete<(String, String)>(
          optionsBuilder: (v) {
            final q = v.text.trim().toLowerCase();
            if (q.isEmpty) return const Iterable.empty();
            return customers.where((c) => c.$1.toLowerCase().contains(q));
          },
          displayStringForOption: (c) => c.$1,
          onSelected: (c) {
            _customerCtrl.text = c.$1;
            if (c.$2.isNotEmpty) _phoneCtrl.text = c.$2;
            setState(() {});
          },
          fieldViewBuilder: (context, ctrl, focus, onSubmit) {
            return TextField(
              controller: ctrl,
              focusNode: focus,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama pelanggan',
                prefixIcon: Icon(Icons.person_rounded),
              ),
              onChanged: (v) {
                _customerCtrl.text = v;
                setState(() {});
              },
            );
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'No. HP (opsional)',
            prefixIcon: Icon(Icons.phone_rounded),
          ),
        ),
        const SizedBox(height: 10),
        const InfoBanner(
          icon: Icons.menu_book_rounded,
          tone: Tone.info,
          message: 'Total belanja akan dicatat di menu Kasbon pelanggan ini.',
        ),
      ],
    );
  }
}

class _MethodTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _MethodTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: selected ? AppColors.primarySoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(icon,
                    size: 22,
                    color: selected ? AppColors.primaryDark : AppColors.body),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? AppColors.primaryDark
                              : AppColors.ink)),
                ),
                if (selected)
                  const Icon(Icons.check_circle_rounded,
                      size: 18, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
