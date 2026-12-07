import 'package:shop_app/features/seller/repositories/seller_dashboard_repository.dart';

class SellerBusinessContext {
  const SellerBusinessContext({
    required this.shopName,
    required this.generatedAt,
    required this.rangeDays,
    required this.revenue,
    required this.orderCount,
    required this.activeProductCount,
    required this.followerCount,
    required this.shopRating,
    required this.reviewCount,
    required this.revenuePoints,
    required this.bestSellingProducts,
    required this.lowStockProducts,
  });

  final String shopName;
  final DateTime generatedAt;
  final int rangeDays;

  final double revenue;
  final int orderCount;
  final int activeProductCount;
  final int followerCount;
  final double shopRating;
  final int reviewCount;

  final List<SellerDashboardRevenuePoint> revenuePoints;
  final List<Map<String, dynamic>> bestSellingProducts;
  final List<Map<String, dynamic>> lowStockProducts;

  Map<String, dynamic> toJson() {
    return {
      'shopName': shopName,
      'generatedAt': generatedAt.toIso8601String(),
      'period': {'days': rangeDays, 'description': _periodDescription},
      'metrics': {
        'revenue': revenue,
        'orderCount': orderCount,
        'activeProductCount': activeProductCount,
        'followerCount': followerCount,
        'shopRating': shopRating,
        'reviewCount': reviewCount,
      },
      'revenueTrend': revenuePoints
          .map((point) => {'label': point.label, 'amount': point.amount})
          .toList(),
      'bestSellingProducts': bestSellingProducts,
      'lowStockProducts': lowStockProducts,
      'metricDefinitions': {
        'revenue':
            'Chỉ tính đơn có shippingStatus = delivered. '
            'Thời gian tính theo deliveredAt. '
            'Doanh thu = itemsSubtotal - discountAmount, '
            'không bao gồm phí vận chuyển.',
        'orderCount':
            'Đếm đơn có createdAt hoặc orderDate nằm trong khoảng thời gian. '
            'Không đồng nghĩa với số đơn đã giao thành công.',
        'activeProductCount': 'Số sản phẩm có approvalStatus = APPROVED và isActive = true.',
        'bestSellingProducts':
            'Sản phẩm đang bán được sắp xếp theo sold giảm dần. '
            'sold là số lượng đã bán được ghi nhận trên sản phẩm.',
        'lowStockProducts': 'Sản phẩm đang bán có tồn kho không quá 5.',
        'shopRating': 'Điểm trung bình đánh giá hợp lệ trên các sản phẩm thuộc Shop.',
        'followerCount': 'Số người theo dõi hiện tại của cửa hàng.',
      },
    };
  }

  String get _periodDescription {
    if (rangeDays == 1) return 'Hôm nay';
    return '$rangeDays ngày gần nhất';
  }
}
