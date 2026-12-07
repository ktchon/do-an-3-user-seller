import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/data/follow/repositories/shop_follow_repository.dart';
import 'package:shop_app/features/personalization/models/user_model.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/features/seller/screens/shop_follow/seller_follower_detail_screen.dart';

class SellerFollowersScreen extends StatefulWidget {
  const SellerFollowersScreen({super.key, required this.shopId, required this.shopName});

  final String shopId;
  final String shopName;

  @override
  State<SellerFollowersScreen> createState() => _SellerFollowersScreenState();
}

class _SellerFollowersScreenState extends State<SellerFollowersScreen> {
  final ShopFollowRepository _repository = ShopFollowRepository();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final Set<String> _removingIds = {};

  Future<List<UserModel>> _loadCustomers(List<String> customerIds) async {
    final users = await Future.wait(
      customerIds.map((id) async {
        final snapshot = await _db.collection('Users').doc(id).get();

        if (!snapshot.exists) {
          return UserModel(
            id: id,
            firstName: 'Tài khoản',
            lastName: 'không khả dụng',
            username: '',
            email: '',
            phoneNumber: '',
            profilePicture: '',
          );
        }

        return UserModel.fromSnapshot(snapshot);
      }),
    );

    return users;
  }

  Future<void> _removeFollower(UserModel customer) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Xóa người theo dõi?'),
        content: Text(
          'Bạn có chắc muốn xóa ${customer.fullName.trim().isEmpty ? 'khách hàng này' : customer.fullName} '
          'khỏi danh sách người theo dõi cửa hàng?',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || _removingIds.contains(customer.id)) return;

    setState(() => _removingIds.add(customer.id));

    try {
      await _repository.removeFollower(shopId: widget.shopId, customerId: customer.id);

      Get.snackbar('Thành công', 'Đã xóa người theo dõi.', snackPosition: SnackPosition.BOTTOM);
    } catch (error) {
      Get.snackbar(
        'Không thể thực hiện',
        error.toString().replaceFirst('Bad state: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) {
        setState(() => _removingIds.remove(customer.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TColors.secondaryBackgroundSeller,

      appBar: AppBar(
        iconTheme: IconThemeData(color: Colors.white),
        title: const Text(
          'Người theo dõi',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: TColors.primarySeller,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<List<String>>(
        stream: _repository.watchFollowerIds(widget.shopId),
        builder: (context, followerSnapshot) {
          if (followerSnapshot.hasError) {
            return _buildMessage(
              icon: Iconsax.warning_2,
              message: 'Không thể tải danh sách người theo dõi.',
            );
          }

          if (followerSnapshot.connectionState == ConnectionState.waiting &&
              !followerSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: TColors.primarySeller));
          }

          final customerIds = followerSnapshot.data ?? [];

          if (customerIds.isEmpty) {
            return _buildMessage(
              icon: Iconsax.people,
              message: 'Chưa có khách hàng theo dõi cửa hàng.',
            );
          }

          return FutureBuilder<List<UserModel>>(
            key: ValueKey(customerIds.join('|')),
            future: _loadCustomers(customerIds),
            builder: (context, customerSnapshot) {
              if (customerSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: TColors.primarySeller));
              }

              if (customerSnapshot.hasError) {
                return _buildMessage(
                  icon: Iconsax.warning_2,
                  message: 'Không thể tải thông tin khách hàng.',
                );
              }

              final customers = customerSnapshot.data ?? [];

              return Column(
                children: [
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Iconsax.people, color: TColors.primarySeller),
                        const SizedBox(width: 10),
                        Text(
                          '${customers.length} người đang theo dõi',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: customers.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final customer = customers[index];
                        final isRemoving = _removingIds.contains(customer.id);
                        final unavailable = customer.firstName == 'Tài khoản';

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 25,
                                backgroundColor: Colors.grey.shade100,
                                backgroundImage: customer.profilePicture.isNotEmpty
                                    ? NetworkImage(customer.profilePicture)
                                    : null,
                                child: customer.profilePicture.isEmpty
                                    ? const Icon(Iconsax.user, color: TColors.primarySeller)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: InkWell(
                                  onTap: unavailable
                                      ? null
                                      : () => Get.to(
                                          () => SellerFollowerDetailScreen(customerId: customer.id),
                                        ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        customer.fullName.trim().isEmpty
                                            ? 'Khách hàng'
                                            : customer.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        unavailable ? 'Tài khoản không khả dụng' : customer.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                                      ),
                                      if (!unavailable)
                                        const Padding(
                                          padding: EdgeInsets.only(top: 5),
                                          child: Text(
                                            'Xem hồ sơ khách hàng',
                                            style: TextStyle(
                                              color: TColors.primarySeller,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Xóa người theo dõi',
                                onPressed: isRemoving || unavailable
                                    ? null
                                    : () => _removeFollower(customer),
                                icon: isRemoving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Iconsax.user_remove, color: Colors.red, size: 21),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildMessage({required IconData icon, required String message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }
}
