import 'package:flutter/material.dart';

import '../../../core/theme/status_colors.dart';
import '../../../core/utils/format.dart';
import '../../../domain/models/product.dart';
import '../../../domain/services/stock_status_calculator.dart';
import '../../../shared/widgets/product_thumbnail.dart';

class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    required this.categoryName,
    required this.onTap,
  });

  final Product product;
  final String categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final status = StockStatusCalculator.calculate(product);
    final color = colors.of(status);
    final ratio = StockStatusCalculator.ratio(product);
    final p = product;
    final expiry = _expiryLabel(theme, colors);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  ProductThumbnail(product: p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$categoryName · ${typeLabel(p.type)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (expiry != null) expiry,
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${formatQuantity(p.quantity)} / ${formatQuantity(p.maxQuantity)} ${p.unit.label}',
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusLabel(status),
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: color, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withAlpha(46),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _expiryLabel(ThemeData theme, StatusColors colors) {
    final e = product.expiryDate;
    if (e == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(e.year, e.month, e.day);
    final days = day.difference(today).inDays;
    if (days > 7) return null;

    final text = days < 0
        ? 'Po terminie'
        : days == 0
            ? 'Ważne do dziś'
            : days == 1
                ? 'Ważne jeszcze 1 dzień'
                : 'Ważne jeszcze $days dni';
    final c = days < 0 ? colors.red : colors.yellow;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 14, color: c),
          const SizedBox(width: 4),
          Text(text, style: theme.textTheme.bodySmall?.copyWith(color: c)),
        ],
      ),
    );
  }
}
