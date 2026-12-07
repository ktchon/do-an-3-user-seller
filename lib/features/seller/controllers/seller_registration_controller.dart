import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/features/personalization/controllers/user/user_controller.dart';
import 'package:shop_app/features/seller/models/seller_application_model.dart';
import 'package:shop_app/features/seller/repositories/seller_repository.dart';

class SellerRegistrationController extends GetxController {
  SellerRegistrationController({SellerRepository? repository})
    : _repository = repository ?? SellerRepository();

  final SellerRepository _repository;

  final formKey = GlobalKey<FormState>();

  final shopNameController = TextEditingController();
  final descriptionController = TextEditingController();
  final contactPhoneController = TextEditingController();
  final contactEmailController = TextEditingController();

  final isLoading = true.obs;
  final isSubmitting = false.obs;
  final isLoadingCategories = false.obs;

  final application = Rxn<SellerApplicationModel>();
  final errorMessage = ''.obs;

  final categoryOptions = <SellerCategoryOption>[].obs;
  final selectedCategoryIds = <String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    _prefillUserData();
    loadApplication();
  }

  void _prefillUserData() {
    try {
      final user = UserController.instance.user.value;

      contactPhoneController.text = user.phoneNumber;
      contactEmailController.text = user.email;
    } catch (_) {
      // Người dùng vẫn có thể nhập thủ công.
    }
  }

  Future<void> loadApplication() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      isLoadingCategories.value = true;

      final categories = await _repository.fetchParentCategories();
      categoryOptions.assignAll(categories);

      final result = await _repository.fetchMyApplication();
      application.value = result;

      if (result != null) {
        shopNameController.text = result.shopName;
        descriptionController.text = result.description;
        contactPhoneController.text = result.contactPhone;
        contactEmailController.text = result.contactEmail;

        selectedCategoryIds.assignAll(
          result.categoryIds.where((id) => categoryOptions.any((category) => category.id == id)),
        );
      } else {
        selectedCategoryIds.clear();
      }

      if (categoryOptions.isEmpty) {
        errorMessage.value = 'Hiện chưa có danh mục cửa hàng. Vui lòng thử lại sau.';
      }
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoadingCategories.value = false;
      isLoading.value = false;
    }
  }

  void toggleCategory(String categoryId, bool selected) {
    if (selected) {
      selectedCategoryIds.add(categoryId);
    } else {
      selectedCategoryIds.remove(categoryId);
    }
  }

  Future<void> submitApplication() async {
    if (isSubmitting.value) return;
    if (!(formKey.currentState?.validate() ?? false)) return;

    if (selectedCategoryIds.isEmpty) {
      Get.snackbar(
        'Thiếu danh mục',
        'Vui lòng chọn ít nhất một danh mục cửa hàng.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    isSubmitting.value = true;

    try {
      await _repository.submitApplication(
        shopName: shopNameController.text,
        description: descriptionController.text,
        contactPhone: contactPhoneController.text,
        contactEmail: contactEmailController.text,
        categoryIds: selectedCategoryIds.toList(),
      );

      await loadApplication();

      Get.snackbar(
        'Đã gửi hồ sơ',
        'Hồ sơ đăng ký bán hàng đang chờ xét duyệt.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar('Không thể gửi hồ sơ', _friendlyError(e), snackPosition: SnackPosition.BOTTOM);
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> confirmSellerWelcome() async {
    try {
      await _repository.markWelcomeAsSeen();
      await loadApplication();
    } catch (e) {
      Get.snackbar('Không thể tiếp tục', _friendlyError(e), snackPosition: SnackPosition.BOTTOM);
      rethrow;
    }
  }

  String _friendlyError(Object error) {
    if (error is StateError) return error.message.toString();
    if (error is ArgumentError) return error.message.toString();
    return 'Đã xảy ra lỗi. Vui lòng thử lại.';
  }

  @override
  void onClose() {
    shopNameController.dispose();
    descriptionController.dispose();
    contactPhoneController.dispose();
    contactEmailController.dispose();
    super.onClose();
  }
}
