import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/common/widgets/appbar/appbar.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/primary_header_container.dart';
import 'package:shop_app/common/widgets/list_titles/settings_menu_tile.dart';
import 'package:shop_app/common/widgets/list_titles/user_profile_tile.dart';
import 'package:shop_app/common/widgets/text/section_heading.dart';
import 'package:shop_app/data/repositories/authentication/authentication_repository.dart';
import 'package:shop_app/features/customer/screens/shop_follow/customer_following_screen.dart';
import 'package:shop_app/data/follow/repositories/shop_follow_repository.dart';
import 'package:shop_app/features/personalization/screens/address/address.dart';
import 'package:shop_app/features/personalization/screens/settings/test_upload/test_upload.dart';
import 'package:shop_app/features/seller/controllers/seller_registration_controller.dart';
import 'package:shop_app/features/seller/navigation_menu_seller.dart';
import 'package:shop_app/features/seller/screens/registration/seller_registration_screen.dart';
import 'package:shop_app/features/shipper/screens/shipper_orders_screen.dart';
import 'package:shop_app/features/customer/screens/cart/cart.dart';
import 'package:shop_app/features/customer/screens/order/order.dart';
import 'package:shop_app/features/customer/screens/product_reviews/full_user_review_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SettingScreen extends StatelessWidget {
  const SettingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sellerController = Get.isRegistered<SellerRegistrationController>()
        ? Get.find<SellerRegistrationController>()
        : Get.put(SellerRegistrationController());
    return SingleChildScrollView(
      child: Column(
        children: [
          // header
          PrimaryHeaderContainer(
            child: Column(
              children: [
                // appbar
                Appbar(
                  title: Text(
                    'Tài khoản',
                    style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
                  ),
                  actions: [
                    Obx(() {
                      final application = sellerController.application.value;

                      final label = sellerController.isLoading.value
                          ? 'Đang tải...'
                          : application?.isApproved == true
                          ? 'Cửa hàng của tôi'
                          : application?.isPending == true
                          ? 'Hồ sơ bán hàng'
                          : application?.isRejected == true
                          ? 'Cập nhật hồ sơ'
                          : 'Bắt đầu bán hàng';

                      return Center(
                        // Đảm bảo nút không bị kéo giãn theo chiều dọc của Appbar
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TColors.primarySeller,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.shade400,
                            elevation: 4,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ), // Thu nhỏ padding để nút gọn
                            minimumSize: Size.zero, // Cho phép nút co lại tự nhiên theo nội dung
                            tapTargetSize: MaterialTapTargetSize
                                .shrinkWrap, // Loại bỏ vùng chạm dư thừa mặc định của Flutter
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            side: const BorderSide(color: TColors.primarySeller),
                          ),
                          onPressed: sellerController.isLoading.value
                              ? null
                              : () {
                                  final application = sellerController.application.value;

                                  if (application?.isApproved == true &&
                                      application?.welcomeSeen == true) {
                                    Get.to(() => const NavigationMenuSeller());
                                  } else {
                                    Get.to(() => const SellerRegistrationScreen());
                                  }
                                },
                          icon: const Icon(Iconsax.shop_copy, size: 16, color: Colors.white),
                          label: Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                // list title
                UserProfileTile(),
                CustomerFollowingButton(),
                SizedBox(height: 32),
              ],
            ),
          ),
          // body
          Column(
            children: [
              // Account settings
              Padding(
                padding: EdgeInsets.all(20),
                child: SectionHeading(textTitle: 'Cài đặt tài khoản', showActionButton: false),
              ),
              // List title
              SettingMenuTile(
                title: 'Địa chỉ của tôi',
                subTitle: 'Thiết lập địa chỉ giao hàng mua sắm',
                icon: Iconsax.home_2_copy,
                onTap: () => Get.to(AddressScreen()),
              ),
              SettingMenuTile(
                title: 'Giỏ hàng của tôi',
                subTitle: 'Thêm, xóa sản phẩm và chuyển sang thanh toán',
                icon: Iconsax.shopping_bag_copy,
                onTap: () => Get.to(() => CartItemScreen()),
              ),
              SettingMenuTile(
                title: 'Đơn hàng của tôi',
                subTitle: 'Đơn hàng đang xử lý và đã hoàn thành',
                icon: Iconsax.receipt_2_copy,
                onTap: () => Get.to(() => OrderScreen()),
              ),
              SettingMenuTile(
                title: 'Bình luận của tôi',
                subTitle: 'Các bình luận sản phẩm trước đó',
                icon: Icons.comment,
                onTap: () => Get.to(() => UserAllReviewDetailScreen()),
              ),
              SettingMenuTile(
                title: 'Tài khoản ngân hàng',
                subTitle: 'Rút số dư về tài khoản ngân hàng đã đăng ký',
                icon: Iconsax.bank_copy,
                onTap: () {},
              ),
              SettingMenuTile(
                title: 'Mã giảm giá của tôi',
                subTitle: 'Danh sách tất cả các mã giảm giá / coupon',
                icon: Iconsax.discount_shape,
                onTap: () {},
              ),
              SettingMenuTile(
                title: 'Thông báo',
                subTitle: 'Thiết lập các loại thông báo',
                icon: Icons.notifications,
                onTap: () {},
              ),
              SettingMenuTile(
                title: 'Quyền riêng tư tài khoản',
                subTitle: 'Quản lý việc sử dụng dữ liệu và các tài khoản liên kết',
                icon: Icons.privacy_tip,
                onTap: () {},
              ),

              SettingMenuTile(
                title: 'Quản lý giao hàng',
                subTitle: 'Để cập nhật đơn hàng giả định với nền tảng giao hàng thứ 3',
                icon: Icons.local_shipping_outlined,
                onTap: () {
                  Get.to(() => const ShipperOrdersScreen());
                },
              ),

              // App settings
              Padding(
                padding: EdgeInsets.all(20),
                child: SectionHeading(textTitle: 'Cài đặt ứng dụng', showActionButton: false),
              ),
              // List title
              SettingMenuTile(
                title: 'Đồng bộ dữ liệu',
                subTitle: 'Tải dữ liệu lên Cloud Firebase của bạn',
                icon: Icons.cloud_upload,
                onTap: () => Get.to(TestUpload()),
              ),
              SettingMenuTile(
                title: 'Vị trí',
                subTitle: 'Thiết lập gợi ý dựa trên vị trí',
                icon: Iconsax.location_copy,
                trailing: Switch(value: true, onChanged: (value) {}),
              ),
              SettingMenuTile(
                title: 'Chế độ an toàn',
                subTitle: 'Kết quả tìm kiếm an toàn cho mọi lứa tuổi',
                icon: Iconsax.shield_tick,
                trailing: Switch(value: false, onChanged: (value) {}),
              ),
              SettingMenuTile(
                title: 'Chất lượng hình ảnh HD',
                subTitle: 'Thiết lập chất lượng hình ảnh hiển thị',
                icon: Iconsax.gallery,
                trailing: Switch(value: true, onChanged: (value) {}),
              ),
              SizedBox(height: 20),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => AuthenticationRepository.instance.logout(),
                    child: Text('Đăng xuất', style: TextStyle(color: Colors.red)),
                  ),
                ),
              ),
              SizedBox(height: 32),
            ],
          ),
        ],
      ),
    );
  }
}

class CustomerFollowingButton extends StatefulWidget {
  const CustomerFollowingButton({super.key});

  @override
  State<CustomerFollowingButton> createState() => _CustomerFollowingButtonState();
}

class _CustomerFollowingButtonState extends State<CustomerFollowingButton> {
  late final String _customerId;
  late final ShopFollowRepository _repository;
  late final Stream<int> _followingCountStream;

  @override
  void initState() {
    super.initState();

    _customerId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _repository = ShopFollowRepository();

    _followingCountStream = _customerId.isEmpty
        ? Stream<int>.value(0)
        : _repository.watchFollowingCount(_customerId);
  }

  @override
  Widget build(BuildContext context) {
    if (_customerId.isEmpty) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<int>(
      stream: _followingCountStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('FOLLOW COUNT ERROR: ${snapshot.error}');

          return const SizedBox.shrink();
        }

        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(left: 24, right: 24, top: 8),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final count = snapshot.data ?? 0;

        return Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 12, right: 24, top: 8),
            child: TextButton.icon(
              onPressed: () {
                Get.to(() => const CustomerFollowingScreen());
              },
              label: Text(
                '$count Đang theo dõi',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        );
      },
    );
  }
}
