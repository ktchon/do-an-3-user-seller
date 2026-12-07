import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_navigation/src/snackbar/snackbar.dart';
import 'package:shop_app/common/widgets/success_screen/success_screen.dart';
import 'package:shop_app/data/repositories/authentication/authentication_repository.dart';
import 'package:shop_app/features/authentication/screens/login/login.dart';
import 'package:shop_app/features/customer/controllers/order_controller.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';
import 'package:shop_app/features/customer/screens/order/order.dart';
import 'package:shop_app/navigation_menu.dart';
import 'package:shop_app/utils/constants/colors.dart';

class QRPaymentScreen extends StatefulWidget {
  final double amount;

  const QRPaymentScreen({super.key, required this.amount});

  @override
  State<QRPaymentScreen> createState() => _QRPaymentScreenState();
}

class _QRPaymentScreenState extends State<QRPaymentScreen> {
  late String paymentNote;

  StreamSubscription? orderListener;
  Timer? countdownTimer;

  Duration remainingTime = const Duration(minutes: 1);

  bool isExpired = false;
  bool isCreatingOrder = true;
  bool isOrderCreated = false;
  bool isFinishing = false;

  late final bool wasBuyNow;
  late final List<CartItemModel> purchasedItems;

  @override
  void initState() {
    super.initState();

    paymentNote = "ORDER${DateTime.now().millisecondsSinceEpoch}";

    // Chụp lại danh sách sản phẩm tại thời điểm bắt đầu thanh toán.
    final cartController = CartController.instance;

    wasBuyNow = cartController.isBuyNow.value;
    purchasedItems = cartController.currentItems.toList();

    _initializePayment();
  }

  Future<void> _initializePayment() async {
    try {
      if (purchasedItems.isEmpty) {
        throw Exception('Không có sản phẩm để thanh toán.');
      }

      await OrderController.instance.createPendingOrder(widget.amount, paymentNote);

      if (!mounted) return;

      isOrderCreated = true;
      isCreatingOrder = false;

      setState(() {});

      startCountdown();
      listenPaymentStatus();
    } catch (e) {
      if (!mounted) return;

      isCreatingOrder = false;

      setState(() {});

      Get.snackbar(
        'Không thể tạo đơn hàng',
        e.toString(),
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 5),
      );

      Get.back();
    }
  }

  void startCountdown() {
    countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || isFinishing) {
        timer.cancel();
        return;
      }

      if (remainingTime.inSeconds <= 0) {
        timer.cancel();

        setState(() {
          isExpired = true;
        });

        handleExpiration();
      } else {
        setState(() {
          remainingTime = remainingTime - const Duration(seconds: 1);
        });
      }
    });
  }

  Future<void> handleExpiration() async {
    if (isFinishing || !isOrderCreated) return;

    isFinishing = true;

    try {
      await OrderController.instance.cancelPendingOrder(paymentNote);

      if (!mounted) return;

      Get.snackbar(
        "Hết thời gian thanh toán",
        "Đơn hàng đã được huỷ vì bạn chưa thanh toán.",
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 5),
      );

      Get.back();
    } catch (e) {
      isFinishing = false;

      if (!mounted) return;

      Get.snackbar(
        'Không thể huỷ đơn hàng',
        e.toString(),
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  void listenPaymentStatus() {
    final authUser = AuthenticationRepository.instance.authUser;

    if (authUser == null) {
      debugPrint("Auth user null, không lắng nghe status");
      return;
    }

    final userId = authUser.uid;

    orderListener = FirebaseFirestore.instance
        .collection("Users")
        .doc(userId)
        .collection("Orders")
        .doc(paymentNote)
        .snapshots()
        .listen(
          (doc) async {
            if (!doc.exists || doc.data() == null) return;

            final data = doc.data()!;
            final status = (data['status'] ?? '').toString().toLowerCase();

            if (status == "paid") {
              if (isFinishing) return;

              isFinishing = true;
              countdownTimer?.cancel();

              try {
                // Bước 1: Tạo ShopOrders sau khi xác nhận đã thanh toán.
                await OrderController.instance.createShopOrdersForPaidOrder(paymentNote);

                // Bước 2: Ngừng lắng nghe sau khi tạo ShopOrders thành công.
                await orderListener?.cancel();

                // Bước 3: Chỉ xóa những sản phẩm thực sự đã thanh toán.
                await CartController.instance.completeCheckout(
                  purchasedItems,
                  wasBuyNow: wasBuyNow,
                );

                if (!mounted) return;

                if (AuthenticationRepository.instance.authUser == null) {
                  Get.offAll(() => LoginScreen());
                  return;
                }

                Get.off(
                  () => SuccessScreen(
                    buttonAdd: true,
                    onPressed: () => Get.offAll(() => NavigationMenu()),
                    titleButton: "Về trang chủ",
                    titleButton1: "Xem đơn hàng",
                    onPressed1: () => Get.to(() => OrderScreen()),
                    width: 150,
                    height: 150,
                    title: "Thanh toán thành công",
                    subTitle: "Đơn hàng của bạn đã được xác nhận",
                    animationJson: 'assets/logo/Success.json',
                    check: false,
                  ),
                );
              } catch (e) {
                isFinishing = false;

                debugPrint('Lỗi hoàn tất đơn hàng QR: $e');

                if (!mounted) return;

                Get.snackbar(
                  'Thanh toán thành công',
                  'Không thể hoàn tất việc tạo đơn hàng cửa hàng. Vui lòng thử lại. Chi tiết: $e',
                  snackPosition: SnackPosition.TOP,
                  backgroundColor: Colors.orange,
                  colorText: Colors.white,
                  duration: const Duration(seconds: 6),
                );
              }
            }
          },
          onError: (error) {
            debugPrint('Lỗi theo dõi thanh toán: $error');
          },
        );
  }

  @override
  void dispose() {
    countdownTimer?.cancel();
    orderListener?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bankId = "MB";
    const accountNo = "3653134814551";
    const template = "compact2";
    const accountName = "KHUONG THIEN CHON";

    final qrUrl =
        "https://img.vietqr.io/image/$bankId-$accountNo-$template.png"
        "?amount=${widget.amount}&addInfo=$paymentNote&accountName=$accountName";

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Thanh Toán QR',
          style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
        ),
      ),

      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 10),

            if (isCreatingOrder) const CircularProgressIndicator(),

            if (!isExpired && !isCreatingOrder && isOrderCreated)
              Image.network(qrUrl, height: 500, width: 500),

            if (!isExpired && !isCreatingOrder && isOrderCreated) const SizedBox(height: 5),

            if (!isExpired && !isCreatingOrder && isOrderCreated)
              const Text("Nội dung chuyển khoản:"),

            if (!isExpired && !isCreatingOrder && isOrderCreated)
              SelectableText(paymentNote, style: const TextStyle(fontWeight: FontWeight.bold)),

            const SizedBox(height: 20),

            // Đếm ngược.
            if (!isExpired && isOrderCreated)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  "Thời gian còn lại: "
                  "${remainingTime.inMinutes}:"
                  "${(remainingTime.inSeconds % 60).toString().padLeft(2, '0')}",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ),

            if (isExpired)
              const Center(
                child: Text(
                  "Đơn hàng đã hết hạn!",
                  style: TextStyle(fontSize: 20, color: Colors.red, fontWeight: FontWeight.bold),
                ),
              ),

            const Center(
              child: Text(
                "Vui lòng tạo đơn hàng mới để mua hàng.",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),

            const SizedBox(height: 20),

            if (!isExpired && isOrderCreated)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: isFinishing
                      ? null
                      : () async {
                          isFinishing = true;

                          await orderListener?.cancel();

                          try {
                            await OrderController.instance.cancelPendingOrder(paymentNote);

                            if (!mounted) return;

                            Get.back();
                          } catch (e) {
                            isFinishing = false;

                            if (!mounted) return;

                            Get.snackbar(
                              'Không thể huỷ thanh toán',
                              e.toString(),
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.red,
                              colorText: Colors.white,
                            );
                          }
                        },
                  child: const Text("Huỷ thanh toán", style: TextStyle(color: Colors.red)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
