import 'package:get/get.dart';
import 'package:shop_app/data/coupon/coupon_repository.dart';
import 'package:shop_app/features/personalization/controllers/address_controller.dart';
import 'package:shop_app/features/personalization/controllers/user/user_controller.dart';
import 'package:shop_app/features/customer/controllers/checkout_controller.dart';
import 'package:shop_app/features/customer/controllers/coupon/coupon_controller.dart';
import 'package:shop_app/features/customer/controllers/notification/notification_controller.dart';
import 'package:shop_app/features/customer/controllers/order_tracking_controller.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/controllers/products/image_controller.dart';
import 'package:shop_app/features/customer/controllers/products/variation_controller.dart';
import 'package:shop_app/features/customer/controllers/reviews/review_controller.dart';
import 'package:shop_app/features/customer/controllers/search/search_controller.dart';
import 'package:shop_app/features/seller/controllers/seller_dashboard_controller.dart';
import 'package:shop_app/features/seller/controllers/seller_notification_controller.dart';

import '../utils/helpers/network_manager.dart';

class GeneralBindings extends Bindings {
  @override
  void dependencies() {
    // Get.put với instance trực tiếp
    Get.put(NetworkManager());

    // Dùng Get.lazyPut
    Get.lazyPut(() => VariationController(), fenix: true);
    Get.lazyPut(() => CouponController(), fenix: true);
    Get.lazyPut(() => CartController(), fenix: true);
    Get.lazyPut(() => AddressController(), fenix: true);
    Get.lazyPut(() => CouponService(), fenix: true);
    Get.lazyPut(() => CheckoutController(), fenix: true);
    Get.lazyPut(() => UserController(), fenix: true);
    Get.lazyPut(() => ReviewController(), fenix: true);
    Get.lazyPut(() => OrderTrackingController(), fenix: true);
    Get.lazyPut(() => NotificationController(), fenix: true);
    Get.lazyPut<SellerNotificationController>(() => SellerNotificationController(), fenix: true);
    Get.lazyPut<SellerDashboardController>(() => SellerDashboardController(), fenix: true);
    Get.lazyPut(() => ImagesController(), fenix: true);
    Get.lazyPut(() => CSearchController(), fenix: true);
  }
}
