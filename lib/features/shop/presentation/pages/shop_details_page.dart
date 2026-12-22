import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/shop.dart';
import '../bloc/shop_bloc.dart';

class ShopDetailsPage extends StatefulWidget {
  const ShopDetailsPage({super.key});

  @override
  State<ShopDetailsPage> createState() => _ShopDetailsPageState();
}

class _ShopDetailsPageState extends State<ShopDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _address1Controller;
  late TextEditingController _address2Controller;
  late TextEditingController _phoneController;
  late TextEditingController _upiController;
  late TextEditingController _footerController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _address1Controller = TextEditingController();
    _address2Controller = TextEditingController();
    _phoneController = TextEditingController();
    _upiController = TextEditingController();
    _footerController = TextEditingController();

    // Load shop data
    context.read<ShopBloc>().add(LoadShopEvent());
  }

  void _updateControllers(Shop shop) {
    if (_nameController.text.isEmpty &&
        _address1Controller.text.isEmpty &&
        (shop.name.isNotEmpty || shop.upiId.isNotEmpty)) {
      _nameController.text = shop.name;
      _address1Controller.text = shop.addressLine1;
      _address2Controller.text = shop.addressLine2;
      _phoneController.text = shop.phoneNumber;
      _upiController.text = shop.upiId;
      _footerController.text = shop.footerText;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _address1Controller.dispose();
    _address2Controller.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _footerController.dispose();
    super.dispose();
  }

  void _saveShop() {
    if (_formKey.currentState!.validate()) {
      final shop = Shop(
        name: _nameController.text,
        addressLine1: _address1Controller.text,
        addressLine2: _address2Controller.text,
        phoneNumber: _phoneController.text,
        upiId: _upiController.text,
        footerText: _footerController.text,
      );

      context.read<ShopBloc>().add(UpdateShopEvent(shop));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Info Toko')),
      body: BlocConsumer<ShopBloc, ShopState>(
        listener: (context, state) {
          if (state is ShopLoaded) {
            _updateControllers(state.shop);
          } else if (state is ShopOperationSuccess) {
            showAppSnack(context, 'Info toko disimpan', tone: Tone.success);
            context.pop();
          } else if (state is ShopError) {
            showAppSnack(context, state.message, tone: Tone.danger);
          }
        },
        buildWhen: (previous, current) =>
            current is ShopLoading || current is ShopLoaded,
        builder: (context, state) {
          if (state is ShopLoading && _nameController.text.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                const InfoBanner(
                  icon: Icons.receipt_long_rounded,
                  tone: Tone.info,
                  message: 'Info ini tampil di struk cetak & struk digital.',
                ),
                const SizedBox(height: 12),
                _section('Identitas toko', Icons.storefront_rounded, [
                  const FieldLabel('Nama toko'),
                  _field(_nameController, 'cth. Warung Donkap',
                      required: 'Nama toko wajib diisi'),
                  const SizedBox(height: 14),
                  const FieldLabel('Alamat'),
                  _field(_address1Controller, 'cth. Jl. Merdeka No. 10',
                      required: 'Alamat wajib diisi'),
                  const SizedBox(height: 10),
                  _field(_address2Controller, 'Kota / kode pos (opsional)'),
                  const SizedBox(height: 14),
                  const FieldLabel('No. telepon / WA'),
                  _field(_phoneController, '08123456789',
                      keyboardType: TextInputType.phone,
                      capitalize: false),
                ]),
                const SizedBox(height: 12),
                _section('QRIS toko', Icons.qr_code_2_rounded, [
                  const Text(
                      'Isi agar QR pembayaran langsung tampil saat pelanggan bayar pakai QRIS.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 12),
                  _field(_upiController, 'Kode QRIS (00020101…)',
                      maxLines: 3, capitalize: false),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final result = await context.push<String>('/scanner?mode=qris');
                      if (result != null && result.isNotEmpty) {
                        setState(() => _upiController.text = result);
                      }
                    },
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Scan QRIS dari HP lain / cetakan'),
                  ),
                  const SizedBox(height: 12),
                  Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: const ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.only(bottom: 8),
                      title: Text('Cara mendapatkan kode QRIS',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark)),
                      children: [
                        Text(
                          '1. Buka aplikasi bank / e-wallet toko (BCA, Mandiri, GoPay, OVO, DANA, dll).\n'
                          '2. Buka menu QRIS Merchant / Terima Pembayaran.\n'
                          '3. Tampilkan atau cetak kode QR-nya.\n'
                          '4. Ketuk tombol scan di atas dan arahkan ke QR tersebut.',
                          style: TextStyle(fontSize: 12.5, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                _section('Catatan struk', Icons.short_text_rounded, [
                  _field(_footerController, 'cth. Terima kasih, datang lagi ya!',
                      maxLines: 2, maxLength: 60, capitalize: false),
                ]),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(
          onPressed: _saveShop,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Simpan'),
        ),
      ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            IconBox(icon, size: 32),
            const SizedBox(width: 10),
            Text(title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint, {
    String? required,
    TextInputType? keyboardType,
    int maxLines = 1,
    int? maxLength,
    bool capitalize = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      textCapitalization:
          capitalize ? TextCapitalization.words : TextCapitalization.sentences,
      validator: required == null
          ? null
          : (v) => (v == null || v.trim().isEmpty) ? required : null,
      decoration: InputDecoration(hintText: hint),
    );
  }
}
