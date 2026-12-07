import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/data/follow/repositories/shop_follow_repository.dart';

import 'package:shop_app/features/seller/controllers/seller_shop_controller.dart';
import 'package:shop_app/features/seller/core/widgets/seller_text_form_field.dart';
import 'package:shop_app/features/seller/models/seller_shop_model.dart';
import 'package:shop_app/features/seller/screens/shop_follow/seller_followers_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerShopInformationScreen extends StatelessWidget {
  SellerShopInformationScreen({super.key});

  static const Color _primary = TColors.primarySeller;
  static const Color _surface = TColors.white;

  // Quản lý trạng thái cho phép chỉnh sửa TextField hay không
  final RxBool isEditing = false.obs;
  final ShopFollowRepository _followRepository = ShopFollowRepository();

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<SellerShopController>()
        ? Get.find<SellerShopController>()
        : Get.put(SellerShopController());

    return Scaffold(
      backgroundColor: TColors.secondaryBackgroundSeller,
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        iconTheme: IconThemeData(color: Colors.white),
        title: Text(
          "Thông tin cửa hàng",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.shop.value == null) {
          return const Center(child: CircularProgressIndicator(color: _primary));
        }

        if (controller.shop.value == null) {
          return _buildLoadError(controller);
        }

        final shop = controller.shop.value!;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _buildCover(controller),
            const SizedBox(height: 12),
            _buildLogoAndStatus(context, controller, shop),
            const SizedBox(height: 28),
            // Tiêu đề phần "Thông tin cửa hàng" và nút Chỉnh sửa
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Thông tin cửa hàng', style: Theme.of(context).textTheme.titleLarge),
                TextButton.icon(
                  onPressed: () => isEditing.toggle(),
                  icon: Icon(
                    isEditing.value ? Iconsax.tick_circle : Iconsax.edit,
                    size: 18,
                    color: TColors.primarySeller,
                  ),
                  label: Text(
                    isEditing.value ? 'Hoàn tất' : 'Chỉnh sửa',
                    style: const TextStyle(
                      color: TColors.primarySeller,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. Tên cửa hàng
            SellerTextFormField(
              controller: controller.nameController,
              enabled: isEditing.value,
              labelText: 'Tên cửa hàng *',
              prefixIcon: Iconsax.shop_copy,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 16),

            // 2. Mô tả cửa hàng
            SellerTextFormField(
              controller: controller.descriptionController,
              enabled: isEditing.value,
              labelText: 'Mô tả cửa hàng',
              prefixIcon: Iconsax.document_text_copy,
              minLines: 3,
              maxLines: 5,
              alignLabelWithHint: true,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 24),

            Text('Thông tin liên hệ', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),

            // 3. Số điện thoại
            SellerTextFormField(
              controller: controller.contactPhoneController,
              enabled: isEditing.value,
              labelText: 'Số điện thoại *',
              prefixIcon: Iconsax.call_copy,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),

            // 4. Email liên hệ
            SellerTextFormField(
              controller: controller.contactEmailController,
              enabled: isEditing.value,
              labelText: 'Email liên hệ *',
              prefixIcon: Iconsax.sms_copy,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 24),

            _buildIdentityCard(shop),
            const SizedBox(height: 24),

            Obx(() {
              final busy = controller.isSaving.value || controller.isUploadingImage;

              return SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: busy ? null : controller.saveShop,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade400,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    side: BorderSide(color: _primary),
                  ),
                  child: controller.isSaving.value
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'Lưu hồ sơ cửa hàng',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                ),
              );
            }),
          ],
        );
      }),
    );
  }

  Widget _buildCover(SellerShopController controller) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: TColors.primaryBackgroundSeller,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final url = controller.coverPreview.value;

            return ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: url.isEmpty
                    ? _imagePlaceholder(icon: Iconsax.gallery, label: 'Ảnh bìa cửa hàng')
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _imagePlaceholder(
                          icon: Iconsax.gallery,
                          label: 'Không thể tải ảnh bìa',
                        ),
                      ),
              ),
            );
          }),
          const SizedBox(height: 4),
          Obx(() {
            final uploading = controller.isUploadingCover.value;

            return Align(
              alignment: Alignment.center,
              child: TextButton.icon(
                onPressed:
                    uploading || controller.isUploadingLogo.value || controller.isSaving.value
                    ? null
                    : controller.uploadCover,
                icon: uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Iconsax.gallery_add, color: TColors.primarySeller),
                label: Text(
                  uploading ? 'Đang tải ảnh...' : 'Thay đổi ảnh bìa',
                  style: const TextStyle(color: TColors.primarySeller),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildLogoAndStatus(
    BuildContext context,
    SellerShopController controller,
    SellerShopModel shop,
  ) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: TColors.primaryBackgroundSeller,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Obx(() {
                final url = controller.logoPreview.value;

                return Container(
                  width: 104,
                  height: 104,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: ClipOval(
                    child: url.isEmpty
                        ? const ColoredBox(
                            color: Color(0xFFE8EDF8),
                            child: Icon(Iconsax.shop, size: 42, color: _primary),
                          )
                        : Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFFE8EDF8),
                              child: Icon(Iconsax.shop, size: 42, color: _primary),
                            ),
                          ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              StreamBuilder<int>(
                stream: _followRepository.watchFollowerCount(shop.id),
                builder: (context, snapshot) {
                  final count = snapshot.data ?? 0;

                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Get.to(() => SellerFollowersScreen(shopId: shop.id, shopName: shop.name));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Iconsax.people, size: 14, color: TColors.primarySeller),
                          const SizedBox(width: 4),
                          Text(
                            '$count theo dõi',
                            style: const TextStyle(
                              color: TColors.primarySeller,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shop.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                _statusLabel(shop.status),
                const SizedBox(height: 6),
                Obx(() {
                  final uploading = controller.isUploadingLogo.value;

                  return ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      foregroundColor: TColors.white,
                      backgroundColor: TColors.primarySeller.withValues(alpha: 0.10),
                      side: BorderSide(color: TColors.primarySeller.withValues(alpha: 0.10)),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    onPressed:
                        uploading || controller.isUploadingCover.value || controller.isSaving.value
                        ? null
                        : controller.uploadLogo,
                    icon: uploading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Iconsax.camera, color: TColors.primarySeller),
                    label: Text(
                      uploading ? 'Đang tải...' : 'Đổi ảnh đại diện',
                      style: const TextStyle(color: TColors.primarySeller),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusLabel(String status) {
    final active = status == 'ACTIVE';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? Colors.green.withValues(alpha: 0.10)
            : Colors.orange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        active ? 'Đang hoạt động' : 'Trạng thái: $status',
        style: TextStyle(
          fontSize: 12,
          color: active ? Colors.green.shade700 : Colors.orange.shade800,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildIdentityCard(SellerShopModel shop) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Thông tin định danh', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          const Text('Mã cửa hàng', style: TextStyle(color: Colors.black54, fontSize: 12)),
          SelectableText(shop.id),
          const SizedBox(height: 8),
          const Text('Mã hồ sơ đăng ký', style: TextStyle(color: Colors.black54, fontSize: 12)),
          SelectableText(shop.applicationId),
        ],
      ),
    );
  }

  Widget _imagePlaceholder({required IconData icon, required String label}) {
    return ColoredBox(
      color: const Color(0xFFE8EDF8),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 36, color: _primary),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(color: _primary)),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadError(SellerShopController controller) {
    final message = controller.errorMessage.value;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Iconsax.warning_2, size: 44),
            const SizedBox(height: 12),
            Text(
              message.isEmpty ? 'Chưa thể tải hồ sơ cửa hàng.' : message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: controller.loadShop, child: const Text('Thử lại')),
          ],
        ),
      ),
    );
  }
}
