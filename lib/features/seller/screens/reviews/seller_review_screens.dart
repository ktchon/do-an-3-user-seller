import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/seller/controllers/seller_review_controller.dart';
import 'package:shop_app/features/customer/screens/product_reviews/widgets/report_review_bottom_sheet.dart';
import 'package:shop_app/features/seller/repositories/seller_review_repository.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerReviewListScreen extends StatelessWidget {
  SellerReviewListScreen({super.key});

  final SellerReviewController controller = Get.isRegistered<SellerReviewController>()
      ? Get.find<SellerReviewController>()
      : Get.put(SellerReviewController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        iconTheme: IconThemeData(color: Colors.white),
        title: Text(
          'Đánh giá sản phẩm',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: controller.loadReviews,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.reviews.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.errorMessage.value.isNotEmpty && controller.reviews.isEmpty) {
          return _ErrorState(
            message: controller.errorMessage.value,
            onRetry: controller.loadReviews,
          );
        }

        if (controller.reviews.isEmpty) {
          return const Center(child: Text('Shop chưa có đánh giá nào.'));
        }

        return RefreshIndicator(
          onRefresh: controller.loadReviews,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: controller.reviews.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = controller.reviews[index];
              return _SellerReviewListCard(
                item: item,
                onTap: () => Get.to(() => SellerReviewDetailScreen(item: item)),
              );
            },
          ),
        );
      }),
    );
  }
}

class _SellerReviewListCard extends StatelessWidget {
  const _SellerReviewListCard({required this.item, required this.onTap});

  final SellerReviewItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final review = item.review;
    final replied = review.sellerReply != null;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(url: review.userAvatar, name: review.userName),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            review.isAnonymous ? 'Khách hàng ẩn danh' : review.userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.star, size: 15, color: Colors.amber.shade700),
                        Text(review.rating.toStringAsFixed(1)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      review.comment,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          replied ? Icons.check_circle : Icons.chat_bubble_outline,
                          size: 14,
                          color: replied ? Colors.green : Colors.orange,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          replied ? 'Đã phản hồi' : 'Chưa phản hồi',
                          style: TextStyle(
                            fontSize: 11,
                            color: replied ? Colors.green : Colors.orange.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class SellerReviewDetailScreen extends StatefulWidget {
  const SellerReviewDetailScreen({super.key, required this.item});

  final SellerReviewItem item;

  @override
  State<SellerReviewDetailScreen> createState() => _SellerReviewDetailScreenState();
}

class _SellerReviewDetailScreenState extends State<SellerReviewDetailScreen> {
  final SellerReviewController controller = SellerReviewController.instance;
  late final TextEditingController _replyController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _replyController = TextEditingController(text: widget.item.review.sellerReply?.comment ?? '');
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _replyController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  SellerReviewItem get _latestItem {
    return controller.reviews.firstWhere(
      (entry) => entry.review.id == widget.item.review.id,
      orElse: () => widget.item,
    );
  }

  Future<void> _submit() async {
    try {
      await controller.saveReply(_latestItem, _replyController.text);
      if (!mounted) return;
      Get.snackbar('Thành công', 'Phản hồi đã được lưu.');
    } catch (e) {
      if (!mounted) return;
      Get.snackbar('Không thể lưu phản hồi', e.toString());
    }
  }

  Future<void> _deleteReply() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Xóa phản hồi?'),
        content: const Text('Chỉ phản hồi của Shop sẽ bị xóa. Đánh giá gốc vẫn được giữ.'),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Xóa phản hồi')),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await controller.deleteReply(_latestItem);
      _replyController.clear();
      if (mounted) Get.snackbar('Thành công', 'Đã xóa phản hồi của Shop.');
    } catch (e) {
      if (mounted) Get.snackbar('Không thể xóa', e.toString());
    }
  }

  void _report() {
    ReportReviewBottomSheet.show(context, (reason) async {
      try {
        await controller.reportReview(_latestItem, reason);
        Get.snackbar('Đã gửi báo cáo', 'Báo cáo đã được ghi nhận.');
      } catch (e) {
        Get.snackbar('Không thể báo cáo', e.toString());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.item.review;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        iconTheme: IconThemeData(color: Colors.white),
        title: const Text(
          'Chi tiết đánh giá',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: Obx(() {
        final item = _latestItem;
        final currentReview = item.review;
        final reply = currentReview.sellerReply;

        // Đồng bộ nội dung khi mở lại hoặc dữ liệu realtime được tải mới.
        if (reply != null && _replyController.text != reply.comment) {
          _replyController.text = reply.comment;
        } else if (reply == null && _replyController.text.isNotEmpty) {
          _replyController.clear();
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ProductSummary(item: item),
            const SizedBox(height: 18),
            const Text(
              'Đánh giá của khách hàng',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            _ReviewContent(item: item),
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Phản hồi của Shop',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: _report,
                  icon: const Icon(Icons.flag_outlined, size: 17),
                  label: const Text('Báo cáo'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (reply != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.storefront, color: Colors.green, size: 20),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reply.sellerName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 5),
                          Text(reply.comment),
                          if (reply.updatedAt != null) ...[
                            const SizedBox(height: 5),
                            Text(
                              'Đã chỉnh sửa',
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            TextField(
              controller: _replyController,
              focusNode: _focusNode,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: 'Nhập phản hồi của Shop...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                alignLabelWithHint: true,
              ),
            ),
            Obx(
              () => SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: controller.isSubmitting.value ? null : _submit,
                  icon: controller.isSubmitting.value
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(reply == null ? 'Gửi phản hồi' : 'Cập nhật phản hồi'),
                ),
              ),
            ),
            if (reply != null)
              TextButton.icon(
                onPressed: _deleteReply,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Xóa phản hồi', style: TextStyle(color: Colors.red)),
              ),
          ],
        );
      }),
    );
  }
}

class _ProductSummary extends StatelessWidget {
  const _ProductSummary({required this.item});
  final SellerReviewItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          _ProductImage(url: item.productThumbnail),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sản phẩm được đánh giá',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Text(item.productName, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (item.productDescription.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.productDescription,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'Mã sản phẩm: ${item.review.productId}',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewContent extends StatelessWidget {
  const _ReviewContent({required this.item});
  final SellerReviewItem item;

  @override
  Widget build(BuildContext context) {
    final review = item.review;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(url: review.userAvatar, name: review.userName),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  review.isAnonymous ? 'Khách hàng ẩn danh' : review.userName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Icon(Icons.star, size: 16, color: Colors.amber),
              Text(review.rating.toStringAsFixed(1)),
            ],
          ),
          const SizedBox(height: 12),
          Text(review.comment),
          if (review.variation?.isNotEmpty == true) ...[
            const SizedBox(height: 9),
            Text(
              'Phân loại: ${review.variation!.entries.map((e) => '${e.key}: ${e.value}').join(' • ')}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
          if (review.images.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: review.images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) =>
                    _ProductImage(url: review.images[index], width: 76, height: 76),
              ),
            ),
          ],
          const SizedBox(height: 9),
          Text(
            '${review.createdAt.day}/${review.createdAt.month}/${review.createdAt.year} • ${review.likes} lượt thích',
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.name});
  final String url;
  final String name;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 21,
      backgroundColor: Colors.grey.shade200,
      backgroundImage: url.trim().isNotEmpty ? NetworkImage(url) : null,
      child: url.trim().isEmpty
          ? Text(name.isEmpty ? '?' : name.characters.first.toUpperCase())
          : null,
    );
  }
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.url, this.width = 64, this.height = 64});
  final String url;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: width,
        height: height,
        color: Colors.grey.shade100,
        child: url.trim().isEmpty
            ? const Icon(Icons.image_outlined, color: Colors.grey)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined, color: Colors.grey),
              ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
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
            const Icon(Icons.error_outline, size: 42, color: Colors.redAccent),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
