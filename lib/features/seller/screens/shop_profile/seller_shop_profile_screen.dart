import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/seller/controllers/seller_shop_controller.dart';
import 'package:shop_app/features/seller/screens/shop_profile/widgets/seller_shop_information_screen.dart.dart';
import 'package:shop_app/features/seller/screens/shop_profile/widgets/seller_payment_account_screen.dart';
import 'package:shop_app/features/seller/screens/shop_profile/widgets/seller_withdrawal_screen.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerShopProfileScreen extends StatelessWidget {
  SellerShopProfileScreen({super.key});

  static const Color _primary = TColors.primarySeller;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<SellerShopController>()) {
      Get.put(SellerShopController());
    }

    return SellerScaffold(
      title: 'Hồ sơ cửa hàng',
      backgroundColor: TColors.secondaryBackgroundSeller,
      primaryColor: _primary,
      appBarBackgroundColor: _primary,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF14532D), Color(0xFF16A34A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quản lý cửa hàng',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 6),
                Text(
                  'Quản lý thông tin, tài khoản thanh toán và lợi nhuận của cửa hàng.',
                  style: TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'THIẾT LẬP CỬA HÀNG',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          _ProfileOptionCard(
            icon: Iconsax.shop,
            title: 'Thông tin cửa hàng',
            subtitle: 'Cập nhật tên, mô tả, hình ảnh và thông tin liên hệ.',
            iconColor: const Color(0xFF2563EB),
            backgroundColor: const Color(0xFFEFF6FF),
            onTap: () => Get.to(() => SellerShopInformationScreen()),
          ),
          const SizedBox(height: 14),
          const Text(
            'TÀI CHÍNH',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          _ProfileOptionCard(
            icon: Iconsax.card,
            title: 'Tài khoản thanh toán',
            subtitle: 'Thêm và quản lý tài khoản ngân hàng nhận tiền.',
            iconColor: const Color(0xFF7C3AED),
            backgroundColor: const Color(0xFFF5F3FF),
            onTap: () => Get.to(() => SellerPaymentAccountScreen()),
          ),
          const SizedBox(height: 14),
          _ProfileOptionCard(
            icon: Iconsax.wallet_money,
            title: 'Rút tiền lợi nhuận',
            subtitle: 'Kiểm tra số dư và thực hiện rút tiền mô phỏng.',
            iconColor: const Color(0xFF16A34A),
            backgroundColor: const Color(0xFFF0FDF4),
            onTap: () => Get.to(() => SellerWithdrawalScreen()),
          ),
          SizedBox(height: 52),

          OutlinedButton(
            onPressed: () {
              // Xử lý hành động dừng hoạt động cửa hàng tại đây
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700, // Màu chữ đỏ cảnh báo
              side: BorderSide(color: Colors.red.shade700, width: 1.5), // Viền đỏ
              overlayColor: Colors.red.withValues(alpha: 0.1), // Hiệu ứng chạm nhẹ màu đỏ
            ),
            child: const Text(
              'Dừng hoạt động cửa hàng',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileOptionCard extends StatelessWidget {
  const _ProfileOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.backgroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final Color backgroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 25),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Iconsax.arrow_right_3, size: 19, color: Colors.black38),
            ],
          ),
        ),
      ),
    );
  }
}
