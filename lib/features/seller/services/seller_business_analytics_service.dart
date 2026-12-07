import 'package:shop_app/features/seller/models/seller_business_context_model.dart';
import 'package:shop_app/features/seller/repositories/seller_dashboard_repository.dart';

class SellerBusinessAnalyticsService {
  SellerBusinessAnalyticsService({SellerDashboardRepository? dashboardRepository})
    : _dashboardRepository = dashboardRepository ?? SellerDashboardRepository();

  final SellerDashboardRepository _dashboardRepository;

  /// Tải dữ liệu kinh doanh bằng chính logic đang được Dashboard sử dụng.
  ///
  /// rangeDays:
  /// - 1: hôm nay
  /// - 7: 7 ngày gần nhất
  /// - 30: 30 ngày gần nhất
  /// - 90: 90 ngày gần nhất
  Future<SellerBusinessContext> loadContext({int rangeDays = 30}) async {
    const supportedRanges = [1, 7, 30, 90];

    if (!supportedRanges.contains(rangeDays)) {
      throw ArgumentError.value(
        rangeDays,
        'rangeDays',
        'Chỉ hỗ trợ các khoảng thời gian: 1, 7, 30 hoặc 90 ngày.',
      );
    }

    final dashboard = await _dashboardRepository.loadDashboard(
      rangeDays: rangeDays,
      grouping: 'day',
    );

    return _mapDashboardToContext(dashboard: dashboard, rangeDays: rangeDays);
  }

  /// Dữ liệu phục vụ các câu hỏi liên quan đến tình hình hôm nay.
  Future<SellerBusinessContext> loadTodayContext() {
    return loadContext(rangeDays: 1);
  }

  SellerBusinessContext _mapDashboardToContext({
    required SellerDashboardData dashboard,
    required int rangeDays,
  }) {
    return SellerBusinessContext(
      shopName: dashboard.shopName,
      generatedAt: DateTime.now(),
      rangeDays: rangeDays,
      revenue: dashboard.revenue,
      orderCount: dashboard.orderCount,
      activeProductCount: dashboard.activeProductCount,
      followerCount: dashboard.followerCount,
      shopRating: dashboard.shopRating,
      reviewCount: dashboard.reviewCount,
      revenuePoints: List.unmodifiable(dashboard.revenuePoints),
      bestSellingProducts: dashboard.bestSellingProducts
          .map((product) => {'name': product.title, 'sold': product.sold, 'stock': product.stock})
          .toList(growable: false),
      lowStockProducts: dashboard.lowStockProducts
          .map((product) => {'name': product.title, 'sold': product.sold, 'stock': product.stock})
          .toList(growable: false),
    );
  }
}
