import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/rounded_container.dart';
import 'package:shop_app/common/widgets/products/cart/coupon_widget.dart';
import 'package:shop_app/features/personalization/controllers/address_controller.dart';
import 'package:shop_app/features/customer/controllers/coupon/coupon_controller.dart';
import 'package:shop_app/features/customer/controllers/order_controller.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/screens/cart/widgets/cart_items.dart';
import 'package:shop_app/features/customer/screens/checkout/widgets/billing_amount_section.dart';
import 'package:shop_app/features/customer/screens/checkout/widgets/billing_payment_section.dart';
import 'package:shop_app/features/customer/screens/checkout/widgets/billinng_address_section.dart';
import 'package:shop_app/features/customer/screens/payment/qr_payment.dart';
import 'package:shop_app/utils/formatters/formatter.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/helpers/pricing_calculator.dart';
import 'package:shop_app/utils/popups/loaders.dart';

class CheckoutScreen extends StatelessWidget {
  const CheckoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cartController = CartController.instance;
    final orderController = Get.put(OrderController());

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: Colors.white),
        title: Text(
          'Đơn hàng',
          style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
        ),
        backgroundColor: TColors.primary,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            children: [
              // Sản phẩm
              Obx(() {
                final items = cartController.currentItems.toList();

                return CartItems(items: items, showAddRemoveButton: false);
              }),

              SizedBox(height: 30),

              // Mã giảm giá
              CouponCode(),

              SizedBox(height: 30),

              // Số lượng đơn hàng
              RoundedContainer(
                showBorder: true,
                borderColor: THelperFunctions.isDarkMode(context) ? Colors.white : Colors.grey,
                child: Column(
                  children: [
                    BillingAmountSection(),
                    SizedBox(height: 12),
                    BillingPaymentSection(),
                    SizedBox(height: 12),
                    BillinngAddressSection(),
                    SizedBox(height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      bottomNavigationBar: Padding(
        padding: EdgeInsets.all(20),
        child: Obx(() {
          // Luôn sử dụng cùng danh sách sản phẩm với Checkout.
          final items = cartController.currentItems.toList();

          final subTotal = items.fold<double>(
            0,
            (total, item) => total + item.price * item.quantity,
          );

          final shipping = CPricingCalculator.calculateShippingCost(subTotal, "Hồ Chí Minh");

          final tax = CPricingCalculator.calculateTax(subTotal, 'VN');

          final discount = CouponController.instance.discount.value;

          final totalAmount = subTotal + shipping + tax - discount;

          return ElevatedButton(
            onPressed: items.isNotEmpty && subTotal > 0
                ? () async {
                    final addressController = AddressController.instance;

                    final paymentMethod =
                        orderController.checkoutController.selectedPaymentMethod.value.name;

                    // Kiểm tra địa chỉ giao hàng.
                    if (addressController.selectedAddress.value.id.isEmpty) {
                      CLoaders.errorSnackBar(
                        title: 'Thiếu thông tin',
                        message: 'Vui lòng chọn hoặc nhập địa chỉ giao hàng',
                      );
                      return;
                    }

                    // Ngăn đặt hàng nếu không có phương thức thanh toán.
                    if (paymentMethod.trim().isEmpty) {
                      CLoaders.errorSnackBar(
                        title: 'Thiếu thông tin',
                        message: 'Vui lòng chọn phương thức thanh toán',
                      );
                      return;
                    }

                    // Chuyển khoản ngân hàng.
                    if (paymentMethod == "Chuyển khoản ngân hàng") {
                      Get.to(() => QRPaymentScreen(amount: totalAmount));
                    }
                    // Các phương thức còn lại giữ nguyên luồng hiện tại.
                    else {
                      await orderController.processOrder(totalAmount);
                    }
                  }
                : () {
                    CLoaders.errorSnackBar(
                      title: 'Giỏ hàng trống',
                      message: 'Vui lòng chọn sản phẩm để tiếp tục thanh toán.',
                    );
                  },
            child: Text('Thanh Toán ${TFormatter.formatVND(totalAmount)}'),
          );
        }),
      ),
    );
  }
}
