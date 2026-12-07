import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerDrawerItem {
  const SellerDrawerItem({
    required this.title,
    required this.icon,
    this.selectedIcon,
    this.onTap,
    this.route,
    this.isCurrentPage = false,
    this.closeDrawer = true,
  }) : assert(onTap == null || route == null, 'Chỉ sử dụng onTap hoặc route, không dùng cả hai.');

  final String title;
  final IconData icon;
  final IconData? selectedIcon;

  /// Callback tùy chỉnh khi nhấn.
  final VoidCallback? onTap;

  /// Route GetX cần mở.
  final GetPageBuilder? route;

  /// Đánh dấu mục đang hiển thị.
  final bool isCurrentPage;

  /// Đóng Drawer trước khi thực hiện hành động.
  final bool closeDrawer;
}

/// Scaffold dùng chung cho các màn hình Seller.
class SellerScaffold extends StatelessWidget {
  const SellerScaffold({
    super.key,
    required this.title,
    required this.body,
    this.drawerItems = const [],
    this.actions,
    this.showMenu = true,
    this.showBackToSettings = true,
    this.drawerHeader,
    this.backgroundColor,
    this.appBarBackgroundColor,
    this.appBarForegroundColor,
    this.primaryColor = TColors.primarySeller,
    this.centerTitle = false,
    this.extendBodyBehindAppBar = false,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.automaticallyImplyLeading = false,
    this.titleSpacing = -4,
  });

  final String title;
  final Widget body;
  final List<SellerDrawerItem> drawerItems;
  final List<Widget>? actions;
  final Widget? drawerHeader;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final double titleSpacing;

  final bool showMenu;
  final bool showBackToSettings;
  final bool centerTitle;
  final bool extendBodyBehindAppBar;
  final bool automaticallyImplyLeading;

  final Color? backgroundColor;
  final Color? appBarBackgroundColor;
  final Color? appBarForegroundColor;
  final Color primaryColor;

  void _handleItemTap(BuildContext context, SellerDrawerItem item) {
    if (item.closeDrawer) {
      Navigator.of(context).pop();
    }

    if (item.isCurrentPage) return;

    if (item.onTap != null) {
      item.onTap!();
      return;
    }

    if (item.route != null) {
      Get.to(item.route!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      appBar: AppBar(
        title: Text(
          title,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        titleSpacing: titleSpacing,
        centerTitle: centerTitle,
        automaticallyImplyLeading: automaticallyImplyLeading,
        backgroundColor: appBarBackgroundColor,
        foregroundColor: appBarForegroundColor,
        actions: actions,
        leading: showMenu
            ? Builder(
                builder: (context) => IconButton(
                  tooltip: 'Mở menu',
                  icon: const Icon(Icons.menu, size: 22, color: Colors.white),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              )
            : null,
      ),
      drawer: showMenu
          ? Drawer(
            backgroundColor: Colors.white,
              child: SafeArea(

                child: Column(
                  children: [
                    if (drawerHeader != null)
                      drawerHeader!
                    else
                      DrawerHeader(
                        decoration: BoxDecoration(color: primaryColor),
                        child: const Align(
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            'Quản lý cửa hàng',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          if (showBackToSettings)
                            ListTile(
                              leading: const Icon(Icons.arrow_back),
                              title: const Text('Quay về'),
                              onTap: () {
                                Navigator.of(context).pop();
                                Get.back();
                              },
                            ),
                          ...drawerItems.map((item) {
                            return ListTile(
                              leading: Icon(
                                item.isCurrentPage ? item.selectedIcon ?? item.icon : item.icon,
                                color: item.isCurrentPage ? primaryColor : null,
                              ),
                              title: Text(item.title),
                              selected: item.isCurrentPage,
                              selectedColor: primaryColor,
                              onTap: () => _handleItemTap(context, item),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: body,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}
