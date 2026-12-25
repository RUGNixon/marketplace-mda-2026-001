import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_config.dart';
import '../core/utils/formatters.dart';
import '../models/product_model.dart';
import '../screens/suppliers/supplier_page.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.onAddToCart,
    this.enableSupplierLink = true,
  });

  final ProductModel product;
  final VoidCallback onTap;
  final VoidCallback? onAddToCart;
  final bool enableSupplierLink;

  static const Color _descriptionColor = Color(0xFF4D2F25);
  static const Color _priceColor = Color(0xFFE0591F);

  @override
  Widget build(BuildContext context) {
    final imageUrl = product.primaryImageUrl;
    final descriptionText = product.description?.trim() ?? '';
    final hasDescription = descriptionText.isNotEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.32,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imageUrl != null)
                    CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 480,
                      placeholder: (_, _) => Container(
                        color: AppTheme.cream,
                        child: const Center(
                          child: Icon(Icons.image_outlined,
                              color: AppTheme.muted, size: 28),
                        ),
                      ),
                      errorWidget: (_, _, _) => Container(
                        color: AppTheme.cream,
                        child: const Center(
                          child: Icon(Icons.broken_image_outlined,
                              color: AppTheme.muted, size: 28),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: AppTheme.cream,
                      child: const Center(
                        child: Icon(Icons.inventory_2_outlined,
                            color: AppTheme.muted, size: 34),
                      ),
                    ),
                  if (!product.inStock)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF991B1B),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Out of stock',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (product.supplierName != null)
                          Expanded(
                            child: (enableSupplierLink &&
                                    product.supplierId.isNotEmpty)
                                ? InkWell(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => SupplierPage(
                                            supplierId: product.supplierId,
                                            initialSupplierName:
                                                product.supplierName,
                                          ),
                                        ),
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(4),
                                    child: Text(
                                      product.supplierName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.primaryDark,
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.underline,
                                        decorationColor: AppTheme.primary,
                                      ),
                                    ),
                                  )
                                : Text(
                                    product.supplierName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.muted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                          )
                        else
                          const Spacer(),
                        if (product.ratingCount > 0) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${product.ratingAvg.toStringAsFixed(1)} (${product.ratingCount})',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: hasDescription ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                              height: 1.2,
                            ),
                          ),
                          if (hasDescription)
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  descriptionText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: _descriptionColor,
                                    height: 1.24,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            Formatters.currency(product.price, product.currency),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: _priceColor,
                            ),
                          ),
                        ),
                        if (onAddToCart != null)
                          IconButton(
                            onPressed: product.inStock ? onAddToCart : null,
                            tooltip: 'Add to cart',
                            style: IconButton.styleFrom(
                              backgroundColor: product.inStock
                                  ? AppTheme.primary
                                  : AppTheme.cream,
                              foregroundColor: product.inStock
                                  ? Colors.white
                                  : AppTheme.muted,
                              minimumSize: const Size(34, 34),
                              padding: EdgeInsets.zero,
                            ),
                            icon: const Icon(Icons.add_shopping_cart, size: 17),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

