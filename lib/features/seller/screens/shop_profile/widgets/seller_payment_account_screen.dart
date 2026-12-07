import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/seller/controllers/seller_shop_controller.dart';
import 'package:shop_app/features/seller/models/seller_payment_account_model.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerPaymentAccountScreen extends StatelessWidget {
  SellerPaymentAccountScreen({super.key});

  final controller = Get.find<SellerShopController>();

  final bankController = TextEditingController();
  final numberController = TextEditingController();
  final holderController = TextEditingController();

  static const Color _primary = TColors.primarySeller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        iconTheme: IconThemeData(color: Colors.white),
        title: Text(
          'Tài khoản thanh toán',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildBankCard(account: null, preview: true),
          const SizedBox(height: 24),
          const Text(
            'Thêm tài khoản ngân hàng',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          _input(
            controller: bankController,
            label: 'Tên ngân hàng',
            hint: 'Ví dụ: Vietcombank',
            icon: Iconsax.bank,
          ),
          const SizedBox(height: 14),
          _input(
            controller: numberController,
            label: 'Số tài khoản',
            hint: 'Nhập số tài khoản ngân hàng',
            icon: Iconsax.card,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 14),
          _input(
            controller: holderController,
            label: 'Tên chủ tài khoản',
            hint: 'NGUYEN VAN A',
            icon: Iconsax.user,
            textCapitalization: TextCapitalization.characters,
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: Obx(
              () => ElevatedButton(
                onPressed: controller.isAddingPaymentAccount.value
                    ? null
                    : () => controller.addPaymentAccount(
                        bankName: bankController.text,
                        accountNumber: numberController.text,
                        accountHolder: holderController.text,
                      ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: controller.isAddingPaymentAccount.value
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Thêm tài khoản', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'TÀI KHOẢN ĐÃ THÊM',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Obx(() {
            if (controller.paymentAccounts.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  children: [
                    Icon(Iconsax.card_remove, size: 36, color: Colors.black38),
                    SizedBox(height: 10),
                    Text('Chưa có tài khoản ngân hàng', style: TextStyle(color: Colors.black54)),
                  ],
                ),
              );
            }

            return Column(
              children: controller.paymentAccounts
                  .map(
                    (account) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildBankCard(account: account),
                    ),
                  )
                  .toList(),
            );
          }),
          const SizedBox(height: 20),
          const Text(
            'Lưu ý: Đây là chức năng mô phỏng phục vụ kiểm thử giao diện. '
            'Thông tin tài khoản chưa được lưu vào hệ thống ngân hàng hoặc cơ sở dữ liệu.',
            style: TextStyle(color: Colors.black45, fontSize: 11, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _input({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildBankCard({required SellerPaymentAccountModel? account, bool preview = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172554), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4ED8).withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Iconsax.bank, color: Colors.white, size: 25),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  preview ? 'BANK ACCOUNT' : account!.bankName.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const Icon(Iconsax.wifi, color: Colors.white70, size: 23),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            preview ? '••••  ••••  ••••  0000' : account!.maskedAccountNumber,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CHỦ TÀI KHOẢN',
                    style: TextStyle(color: Colors.white60, fontSize: 9, letterSpacing: 1),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    preview ? 'YOUR ACCOUNT NAME' : account!.accountHolder,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const Icon(Iconsax.card, color: Colors.white70, size: 30),
            ],
          ),
        ],
      ),
    );
  }
}
