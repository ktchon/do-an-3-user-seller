import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shop_app/features/seller/models/seller_product_model.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'seller_product_status_badge.dart';

class SellerProductCard extends StatelessWidget {
  const SellerProductCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.onToggleActive,
  });

  final SellerProductModel product;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggleActive;

  String _formatPrice(double price) {
    return '${NumberFormat('#,##0.##', 'vi_VN').format(price)} ₫';
  }

  double get _minimumPrice {
    if (product.productType != 'variable' || product.productVariations.isEmpty)
      return product.price;
    return product.productVariations
        .map((v) => v.salePrice > 0 && v.salePrice < v.price ? v.salePrice : v.price)
        .reduce((a, b) => a < b ? a : b);
  }

  double get _maximumPrice {
    if (product.productType != 'variable' || product.productVariations.isEmpty)
      return product.price;
    return product.productVariations
        .map((v) => v.salePrice > 0 && v.salePrice < v.price ? v.salePrice : v.price)
        .reduce((a, b) => a > b ? a : b);
  }

  int get _totalStock => product.productType == 'variable' && product.productVariations.isNotEmpty
      ? product.productVariations.fold(0, (sum, v) => sum + v.stock)
      : product.stock;

  int get _totalSold => product.productType == 'variable' && product.productVariations.isNotEmpty
      ? product.productVariations.fold(0, (sum, v) => sum + v.sold)
      : product.sold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final variable = product.productType == 'variable' && product.productVariations.isNotEmpty;
    final minPrice = _minimumPrice;
    final maxPrice = _maximumPrice;

    return Card(
      color: TColors.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnail(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.title.isEmpty ? 'Sản phẩm chưa có tên' : product.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      variable && minPrice != maxPrice
                          ? '${_formatPrice(minPrice)} - ${_formatPrice(maxPrice)}'
                          : _formatPrice(minPrice),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (!variable &&
                        product.salePrice > 0 &&
                        product.salePrice < product.price) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Khuyến mãi: ${_formatPrice(product.salePrice)}',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Text(
                      'Kho: ${_totalStock}  •  Đã bán: ${_totalSold}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    SellerProductStatusBadge(
                      approvalStatus: product.approvalStatus,
                      isActive: product.isActive,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Thao tác sản phẩm',
                onSelected: (value) {
                  if (value == 'edit') {
                    onTap();
                  } else if (value == 'toggle') {
                    onToggleActive(!product.isActive);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Xem / chỉnh sửa')),
                  if (product.approvalStatus == 'APPROVED')
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(product.isActive ? 'Ngừng bán' : 'Kích hoạt bán'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 82,
        height: 82,
        child: product.thumbnail.isEmpty
            ? Container(
                color: Colors.grey.shade100,
                child: const Icon(Icons.image_outlined, size: 32, color: Colors.grey),
              )
            : Image.network(
                product.thumbnail,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.grey.shade100,
                  child: const Icon(Icons.broken_image_outlined, size: 32, color: Colors.grey),
                ),
              ),
      ),
    );
  }
}
