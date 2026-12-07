import 'package:flutter/material.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/common/widgets/products/product_card_compact.dart';

class CustomerAIProductList extends StatelessWidget {
  const CustomerAIProductList({super.key, required this.products});

  final List<ProductModel> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Sản phẩm gợi ý',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
        SizedBox(
          height: 218,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final product = products[index];

              return SizedBox(
                width: 148,
                height: 210,
                child: ProductCardCompact(
                  product: product,
                  width: 148,
                  imageHeight: 112,
                  isStore: false,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
