import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/features/seller/controllers/seller_registration_controller.dart';
import 'package:shop_app/features/seller/navigation_menu_seller.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerRegistrationScreen extends StatelessWidget {
  const SellerRegistrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<SellerRegistrationController>()
        ? Get.find<SellerRegistrationController>()
        : Get.put(SellerRegistrationController());

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        foregroundColor: Colors.white, // ← Quan trọng: chữ & icon trắng
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Đăng ký bán hàng',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => controller.loadApplication(),
        child: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }

          if (controller.errorMessage.value.isNotEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Iconsax.warning_2, size: 48),
                    const SizedBox(height: 12),
                    Text(controller.errorMessage.value, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: controller.loadApplication,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }

          final application = controller.application.value;

          if (application?.isApproved == true && application?.welcomeSeen == true) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (Get.currentRoute.contains('seller_registration')) {
                Get.off(() => const NavigationMenuSeller());
              }
            });

            return const Center(child: CircularProgressIndicator());
          }

          if (application?.isApproved == true) {
            return _StatusView(
              icon: Iconsax.verify,
              title: 'Chúc mừng! Cửa hàng đã được duyệt',
              message:
                  'Hồ sơ đăng ký của bạn đã được phê duyệt. '
                  'Bạn đã sẵn sàng bắt đầu hành trình kinh doanh!',
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    try {
                      await controller.confirmSellerWelcome();
                      Get.off(() => const NavigationMenuSeller());
                    } catch (_) {
                      // Controller đã hiển thị thông báo lỗi.
                    }
                  },
                  icon: const Icon(Iconsax.shop),
                  label: const Text('Vào cửa hàng của tôi'),
                ),
              ),
            );
          }

          // 2. Thêm nút làm mới & bọc scroll để RefreshIndicator hoạt động
          if (application?.isPending == true) {
            return LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: _StatusView(
                      icon: Iconsax.clock,
                      title: 'Hồ sơ đang chờ duyệt',
                      message:
                          'Chúng tôi đã nhận được hồ sơ. Bạn có thể kéo xuống hoặc bấm nút bên dưới để kiểm tra trạng thái.',
                      child: OutlinedButton.icon(
                        onPressed: () => controller.loadApplication(),
                        icon: const Icon(Iconsax.refresh),
                        label: const Text('Kiểm tra trạng thái'),
                      ),
                    ),
                  ),
                );
              },
            );
          }

          return _RegistrationForm(
            controller: controller,
            wasRejected: application?.isRejected == true,
            rejectionReason: application?.rejectionReason,
          );
        }),
      ),
    );
  }
}

class _RegistrationForm extends StatelessWidget {
  const _RegistrationForm({
    required this.controller,
    required this.wasRejected,
    this.rejectionReason,
  });

  final SellerRegistrationController controller;
  final bool wasRejected;
  final String? rejectionReason;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: controller.formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Iconsax.shop, size: 52),
          const SizedBox(height: 12),
          Text(
            wasRejected ? 'Cập nhật hồ sơ bán hàng' : 'Bắt đầu kinh doanh',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Cung cấp thông tin cửa hàng để đăng ký trở thành người bán.',
            textAlign: TextAlign.center,
          ),
          if (wasRejected && rejectionReason != null && rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('Lý do từ chối: $rejectionReason'),
            ),
          ],
          const SizedBox(height: 24),
          TextFormField(
            controller: controller.shopNameController,
            decoration: const InputDecoration(
              labelText: 'Tên cửa hàng *',
              prefixIcon: Icon(Iconsax.shop),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập tên cửa hàng.';
              }
              if (value.trim().length < 2) {
                return 'Tên cửa hàng phải có ít nhất 2 ký tự.';
              }
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Chọn nhiều danh mục cha của cửa hàng.
          Obx(() {
            if (controller.isLoadingCategories.value) {
              return const Center(child: CircularProgressIndicator());
            }

            if (controller.categoryOptions.isEmpty) {
              return const Text(
                'Chưa có danh mục cửa hàng khả dụng.',
                style: TextStyle(color: Colors.red),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Danh mục kinh doanh *',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Bạn có thể chọn nhiều danh mục phù hợp với cửa hàng.',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: controller.categoryOptions.map((category) {
                      final isSelected = controller.selectedCategoryIds.contains(category.id);

                      return CheckboxListTile(
                        value: isSelected,
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(category.name),
                        onChanged: (value) {
                          controller.toggleCategory(category.id, value ?? false);
                        },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Đã chọn ${controller.selectedCategoryIds.length} danh mục',
                  style: TextStyle(
                    fontSize: 12,
                    color: controller.selectedCategoryIds.isEmpty ? Colors.red : Colors.green,
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          TextFormField(
            controller: controller.descriptionController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Mô tả cửa hàng',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: controller.contactPhoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Số điện thoại liên hệ *',
              prefixIcon: Icon(Iconsax.call),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final phone = value?.trim() ?? '';
              if (phone.isEmpty) return 'Vui lòng nhập số điện thoại.';
              if (!RegExp(r'^[0-9+() .-]{9,15}$').hasMatch(phone)) {
                return 'Số điện thoại không hợp lệ.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: controller.contactEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email liên hệ *',
              prefixIcon: Icon(Iconsax.sms),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) return 'Vui lòng nhập email.';
              if (!GetUtils.isEmail(email)) {
                return 'Email không hợp lệ.';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          Obx(
            () => SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: controller.isSubmitting.value ? null : controller.submitApplication,
                child: controller.isSubmitting.value
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(wasRejected ? 'Gửi lại hồ sơ' : 'Gửi hồ sơ đăng ký'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView({required this.icon, required this.title, required this.message, this.child});

  final IconData icon;
  final String title;
  final String message;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 20),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (child != null) ...[const SizedBox(height: 24), child!],
          ],
        ),
      ),
    );
  }
}
