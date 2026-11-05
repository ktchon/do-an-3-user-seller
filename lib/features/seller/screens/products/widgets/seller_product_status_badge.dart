import 'package:flutter/material.dart';

class SellerProductStatusBadge extends StatelessWidget {
  const SellerProductStatusBadge({super.key, required this.approvalStatus, required this.isActive});

  final String approvalStatus;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    late final String label;
    late final Color color;

    switch (approvalStatus.toUpperCase()) {
      case 'PENDING':
        label = 'Chờ duyệt';
        color = Colors.orange;
        break;
      case 'REJECTED':
        label = 'Bị từ chối';
        color = Colors.red;
        break;
      case 'APPROVED':
        label = isActive ? 'Đang kinh doanh' : 'Ngừng bán';
        color = isActive ? Colors.green : Colors.grey;
        break;
      default:
        label = 'Chưa xác định';
        color = Colors.blueGrey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
