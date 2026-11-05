import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/seller/models/seller_shop_model.dart';
import 'package:shop_app/features/seller/repositories/seller_shop_repository.dart';

class SellerShopController extends GetxController {
  SellerShopController({SellerShopRepository? repository})
    : _repository = repository ?? SellerShopRepository();

  final SellerShopRepository _repository;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isUploadingLogo = false.obs;
  final isUploadingCover = false.obs;

  final errorMessage = ''.obs;
  final saveSuccess = false.obs;

  final shop = Rxn<SellerShopModel>();

  final logoPreview = ''.obs;
  final coverPreview = ''.obs;

  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final contactPhoneController = TextEditingController();
  final contactEmailController = TextEditingController();

  bool get isUploading => isUploadingLogo.value || isUploadingCover.value;
  bool get isUploadingImage => isUploadingLogo.value || isUploadingCover.value;

  @override
  void onInit() {
    super.onInit();
    loadShop();
  }

  Future<void> loadShop() async {
    if (isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';
    saveSuccess.value = false;

    try {
      final result = await _repository.getOrCreateMyShop();

      shop.value = result;
      nameController.text = result.name;
      descriptionController.text = result.description;
      contactPhoneController.text = result.contactPhone;
      contactEmailController.text = result.contactEmail;

      logoPreview.value = result.logo;
      coverPreview.value = result.coverImage;
    } catch (e) {
      errorMessage.value = _friendlyError(e);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadLogo() async {
    if (isUploadingLogo.value || isSaving.value) return;

    isUploadingLogo.value = true;
    errorMessage.value = '';

    try {
      final url = await _repository.pickAndUploadImage(type: SellerShopImageType.logo);

      if (url == null) return;

      logoPreview.value = url;
      shop.value = _copyShop(shop.value, logo: url);
    } catch (e) {
      errorMessage.value = _friendlyError(e);
      _showError(errorMessage.value);
    } finally {
      isUploadingLogo.value = false;
    }
  }

  Future<void> uploadCover() async {
    if (isUploadingCover.value || isSaving.value) return;

    isUploadingCover.value = true;
    errorMessage.value = '';

    try {
      final url = await _repository.pickAndUploadImage(type: SellerShopImageType.cover);

      if (url == null) return;

      coverPreview.value = url;
      shop.value = _copyShop(shop.value, coverImage: url);
    } catch (e) {
      errorMessage.value = _friendlyError(e);
      _showError(errorMessage.value);
    } finally {
      isUploadingCover.value = false;
    }
  }

  Future<void> saveShop() async {
    if (isSaving.value || isUploading) return;

    final name = nameController.text.trim();
    final phone = contactPhoneController.text.trim();
    final email = contactEmailController.text.trim();

    if (name.isEmpty) {
      _showError('Tên cửa hàng không được để trống.');
      return;
    }

    if (phone.isEmpty) {
      _showError('Vui lòng nhập số điện thoại liên hệ.');
      return;
    }

    if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _showError('Email liên hệ không hợp lệ.');
      return;
    }

    isSaving.value = true;
    errorMessage.value = '';
    saveSuccess.value = false;

    try {
      await _repository.updateMyShop(
        name: name,
        description: descriptionController.text.trim(),
        logo: logoPreview.value,
        coverImage: coverPreview.value,
        contactPhone: phone,
        contactEmail: email,
      );

      final currentShop = shop.value;
      if (currentShop != null) {
        shop.value = _copyShop(
          currentShop,
          name: name,
          description: descriptionController.text.trim(),
          logo: logoPreview.value,
          coverImage: coverPreview.value,
          contactPhone: phone,
          contactEmail: email,
          updatedAt: DateTime.now(),
        );
      }

      saveSuccess.value = true;

      Get.snackbar(
        'Thành công',
        'Đã cập nhật hồ sơ cửa hàng.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      errorMessage.value = _friendlyError(e);
      _showError(errorMessage.value);
    } finally {
      isSaving.value = false;
    }
  }

  SellerShopModel _copyShop(
    SellerShopModel? current, {
    String? name,
    String? description,
    String? logo,
    String? coverImage,
    String? contactPhone,
    String? contactEmail,
    DateTime? updatedAt,
  }) {
    if (current == null) {
      throw StateError('Hồ sơ cửa hàng chưa được tải.');
    }

    return SellerShopModel(
      id: current.id,
      ownerId: current.ownerId,
      applicationId: current.applicationId,
      name: name ?? current.name,
      description: description ?? current.description,
      logo: logo ?? current.logo,
      coverImage: coverImage ?? current.coverImage,
      contactPhone: contactPhone ?? current.contactPhone,
      contactEmail: contactEmail ?? current.contactEmail,
      status: current.status,
      createdAt: current.createdAt,
      updatedAt: updatedAt ?? current.updatedAt,
    );
  }

  String _friendlyError(Object error) {
    if (error is StateError || error is ArgumentError) {
      return error
          .toString()
          .replaceFirst('Bad state: ', '')
          .replaceFirst('Invalid argument(s): ', '');
    }

    return 'Đã xảy ra lỗi. Vui lòng kiểm tra kết nối và thử lại.';
  }

  void _showError(String message) {
    if (message.trim().isEmpty) return;

    Get.snackbar('Có lỗi xảy ra', message, snackPosition: SnackPosition.BOTTOM);
  }

  @override
  void onClose() {
    nameController.dispose();
    descriptionController.dispose();
    contactPhoneController.dispose();
    contactEmailController.dispose();
    super.onClose();
  }
}
