import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/seller/controllers/seller_dashboard_controller.dart';
import 'package:shop_app/features/seller/controllers/seller_shop_controller.dart';
import 'package:shop_app/features/seller/models/seller_payment_account_model.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerWithdrawalScreen extends StatelessWidget {
  SellerWithdrawalScreen({super.key});

  final shopController = Get.find<SellerShopController>();

  // Sử dụng đúng dữ liệu Dashboard hiện tại.
  final dashboardController = Get.find<SellerDashboardController>();

  final amountController = TextEditingController();
  final selectedAccountId = RxnString();

  static const Color _primary = TColors.primarySeller;

  String _formatCurrency(num amount) {
    final value = amount.toStringAsFixed(0);
    final result = value.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );
    return '$result đ';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        iconTheme: IconThemeData(color: Colors.white),
        title: Text(
          'Rút tiền lợi nhuận',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: Obx(() {
        // Lấy dữ liệu doanh thu từ Dashboard Controller.
        final data = dashboardController.dashboard.value;

        if (dashboardController.isLoading.value && data == null) {
          return const Center(child: CircularProgressIndicator());
        }

        if (data == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Iconsax.wallet_remove, size: 48, color: Colors.black38),
                  const SizedBox(height: 12),
                  const Text('Chưa có dữ liệu doanh thu.', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: dashboardController.refreshDashboard,
                    child: const Text('Tải lại dữ liệu'),
                  ),
                ],
              ),
            ),
          );
        }

        final revenue = data.revenue.toDouble();
        final availableBalance = shopController.getAvailableBalance(revenue);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildBalanceCard(revenue: revenue, availableBalance: availableBalance),
            const SizedBox(height: 24),
            const Text(
              'THÔNG TIN RÚT TIỀN',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),

            // Chọn tài khoản nhận tiền.
            Obx(() {
              final accounts = shopController.paymentAccounts;

              if (accounts.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Iconsax.card_remove, size: 34, color: Colors.black38),
                      const SizedBox(height: 10),
                      const Text(
                        'Bạn chưa thêm tài khoản ngân hàng.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => Get.toNamed('/seller-payment-account'),
                        child: const Text('Thêm tài khoản'),
                      ),
                    ],
                  ),
                );
              }

              final selectedExists = accounts.any((item) => item.id == selectedAccountId.value);

              if (!selectedExists) {
                selectedAccountId.value = accounts.first.id;
              }

              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tài khoản nhận tiền',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedAccountId.value,
                      isExpanded: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Iconsax.bank),
                        filled: true,
                        fillColor: const Color(0xFFF9FAFB),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: accounts.map((account) {
                        return DropdownMenuItem<String>(
                          value: account.id,
                          child: Text(
                            '${account.bankName} - ${account.maskedAccountNumber}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        selectedAccountId.value = value;
                      },
                    ),
                    const SizedBox(height: 12),
                    Obx(() {
                      final account = accounts.firstWhere(
                        (item) => item.id == selectedAccountId.value,
                        orElse: () => accounts.first,
                      );

                      return _buildSelectedAccount(account);
                    }),
                  ],
                ),
              );
            }),
            const SizedBox(height: 20),

            const Text('Số tiền muốn rút', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: false),
              decoration: InputDecoration(
                hintText: 'Nhập số tiền muốn rút',
                suffixText: 'VNĐ',
                prefixIcon: const Icon(Iconsax.money),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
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
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  amountController.text = availableBalance.toStringAsFixed(0);
                },
                child: const Text('Rút toàn bộ số dư'),
              ),
            ),
            const SizedBox(height: 14),

            SizedBox(
              height: 52,
              child: Obx(
                () => ElevatedButton.icon(
                  onPressed:
                      shopController.isWithdrawing.value || shopController.paymentAccounts.isEmpty
                      ? null
                      : () {
                          final account = shopController.paymentAccounts.firstWhereOrNull(
                            (item) => item.id == selectedAccountId.value,
                          );

                          if (account == null) {
                            Get.snackbar(
                              'Chưa chọn tài khoản',
                              'Vui lòng chọn tài khoản ngân hàng nhận tiền.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }

                          final amount = double.tryParse(amountController.text.trim());

                          if (amount == null) {
                            Get.snackbar(
                              'Số tiền không hợp lệ',
                              'Vui lòng nhập số tiền bằng chữ số.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }

                          shopController.withdraw(
                            dashboardRevenue: revenue,
                            amount: amount,
                            account: account,
                          );
                        },
                  icon: shopController.isWithdrawing.value
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Iconsax.wallet_add),
                  label: Text(
                    shopController.isWithdrawing.value ? 'Đang xử lý...' : 'Xác nhận rút tiền',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Chức năng rút tiền hiện chỉ mô phỏng. '
              'Số dư được lấy từ doanh thu Dashboard và trừ đi '
              'các lần rút tiền mô phỏng trong phiên sử dụng.',
              style: TextStyle(color: Colors.black45, fontSize: 11, height: 1.5),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildBalanceCard({required double revenue, required double availableBalance}) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF064E3B), Color(0xFF16A34A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Iconsax.wallet_3, color: Colors.white, size: 24),
              SizedBox(width: 10),
              Text(
                'SỐ DƯ KHẢ DỤNG',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _formatCurrency(availableBalance),
            style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 22),
          const Divider(color: Colors.white24),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Tổng doanh thu Dashboard',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                _formatCurrency(revenue),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Obx(
            () => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Đã rút mô phỏng',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  _formatCurrency(shopController.totalWithdrawn.value),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedAccount(SellerPaymentAccountModel account) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Iconsax.bank, color: _primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.accountHolder,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  '${account.bankName} • ${account.maskedAccountNumber}',
                  style: const TextStyle(color: Colors.black54, fontSize: 11),
                ),
              ],
            ),
          ),
          const Icon(Iconsax.verify, color: _primary, size: 20),
        ],
      ),
    );
  }
}
