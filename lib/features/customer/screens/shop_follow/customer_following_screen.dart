import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/customer/models/shop_info/customer_shop_model.dart';
import 'package:shop_app/features/customer/screens/shop_store_info/shop_store_screen.dart';
import 'package:shop_app/data/follow/repositories/shop_follow_repository.dart';
import 'package:shop_app/utils/constants/colors.dart';

class CustomerFollowingScreen extends StatefulWidget {
  const CustomerFollowingScreen({super.key});

  @override
  State<CustomerFollowingScreen> createState() => _CustomerFollowingScreenState();
}

class _CustomerFollowingScreenState extends State<CustomerFollowingScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late final ShopFollowRepository _followRepository;

  String get _customerId => _auth.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    debugPrint('CURRENT CUSTOMER UID: ${FirebaseAuth.instance.currentUser?.uid}');
    _followRepository = ShopFollowRepository();
  }

  Future<void> _unfollowShop(String shopId) async {
    if (_customerId.isEmpty) {
      Get.snackbar('Thông báo', 'Vui lòng đăng nhập để thực hiện thao tác.');
      return;
    }

    try {
      await _followRepository.unfollowShop(shopId);

      Get.snackbar(
        'Đã cập nhật',
        'Bạn đã bỏ theo dõi cửa hàng.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (error) {
      Get.snackbar(
        'Không thể thực hiện',
        error.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<List<_FollowingShop>> _loadShops(List<String> shopIds) async {
    if (shopIds.isEmpty) return [];

    final results = await Future.wait(
      shopIds.map((shopId) async {
        final snapshot = await _firestore.collection('Shops').doc(shopId).get();

        if (!snapshot.exists) return null;

        final data = snapshot.data() ?? {};
        final status = (data['status'] ?? '').toString().toUpperCase();

        // Không hiển thị Shop đã bị vô hiệu hóa.
        if (status != 'ACTIVE') return null;

        return _FollowingShop(id: snapshot.id, data: data);
      }),
    );

    return results.whereType<_FollowingShop>().toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_customerId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đang theo dõi')),
        body: const Center(child: Text('Vui lòng đăng nhập để xem danh sách.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: TColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0.5,
        title: const Text(
          'Danh sách đang theo dõi',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: StreamBuilder<List<String>>(
        stream: _followRepository.watchFollowingShopIds(_customerId),
        builder: (context, idSnapshot) {
          if (idSnapshot.hasError) {
            return _buildMessage('Không thể tải danh sách cửa hàng.', icon: Icons.error_outline);
          }

          if (idSnapshot.connectionState == ConnectionState.waiting && !idSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final shopIds = idSnapshot.data ?? [];

          if (shopIds.isEmpty) {
            return _buildMessage(
              'Bạn chưa theo dõi cửa hàng nào.',
              icon: Icons.storefront_outlined,
            );
          }

          return FutureBuilder<List<_FollowingShop>>(
            future: _loadShops(shopIds),
            builder: (context, shopSnapshot) {
              if (shopSnapshot.hasError) {
                return _buildMessage(
                  'Không thể tải thông tin cửa hàng.',
                  icon: Icons.error_outline,
                );
              }

              if (shopSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final shops = shopSnapshot.data ?? [];

              if (shops.isEmpty) {
                return _buildMessage(
                  'Không có cửa hàng nào đang hoạt động.',
                  icon: Icons.storefront_outlined,
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                itemCount: shops.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final shop = shops[index];

                  return _FollowingShopCard(
                    shop: shop,
                    firestore: _firestore,
                    onTap: () {
                      Get.to(() => ShopStoreScreen(shopId: shop.id));
                    },
                    onUnfollow: () => _unfollowShop(shop.id),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildMessage(String message, {required IconData icon}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

class _FollowingShop {
  const _FollowingShop({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;
}

class _FollowingShopCard extends StatelessWidget {
  const _FollowingShopCard({
    required this.shop,
    required this.firestore,
    required this.onTap,
    required this.onUnfollow,
  });

  final _FollowingShop shop;
  final FirebaseFirestore firestore;
  final VoidCallback onTap;
  final VoidCallback onUnfollow;

  @override
  Widget build(BuildContext context) {
    final shopData = shop.data;

    final shopName = (shopData['name'] ?? shopData['shopName'] ?? 'Cửa hàng').toString();

    final logo = (shopData['logo'] ?? shopData['logoUrl'] ?? '').toString();

    final ownerId = (shopData['ownerId'] ?? '').toString();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 27,
                backgroundColor: Colors.grey.shade100,
                backgroundImage: logo.isNotEmpty ? NetworkImage(logo) : null,
                child: logo.isEmpty
                    ? const Icon(Icons.storefront_outlined, color: Colors.grey)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 5),
                    _SellerActivity(
                      firestore: firestore,
                      ownerId: ownerId,
                      shopId: shop.id,
                      shopData: shopData,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onUnfollow,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  side: BorderSide(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Đang theo dõi', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SellerActivity extends StatelessWidget {
  const _SellerActivity({
    required this.firestore,
    required this.ownerId,
    required this.shopId,
    required this.shopData,
  });

  final FirebaseFirestore firestore;
  final String ownerId;
  final String shopId;
  final Map<String, dynamic> shopData;

  @override
  Widget build(BuildContext context) {
    if (ownerId.isEmpty) {
      return _activityLabel('Chưa cập nhật trạng thái', isOnline: false);
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: firestore.collection('Users').doc(ownerId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return _activityLabel('Chưa cập nhật trạng thái', isOnline: false);
        }

        final userData = snapshot.data!.data() ?? {};
        final lastActiveAt = CustomerShopModel.parseDate(userData['lastActiveAt']);

        final seller = CustomerShopModel.fromMap(shopId, shopData, lastActiveAt: lastActiveAt);

        return _activityLabel(seller.activityLabel, isOnline: seller.isOnline);
      },
    );
  }

  Widget _activityLabel(String label, {required bool isOnline}) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isOnline ? Colors.green : Colors.grey,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: isOnline ? Colors.green.shade700 : Colors.grey.shade600,
            ),
          ),
        ),
      ],
    );
  }
}
