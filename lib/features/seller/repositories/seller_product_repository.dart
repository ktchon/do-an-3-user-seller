import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/seller_product_model.dart';

class SellerProductRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  SellerProductRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _products => _firestore.collection('Products');

  // ---------------------------------------------------------------------------
  // SHOP OWNERSHIP
  // ---------------------------------------------------------------------------

  Future<void> _verifyShopOwnership(String shopId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập để quản lý sản phẩm.');
    }

    final normalizedShopId = shopId.trim();

    print('[SellerProduct] UID đăng nhập: ${user.uid}');
    print('[SellerProduct] shopId nhận được: "$shopId"');
    print('[SellerProduct] shopId sau trim: "$normalizedShopId"');
    print('[SellerProduct] shopId length: ${shopId.length}');

    if (normalizedShopId.isEmpty) {
      throw ArgumentError('ID cửa hàng không hợp lệ.');
    }

    final shopRef = _firestore.collection('Shops').doc(normalizedShopId);

    print('[SellerProduct] Đang đọc document: ${shopRef.path}');

    final shopSnapshot = await shopRef.get();

    print('[SellerProduct] Document exists: ${shopSnapshot.exists}');
    print('[SellerProduct] Document ID: ${shopSnapshot.id}');

    if (!shopSnapshot.exists) {
      // Đối chiếu bằng UID để phát hiện shopId được truyền sai.
      final ownedShops = await _firestore
          .collection('Shops')
          .where('ownerId', isEqualTo: user.uid)
          .get();

      print(
        '[SellerProduct] Shop IDs theo ownerId: '
        '${ownedShops.docs.map((doc) => doc.id).toList()}',
      );

      throw StateError('Không tìm thấy cửa hàng "$normalizedShopId" trong collection Shops.');
    }

    final shopData = shopSnapshot.data();

    if (shopData == null || shopData['ownerId'] != user.uid) {
      throw StateError('Bạn không có quyền quản lý cửa hàng này.');
    }

    if (shopData['status'] != 'ACTIVE') {
      throw StateError('Cửa hàng hiện không hoạt động.');
    }

    print('[SellerProduct] Xác minh cửa hàng thành công.');
  }

  // ---------------------------------------------------------------------------
  // READ
  // ---------------------------------------------------------------------------

  Stream<List<SellerProductModel>> getProductsStream(String shopId) {
    return _products.where('shopId', isEqualTo: shopId).snapshots().map((snapshot) {
      final products = snapshot.docs
          .map((doc) => SellerProductModel.fromMap(doc.data(), id: doc.id))
          .toList();

      products.sort((a, b) {
        final aDate = a.createdAt;
        final bDate = b.createdAt;

        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return 1;
        if (bDate == null) return -1;

        return bDate.compareTo(aDate);
      });

      return products;
    });
  }

  // ---------------------------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------------------------

  void _validateProduct(SellerProductModel product) {
    // ------------------------------------------------------------
    // 1. VALIDATE BASIC INFORMATION
    // ------------------------------------------------------------

    if (product.id.trim().isEmpty) {
      throw ArgumentError('ID sản phẩm không hợp lệ.');
    }

    if (product.title.trim().isEmpty) {
      throw ArgumentError('Tên sản phẩm không được để trống.');
    }

    // SKU không bắt buộc theo giao diện SellerProductFormScreen.
    // Vì vậy không từ chối sản phẩm khi SKU rỗng.

    if (product.categoryId.trim().isEmpty) {
      throw ArgumentError('Vui lòng chọn danh mục sản phẩm.');
    }

    if (product.thumbnail.trim().isEmpty) {
      throw ArgumentError('Vui lòng chọn ảnh đại diện sản phẩm.');
    }

    // Thương hiệu không bắt buộc, nhưng nếu đã chọn thì ID phải hợp lệ.
    if (product.brand != null && product.brand!.id.trim().isEmpty) {
      throw ArgumentError('Thương hiệu chưa có ID hợp lệ. Vui lòng chọn lại thương hiệu.');
    }

    // ------------------------------------------------------------
    // 2. VALIDATE SINGLE PRODUCT
    // ------------------------------------------------------------

    if (product.productType == 'single') {
      if (product.images.isEmpty) {
        throw ArgumentError('Sản phẩm đơn cần ít nhất một ảnh bổ sung.');
      }

      if (product.images.length > 8) {
        throw ArgumentError('Sản phẩm đơn chỉ được có tối đa 8 ảnh bổ sung.');
      }

      _validatePrice(product.price, product.salePrice, 'sản phẩm');

      if (product.stock < 0) {
        throw ArgumentError('Tồn kho không được âm.');
      }

      return;
    }

    // ------------------------------------------------------------
    // 3. VALIDATE PRODUCT TYPE
    // ------------------------------------------------------------

    if (product.productType != 'variable') {
      throw ArgumentError('Loại sản phẩm không hợp lệ.');
    }

    // ------------------------------------------------------------
    // 4. VALIDATE VARIABLE PRODUCT ATTRIBUTES
    // ------------------------------------------------------------

    if (product.productAttributes.isEmpty) {
      throw ArgumentError('Sản phẩm phân loại phải có ít nhất một thuộc tính.');
    }

    if (product.productVariations.isEmpty) {
      throw ArgumentError('Vui lòng chọn ít nhất một tổ hợp đang kinh doanh.');
    }

    final attributeNames = <String>{};

    for (final attribute in product.productAttributes) {
      final name = attribute.name.trim();

      if (name.isEmpty || attribute.values.isEmpty) {
        throw ArgumentError('Tên thuộc tính và danh sách giá trị không được để trống.');
      }

      if (!attributeNames.add(name.toLowerCase())) {
        throw ArgumentError('Tên thuộc tính "$name" bị trùng.');
      }

      final values = <String>{};

      for (final value in attribute.values) {
        final normalizedValue = value.trim().toLowerCase();

        if (normalizedValue.isEmpty || !values.add(normalizedValue)) {
          throw ArgumentError('Giá trị thuộc tính của "$name" bị trống hoặc trùng.');
        }
      }
    }

    // ------------------------------------------------------------
    // 5. VALIDATE VARIABLE COMBINATIONS
    // ------------------------------------------------------------

    final combinationKeys = <String>{};

    for (final variation in product.productVariations) {
      // Mỗi tổ hợp phải có đủ giá trị thuộc tính.
      if (variation.attributeValues.length != product.productAttributes.length) {
        throw ArgumentError('Mỗi tổ hợp phải chọn đúng một giá trị cho tất cả thuộc tính.');
      }

      // Kiểm tra giá trị của từng thuộc tính.
      for (final attribute in product.productAttributes) {
        final selectedValue = variation.attributeValues[attribute.name];

        if (selectedValue == null || !attribute.values.contains(selectedValue)) {
          throw ArgumentError('Giá trị tổ hợp không hợp lệ cho "${attribute.name}".');
        }
      }

      // Kiểm tra tổ hợp trùng lặp.
      final keys = variation.attributeValues.keys.toList()..sort();

      final combinationKey = keys.map((key) => '$key=${variation.attributeValues[key]}').join('|');

      if (!combinationKeys.add(combinationKey)) {
        throw ArgumentError('Tổ hợp bị trùng: $combinationKey.');
      }

      // Kiểm tra giá và giá khuyến mãi.
      _validatePrice(
        variation.price,
        variation.salePrice,
        'tổ hợp ${variation.attributeValues.values.join(' / ')}',
      );

      // Kiểm tra tồn kho.
      if (variation.stock < 0) {
        throw ArgumentError('Tồn kho từng tổ hợp không được âm.');
      }
    }

    // Lưu ý:
    // Variable không bắt buộc product.images phải có dữ liệu.
    // Images được tạo từ ảnh của các tổ hợp ở SellerProductFormScreen.
  }

  void _validatePrice(double price, double salePrice, String label) {
    if (!price.isFinite || price <= 0) throw ArgumentError('Giá của $label phải lớn hơn 0.');
    if (!salePrice.isFinite || salePrice < 0)
      throw ArgumentError('Giá khuyến mãi của $label không hợp lệ.');
    if (salePrice > 0 && salePrice >= price) {
      throw ArgumentError('Giá khuyến mãi của $label phải nhỏ hơn giá gốc.');
    }
  }

  Future<String> createProduct(SellerProductModel product) async {
    await _verifyShopOwnership(product.shopId);
    _validateProduct(product);

    // Dùng chính ID đã được form tạo để upload ảnh.
    final productRef = _products.doc(product.id);

    // Tránh vô tình ghi đè sản phẩm nếu ID đã tồn tại.
    final existingProduct = await productRef.get();
    if (existingProduct.exists) {
      throw StateError('ID sản phẩm đã tồn tại. Vui lòng thử lại.');
    }

    final normalizedProduct = product.productType == 'variable'
        ? SellerProductModel(
            id: product.id,
            shopId: product.shopId,
            title: product.title,
            searchName: product.searchName,
            description: product.description,
            sku: product.sku,
            price: product.productVariations.map((v) => v.price).reduce((a, b) => a < b ? a : b),
            salePrice: product.productVariations
                .map((v) => v.salePrice > 0 ? v.salePrice : v.price)
                .reduce((a, b) => a < b ? a : b),
            stock: product.productVariations.fold<int>(0, (sum, v) => sum + v.stock),
            sold: product.productVariations.fold<int>(0, (sum, v) => sum + v.sold),
            thumbnail: product.thumbnail,
            images: product.images,
            categoryId: product.categoryId,
            brand: product.brand,
            productType: product.productType,
            productAttributes: product.productAttributes,
            productVariations: product.productVariations,
            complementaryProductIds: product.complementaryProductIds,
            isFeatured: product.isFeatured,
            approvalStatus: product.approvalStatus,
            isActive: product.isActive,
            rejectionReason: product.rejectionReason,
          )
        : product;

    final data = <String, dynamic>{
      ...normalizedProduct.toMap(),

      // Metadata dành riêng cho Seller/Admin.
      'shopId': product.shopId,
      'approvalStatus': 'PENDING',
      'isActive': true,
      'rejectionReason': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'date': FieldValue.serverTimestamp(),
    };

    await productRef.set(data);

    return productRef.id;
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  Future<void> updateProduct({
    required String productId,
    required String shopId,
    required Map<String, dynamic> data,
  }) async {
    await _verifyShopOwnership(shopId);

    const allowedFields = <String>{
      'title',
      'searchName',
      'description',
      'sku',
      'price',
      'salePrice',
      'stock',
      'thumbnail',
      'images',
      'categoryId',
      'brand',
      'productType',
      'productAttributes',
      'productVariations',
      'complementaryProductIds',
      'Title',
      'SearchName',
      'Description',
      'SKU',
      'Price',
      'SalePrice',
      'Stock',
      'Thumbnail',
      'Images',
      'CategoryId',
      'Brand',
      'ProductType',
      'ProductAttributes',
      'ProductVariations',
    };

    if (data.isEmpty) {
      throw ArgumentError('Không có dữ liệu cần cập nhật.');
    }

    final invalidFields = data.keys.where((key) => !allowedFields.contains(key)).toList();

    if (invalidFields.isNotEmpty) {
      throw ArgumentError('Không được cập nhật các trường: ${invalidFields.join(', ')}');
    }

    final productRef = _products.doc(productId);
    final snapshot = await productRef.get();

    if (!snapshot.exists) {
      throw StateError('Sản phẩm không tồn tại.');
    }

    final productData = snapshot.data();

    if (productData == null || productData['shopId'] != shopId) {
      throw StateError('Sản phẩm không thuộc cửa hàng của bạn.');
    }

    const fieldMap = <String, String>{
      'title': 'Title',
      'searchName': 'SearchName',
      'description': 'Description',
      'sku': 'SKU',
      'price': 'Price',
      'salePrice': 'SalePrice',
      'stock': 'Stock',
      'thumbnail': 'Thumbnail',
      'images': 'Images',
      'categoryId': 'CategoryId',
      'brand': 'Brand',
      'productType': 'ProductType',
      'productAttributes': 'ProductAttributes',
      'productVariations': 'ProductVariations',
    };
    final normalizedData = <String, dynamic>{};
    data.forEach((key, value) {
      final targetKey = fieldMap[key] ?? key;
      if (key == 'productType' || key == 'ProductType') {
        final type = value.toString();
        normalizedData['ProductType'] = type.startsWith('ProductType.')
            ? type
            : 'ProductType.$type';
      } else {
        normalizedData[targetKey] = value;
      }
    });
    final mergedData = <String, dynamic>{...productData, ...normalizedData};
    _validateProduct(SellerProductModel.fromMap(mergedData, id: productId));
    await productRef.update({...normalizedData, 'updatedAt': FieldValue.serverTimestamp()});
  }

  // ---------------------------------------------------------------------------
  // ACTIVATE / DEACTIVATE
  // ---------------------------------------------------------------------------

  Future<void> setProductActive({
    required String productId,
    required String shopId,
    required bool isActive,
  }) async {
    await _verifyShopOwnership(shopId);

    final productRef = _products.doc(productId);
    final snapshot = await productRef.get();

    if (!snapshot.exists) {
      throw StateError('Sản phẩm không tồn tại.');
    }

    final productData = snapshot.data();

    if (productData == null || productData['shopId'] != shopId) {
      throw StateError('Sản phẩm không thuộc cửa hàng của bạn.');
    }

    if (productData['approvalStatus'] != 'APPROVED') {
      throw StateError('Chỉ sản phẩm đã được Admin duyệt mới có thể kích hoạt bán.');
    }

    await productRef.update({'isActive': isActive, 'updatedAt': FieldValue.serverTimestamp()});
  }
}
