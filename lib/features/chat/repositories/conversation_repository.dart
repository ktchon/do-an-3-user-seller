import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:shop_app/features/chat/models/conversation_model.dart';

class ConversationRepository {
  ConversationRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection(ConversationModel.collectionName);

  /// Tạo ID ổn định cho một cặp Customer - Shop.
  ///
  /// Cùng customerId và shopId luôn cho cùng một conversationId.
  /// JSON tuple giúp phân biệt chính xác hai thành phần.
  String buildConversationId({required String customerId, required String shopId}) {
    final encoded = base64Url.encode(utf8.encode(jsonEncode([customerId, shopId])));

    return encoded.replaceAll('=', '');
  }

  /// Tìm hoặc tạo Conversation từ một sản phẩm.
  ///
  /// Mỗi cặp Customer - Shop chỉ có một Conversation.
  /// Khi mở sản phẩm khác của cùng Shop:
  /// - Giữ nguyên initialProductId.
  /// - Cập nhật activeProductId.
  Future<ConversationModel> getOrCreateConversation({required String productId}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập để sử dụng chức năng Chat.');
    }

    final customerId = user.uid;
    final normalizedProductId = productId.trim();

    if (normalizedProductId.isEmpty) {
      throw ArgumentError('productId không được để trống.');
    }

    final productRef = _firestore.collection('Products').doc(normalizedProductId);

    final productSnapshot = await productRef.get();

    if (!productSnapshot.exists) {
      throw StateError('Không tìm thấy sản phẩm.');
    }

    final productData = productSnapshot.data();

    if (productData == null) {
      throw StateError('Dữ liệu sản phẩm không hợp lệ.');
    }

    final shopId = (productData['shopId'] ?? '').toString().trim();

    if (shopId.isEmpty) {
      throw StateError('Sản phẩm này chưa được liên kết với cửa hàng.');
    }

    // Kiểm tra sản phẩm có được phép hiển thị cho Customer không.
    _validateProduct(productData);

    final shopRef = _firestore.collection('Shops').doc(shopId);

    final conversationId = buildConversationId(customerId: customerId, shopId: shopId);

    final conversationRef = _conversations.doc(conversationId);

    return _firestore.runTransaction<ConversationModel>((transaction) async {
      // Đọc tất cả document trước khi ghi.
      final shopSnapshot = await transaction.get(shopRef);
      final conversationSnapshot = await transaction.get(conversationRef);

      if (!shopSnapshot.exists) {
        throw StateError('Không tìm thấy cửa hàng.');
      }

      final shopData = shopSnapshot.data();

      if (shopData == null) {
        throw StateError('Dữ liệu cửa hàng không hợp lệ.');
      }

      final sellerId = (shopData['ownerId'] ?? '').toString().trim();

      final shopStatus = (shopData['status'] ?? '').toString().trim().toUpperCase();

      if (sellerId.isEmpty) {
        throw StateError('Cửa hàng chưa có ownerId hợp lệ.');
      }

      if (sellerId == customerId) {
        throw StateError('Bạn không thể tự tạo cuộc trò chuyện với cửa hàng của mình.');
      }

      if (shopStatus != 'ACTIVE') {
        throw StateError('Cửa hàng hiện không hoạt động.');
      }

      // Conversation đã tồn tại: cập nhật sản phẩm đang trao đổi.
      if (conversationSnapshot.exists) {
        final existing = conversationSnapshot.data();

        if (existing == null) {
          throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
        }

        // Kiểm tra tính nhất quán của ID và dữ liệu.
        if (existing['customerId'] != customerId || existing['shopId'] != shopId) {
          throw StateError('Dữ liệu Conversation không nhất quán.');
        }

        final currentActiveProductId =
            (existing['activeProductId'] ?? existing['initialProductId'] ?? '').toString();

        final hiddenFor = existing['hiddenFor'];

        if (hiddenFor is Iterable && hiddenFor.contains(customerId)) {
          transaction.update(conversationRef, {
            'hiddenFor': FieldValue.arrayRemove([customerId]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Chỉ cập nhật khi sản phẩm thực sự thay đổi.
        if (currentActiveProductId != normalizedProductId) {
          transaction.update(conversationRef, {
            'activeProductId': normalizedProductId,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Trả về model phản ánh activeProductId mới ngay lập tức.
        return ConversationModel.fromMap(conversationId, {
          ...existing,
          'activeProductId': normalizedProductId,
        });
      }

      // Chưa tồn tại: tạo Conversation mới.
      final now = FieldValue.serverTimestamp();

      final data = <String, dynamic>{
        'customerId': customerId,
        'shopId': shopId,
        'sellerId': sellerId,

        // Sản phẩm đầu tiên tạo cuộc trò chuyện.
        'initialProductId': normalizedProductId,

        // Sản phẩm hiện tại ban đầu chính là sản phẩm đầu tiên.
        'activeProductId': normalizedProductId,

        'lastMessage': '',
        'lastMessageType': '',
        'lastSenderType': '',
        'lastMessageAt': null,
        'customerUnreadCount': 0,
        'sellerUnreadCount': 0,
        'status': ConversationModel.statusActive,
        'aiStatus': ConversationModel.aiActive,
        'createdAt': now,
        'updatedAt': now,
      };

      transaction.set(conversationRef, data);

      return ConversationModel(
        id: conversationId,
        customerId: customerId,
        shopId: shopId,
        sellerId: sellerId,
        initialProductId: normalizedProductId,
        activeProductId: normalizedProductId,
        status: ConversationModel.statusActive,
        aiStatus: ConversationModel.aiActive,
      );
    });
  }

  /// Tìm hoặc tạo Conversation trực tiếp từ Shop.
  /// Dùng khi Customer nhấn Chat tại màn hình cửa hàng,
  /// không cần phải chọn một sản phẩm trước.
  Future<ConversationModel> getOrCreateConversationByShop({required String shopId}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập để sử dụng chức năng Chat.');
    }

    final customerId = user.uid;
    final normalizedShopId = shopId.trim();

    if (normalizedShopId.isEmpty) {
      throw ArgumentError('shopId không được để trống.');
    }

    final shopRef = _firestore.collection('Shops').doc(normalizedShopId);

    final conversationId = buildConversationId(customerId: customerId, shopId: normalizedShopId);

    final conversationRef = _conversations.doc(conversationId);

    return _firestore.runTransaction<ConversationModel>((transaction) async {
      // Đọc dữ liệu trước khi ghi.
      final shopSnapshot = await transaction.get(shopRef);
      final conversationSnapshot = await transaction.get(conversationRef);

      if (!shopSnapshot.exists) {
        throw StateError('Không tìm thấy cửa hàng.');
      }

      final shopData = shopSnapshot.data();

      if (shopData == null) {
        throw StateError('Dữ liệu cửa hàng không hợp lệ.');
      }

      final sellerId = (shopData['ownerId'] ?? '').toString().trim();
      final shopStatus = (shopData['status'] ?? '').toString().trim().toUpperCase();

      if (sellerId.isEmpty) {
        throw StateError('Cửa hàng chưa có ownerId hợp lệ.');
      }

      if (sellerId == customerId) {
        throw StateError('Bạn không thể tự tạo cuộc trò chuyện với cửa hàng của mình.');
      }

      if (shopStatus != 'ACTIVE') {
        throw StateError('Cửa hàng hiện không hoạt động.');
      }

      if (conversationSnapshot.exists) {
        final existing = conversationSnapshot.data();

        if (existing == null) {
          throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
        }

        if (existing['customerId'] != customerId ||
            existing['shopId'] != normalizedShopId ||
            existing['sellerId'] != sellerId) {
          throw StateError('Dữ liệu Conversation không nhất quán.');
        }

        final hiddenFor = existing['hiddenFor'];

        if (hiddenFor is Iterable && hiddenFor.contains(customerId)) {
          transaction.update(conversationRef, {
            'hiddenFor': FieldValue.arrayRemove([customerId]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        return ConversationModel.fromMap(conversationId, existing);
      }

      final now = FieldValue.serverTimestamp();

      final data = <String, dynamic>{
        'customerId': customerId,
        'shopId': normalizedShopId,
        'sellerId': sellerId,

        // Không có sản phẩm khởi tạo trong cuộc trò chuyện.
        'initialProductId': '',
        'activeProductId': '',

        'lastMessage': '',
        'lastMessageType': '',
        'lastSenderType': '',
        'lastMessageAt': null,
        'customerUnreadCount': 0,
        'sellerUnreadCount': 0,
        'status': ConversationModel.statusActive,
        'aiStatus': ConversationModel.aiActive,
        'createdAt': now,
        'updatedAt': now,
      };

      transaction.set(conversationRef, data);

      return ConversationModel(
        id: conversationId,
        customerId: customerId,
        shopId: normalizedShopId,
        sellerId: sellerId,
        initialProductId: '',
        activeProductId: '',
        status: ConversationModel.statusActive,
        aiStatus: ConversationModel.aiActive,
      );
    });
  }

  Stream<List<ConversationModel>> watchCustomerConversations() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập.');
    }

    return _conversations
        .where('customerId', isEqualTo: user.uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .where((doc) {
                final hiddenFor = doc.data()['hiddenFor'];
                if (hiddenFor is! Iterable) return true;

                return !hiddenFor.map((item) => item.toString()).contains(user.uid);
              })
              .map(ConversationModel.fromSnapshot)
              .toList();
        });
  }

  Stream<List<ConversationModel>> watchSellerConversations() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập.');
    }

    return _conversations
        .where('sellerId', isEqualTo: user.uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .where((doc) {
                final hiddenFor = doc.data()['hiddenFor'];
                if (hiddenFor is! Iterable) return true;

                return !hiddenFor.map((item) => item.toString()).contains(user.uid);
              })
              .map(ConversationModel.fromSnapshot)
              .toList();
        });
  }

  Future<void> hideConversationForCurrentUser(String conversationId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập.');
    }

    final normalizedId = conversationId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError('conversationId không hợp lệ.');
    }

    final conversationRef = _conversations.doc(normalizedId);
    final snapshot = await conversationRef.get();

    if (!snapshot.exists) {
      throw StateError('Cuộc trò chuyện không tồn tại.');
    }

    final data = snapshot.data();

    if (data == null) {
      throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
    }

    final isCustomer = data['customerId'] == user.uid;
    final isSeller = data['sellerId'] == user.uid;

    if (!isCustomer && !isSeller) {
      throw StateError('Bạn không có quyền ẩn cuộc trò chuyện này.');
    }

    await conversationRef.update({
      'hiddenFor': FieldValue.arrayUnion([user.uid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Lấy một Conversation theo ID.
  Future<ConversationModel?> getConversation(String conversationId) async {
    final snapshot = await _conversations.doc(conversationId).get();

    if (!snapshot.exists) return null;

    return ConversationModel.fromSnapshot(snapshot);
  }

  /// Lắng nghe một Conversation cụ thể.
  Stream<ConversationModel?> watchConversation(String conversationId) {
    return _conversations.doc(conversationId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;

      return ConversationModel.fromSnapshot(snapshot);
    });
  }

  void _validateProduct(Map<String, dynamic> data) {
    final approvalStatus = (data['approvalStatus'] ?? '').toString().trim().toUpperCase();

    final isActive = data['isActive'];

    if (approvalStatus.isNotEmpty && approvalStatus != 'APPROVED') {
      throw StateError('Sản phẩm chưa được duyệt hoặc không còn khả dụng.');
    }

    if (isActive == false) {
      throw StateError('Sản phẩm hiện không còn hoạt động.');
    }
  }
}
