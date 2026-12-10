import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';

import '../../../../config/routes/app_shell.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_constants.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/backup_service.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../domain/entities/cart_item.dart';
import '../bloc/billing_bloc.dart';
import '../widgets/product_picker_sheet.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _cameraPrefKey = 'camera_on';

  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    returnImage: false,
    autoStart: false,
  );

  late bool _cameraOn =
      HiveDatabase.settingsBox.get(_cameraPrefKey, defaultValue: true) as bool;
  bool _torchOn = false;
  bool _pushedRoute = false;
  bool _bannerDismissed = false;
  final Map<String, DateTime> _lastScan = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    activeTab.addListener(_syncCamera);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    activeTab.removeListener(_syncCamera);
    _scanner.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncCamera();
    } else if (state == AppLifecycleState.paused) {
      _scanner.stop();
    }
  }

  bool get _shouldRunCamera =>
      _cameraOn && activeTab.value == 0 && !_pushedRoute && mounted;

  Future<void> _syncCamera() async {
    try {
      if (_shouldRunCamera) {
        await _scanner.start();
      } else {
        await _scanner.stop();
        if (_torchOn && mounted) setState(() => _torchOn = false);
      }
    } catch (_) {
      // Camera may already be starting/stopping; the next sync settles it.
    }
  }

  void _setCamera(bool on) {
    setState(() => _cameraOn = on);
    HiveDatabase.settingsBox.put(_cameraPrefKey, on);
    _syncCamera();
  }

  /// Pauses the camera while a full-screen page is open on top.
  Future<T?> _push<T>(String location, {Object? extra}) async {
    _pushedRoute = true;
    await _syncCamera();
    if (!mounted) return null;
    final result = await context.push<T>(location, extra: extra);
    _pushedRoute = false;
    _syncCamera();
    return result;
  }

  void _onDetect(BarcodeCapture capture) {
    final now = DateTime.now();
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final last = _lastScan[raw];
      if (last != null && now.difference(last).inMilliseconds < 1800) return;
      _lastScan[raw] = now;
      HapticFeedback.mediumImpact();
      Vibration.hasVibrator().then((has) {
        if (has == true) Vibration.vibrate(duration: 60);
      });
      context.read<BillingBloc>().add(ScanBarcodeEvent(raw));
      return;
    }
  }

  void _openPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ProductPickerSheet(),
    );
  }

  Future<void> _editQty(CartItem item) async {
    final controller = TextEditingController(text: '${item.quantity}');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.product.name),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: const InputDecoration(labelText: 'Jumlah (pcs)'),
            onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
          ),
          if (item.product.hasPack) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in [1, 2, 5])
                ActionChip(
                  label: Text('$n ${item.product.packName}'),
                  onPressed: () =>
                      Navigator.pop(ctx, n * item.product.packSize),
                ),
            ]),
            const SizedBox(height: 6),
            Text('1 ${item.product.packName} = ${item.product.packSize} pcs',
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (qty != null && mounted) {
      context
          .read<BillingBloc>()
          .add(UpdateQuantityEvent(item.product.id, qty));
    }
  }

  Future<void> _clearCart() async {
    final ok = await showConfirmDialog(context,
        title: 'Kosongkan keranjang?',
        message: 'Semua barang di keranjang akan dihapus.',
        confirmLabel: 'Kosongkan',
        destructive: true);
    if (ok && mounted) context.read<BillingBloc>().add(ClearCartEvent());
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BillingBloc, BillingState>(
      listenWhen: (p, c) => c.error != null && p.error != c.error,
      listener: (context, state) {
        final msg = state.error!;
        final unknownBarcode = msg.startsWith('Barcode ');
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            backgroundColor: AppColors.ink,
            content: Row(children: [
              const Icon(Icons.info_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(msg)),
            ]),
            action: unknownBarcode
                ? SnackBarAction(
                    label: 'TAMBAH',
                    textColor: const Color(0xFF7EE3D6),
                    onPressed: () =>
                        _push('/products/add', extra: msg.split(' ')[1]),
                  )
                : null,
          ));
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: BlocBuilder<BillingBloc, BillingState>(
            builder: (context, billing) {
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader()),
                  SliverToBoxAdapter(child: _buildBanner()),
                  SliverToBoxAdapter(child: _buildScanner()),
                  SliverToBoxAdapter(child: _buildSearchBar()),
                  SliverToBoxAdapter(child: _buildCartHeader(billing)),
                  if (billing.cartItems.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 24),
                        child: EmptyState(
                          icon: Icons.shopping_basket_outlined,
                          title: 'Keranjang masih kosong',
                          message:
                              'Scan barcode barang atau ketuk kolom cari untuk menambahkan.',
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      sliver: SliverList.separated(
                        itemCount: billing.cartItems.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) =>
                            _buildCartItem(billing.cartItems[i]),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        bottomNavigationBar: BlocBuilder<BillingBloc, BillingState>(
          buildWhen: (p, c) =>
              p.subtotal != c.subtotal || p.itemCount != c.itemCount,
          builder: (context, billing) {
            if (billing.cartItems.isEmpty) return const SizedBox.shrink();
            return BottomActionBar(
              child: FilledButton(
                onPressed: () => _push('/checkout'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('${billing.itemCount} barang',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                    const Spacer(),
                    Text('Bayar  ${AppFormatters.rupiah(billing.subtotal)}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BlocBuilder<ShopBloc, ShopState>(
                  builder: (context, state) {
                    final name =
                        state is ShopLoaded && state.shop.name.isNotEmpty
                            ? state.shop.name
                            : 'Donkap POS';
                    return Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted));
                  },
                ),
                const SizedBox(height: 2),
                const Text('Kasir',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          BlocBuilder<TransactionBloc, TransactionState>(
            builder: (context, state) {
              if (state is! TransactionLoaded) return const SizedBox.shrink();
              final now = DateTime.now();
              final today = state.transactions.where((t) =>
                  !t.isVoided &&
                  t.createdAt.year == now.year &&
                  t.createdAt.month == now.month &&
                  t.createdAt.day == now.day);
              final revenue = today.fold(0.0, (s, t) => s + t.totalAmount);
              return Material(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () {
                    activeTab.value = 2;
                    context.go('/report');
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Hari ini · ${today.length} transaksi',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryDark)),
                        const SizedBox(height: 1),
                        Text(AppFormatters.rupiah(revenue),
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDark)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBanner() {
    if (_bannerDismissed) return const SizedBox.shrink();
    if (BackupService.isBackupDue) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: InfoBanner(
          icon: Icons.cloud_upload_outlined,
          tone: Tone.info,
          message: BackupService.lastBackupAt == null
              ? 'Data belum pernah di-backup. Amankan sekarang.'
              : 'Sudah ${BackupService.reminderDays}+ hari sejak backup terakhir.',
          actionLabel: 'Backup',
          onTap: () {
            activeTab.value = 4;
            context.go('/more');
          },
          onClose: () => setState(() => _bannerDismissed = true),
        ),
      );
    }
    return BlocBuilder<ProductBloc, ProductState>(
      builder: (context, state) {
        final low = state.products
            .where((p) => p.stock <= AppConstants.lowStockThreshold)
            .length;
        if (low == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: InfoBanner(
            icon: Icons.inventory_rounded,
            tone: Tone.warning,
            message: '$low produk stok menipis',
            actionLabel: 'Lihat',
            onTap: () {
              activeTab.value = 1;
              context.go('/products?filter=low');
            },
            onClose: () => setState(() => _bannerDismissed = true),
          ),
        );
      },
    );
  }

  Widget _buildScanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: _cameraOn
              ? SizedBox(
                  height: 168,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Colors.black),
                      MobileScanner(
                        controller: _scanner,
                        onDetect: _onDetect,
                        errorBuilder: (_, error, __) => const _CameraError(),
                      ),
                      const _ScanFrame(),
                      Positioned(
                        left: 12,
                        top: 12,
                        child: _GlassChip(
                          icon: Icons.qr_code_scanner_rounded,
                          label: 'Arahkan ke barcode',
                        ),
                      ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Row(children: [
                          _GlassButton(
                            icon: _torchOn
                                ? Icons.flash_on_rounded
                                : Icons.flash_off_rounded,
                            onTap: () {
                              _scanner.toggleTorch();
                              setState(() => _torchOn = !_torchOn);
                            },
                          ),
                          const SizedBox(width: 6),
                          _GlassButton(
                            icon: Icons.videocam_off_rounded,
                            onTap: () => _setCamera(false),
                          ),
                        ]),
                      ),
                    ],
                  ),
                )
              : Material(
                  color: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    onTap: () => _setCamera(true),
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Row(
                        children: [
                          IconBox(Icons.qr_code_scanner_rounded),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Kamera scan mati',
                                    style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700)),
                                Text('Ketuk untuk menyalakan',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.muted)),
                              ],
                            ),
                          ),
                          Icon(Icons.videocam_rounded,
                              color: AppColors.primary),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: _openPicker,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: AppColors.muted),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Cari produk tanpa barcode…',
                      style: TextStyle(fontSize: 14, color: AppColors.muted)),
                ),
                Icon(Icons.add_circle_rounded, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCartHeader(BillingState billing) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
      child: Row(
        children: [
          const Text('Keranjang',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          if (billing.cartItems.isNotEmpty) ...[
            const SizedBox(width: 8),
            StatusBadge('${billing.itemCount} barang', tone: Tone.primary),
            const Spacer(),
            TextButton.icon(
              onPressed: _clearCart,
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Kosongkan'),
            ),
          ] else
            const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildCartItem(CartItem item) {
    final bloc = context.read<BillingBloc>();
    return Dismissible(
      key: ValueKey(item.product.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => bloc.add(RemoveProductFromCartEvent(item.product.id)),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text.rich(TextSpan(children: [
                    if (item.isWholesale)
                      TextSpan(
                          text: '${AppFormatters.rupiah(item.product.price)} ',
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                              decoration: TextDecoration.lineThrough)),
                    TextSpan(
                        text: '${AppFormatters.rupiah(item.unitPrice)}  ',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: item.isWholesale
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: item.isWholesale
                                ? AppColors.success
                                : AppColors.muted)),
                    TextSpan(
                        text: AppFormatters.rupiah(item.total),
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                  ])),
                  if (item.isWholesale)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: StatusBadge('Harga grosir',
                          tone: Tone.success, icon: Icons.sell_rounded),
                    )
                  else if (item.product.hasWholesale)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                          'Beli ${item.product.wholesaleMinQty}+ jadi ${AppFormatters.rupiah(item.product.wholesalePrice)}/pcs',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.info)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            QtyStepper(
              value: item.quantity,
              onMinus: () => bloc
                  .add(UpdateQuantityEvent(item.product.id, item.quantity - 1)),
              onPlus: () => bloc
                  .add(UpdateQuantityEvent(item.product.id, item.quantity + 1)),
              onTapValue: () => _editQty(item),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 220,
        height: 96,
        child: CustomPaint(painter: _CornerPainter()),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF5EEAD4)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const l = 22.0;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, 0)
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w, 0)
      ..lineTo(w, l)
      ..moveTo(w, h - l)
      ..lineTo(w, h)
      ..lineTo(w - l, h)
      ..moveTo(l, h)
      ..lineTo(0, h)
      ..lineTo(0, h - l);
    canvas.drawPath(path, p);
    canvas.drawLine(
        Offset(12, h / 2),
        Offset(w - 12, h / 2),
        Paint()
          ..color = const Color(0xAAF87171)
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _GlassButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black45,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _GlassChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white, size: 14),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF1E293B),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Kamera tidak bisa dibuka.\nPastikan izin kamera sudah diberikan.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
