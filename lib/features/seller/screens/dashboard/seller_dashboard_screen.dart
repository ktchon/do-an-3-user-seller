import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/seller/controllers/seller_dashboard_controller.dart';
import 'package:shop_app/features/seller/controllers/seller_notification_controller.dart';
import 'package:shop_app/features/seller/controllers/seller_review_controller.dart';
import 'package:shop_app/features/seller/models/seller_product_model.dart';
import 'package:shop_app/features/seller/repositories/seller_dashboard_repository.dart';
import 'package:shop_app/features/seller/screens/notifications/seller_notification_screen.dart';
import 'package:shop_app/features/seller/screens/reviews/seller_review_screens.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  int _selectedIndex = 0;

  late final SellerDashboardController _dashboardController;

  final List<Widget> _pages = const [
    _SellerOverviewPage(),
    _SellerProductsPage(),
    _SellerOrdersPage(),
    _SellerProfilePage(),
  ];

  @override
  void initState() {
    super.initState();

    _dashboardController = Get.find<SellerDashboardController>();

    if (!Get.isRegistered<SellerNotificationController>()) {
      Get.put(SellerNotificationController(), permanent: true);
    }

    if (!Get.isRegistered<SellerReviewController>()) {
      Get.put(SellerReviewController(), permanent: true);
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SellerScaffold(
      title: const ['Tổng quan', 'Bán hàng', 'Đơn hàng', 'Hồ sơ cửa hàng'][_selectedIndex],
      appBarBackgroundColor: TColors.primarySeller,
      appBarForegroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Đánh giá sản phẩm',
          onPressed: () async {
            final controller = Get.find<SellerReviewController>();

            try {
              // Đánh dấu các đánh giá chưa xem thành đã xem.
              await controller.markUnreadReviewsAsViewed();

              Get.to(() => SellerReviewListScreen());
            } catch (e) {
              Get.snackbar(
                'Không thể mở đánh giá',
                e.toString(),
                snackPosition: SnackPosition.BOTTOM,
              );
            }
          },
          icon: Obx(() {
            final count = Get.find<SellerReviewController>().unreadReviewCount.value;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(CupertinoIcons.chat_bubble_text, size: 23, color: Colors.white),
                if (count > 0)
                  Positioned(
                    right: -7,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      child: Center(
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
        IconButton(
          tooltip: 'Thông báo',
          onPressed: () {
            Get.to(() => const SellerNotificationScreen());
          },
          icon: Obx(() {
            final count = Get.find<SellerNotificationController>().unreadCount.value;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Iconsax.notification_copy, size: 23, color: Colors.white),
                if (count > 0)
                  Positioned(
                    right: -7,
                    top: -6,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      child: Center(
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
      body: IndexedStack(index: _selectedIndex, children: _pages),
    );
  }
}

class _SellerOverviewPage extends StatelessWidget {
  const _SellerOverviewPage();

  static const Color _primary = TColors.primarySeller;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<SellerDashboardController>();

    return Obx(() {
      if (controller.isLoading.value && controller.dashboard.value == null) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.errorMessage.value.isNotEmpty && controller.dashboard.value == null) {
        return _DashboardError(
          message: controller.errorMessage.value,
          onRetry: controller.refreshDashboard,
        );
      }

      final data = controller.dashboard.value;
      if (data == null) {
        return const Center(child: Text('Chưa có dữ liệu Dashboard.'));
      }

      return RefreshIndicator(
        onRefresh: controller.refreshDashboard,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF14532D), Color(0xFF16A34A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Xin chào, ${data.shopName}!',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Theo dõi tình hình kinh doanh của cửa hàng.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            _SectionTitle(
              title: 'Tình hình kinh doanh',
              trailing: controller.isLoading.value
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.48,
              children: [
                _MetricCard(
                  icon: Iconsax.wallet_3,
                  title: 'Doanh thu',
                  value: _formatCurrency(data.revenue),
                  color: const Color(0xFF16A34A),
                ),
                _MetricCard(
                  icon: Iconsax.box,
                  title: 'Sản phẩm đang bán',
                  value: '${data.activeProductCount}',
                  color: const Color(0xFF7C3AED),
                ),
                _MetricCard(
                  icon: Iconsax.shopping_bag,
                  title: 'Đơn hàng',
                  value: '${data.orderCount}',
                  color: const Color(0xFF2563EB),
                ),
                _MetricCard(
                  icon: Iconsax.close_circle,
                  title: 'Đơn hàng đã hủy',
                  value: '${data.cancelledOrderCount}',
                  color: const Color(0xFFDC2626),
                ),
                _MetricCard(
                  icon: Iconsax.people,
                  title: 'Người theo dõi',
                  value: '${data.followerCount}',
                  color: const Color(0xFF0891B2),
                ),
                _MetricCard(
                  icon: Iconsax.star_1,
                  title: 'Đánh giá Shop',
                  value: data.reviewCount == 0
                      ? 'Chưa có'
                      : '${data.shopRating.toStringAsFixed(1)} / 5',
                  subtitle: '${data.reviewCount} đánh giá',
                  color: const Color(0xFFD97706),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SectionTitle(title: 'Doanh thu'),
            const SizedBox(height: 10),
            _RevenueChartCard(
              points: data.revenuePoints,
              selectedRange: controller.selectedRangeDays.value,
              selectedGrouping: controller.selectedGrouping.value,
              onRangeChanged: controller.changeRange,
              onGroupingChanged: controller.changeGrouping,
            ),
            const SizedBox(height: 24),
            _SectionTitle(title: 'Sản phẩm nổi bật'),
            const SizedBox(height: 12),
            _ProductSection(
              title: 'Bán chạy',
              subtitle: 'Sắp xếp theo số lượng đã bán',
              icon: Iconsax.trend_up,
              products: data.bestSellingProducts,
              emptyMessage: 'Chưa có dữ liệu sản phẩm bán chạy.',
              trailingBuilder: (product) => 'Đã bán ${product.sold}',
            ),
            const SizedBox(height: 14),
            _ProductSection(
              title: 'Sắp hết hàng',
              subtitle: 'Tồn kho không quá ${SellerDashboardRepository.lowStockThreshold} sản phẩm',
              icon: Iconsax.warning_2,
              products: data.lowStockProducts,
              emptyMessage: 'Không có sản phẩm nào sắp hết hàng.',
              trailingBuilder: (product) => 'Còn ${product.stock}',
              warning: true,
            ),
            if (controller.errorMessage.value.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Không thể cập nhật dữ liệu mới: ${controller.errorMessage.value}',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      );
    });
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 23),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
              ),
              const SizedBox(height: 5),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827),
                ),
              ),
              if (subtitle != null)
                Text(subtitle!, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RevenueChartCard extends StatelessWidget {
  const _RevenueChartCard({
    required this.points,
    required this.selectedRange,
    required this.selectedGrouping,
    required this.onRangeChanged,
    required this.onGroupingChanged,
  });

  final List<SellerDashboardRevenuePoint> points;
  final int selectedRange;
  final String selectedGrouping;
  final ValueChanged<int> onRangeChanged;
  final ValueChanged<String> onGroupingChanged;

  @override
  Widget build(BuildContext context) {
    final maxAmount = points.fold<double>(
      0,
      (maxValue, point) => point.amount > maxValue ? point.amount : maxValue,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'day', label: Text('Ngày')),
              ButtonSegment(value: 'week', label: Text('Tuần')),
              ButtonSegment(value: 'month', label: Text('Tháng')),
            ],
            selected: {selectedGrouping},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) onGroupingChanged(selection.first);
            },
            showSelectedIcon: false,
            style: ButtonStyle(
              // Màu nền khi chọn và chưa chọn
              backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                if (states.contains(WidgetState.selected)) {
                  return TColors.primarySeller; // Màu nền mục đang chọn
                }
                return Colors.white; // Màu nền mục chưa chọn
              }),
              // Màu chữ khi chọn và chưa chọn
              foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return Colors.black87;
              }),
              // Màu viền (tùy chọn)
              side: WidgetStateProperty.all(BorderSide(color: Colors.grey.shade300)),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 190,
            width: double.infinity,
            child: points.isEmpty
                ? const Center(child: Text('Chưa có dữ liệu doanh thu.'))
                : CustomPaint(
                    painter: _RevenueChartPainter(points: points, maxAmount: maxAmount),
                    child: const SizedBox.expand(),
                  ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Iconsax.info_circle, size: 14, color: Color(0xFF9CA3AF)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Doanh thu tính từ đơn đã giao thành công, sau khi trừ giảm giá.',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RevenueChartPainter extends CustomPainter {
  _RevenueChartPainter({required this.points, required this.maxAmount});

  final List<SellerDashboardRevenuePoint> points;
  final double maxAmount;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 8.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 28.0;

    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    final baseY = top + chartHeight;

    final gridPaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = top + chartHeight * i / 3;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), gridPaint);
    }

    if (points.isEmpty) return;

    final safeMax = maxAmount <= 0 ? 1.0 : maxAmount;
    final pointGap = points.length <= 1 ? 0.0 : chartWidth / (points.length - 1);

    final path = Path();
    final fillPath = Path();
    final positions = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1 ? left + chartWidth / 2 : left + pointGap * i;
      final y = baseY - (points[i].amount / safeMax) * chartHeight;
      final position = Offset(x, y);
      positions.add(position);

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, baseY);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(positions.last.dx, baseY);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x5533A06B), Color(0x0033A06B)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight));

    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = const Color(0xFF16A34A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = const Color(0xFF16A34A);
    final labelStyle = const TextStyle(color: Color(0xFF6B7280), fontSize: 9);

    final labelIndexes = points.length <= 6
        ? List<int>.generate(points.length, (index) => index)
        : <int>{0, points.length ~/ 2, points.length - 1}.toList();

    for (final position in positions) {
      canvas.drawCircle(position, 3.5, dotPaint);
    }

    for (final index in labelIndexes) {
      final text = TextPainter(
        text: TextSpan(text: points[index].label, style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: 55);

      final x = (positions[index].dx - text.width / 2)
          .clamp(0.0, size.width - text.width)
          .toDouble();
      text.paint(canvas, Offset(x, baseY + 7));
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueChartPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.maxAmount != maxAmount;
  }
}

class _ProductSection extends StatelessWidget {
  const _ProductSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.products,
    required this.emptyMessage,
    required this.trailingBuilder,
    this.warning = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<SellerProductModel> products;
  final String emptyMessage;
  final String Function(SellerProductModel) trailingBuilder;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: warning ? Colors.orange : const Color(0xFF002991)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(subtitle, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (products.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  emptyMessage,
                  style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                ),
              ),
            )
          else
            ...products.map((product) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    _ProductThumbnail(url: product.thumbnail),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        product.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      trailingBuilder(product),
                      style: TextStyle(
                        color: warning ? Colors.deepOrange : const Color(0xFF6B7280),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ProductThumbnail extends StatelessWidget {
  const _ProductThumbnail({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 46,
        height: 46,
        color: const Color(0xFFF3F4F6),
        child: url.trim().isEmpty
            ? const Icon(Iconsax.image, color: Color(0xFF9CA3AF))
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Iconsax.image, color: Color(0xFF9CA3AF)),
              ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      backgroundColor: Colors.white,
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(
        color: selected ? Colors.white : Colors.black87,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Iconsax.warning_2, size: 44, color: Colors.orange),
            const SizedBox(height: 12),
            const Text(
              'Không thể tải Dashboard',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Iconsax.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatCurrency(double amount) {
  final value = amount.round().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < value.length; i++) {
    buffer.write(value[i]);
    final remaining = value.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
  }

  return '$buffer ₫';
}

class _SellerProductsPage extends StatelessWidget {
  const _SellerProductsPage();

  @override
  Widget build(BuildContext context) {
    return const _SellerEmptyPage(
      icon: Iconsax.box,
      title: 'Quản lý sản phẩm',
      message: 'Sản phẩm của cửa hàng sẽ được hiển thị tại đây.',
    );
  }
}

class _SellerOrdersPage extends StatelessWidget {
  const _SellerOrdersPage();

  @override
  Widget build(BuildContext context) {
    return const _SellerEmptyPage(
      icon: Iconsax.receipt_2,
      title: 'Quản lý đơn hàng',
      message: 'Các đơn hàng của cửa hàng sẽ được hiển thị tại đây.',
    );
  }
}

class _SellerProfilePage extends StatelessWidget {
  const _SellerProfilePage();

  @override
  Widget build(BuildContext context) {
    return const _SellerEmptyPage(
      icon: Iconsax.shop,
      title: 'Hồ sơ cửa hàng',
      message: 'Thông tin và thiết lập cửa hàng sẽ được bổ sung sau.',
    );
  }
}

class _SellerEmptyPage extends StatelessWidget {
  const _SellerEmptyPage({required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: const Color(0xFF002991)),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
