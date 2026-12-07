import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shop_app/utils/constants/colors.dart';

import '../../models/seller_product_model.dart';
import '../../repositories/seller_product_repository.dart';

class SellerProductFormScreen extends StatefulWidget {
  const SellerProductFormScreen({
    super.key,
    required this.shopId,
    required this.repository,
    this.product,
  });

  final String shopId;
  final SellerProductRepository repository;
  final SellerProductModel? product;

  bool get isEditing => product != null;

  @override
  State<SellerProductFormScreen> createState() => _SellerProductFormScreenState();
}

class _SellerProductFormScreenState extends State<SellerProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _firestore = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  String? _existingThumbnailUrl;
  final List<String> _existingGalleryUrls = [];

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _skuController = TextEditingController();
  final _priceController = TextEditingController();
  final _salePriceController = TextEditingController();
  final _stockController = TextEditingController();
  final List<_AttributeDraft> _attributes = [_AttributeDraft()];
  final List<_VariationDraft> _variations = [];

  List<Map<String, String>> _categories = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _brands = [];

  String? _selectedCategoryId;
  String? _selectedBrandId;

  XFile? _thumbnailFile;
  final List<XFile> _galleryFiles = [];

  bool _isLoadingOptions = true;
  bool _isSaving = false;
  String? _optionsError;

  String _productType = 'single';

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _skuController.dispose();
    _priceController.dispose();
    _salePriceController.dispose();
    _stockController.dispose();
    for (final attribute in _attributes) {
      attribute.dispose();
    }
    for (final variation in _variations) {
      variation.dispose();
    }
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _isLoadingOptions = true;
      _optionsError = null;
    });

    try {
      final registeredCategories = await widget.repository.fetchRegisteredCategories(widget.shopId);

      final brandsSnapshot = await _firestore.collection('Brands').get();

      if (!mounted) return;

      _categories = registeredCategories;

      _brands =
          brandsSnapshot.docs.where((doc) {
            final data = doc.data();
            final name = (data['Name'] ?? data['name'] ?? '').toString();
            return name.trim().isNotEmpty;
          }).toList()..sort((a, b) {
            final aName = (a.data()['Name'] ?? a.data()['name'] ?? '').toString();
            final bName = (b.data()['Name'] ?? b.data()['name'] ?? '').toString();
            return aName.compareTo(bName);
          });

      _initializeEditValues();

      setState(() {
        _isLoadingOptions = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoadingOptions = false;
        _optionsError = error.toString();
      });
    }
  }

  String _brandName(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return (doc.data()['Name'] ?? doc.data()['name'] ?? '').toString();
  }

  String _brandImage(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return (doc.data()['Image'] ?? doc.data()['image'] ?? '').toString();
  }

  String? _validateTitle(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập tên sản phẩm.';
    }
    if (value.trim().length < 3) {
      return 'Tên sản phẩm cần ít nhất 3 ký tự.';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập giá bán.';
    }

    final price = double.tryParse(value.trim());
    if (price == null || !price.isFinite || price <= 0) {
      return 'Giá bán phải là số lớn hơn 0.';
    }

    return null;
  }

  String? _validateSalePrice(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final salePrice = double.tryParse(value.trim());
    final price = double.tryParse(_priceController.text.trim());

    if (salePrice == null || !salePrice.isFinite || salePrice < 0) {
      return 'Giá khuyến mãi không hợp lệ.';
    }

    if (salePrice > 0 && price != null && salePrice >= price) {
      return 'Giá khuyến mãi phải thấp hơn giá bán.';
    }

    return null;
  }

  String? _validateStock(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập số lượng tồn kho.';
    }

    final stock = int.tryParse(value.trim());
    if (stock == null || stock < 0) {
      return 'Tồn kho phải là số nguyên không âm.';
    }

    return null;
  }

  Future<void> _pickThumbnail() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1800,
      );

      if (!mounted || file == null) return;

      setState(() => _thumbnailFile = file);
    } catch (error) {
      _showError('Không thể chọn ảnh đại diện: $error');
    }
  }

  Future<void> _pickGalleryImages() async {
    try {
      final files = await _picker.pickMultiImage(imageQuality: 85, maxWidth: 1800);

      if (!mounted || files.isEmpty) return;

      final existingPaths = _galleryFiles.map((file) => file.path).toSet();

      setState(() {
        for (final file in files) {
          final alreadySelected = _galleryFiles.any((item) => item.path == file.path);
          final totalImages = _existingGalleryUrls.length + _galleryFiles.length;

          if (file.path != _thumbnailFile?.path && !alreadySelected && totalImages < 8) {
            _galleryFiles.add(file);
          }
        }
      });

      if (_existingGalleryUrls.length + _galleryFiles.length >= 8) {
        Get.snackbar(
          'Hình ảnh',
          'Bạn có thể chọn tối đa 8 ảnh bổ sung.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (error) {
      _showError('Không thể chọn ảnh bổ sung: $error');
    }
  }

  Future<void> _pickVariationImage(_VariationDraft variation) async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1800,
      );

      if (!mounted || file == null) return;

      setState(() {
        variation.imageFile = file;
      });
    } catch (error) {
      _showError('Không thể chọn ảnh cho tổ hợp: $error');
    }
  }

  void _removeVariationImage(_VariationDraft variation) {
    if (_isSaving) return;

    setState(() {
      variation.imageFile = null;
      variation.existingImageUrl = '';
    });
  }

  void _removeGalleryImage(int index) {
    if (_isSaving) return;

    setState(() {
      if (index < _existingGalleryUrls.length) {
        _existingGalleryUrls.removeAt(index);
      } else {
        _galleryFiles.removeAt(index - _existingGalleryUrls.length);
      }
    });
  }

  void _showError(String message) {
    Get.snackbar(
      'Có lỗi xảy ra',
      message,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 5),
    );
  }

  Future<String> _uploadImage(
    XFile file, {
    required String productId,
    required String fileName,
  }) async {
    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      throw StateError('Tệp ảnh $fileName không có dữ liệu.');
    }

    final ref = _storage.ref().child('Shops/${widget.shopId}/Products/$productId/$fileName');

    final metadata = SettableMetadata(contentType: _contentType(file.name));

    final snapshot = await ref.putData(bytes, metadata);
    return snapshot.ref.getDownloadURL();
  }

  String _contentType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();

    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'heic':
        return 'image/heic';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _submit() async {
    if (_isSaving || _isLoadingOptions) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null) {
      _showError('Vui lòng chọn danh mục sản phẩm.');
      return;
    }

    if (!_categories.any((category) => category['categoryId'] == _selectedCategoryId)) {
      _showError('Danh mục đã chọn không thuộc cửa hàng.');
      return;
    }

    if (_thumbnailFile == null &&
        (_existingThumbnailUrl == null || _existingThumbnailUrl!.trim().isEmpty)) {
      _showError('Vui lòng chọn ảnh đại diện sản phẩm.');
      return;
    }

    if (_productType == 'single' && _existingGalleryUrls.length + _galleryFiles.length == 0) {
      _showError('Vui lòng chọn ít nhất một ảnh bổ sung.');
      return;
    }

    if (_productType == 'single' && _existingGalleryUrls.length + _galleryFiles.length > 8) {
      _showError('Sản phẩm đơn chỉ được có tối đa 8 ảnh bổ sung.');
      return;
    }

    var price = double.tryParse(_priceController.text.trim()) ?? 0;
    final salePriceInput = double.tryParse(_salePriceController.text.trim());
    var stock = int.tryParse(_stockController.text.trim()) ?? 0;
    var normalizedSalePrice = salePriceInput ?? 0;

    if (_productType == 'single') {
      if (price <= 0 || !price.isFinite) {
        _showError('Giá bán phải là số lớn hơn 0.');
        return;
      }
      if (salePriceInput == null && _salePriceController.text.trim().isNotEmpty) {
        _showError('Giá khuyến mãi không hợp lệ.');
        return;
      }
      if (!normalizedSalePrice.isFinite ||
          normalizedSalePrice < 0 ||
          (normalizedSalePrice > 0 && normalizedSalePrice >= price)) {
        _showError('Giá khuyến mãi phải nhỏ hơn giá bán.');
        return;
      }
      if (stock < 0 || _stockController.text.trim().isEmpty) {
        _showError('Tồn kho phải là số nguyên không âm.');
        return;
      }
    }

    final productAttributes = <SellerProductAttribute>[];
    final productVariations = <SellerProductVariation>[];
    final selectedVariations = <_VariationDraft>[];

    double productPrice = price;
    double productSalePrice = normalizedSalePrice;
    int totalStock = stock;

    if (_productType == 'variable') {
      for (final attribute in _attributes) {
        final name = attribute.nameController.text.trim();
        final values = _valuesFor(attribute);
        if (name.isEmpty || values.isEmpty) {
          _showError('Vui lòng nhập tên và giá trị cho tất cả thuộc tính.');
          return;
        }
        productAttributes.add(SellerProductAttribute(name: name, values: values));
      }

      selectedVariations.addAll(_variations.where((variation) => variation.enabled));
      if (selectedVariations.isEmpty) {
        _showError('Vui lòng chọn ít nhất một tổ hợp đang kinh doanh.');
        return;
      }

      for (var index = 0; index < selectedVariations.length; index++) {
        final draft = selectedVariations[index];
        final variantPrice = double.tryParse(draft.priceController.text.trim());
        final variantSalePrice = double.tryParse(draft.salePriceController.text.trim()) ?? 0;
        final variantStock = int.tryParse(draft.stockController.text.trim());

        if (variantPrice == null || !variantPrice.isFinite || variantPrice <= 0) {
          _showError('Giá gốc của từng tổ hợp phải lớn hơn 0.');
          return;
        }

        if (!variantSalePrice.isFinite ||
            variantSalePrice < 0 ||
            (variantSalePrice > 0 && variantSalePrice >= variantPrice)) {
          _showError('Giá khuyến mãi của từng tổ hợp phải nhỏ hơn giá gốc.');
          return;
        }
        if (variantStock == null || variantStock < 0) {
          _showError('Tồn kho của từng tổ hợp phải là số nguyên không âm.');
          return;
        }

        if (draft.imageFile == null && draft.existingImageUrl.trim().isEmpty) {
          _showError(
            'Vui lòng chọn ảnh cho tổ hợp '
            '${draft.attributeValues.entries.map((e) => e.value).join(' - ')}.',
          );
          return;
        }

        productVariations.add(
          SellerProductVariation(
            id: draft.id.isNotEmpty ? draft.id : 'var${index + 1}',
            attributeValues: draft.attributeValues,
            sku: draft.skuController.text.trim(),
            price: variantPrice,
            salePrice: variantSalePrice,
            stock: variantStock,
            sold: draft.sold,
          ),
        );
      }

      productPrice = productVariations.map((v) => v.price).reduce((a, b) => a < b ? a : b);
      final effectivePrices = productVariations.map((v) => v.salePrice > 0 ? v.salePrice : v.price);
      productSalePrice = effectivePrices.reduce((a, b) => a < b ? a : b);
      totalStock = productVariations.fold<int>(0, (sum, variation) => sum + variation.stock);
      if (totalStock < 0) {
        _showError('Tổng tồn kho vượt quá giới hạn cho phép.');
        return;
      }
    } else if (_productType != 'single') {
      _showError('Loại sản phẩm không hợp lệ.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Kiểm tra lại quyền sở hữu Shop và danh mục ngay trước khi upload.
      await widget.repository.validateRegisteredCategory(
        shopId: widget.shopId,
        categoryId: _selectedCategoryId!,
      );
      // Chỉnh sửa phải dùng lại ID sản phẩm để không tạo document mới.
      final productId = widget.product?.id ?? _firestore.collection('Products').doc().id;

      // Giữ ảnh đại diện cũ nếu người bán không chọn ảnh mới.
      final thumbnailUrl = _thumbnailFile == null
          ? _existingThumbnailUrl!
          : await _uploadImage(
              _thumbnailFile!,
              productId: productId,
              fileName: 'thumbnail.${_extension(_thumbnailFile!.name)}',
            );

      final imageUrls = <String>[];

      // Sản phẩm đơn: giữ URL ảnh cũ và upload những ảnh mới.
      if (_productType == 'single') {
        imageUrls.addAll(_existingGalleryUrls);

        for (var index = 0; index < _galleryFiles.length; index++) {
          final file = _galleryFiles[index];

          final imageUrl = await _uploadImage(
            file,
            productId: productId,
            fileName: 'gallery_${_existingGalleryUrls.length + index + 1}.${_extension(file.name)}',
          );

          imageUrls.add(imageUrl);
        }
      }

      // Sản phẩm phân loại: ảnh thư viện được lấy từ ảnh của từng biến thể.
      final uploadedImageUrlsByPath = <String, String>{};
      final uploadedVariations = <SellerProductVariation>[];

      for (var index = 0; index < productVariations.length; index++) {
        final variation = productVariations[index];
        final draft = selectedVariations[index];

        var variationImageUrl = draft.existingImageUrl;

        if (draft.imageFile != null) {
          final imageFile = draft.imageFile!;
          final filePath = imageFile.path;

          if (uploadedImageUrlsByPath.containsKey(filePath)) {
            variationImageUrl = uploadedImageUrlsByPath[filePath]!;
          } else {
            variationImageUrl = await _uploadImage(
              imageFile,
              productId: productId,
              fileName: 'Variations/${variation.id}.${_extension(imageFile.name)}',
            );

            uploadedImageUrlsByPath[filePath] = variationImageUrl;
          }
        }

        if (_productType == 'variable' &&
            variationImageUrl.isNotEmpty &&
            !imageUrls.contains(variationImageUrl)) {
          imageUrls.add(variationImageUrl);
        }

        uploadedVariations.add(
          SellerProductVariation(
            id: variation.id,
            attributeValues: variation.attributeValues,
            image: variationImageUrl,
            sku: variation.sku,
            price: variation.price,
            salePrice: variation.salePrice,
            stock: variation.stock,
            sold: variation.sold,
          ),
        );
      }
      // ------------------------------------------------------------
      // 3. Chuẩn hóa thông tin thương hiệu theo schema cũ
      // ------------------------------------------------------------

      final selectedBrandDoc = _selectedBrandId == null
          ? null
          : _brands.firstWhereOrNull((doc) => doc.id == _selectedBrandId);

      SellerProductBrand? brand;

      if (selectedBrandDoc != null) {
        final brandData = selectedBrandDoc.data();

        brand = SellerProductBrand(
          id: (brandData['Id'] ?? selectedBrandDoc.id).toString(),
          name: _brandName(selectedBrandDoc),
          image: _brandImage(selectedBrandDoc),
          isFeatured: brandData['IsFeatured'] == true,
          productsCount: brandData['ProductsCount'] is num
              ? (brandData['ProductsCount'] as num).toInt()
              : int.tryParse('${brandData['ProductsCount'] ?? 0}') ?? 0,
          categoryId: (brandData['CategoryId'] ?? brandData['categoryId'] ?? '').toString(),
        );
      }

      final oldProduct = widget.product;

      final product = SellerProductModel(
        id: productId,
        shopId: widget.shopId,
        title: _titleController.text.trim(),
        searchName: _titleController.text.trim().toLowerCase(),
        description: _descriptionController.text.trim(),
        sku: _skuController.text.trim(),
        price: productPrice,
        salePrice: productSalePrice,
        stock: totalStock,

        // Không đặt lại số lượng đã bán khi chỉnh sửa.
        sold: oldProduct?.sold ?? 0,

        thumbnail: thumbnailUrl,
        images: imageUrls,
        categoryId: _selectedCategoryId!,
        brand: brand,
        productType: _productType,
        productAttributes: productAttributes,
        productVariations: uploadedVariations,

        // Form này không chỉnh sửa các sản phẩm liên quan.
        complementaryProductIds: oldProduct?.complementaryProductIds ?? const [],

        isFeatured: oldProduct?.isFeatured ?? false,
        approvalStatus: oldProduct?.approvalStatus ?? 'PENDING',
        isActive: oldProduct?.isActive ?? true,
        rejectionReason: oldProduct?.rejectionReason ?? '',
      );

      if (widget.isEditing) {
        // Chỉ gửi các trường Seller được phép chỉnh sửa.
        // Không gửi Sold, IsFeatured, approvalStatus, isActive,
        // rejectionReason hoặc các timestamp hệ thống.
        await widget.repository.updateProduct(
          productId: product.id,
          shopId: widget.shopId,
          data: {
            'title': product.title,
            'searchName': product.searchName,
            'description': product.description,
            'sku': product.sku,
            'price': product.price,
            'salePrice': product.salePrice,
            'stock': product.stock,
            'thumbnail': product.thumbnail,
            'images': product.images,
            'categoryId': product.categoryId,
            'brand': product.brand?.toLegacyMap(),
            'productType': product.productType,
            'productAttributes': product.productAttributes
                .map((item) => item.toLegacyMap())
                .toList(),
            'productVariations': product.productVariations
                .map((item) => item.toLegacyMap())
                .toList(),
            'complementaryProductIds': product.complementaryProductIds,
          },
        );
      } else {
        await widget.repository.createProduct(product);
      }

      if (!mounted) return;

      Get.snackbar(
        widget.isEditing ? 'Đã cập nhật sản phẩm' : 'Đã gửi sản phẩm',
        widget.isEditing ? 'Thông tin sản phẩm đã được lưu.' : 'Sản phẩm đang chờ Admin phê duyệt.',
        snackPosition: SnackPosition.BOTTOM,
      );

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      _showError('Không thể lưu sản phẩm. Chi tiết: $error');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _extension(String fileName) {
    final parts = fileName.split('.');
    if (parts.length < 2 || parts.last.trim().isEmpty) return 'jpg';
    return parts.last.toLowerCase();
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    String? hint,
    String? Function(String?)? validator,
    int maxLines = 1,
    TextInputType? keyboardType,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: validator,
        enabled: !_isSaving,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          alignLabelWithHint: maxLines > 1,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    if (_categories.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: Text(
          'Cửa hàng chưa có danh mục gốc hợp lệ. '
          'Vui lòng kiểm tra hồ sơ đăng ký danh mục kinh doanh.',
          style: TextStyle(color: Colors.red),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _selectedCategoryId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Danh mục *',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: _categories.map((category) {
          return DropdownMenuItem<String>(
            value: category['categoryId'],
            child: Text(category['categoryName'] ?? '', overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Vui lòng chọn danh mục.';
          }

          final isAllowed = _categories.any((category) => category['categoryId'] == value);

          if (!isAllowed) {
            return 'Danh mục không thuộc cửa hàng.';
          }

          return null;
        },
        onChanged: _isSaving
            ? null
            : (value) {
                setState(() {
                  _selectedCategoryId = value;
                });
              },
      ),
    );
  }

  Widget _buildBrandDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String?>(
        value: _selectedBrandId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Thương hiệu (không bắt buộc)',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('Không có thương hiệu')),
          ..._brands.map((doc) {
            return DropdownMenuItem<String?>(
              value: doc.id,
              child: Text(_brandName(doc), overflow: TextOverflow.ellipsis),
            );
          }),
        ],
        onChanged: _isSaving ? null : (value) => setState(() => _selectedBrandId = value),
      ),
    );
  }

  Widget _buildThumbnailPicker() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ảnh đại diện *', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          InkWell(
            onTap: _isSaving ? null : _pickThumbnail,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 190,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: _thumbnailFile != null
                  ? FutureBuilder<Uint8List>(
                      future: _thumbnailFile!.readAsBytes(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            snapshot.data!,
                            width: double.infinity,
                            height: 190,
                            fit: BoxFit.contain,
                          ),
                        );
                      },
                    )
                  : (_existingThumbnailUrl != null && _existingThumbnailUrl!.trim().isNotEmpty)
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        _existingThumbnailUrl!,
                        width: double.infinity,
                        height: 190,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const Center(child: Icon(Icons.broken_image_outlined)),
                      ),
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, size: 42),
                        SizedBox(height: 8),
                        Text('Chạm để chọn ảnh đại diện'),
                      ],
                    ),
            ),
          ),
          if (_thumbnailFile != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isSaving
                    ? null
                    : () {
                        setState(() {
                          _thumbnailFile = null;
                          _existingThumbnailUrl = null;
                        });
                      },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Bỏ ảnh đại diện'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGalleryPicker() {
    final totalImages = _existingGalleryUrls.length + _galleryFiles.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Ảnh bổ sung *', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            TextButton.icon(
              onPressed: _isSaving || totalImages >= 8 ? null : _pickGalleryImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Chọn ảnh'),
            ),
          ],
        ),
        Text(
          'Đã chọn $totalImages/8 ảnh bổ sung.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 10),
        if (totalImages == 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text('Chưa có ảnh bổ sung.', textAlign: TextAlign.center),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(totalImages, (index) {
              final isExisting = index < _existingGalleryUrls.length;

              return SizedBox(
                width: 100,
                height: 100,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: isExisting
                          ? Image.network(
                              _existingGalleryUrls[index],
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined),
                            )
                          : FutureBuilder<Uint8List>(
                              future: _galleryFiles[index - _existingGalleryUrls.length]
                                  .readAsBytes(),
                              builder: (context, snapshot) {
                                if (!snapshot.hasData) {
                                  return const Center(child: CircularProgressIndicator());
                                }

                                return Image.memory(snapshot.data!, fit: BoxFit.cover);
                              },
                            ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton(
                        tooltip: 'Xóa ảnh',
                        onPressed: _isSaving ? null : () => _removeGalleryImage(index),
                        icon: const Icon(Icons.cancel, color: Colors.red),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        iconTheme: IconThemeData(color: Colors.white),
        title: Text(
          widget.isEditing ? 'Chỉnh sửa sản phẩm' : 'Thêm sản phẩm',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: SafeArea(
        child: _isLoadingOptions
            ? const Center(child: CircularProgressIndicator())
            : _optionsError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 44),
                      const SizedBox(height: 12),
                      const Text(
                        'Không tải được danh mục và thương hiệu.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _optionsError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _loadOptions,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              )
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _sectionTitle(
                      'Thông tin cơ bản',
                      'Nhập tên và mô tả để khách hàng hiểu sản phẩm.',
                    ),
                    _textField(
                      label: 'Tên sản phẩm',
                      controller: _titleController,
                      hint: 'Ví dụ: Áo thun cotton',
                      required: true,
                      validator: _validateTitle,
                    ),
                    _textField(
                      label: 'Mô tả sản phẩm',
                      controller: _descriptionController,
                      hint: 'Chất liệu, công dụng, đặc điểm...',
                      maxLines: 5,
                    ),
                    _textField(
                      label: 'SKU',
                      controller: _skuController,
                      hint: 'Mã sản phẩm của cửa hàng',
                    ),
                    if (_productType == 'single') ...[
                      _sectionTitle('Giá bán và kho hàng', 'Giá khuyến mãi không bắt buộc.'),
                      _textField(
                        label: 'Giá bán (VNĐ)',
                        controller: _priceController,
                        hint: 'Ví dụ: 150000',
                        required: true,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: _validatePrice,
                      ),
                      _textField(
                        label: 'Giá khuyến mãi (VNĐ)',
                        controller: _salePriceController,
                        hint: 'Để trống nếu không giảm giá',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: _validateSalePrice,
                      ),
                      _textField(
                        label: 'Số lượng tồn kho',
                        controller: _stockController,
                        hint: 'Ví dụ: 100',
                        required: true,
                        keyboardType: TextInputType.number,
                        validator: _validateStock,
                      ),
                    ],
                    _sectionTitle(
                      'Phân loại sản phẩm',
                      'Chọn loại sản phẩm và thiết lập thuộc tính nếu có.',
                    ),
                    _buildProductTypeDropdown(),
                    _buildVariableFields(),
                    _buildCategoryDropdown(),
                    _buildBrandDropdown(),
                    _sectionTitle(
                      'Hình ảnh sản phẩm',
                      _productType == 'single'
                          ? 'Chọn ảnh đại diện và từ 1 đến 8 ảnh bổ sung.'
                          : 'Ảnh đại diện và ảnh của các tổ hợp sẽ được sử dụng làm thư viện ảnh sản phẩm.',
                    ),
                    _buildThumbnailPicker(),

                    if (_productType == 'single') _buildGalleryPicker(),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _submit,
                        child: _isSaving
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  SizedBox(width: 12),
                                  Text('Đang tải ảnh và lưu...'),
                                ],
                              )
                            : Text(widget.isEditing ? 'Lưu thay đổi' : 'Gửi sản phẩm để phê duyệt'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sản phẩm mới sẽ chờ Admin phê duyệt. '
                      'Seller không thể tự phê duyệt sản phẩm của mình.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    if (!widget.isEditing) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Sản phẩm mới sẽ chờ Admin phê duyệt. '
                        'Seller không thể tự phê duyệt sản phẩm của mình.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildProductTypeDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _productType,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Loại sản phẩm *',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
        items: const [
          DropdownMenuItem(value: 'single', child: Text('Sản phẩm đơn')),
          DropdownMenuItem(value: 'variable', child: Text('Sản phẩm có phân loại')),
        ],
        onChanged: (_isSaving || widget.isEditing)
            ? null
            : (value) {
                if (value == null || value == _productType) return;

                setState(() {
                  _productType = value;
                  _galleryFiles.clear();
                  _existingGalleryUrls.clear();
                  _clearVariations();
                });
              },
      ),
    );
  }

  void _addAttribute() {
    if (_isSaving || _attributes.length >= 3) return;
    setState(() {
      _attributes.add(_AttributeDraft());
      _variations.clear();
    });
  }

  void _removeAttribute(int index) {
    if (_isSaving || _attributes.length <= 1) return;
    setState(() {
      _attributes.removeAt(index).dispose();
      _clearVariations();
    });
  }

  void _clearVariations() {
    for (final variation in _variations) {
      variation.dispose();
    }
    _variations.clear();
  }

  List<String> _valuesFor(_AttributeDraft attribute) {
    final seen = <String>{};
    return attribute.valuesController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty && seen.add(value.toLowerCase()))
        .toList();
  }

  void _generateCombinationOptions() {
    final names = <String>{};
    for (final attribute in _attributes) {
      final name = attribute.nameController.text.trim();
      final values = _valuesFor(attribute);
      if (name.isEmpty || values.isEmpty) {
        _showError('Vui lòng nhập tên và giá trị cho tất cả thuộc tính.');
        return;
      }
      if (!names.add(name.toLowerCase())) {
        _showError('Tên thuộc tính không được trùng nhau.');
        return;
      }
    }

    final combinations = <Map<String, String>>[{}];
    for (final attribute in _attributes) {
      final name = attribute.nameController.text.trim();
      final values = _valuesFor(attribute);
      final next = <Map<String, String>>[];
      for (final combination in combinations) {
        for (final value in values) {
          next.add({...combination, name: value});
        }
      }
      combinations
        ..clear()
        ..addAll(next);
      if (combinations.length > 100) {
        _showError('Không thể tạo quá 100 tổ hợp cùng lúc. Hãy giảm số giá trị thuộc tính.');
        return;
      }
    }

    final oldByKey = <String, _VariationDraft>{};
    for (final variation in _variations) {
      oldByKey[_combinationKey(variation.attributeValues)] = variation;
    }

    final rebuilt = <_VariationDraft>[];

    for (final combo in combinations) {
      final key = _combinationKey(combo);
      final existingVariation = oldByKey.remove(key);

      rebuilt.add(existingVariation ?? _VariationDraft(combo, enabled: !widget.isEditing));
    }
    for (final removed in oldByKey.values) {
      removed.dispose();
    }

    setState(() {
      _variations
        ..clear()
        ..addAll(rebuilt);
    });
  }

  String _combinationKey(Map<String, String> values) {
    final keys = values.keys.toList()..sort();
    return keys.map((key) => '$key=${values[key]}').join('|');
  }

  Widget _buildVariationEditor(_VariationDraft variation, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: variation.enabled,
              title: Text(
                variation.attributeValues.entries.map((e) => '${e.key}: ${e.value}').join(' · '),
              ),
              subtitle: const Text('Bỏ chọn nếu cửa hàng không kinh doanh tổ hợp này'),
              onChanged: _isSaving
                  ? null
                  : (value) => setState(() => variation.enabled = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (variation.enabled) ...[
              _buildVariationImagePicker(variation),

              _textField(
                label: 'SKU tổ hợp (không bắt buộc)',
                controller: variation.skuController,
                hint: 'Mã riêng cho tổ hợp ${index + 1}',
              ),
              Row(
                children: [
                  Expanded(
                    child: _textField(
                      label: 'Giá gốc (VNĐ)',
                      controller: variation.priceController,
                      required: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) => _validateVariationPrice(value, 'Giá gốc'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _textField(
                      label: 'Giá khuyến mãi',
                      controller: variation.salePriceController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) =>
                          _validateVariationSalePrice(value, variation.priceController.text),
                    ),
                  ),
                ],
              ),
              _textField(
                label: 'Tồn kho tổ hợp',
                controller: variation.stockController,
                required: true,
                keyboardType: TextInputType.number,
                validator: _validateStock,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVariationImagePicker(_VariationDraft variation) {
    final imageFile = variation.imageFile;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ảnh riêng của tổ hợp *', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageFile != null
                    ? FutureBuilder<Uint8List>(
                        future: imageFile.readAsBytes(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(child: CircularProgressIndicator());
                          }

                          return Image.memory(
                            snapshot.data!,
                            fit: BoxFit.cover,
                            width: 100,
                            height: 100,
                          );
                        },
                      )
                    : variation.existingImageUrl.isNotEmpty
                    ? Image.network(
                        variation.existingImageUrl,
                        fit: BoxFit.cover,
                        width: 100,
                        height: 100,
                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined),
                      )
                    : Icon(Icons.image_outlined, size: 36, color: Colors.grey.shade500),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSaving ? null : () => _pickVariationImage(variation),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(
                        imageFile != null || variation.existingImageUrl.isNotEmpty
                            ? 'Đổi ảnh'
                            : 'Chọn ảnh',
                      ),
                    ),
                    if (imageFile != null || variation.existingImageUrl.isNotEmpty)
                      TextButton.icon(
                        onPressed: _isSaving ? null : () => _removeVariationImage(variation),
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        label: const Text('Xóa ảnh', style: TextStyle(color: Colors.red)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String? _validateVariationPrice(String? value, String label) {
    if (_productType != 'variable') return null;
    final price = double.tryParse((value ?? '').trim());
    if (price == null || !price.isFinite || price <= 0) return '$label phải lớn hơn 0.';
    return null;
  }

  String? _validateVariationSalePrice(String? value, String priceText) {
    if (_productType != 'variable' || value == null || value.trim().isEmpty) return null;
    final sale = double.tryParse(value.trim());
    final price = double.tryParse(priceText.trim());
    if (sale == null || !sale.isFinite || sale < 0) return 'Giá khuyến mãi không hợp lệ.';
    if (sale > 0 && price != null && sale >= price) return 'Giá khuyến mãi phải thấp hơn giá gốc.';
    return null;
  }

  Widget _buildVariableFields() {
    if (_productType != 'variable') return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Thuộc tính và tổ hợp kinh doanh',
          'Nhập các thuộc tính, sau đó tạo danh sách tổ hợp và chỉ giữ những tổ hợp cửa hàng thực sự bán.',
        ),
        ...List.generate(_attributes.length, (index) {
          final attribute = _attributes[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Thuộc tính ${index + 1}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_attributes.length > 1)
                        IconButton(
                          tooltip: 'Xóa thuộc tính',
                          onPressed: _isSaving ? null : () => _removeAttribute(index),
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                        ),
                    ],
                  ),
                  _textField(
                    label: 'Tên thuộc tính',
                    controller: attribute.nameController,
                    hint: index == 0 ? 'Ví dụ: Size' : 'Ví dụ: Color',
                    required: true,
                    validator: (value) {
                      if (_productType != 'variable') return null;
                      if (value == null || value.trim().isEmpty)
                        return 'Vui lòng nhập tên thuộc tính.';
                      return null;
                    },
                  ),
                  _textField(
                    label: 'Các giá trị',
                    controller: attribute.valuesController,
                    hint: 'Ví dụ: S, M, L hoặc Đỏ, Trắng, Đen',
                    required: true,
                    validator: (value) {
                      if (_productType != 'variable') return null;
                      if (_valuesFor(attribute).isEmpty) return 'Nhập ít nhất một giá trị.';
                      return null;
                    },
                  ),
                ],
              ),
            ),
          );
        }),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _isSaving || _attributes.length >= 3 ? null : _addAttribute,
            icon: const Icon(Icons.add),
            label: const Text('Thêm thuộc tính'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _isSaving ? null : _generateCombinationOptions,
            icon: const Icon(Icons.grid_view_outlined),
            label: const Text('Tạo / cập nhật danh sách tổ hợp'),
          ),
        ),
        if (_variations.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Đã tạo ${_variations.length} tổ hợp. Chỉ những tổ hợp được chọn mới được lưu.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 8),
          ...List.generate(
            _variations.length,
            (index) => _buildVariationEditor(_variations[index], index),
          ),
        ],
      ],
    );
  }

  void _initializeEditValues() {
    final product = widget.product;
    if (product == null) return;

    _titleController.text = product.title;
    _descriptionController.text = product.description;
    _skuController.text = product.sku;
    _priceController.text = product.price.toString();
    _salePriceController.text = product.salePrice > 0 ? product.salePrice.toString() : '';
    _stockController.text = product.stock.toString();

    _selectedCategoryId = _categories.any((category) => category['id'] == product.categoryId)
        ? product.categoryId
        : null;

    if (product.brand != null) {
      final brandDoc = _brands.firstWhereOrNull(
        (doc) =>
            doc.id == product.brand!.id || (doc.data()['Id'] ?? '').toString() == product.brand!.id,
      );

      _selectedBrandId = brandDoc?.id;
    }

    _existingThumbnailUrl = product.thumbnail;
    _existingGalleryUrls
      ..clear()
      ..addAll(product.images);

    _productType = product.productType;

    for (final attribute in _attributes) {
      attribute.dispose();
    }
    _attributes.clear();

    if (product.productAttributes.isEmpty) {
      _attributes.add(_AttributeDraft());
    } else {
      for (final item in product.productAttributes) {
        final draft = _AttributeDraft();
        draft.nameController.text = item.name;
        draft.valuesController.text = item.values.join(', ');
        _attributes.add(draft);
      }
    }

    _clearVariations();

    for (final item in product.productVariations) {
      final draft = _VariationDraft(
        item.attributeValues,
        id: item.id,
        existingImageUrl: item.image,
        sold: item.sold,
      );

      draft.skuController.text = item.sku;
      draft.priceController.text = item.price.toString();
      draft.salePriceController.text = item.salePrice > 0 ? item.salePrice.toString() : '';
      draft.stockController.text = item.stock.toString();

      _variations.add(draft);
    }
  }
}

class _AttributeDraft {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController valuesController = TextEditingController();

  void dispose() {
    nameController.dispose();
    valuesController.dispose();
  }
}

class _VariationDraft {
  _VariationDraft(
    Map<String, String> values, {
    this.id = '',
    this.existingImageUrl = '',
    this.sold = 0,
    this.enabled = true,
  }) : attributeValues = Map<String, String>.unmodifiable(values);

  final Map<String, String> attributeValues;

  final String id;
  final int sold;

  String existingImageUrl;

  bool enabled;
  XFile? imageFile;

  final TextEditingController skuController = TextEditingController();
  final TextEditingController priceController = TextEditingController();
  final TextEditingController salePriceController = TextEditingController();
  final TextEditingController stockController = TextEditingController();

  void dispose() {
    skuController.dispose();
    priceController.dispose();
    salePriceController.dispose();
    stockController.dispose();
  }
}
