import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    _SellerOverviewPage(),
    _SellerProductsPage(),
    _SellerOrdersPage(),
    _SellerProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(const ['Tổng quan', 'Bán hàng', 'Đơn hàng', 'Hồ sơ cửa hàng'][_selectedIndex]),
        leading: IconButton(
          tooltip: 'Quay lại',
          icon: const Icon(Iconsax.arrow_left_2),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: IndexedStack(index: _selectedIndex, children: _pages),
    );
  }
}

class _SellerOverviewPage extends StatelessWidget {
  const _SellerOverviewPage();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF002991),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Iconsax.shop, color: Colors.white, size: 32),
              SizedBox(height: 16),
              Text(
                'Xin chào, người bán!',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Quản lý cửa hàng và theo dõi hoạt động kinh doanh.',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Tình hình kinh doanh', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        const Row(
          children: [
            Expanded(
              child: _OverviewCard(icon: Iconsax.shopping_bag, title: 'Đơn hàng mới', value: '0'),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _OverviewCard(icon: Iconsax.box, title: 'Sản phẩm', value: '0'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            Expanded(
              child: _OverviewCard(icon: Iconsax.wallet_3, title: 'Doanh thu', value: '0 ₫'),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _OverviewCard(icon: Iconsax.clock, title: 'Chờ xử lý', value: '0'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Truy cập nhanh', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        const _QuickActionTile(
          icon: Iconsax.add_circle,
          title: 'Thêm sản phẩm',
          subtitle: 'Đăng bán sản phẩm mới',
        ),
        const _QuickActionTile(
          icon: Iconsax.receipt_2,
          title: 'Quản lý đơn hàng',
          subtitle: 'Theo dõi đơn hàng của cửa hàng',
        ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF002991), size: 26),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF002991), size: 28),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Iconsax.arrow_right_3),
        onTap: () {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Chức năng sẽ được phát triển sau.')));
        },
      ),
    );
  }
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
