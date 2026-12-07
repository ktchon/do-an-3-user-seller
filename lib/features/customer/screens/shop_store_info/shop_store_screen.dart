import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/widgets/chips/choice_chip_atribute.dart';
import 'package:shop_app/common/widgets/products/product_card_vartical.dart';
import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/chat/screens/chat_conversation_screen.dart';
import 'package:shop_app/features/customer/controllers/shop_info/shop_information_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/shop_info/customer_shop_model.dart';
import 'package:shop_app/data/follow/repositories/shop_follow_repository.dart';
import 'package:shop_app/utils/constants/colors.dart';

enum ShopProductSort { all, bestSelling, newest, priceLowToHigh, priceHighToLow }

class ShopStoreScreen extends StatefulWidget {
  const ShopStoreScreen({super.key, required this.shopId});

  final String shopId;

  @override
  State<ShopStoreScreen> createState() => _ShopStoreScreenState();
}

class _ShopStoreScreenState extends State<ShopStoreScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late final ShopInformationController _shopInformationController;
  late final ShopFollowRepository _followRepository = ShopFollowRepository();

  Map<String, dynamic>? _shop;
  List<ProductModel> _products = [];

  bool _isLoading = true;
  bool _isFollowProcessing = false;
  bool _isChatOpening = false;

  String? _error;

  ShopProductSort _selectedSort = ShopProductSort.all;

  String get _customerId => _auth.currentUser?.uid ?? '';

  DocumentReference<Map<String, dynamic>> get _shopRef =>
      _firestore.collection('Shops').doc(widget.shopId);

  @override
  void initState() {
    super.initState();

    _shopInformationController = Get.isRegistered<ShopInformationController>(tag: widget.shopId)
        ? Get.find<ShopInformationController>(tag: widget.shopId)
        : Get.put(ShopInformationController(shopId: widget.shopId), tag: widget.shopId);

    _loadShop();
  }

  Future<void> _loadShop() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final shopSnapshot = await _shopRef.get();

      if (!shopSnapshot.exists || shopSnapshot.data() == null) {
        throw StateError('Không tìm thấy cửa hàng.');
      }

      final shopData = shopSnapshot.data()!;
      final status = (shopData['status'] ?? '').toString().trim().toUpperCase();

      if (status != 'ACTIVE') {
        throw StateError('Cửa hàng hiện không hoạt động.');
      }

      // Tải sản phẩm thuộc Shop.
      final productSnapshot = await _firestore
          .collection('Products')
          .where('shopId', isEqualTo: widget.shopId)
          .get();

      final products = productSnapshot.docs
          .where((doc) {
            final data = doc.data();

            final approvalStatus = (data['approvalStatus'] ?? '').toString().trim().toUpperCase();

            final isActive = data['isActive'];

            // Tương thích sản phẩm cũ chưa có approvalStatus.
            if (approvalStatus.isNotEmpty && approvalStatus != 'APPROVED') {
              return false;
            }

            if (isActive == false) return false;

            return true;
          })
          .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
          .toList();

      if (!mounted) return;

      setState(() {
        _shop = shopData;
        _products = products;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFollow(bool isFollowing) async {
    if (_customerId.isEmpty) {
      Get.snackbar('Thông báo', 'Vui lòng đăng nhập để theo dõi cửa hàng.');
      return;
    }

    if (_isFollowProcessing) return;

    setState(() => _isFollowProcessing = true);

    try {
      if (isFollowing) {
        await _followRepository.unfollowShop(widget.shopId);
      } else {
        await _followRepository.followShop(shopId: widget.shopId, customerId: _customerId);
      }
    } catch (error, stackTrace) {
      debugPrint('Shop Follow Error: $error');
      debugPrintStack(stackTrace: stackTrace);

      Get.snackbar('Không thể thực hiện', error.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isFollowProcessing = false);
      }
    }
  }

  Future<void> _openChat() async {
    if (_isChatOpening) return;

    if (_customerId.isEmpty) {
      Get.snackbar('Thông báo', 'Vui lòng đăng nhập để nhắn tin với Shop.');
      return;
    }

    setState(() => _isChatOpening = true);

    try {
      final controller = Get.isRegistered<ChatController>()
          ? Get.find<ChatController>()
          : Get.put(ChatController());

      final conversation = await controller.openConversationByShop(shopId: widget.shopId);

      if (!mounted) return;

      if (conversation == null) {
        Get.snackbar(
          'Không thể mở tin nhắn',
          controller.conversationError.value.isNotEmpty
              ? controller.conversationError.value
              : 'Vui lòng thử lại sau.',
        );
        return;
      }

      Get.to(() => ChatConversationScreen(conversationId: conversation.id, isSeller: false));
    } finally {
      if (mounted) {
        setState(() => _isChatOpening = false);
      }
    }
  }

  num _effectivePrice(ProductModel product) {
    final isVariable =
        product.productType.trim().toLowerCase().replaceFirst('producttype.', '') == 'variable';

    if (isVariable && (product.productVariations ?? []).isNotEmpty) {
      final prices = product.productVariations!.map((variation) {
        return variation.salePrice > 0 && variation.salePrice < variation.price
            ? variation.salePrice
            : variation.price;
      });

      return prices.reduce((a, b) => a < b ? a : b);
    }

    return product.salePrice > 0 && product.salePrice < product.price
        ? product.salePrice
        : product.price;
  }

  List<ProductModel> get _sortedProducts {
    final result = List<ProductModel>.from(_products);

    switch (_selectedSort) {
      case ShopProductSort.all:
        break;

      case ShopProductSort.bestSelling:
        result.sort((a, b) => b.sold.compareTo(a.sold));
        break;

      case ShopProductSort.newest:
        result.sort((a, b) {
          final dateA = a.createdAt ?? a.date;
          final dateB = b.createdAt ?? b.date;

          if (dateA == null && dateB == null) return 0;
          if (dateA == null) return 1;
          if (dateB == null) return -1;

          return dateB.compareTo(dateA);
        });
        break;

      case ShopProductSort.priceLowToHigh:
        result.sort((a, b) => _effectivePrice(a).compareTo(_effectivePrice(b)));
        break;

      case ShopProductSort.priceHighToLow:
        result.sort((a, b) => _effectivePrice(b).compareTo(_effectivePrice(a)));
        break;
    }

    return result;
  }

  String _sortLabel(ShopProductSort sort) {
    switch (sort) {
      case ShopProductSort.all:
        return 'Tất cả';
      case ShopProductSort.bestSelling:
        return 'Bán chạy';
      case ShopProductSort.newest:
        return 'Mới nhất';
      case ShopProductSort.priceLowToHigh:
        return 'Giá thấp';
      case ShopProductSort.priceHighToLow:
        return 'Giá cao';
    }
  }

  String _addressText(dynamic address) {
    if (address is String) return address;

    if (address is Map) {
      final parts =
          [
                address['Street'] ?? address['street'],
                address['State'] ?? address['state'],
                address['City'] ?? address['city'],
                address['Country'] ?? address['country'],
              ]
              .where((item) => item != null && item.toString().trim().isNotEmpty)
              .map((item) => item.toString().trim())
              .toList();

      return parts.join(', ');
    }

    return '';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_error != null || _shop == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cửa hàng')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.store_outlined, size: 52),
                const SizedBox(height: 12),
                Text(_error ?? 'Không thể tải cửa hàng.'),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: _loadShop, child: const Text('Thử lại')),
              ],
            ),
          ),
        ),
      );
    }

    final shop = _shop!;
    final shopName = (shop['name'] ?? 'Cửa hàng').toString();
    final logo = (shop['logo'] ?? '').toString();
    final cover = (shop['coverImage'] ?? '').toString();
    final address = _addressText(shop['address']);

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: TColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          shopName,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadShop,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cover.
                  SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: cover.isNotEmpty
                        ? Image.network(
                            cover,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _coverPlaceholder(),
                          )
                        : _coverPlaceholder(),
                  ),

                  // Shop information.
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 34,
                              backgroundColor: Colors.grey.shade200,
                              backgroundImage: logo.isNotEmpty ? NetworkImage(logo) : null,
                              child: logo.isEmpty ? const Icon(Icons.store, size: 32) : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shopName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 5),
                                  _buildFollowerCount(),
                                  const SizedBox(height: 5),
                                  _buildSellerActivity((shop['ownerId'] ?? '').toString()),
                                ],
                              ),
                            ),
                          ],
                        ),

                        if (address.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on_outlined, size: 18),
                              const SizedBox(width: 6),
                              Expanded(child: Text(address)),
                            ],
                          ),
                        ],

                        if ((shop['description'] ?? '').toString().trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(shop['description'].toString()),
                        ],

                        const SizedBox(height: 16),

                        _buildShopStatistics(),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: _buildFollowButton()),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(width: 0, color: TColors.accent),

                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  minimumSize: const Size(
                                    0,
                                    50,
                                  ), // Cho phép nút thấp hơn mặc định (thường là 40-48px)
                                  tapTargetSize: MaterialTapTargetSize
                                      .shrinkWrap, // Giảm vùng chạm thừa quanh nút
                                  visualDensity:
                                      VisualDensity.compact, // Thu gọn khoảng cách mặc định
                                  iconSize: 16,
                                  textStyle: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                onPressed: _isChatOpening ? null : _openChat,
                                icon: const Icon(Icons.chat_outlined),
                                label: Text(_isChatOpening ? 'Đang mở...' : 'Chat ngay'),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),
                        const Divider(),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Sản phẩm của Shop',
                              style: Theme.of(
                                context,
                              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Sorting.
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: ShopProductSort.values.map((sort) {
                              final selected = _selectedSort == sort;

                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChipAttribute(
                                  selected: selected,
                                  onSelected: (_) {
                                    setState(() => _selectedSort = sort);
                                  },
                                  text: _sortLabel(sort),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_sortedProducts.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Shop chưa có sản phẩm đang kinh doanh.')),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => ProductCardVartical(product: _sortedProducts[index]),
                    childCount: _sortedProducts.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.55,
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _buildSellerActivity(String ownerId) {
    if (ownerId.trim().isEmpty) {
      return const Text(
        'Chưa cập nhật trạng thái',
        style: TextStyle(fontSize: 12, color: Colors.grey),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _firestore.collection('Users').doc(ownerId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Không thể tải trạng thái hoạt động',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Text(
            'Chưa cập nhật trạng thái',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          );
        }

        final userData = snapshot.data!.data() ?? {};
        final lastActiveAt = CustomerShopModel.parseDate(userData['lastActiveAt']);

        final seller = CustomerShopModel.fromMap(
          widget.shopId,
          _shop ?? {},
          lastActiveAt: lastActiveAt,
        );

        return Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: seller.isOnline ? Colors.green : Colors.grey,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                seller.activityLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: seller.isOnline ? Colors.green.shade700 : Colors.grey.shade600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildShopStatistics() {
    return Obx(() {
      final statistics = _shopInformationController.statistics.value;

      if (statistics == null) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator(),
        );
      }

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: _buildStatisticItem(
                value: statistics.formattedRating,
                label: 'Điểm đánh giá',
                icon: Icons.star_rounded,
                iconColor: Colors.amber,
              ),
            ),
            _buildStatisticDivider(),
            Expanded(
              child: _buildStatisticItem(
                value: statistics.reviewCount.toString(),
                label: 'Lượt đánh giá',
                icon: Icons.rate_review_outlined,
                iconColor: Colors.blue,
              ),
            ),
            _buildStatisticDivider(),
            Expanded(
              child: _buildStatisticItem(
                value: statistics.productCount.toString(),
                label: 'Sản phẩm',
                icon: Icons.inventory_2_outlined,
                iconColor: Colors.green,
              ),
            ),
            _buildStatisticDivider(),
            Expanded(
              child: _buildStatisticItem(
                value: statistics.formattedResponseRate,
                label: 'Tỉ lệ phản hồi',
                icon: Icons.feedback,
                iconColor: Colors.green,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStatisticItem({
    required String value,
    required String label,
    required IconData icon,
    required Color iconColor,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 4),
            Icon(icon, size: 17, color: iconColor),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildFollowerCount() {
    return StreamBuilder<int>(
      stream: _followRepository.watchFollowerCount(widget.shopId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('FOLLOWER COUNT ERROR: ${snapshot.error}');
        }

        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Text('Đang tải người theo dõi...', style: Theme.of(context).textTheme.bodySmall);
        }

        return Text(
          '${snapshot.data ?? 0} người theo dõi',
          style: Theme.of(context).textTheme.bodySmall,
        );
      },
    );
  }

  Widget _buildFollowButton() {
    final ownerId = (_shop?['ownerId'] ?? '').toString();

    if (_customerId.isNotEmpty && ownerId == _customerId) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<bool>(
      stream: _followRepository.watchIsFollowing(widget.shopId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('FOLLOW STATUS ERROR: ${snapshot.error}');
        }

        final isFollowing = snapshot.data ?? false;
        final isWaiting = snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData;

        return OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: const Size(0, 50), // Cho phép nút thấp hơn mặc định (thường là 40-48px)
            tapTargetSize: MaterialTapTargetSize.shrinkWrap, // Giảm vùng chạm thừa quanh nút
            visualDensity: VisualDensity.compact, // Thu gọn khoảng cách mặc định
            iconSize: 16,
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
          onPressed: _isFollowProcessing || isWaiting ? null : () => _toggleFollow(isFollowing),
          icon: _isFollowProcessing
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(isFollowing ? Icons.check : Icons.add),
          label: Text(
            isWaiting
                ? 'Đang tải...'
                : isFollowing
                ? 'Đang theo dõi'
                : 'Theo dõi',
          ),
        );
      },
    );
  }

  Widget _buildStatisticDivider() {
    return Container(height: 35, width: 1, color: Colors.grey.shade300);
  }

  Widget _coverPlaceholder() {
    return Container(
      color: Colors.grey.shade200,
      alignment: Alignment.center,
      child: Icon(Icons.storefront_outlined, size: 48, color: Colors.grey.shade500),
    );
  }
}
