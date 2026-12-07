import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/personalization/models/user_model.dart';
import 'package:shop_app/utils/constants/colors.dart';

class CustomerOrderStatistics {
  const CustomerOrderStatistics({
    required this.totalOrders,
    required this.successfulOrders,
    required this.cancelledOrders,
  });

  final int totalOrders;
  final int successfulOrders;
  final int cancelledOrders;

  double get receiveRate => totalOrders == 0 ? 0 : successfulOrders / totalOrders * 100;

  double get cancellationRate => totalOrders == 0 ? 0 : cancelledOrders / totalOrders * 100;

  factory CustomerOrderStatistics.fromDocuments(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    final uniqueOrders = <String, Map<String, dynamic>>{};

    for (final document in documents) {
      uniqueOrders[document.id] = document.data();
    }

    var successful = 0;
    var cancelled = 0;

    for (final data in uniqueOrders.values) {
      final shippingStatus = (data['shippingStatus'] ?? '').toString().trim().toLowerCase();

      final orderStatus = (data['orderStatus'] ?? '').toString().trim().toLowerCase();

      final legacyStatus = (data['status'] ?? '').toString().trim().toLowerCase();

      final isSuccessful = shippingStatus == 'delivered' || orderStatus == 'completed';

      final isCancelled = orderStatus == 'cancelled' || legacyStatus == 'cancelled';

      if (isSuccessful) {
        successful++;
      } else if (isCancelled) {
        cancelled++;
      }
    }

    return CustomerOrderStatistics(
      totalOrders: uniqueOrders.length,
      successfulOrders: successful,
      cancelledOrders: cancelled,
    );
  }
}

class SellerFollowerDetailScreen extends StatefulWidget {
  const SellerFollowerDetailScreen({super.key, required this.customerId});

  final String customerId;

  @override
  State<SellerFollowerDetailScreen> createState() => _SellerFollowerDetailScreenState();
}

class _SellerFollowerDetailScreenState extends State<SellerFollowerDetailScreen> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  late final Future<_CustomerDetailData> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = _loadDetail();
  }

  Future<_CustomerDetailData> _loadDetail() async {
    final userSnapshot = await _db.collection('Users').doc(widget.customerId).get();

    if (!userSnapshot.exists) {
      throw StateError('Không tìm thấy thông tin khách hàng.');
    }

    final user = UserModel.fromSnapshot(userSnapshot);

    // Đơn hàng mới: collection Orders, mỗi document có userId.
    final globalOrdersFuture = _db
        .collection('Orders')
        .where('userId', isEqualTo: widget.customerId)
        .get();

    // Đơn hàng QR/legacy: Users/{userId}/Orders.
    final legacyOrdersFuture = _db
        .collection('Users')
        .doc(widget.customerId)
        .collection('Orders')
        .get();

    final results = await Future.wait([globalOrdersFuture, legacyOrdersFuture]);

    final globalOrders = results[0];
    final legacyOrders = results[1];

    final uniqueOrders = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};

    for (final document in globalOrders.docs) {
      uniqueOrders[document.id] = document;
    }

    for (final document in legacyOrders.docs) {
      uniqueOrders.putIfAbsent(document.id, () => document);
    }

    final statistics = CustomerOrderStatistics.fromDocuments(uniqueOrders.values.toList());

    return _CustomerDetailData(user: user, statistics: statistics);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TColors.secondaryBackgroundSeller,
      appBar: AppBar(
        title: const Text('Thông tin khách hàng'),
        backgroundColor: TColors.primarySeller,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: FutureBuilder<_CustomerDetailData>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: TColors.primarySeller));
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Iconsax.user_search, size: 48, color: Colors.grey),
                    const SizedBox(height: 12),
                    const Text('Không thể tải thông tin khách hàng.', textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(
                      snapshot.error?.toString().replaceFirst('Bad state: ', '') ?? '',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        // Khởi tạo lại Future ở lần tải lại.
                        _detailFuture = _loadDetail();
                      }),
                      icon: const Icon(Iconsax.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }

          final detail = snapshot.data!;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildProfileCard(detail.user),
              const SizedBox(height: 16),
              _buildStatistics(detail.statistics),
              const SizedBox(height: 16),
              _buildOrderNote(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProfileCard(UserModel user) {
    final fullName = user.fullName.trim().isEmpty ? 'Khách hàng' : user.fullName.trim();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          CircleAvatar(
            radius: 42,
            backgroundColor: Colors.grey.shade100,
            backgroundImage: user.profilePicture.isNotEmpty
                ? NetworkImage(user.profilePicture)
                : null,
            child: user.profilePicture.isEmpty
                ? const Icon(Iconsax.user, size: 36, color: TColors.primarySeller)
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          if (user.username.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('@${user.username}', style: TextStyle(color: Colors.grey.shade600)),
          ],
          const Divider(height: 28),
          _buildInfoRow(icon: Iconsax.sms, label: 'Email', value: user.email),
          const SizedBox(height: 14),
          _buildInfoRow(icon: Iconsax.call, label: 'Số điện thoại', value: user.phoneNumber),
          const SizedBox(height: 14),
          _buildInfoRow(icon: Iconsax.profile_circle, label: 'Mã khách hàng', value: user.id),
        ],
      ),
    );
  }

  Widget _buildStatistics(CustomerOrderStatistics statistics) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thống kê mua hàng',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  title: 'Tổng số đơn',
                  value: '${statistics.totalOrders}',
                  icon: Iconsax.receipt_text,
                  color: TColors.primarySeller,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  title: 'Đơn thành công',
                  value: '${statistics.successfulOrders}',
                  icon: Iconsax.tick_circle,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  title: 'Tỷ lệ nhận hàng',
                  value: '${statistics.receiveRate.toStringAsFixed(1)}%',
                  icon: Iconsax.truck_tick,
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  title: 'Tỷ lệ hủy đơn',
                  value: '${statistics.cancellationRate.toStringAsFixed(1)}%',
                  icon: Iconsax.close_circle,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildInfoRow(
            icon: Iconsax.close_circle,
            label: 'Đơn đã hủy',
            value: '${statistics.cancelledOrders}',
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: color),
          ),
          const SizedBox(height: 4),
          Text(title, maxLines: 2, style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildInfoRow({required IconData icon, required String label, required String value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: TColors.primarySeller),
        const SizedBox(width: 10),
        SizedBox(
          width: 112,
          child: Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? 'Chưa cập nhật' : value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderNote() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Iconsax.info_circle, color: TColors.primarySeller, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Thống kê được tổng hợp từ lịch sử đơn hàng của khách hàng. '
              'Đơn đang xử lý hoặc đang giao vẫn được tính trong tổng số đơn. '
              'Đơn từ chối nhận và giao thất bại không được tính là đơn hủy.',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerDetailData {
  const _CustomerDetailData({required this.user, required this.statistics});

  final UserModel user;
  final CustomerOrderStatistics statistics;
}
