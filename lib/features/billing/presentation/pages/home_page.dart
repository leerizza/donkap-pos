import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_beep/flutter_beep.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';

import '../../../../config/routes/app_shell.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/backup_service.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../domain/entities/cart_item.dart';
import '../bloc/billing_bloc.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/domain/low_stock_alert.dart';
import '../widgets/barcode_formats.dart';
import '../widgets/cart_actions.dart';
import '../widgets/weight_sheet.dart';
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
    formats: productBarcodeFormats,
  );

  late bool _cameraOn =
      HiveDatabase.settingsBox.get(_cameraPrefKey, defaultValue: true) as bool;
  bool _torchOn = false;
  bool _pushedRoute = false;
  bool _backupBannerDismissed = false;
  final _lowStockAlert = LowStockAlert();
  final Map<String, DateTime> _lastScan = {};

  // USB/Bluetooth barcode scanners act as a keyboard: fast keystrokes ending
  // with Enter.
  final _hidBuffer = StringBuffer();
  DateTime _hidLastKey = DateTime(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    activeTab.addListener(_syncCamera);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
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
    final code = firstCode(capture, productBarcodeFormats);
    if (code != null) _onCode(code);
  }

  /// The camera keeps seeing the same code for a while; ignore repeats briefly.
  void _onCode(String code, {bool dedupe = true}) {
    if (_weighing) return;
    final now = DateTime.now();
    final last = _lastScan[code];
    if (dedupe && last != null && now.difference(last).inMilliseconds < 1800) {
      return;
    }
    _lastScan[code] = now;
    HapticFeedback.mediumImpact();
    Vibration.hasVibrator().then((has) {
      if (has == true) Vibration.vibrate(duration: 60);
    });
    final weighed = context
        .read<ProductBloc>()
        .state
        .products
        .where((p) => p.soldByWeight && p.barcode == code)
        .firstOrNull;
    if (weighed != null) {
      _weigh(weighed);
      return;
    }
    context.read<BillingBloc>().add(ScanBarcodeEvent(code));
  }

  /// Scanning is ignored while the weight sheet is open.
  bool _weighing = false;

  Future<void> _weigh(Product p) async {
    _weighing = true;
    await addProductToCart(context, p, fromScan: true);
    _weighing = false;
  }

  bool _onHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        !mounted ||
        activeTab.value != 0 ||
        _pushedRoute) {
      return false;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused?.findAncestorStateOfType<EditableTextState>() != null) {
      return false;
    }
    final now = DateTime.now();
    if (now.difference(_hidLastKey).inMilliseconds > 300) _hidBuffer.clear();
    _hidLastKey = now;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final code = _hidBuffer.toString().trim();
      _hidBuffer.clear();
      if (code.length < 3) return false;
      // A hand scanner reading the same item twice means two items.
      _onCode(code, dedupe: false);
      return true;
    }
    final ch = event.character;
    if (ch != null && ch.length == 1 && ch.codeUnitAt(0) >= 32) {
      _hidBuffer.write(ch);
      return true;
    }
    return false;
  }

  Future<void> _openPicker() async {
    final newBarcode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ProductPickerSheet(),
    );
    if (newBarcode != null && mounted) {
      _push('/products/add', extra: newBarcode);
    }
  }

  Future<void> _editQty(CartItem item) async {
    if (item.product.soldByWeight) {
      final grams =
          await showWeightSheet(context, item.product, current: item.quantity);
      if (grams != null && mounted) {
        context
            .read<BillingBloc>()
            .add(UpdateQuantityEvent(item.product.id, grams));
      }
      return;
    }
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
            decoration: InputDecoration(
                labelText: 'Jumlah (${item.product.unitLabel})'),
            onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
          ),
          for (final u in item.product.units) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in [1, 2, 5])
                ActionChip(
                  label: Text('$n ${u.name}'),
                  onPressed: () => Navigator.pop(ctx, n * u.size),
                ),
            ]),
            const SizedBox(height: 6),
            Text(
                '1 ${u.name} = ${u.size} ${item.product.unitLabel}'
                '${u.price > 0 ? ' · ${AppFormatters.rupiah(u.price)}' : ''}',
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

  static final _unknownBarcode = RegExp(r'^Barcode (\S+) belum terdaftar$');

  @override
  Widget build(BuildContext context) {
    return BlocListener<BillingBloc, BillingState>(
      listenWhen: (p, c) => c.scanAdded > p.scanAdded,
      listener: (_, __) => FlutterBeep.beep(),
      child: _errorListener(context),
    );
  }

  Widget _errorListener(BuildContext context) {
    return BlocListener<BillingBloc, BillingState>(
      listenWhen: (p, c) => c.error != null && p.error != c.error,
      listener: (context, state) {
        final msg = state.error!;
        final unknown = _unknownBarcode.firstMatch(msg)?.group(1);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            backgroundColor: AppColors.ink,
            content: Text(msg),
            action: unknown != null
                ? SnackBarAction(
                    label: 'Daftarkan',
                    textColor: AppColors.primarySoft,
                    onPressed: () => _push('/products/add', extra: unknown),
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
                  if (_cameraOn) SliverToBoxAdapter(child: _buildCamera()),
                  SliverToBoxAdapter(child: _buildSearchRow()),
                  SliverToBoxAdapter(child: _buildQuickButtons()),
                  SliverToBoxAdapter(child: _buildCartHeader(billing)),
                  if (billing.cartItems.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: EmptyState(
                          icon: Icons.shopping_basket_outlined,
                          title: 'Keranjang kosong',
                          message: _cameraOn
                              ? 'Arahkan kamera ke barcode, atau cari barang dengan nama.'
                              : 'Scan barcode atau cari barang dengan nama.',
                        ),
                      ),
                    )
                  else
                    DecoratedSliver(
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border.symmetric(
                            horizontal: BorderSide(color: AppColors.border)),
                      ),
                      sliver: SliverList.separated(
                        itemCount: billing.cartItems.length,
                        separatorBuilder: (_, __) => const Divider(indent: 16),
                        itemBuilder: (_, i) =>
                            _buildCartItem(billing.cartItems[i]),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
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
                style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 16)),
                child: Row(
                  children: [
                    Text('${billing.itemCount} barang',
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                            'Bayar ${AppFormatters.rupiah(billing.subtotal)}',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                    ),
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
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
      child: Row(
        children: [
          const Expanded(
            child: Text('Kasir',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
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
              return InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () {
                  activeTab.value = 2;
                  context.go('/report');
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Penjualan hari ini (${today.length})',
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                        Text(AppFormatters.rupiah(revenue),
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink)),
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
    if (!_backupBannerDismissed && BackupService.isBackupDue) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: InfoBanner(
          icon: Icons.cloud_upload_outlined,
          tone: Tone.info,
          message: BackupService.lastBackupAt == null
              ? 'Data belum pernah dicadangkan.'
              : 'Sudah ${BackupService.reminderDays} hari lebih sejak backup terakhir.',
          actionLabel: 'Backup',
          onTap: () {
            activeTab.value = 4;
            context.go('/more');
          },
          onClose: () => setState(() => _backupBannerDismissed = true),
        ),
      );
    }
    return BlocBuilder<ProductBloc, ProductState>(
      builder: (context, state) {
        final low = _lowStockAlert.count(state.products);
        if (low == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: InfoBanner(
            icon: Icons.inventory_2_outlined,
            tone: Tone.warning,
            message: '$low produk stoknya menipis',
            actionLabel: 'Lihat',
            onTap: () {
              activeTab.value = 1;
              context.go('/products?filter=low');
            },
            onClose: () =>
                setState(() => _lowStockAlert.dismiss(state.products)),
          ),
        );
      },
    );
  }

  Widget _buildCamera() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: SizedBox(
          height: 160,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              MobileScanner(
                controller: _scanner,
                onDetect: _onDetect,
                errorBuilder: (_, error, __) => _CameraError(
                  permissionDenied: error.errorCode ==
                      MobileScannerErrorCode.permissionDenied,
                  onRetry: _syncCamera,
                ),
              ),
              const _ScanFrame(),
              Positioned(
                right: 4,
                top: 4,
                child: IconButton(
                  tooltip: _torchOn ? 'Matikan lampu' : 'Nyalakan lampu',
                  onPressed: () {
                    _scanner.toggleTorch();
                    setState(() => _torchOn = !_torchOn);
                  },
                  style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white),
                  icon: Icon(_torchOn
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Products marked "tombol cepat": loose goods without a barcode.
  Widget _buildQuickButtons() {
    return BlocBuilder<ProductBloc, ProductState>(
      buildWhen: (a, b) => a.products != b.products,
      builder: (context, state) {
        final quick = state.products.where((p) => p.quickButton).toList()
          ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        if (quick.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final p in quick) _quickButton(p)],
          ),
        );
      },
    );
  }

  Widget _quickButton(Product p) {
    final out = p.isOutOfStock;
    return Material(
      color: out ? AppColors.background : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => addProductToCart(context, p),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 96),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (p.soldByWeight) ...[
                    const Icon(Icons.scale_rounded,
                        size: 15, color: AppColors.primaryDark),
                    const SizedBox(width: 4),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700)),
                  ),
                ]),
                Text(
                    out
                        ? 'Stok habis'
                        : p.soldByWeight
                            ? '${AppFormatters.rupiah(p.price)}/kg'
                            : AppFormatters.rupiah(p.price),
                    style: TextStyle(
                        fontSize: 12,
                        color: out ? AppColors.danger : AppColors.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                side: const BorderSide(color: AppColors.border),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: _openPicker,
                child: const SizedBox(
                  height: 48,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: AppColors.muted),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('Cari nama atau barcode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14, color: AppColors.muted)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 48,
            height: 48,
            child: _cameraOn
                ? IconButton.outlined(
                    tooltip: 'Matikan kamera scan',
                    onPressed: () => _setCamera(false),
                    style: IconButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      backgroundColor: AppColors.surface,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md)),
                    ),
                    icon: const Icon(Icons.videocam_off_outlined,
                        color: AppColors.body),
                  )
                : IconButton.filled(
                    tooltip: 'Nyalakan kamera scan',
                    onPressed: () => _setCamera(true),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md)),
                    ),
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartHeader(BillingState billing) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const Text('Keranjang',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (billing.cartItems.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text('${billing.cartItems.length} produk',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted)),
              const Spacer(),
              TextButton(
                onPressed: _clearCart,
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size(48, 48)),
                child: const Text('Kosongkan'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCartItem(CartItem item) {
    final bloc = context.read<BillingBloc>();
    final p = item.product;
    return Dismissible(
      key: ValueKey(p.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => bloc.add(RemoveProductFromCartEvent(p.id)),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.danger,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(children: [
                      if (item.isWholesale) ...[
                        TextSpan(
                            text: AppFormatters.rupiah(p.price),
                            style: const TextStyle(
                                decoration: TextDecoration.lineThrough)),
                        const TextSpan(text: ' '),
                        TextSpan(
                            text:
                                '${AppFormatters.rupiah(item.unitPrice)} grosir',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.success)),
                      ] else
                        TextSpan(
                            text:
                                '${AppFormatters.rupiah(item.unitPrice)}/${p.unitLabel}'),
                    ]),
                    style:
                        const TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                  if (!item.isWholesale && p.hasWholesale)
                    Text(
                        'Grosir ${p.wholesaleMinQty}+ pcs: ${AppFormatters.rupiah(p.wholesalePrice)}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.info)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(AppFormatters.rupiah(item.total),
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                ),
                const SizedBox(height: 4),
                if (p.soldByWeight)
                  OutlinedButton.icon(
                    onPressed: () => _editQty(item),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12)),
                    icon: const Icon(Icons.scale_rounded, size: 18),
                    label: Text(p.qtyText(item.quantity)),
                  )
                else
                  QtyStepper(
                    value: item.quantity,
                    onMinus: () =>
                        bloc.add(UpdateQuantityEvent(p.id, item.quantity - 1)),
                    onPlus: () =>
                        bloc.add(UpdateQuantityEvent(p.id, item.quantity + 1)),
                    onTapValue: () => _editQty(item),
                  ),
              ],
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
        height: 90,
        child: CustomPaint(painter: _CornerPainter()),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    const l = 20.0;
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
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CameraError extends StatelessWidget {
  final bool permissionDenied;
  final VoidCallback onRetry;

  const _CameraError({required this.permissionDenied, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.ink,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                permissionDenied
                    ? 'Izin kamera ditolak. Buka Pengaturan > Aplikasi > Donkap POS > Izin, lalu izinkan Kamera.'
                    : 'Kamera tidak bisa dibuka.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.primarySoft),
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
