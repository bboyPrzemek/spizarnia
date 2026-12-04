import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/status_colors.dart';
import '../../../core/utils/format.dart';
import '../../../data/providers.dart';
import '../../../domain/models/product.dart';
import '../../../domain/services/stock_status_calculator.dart';
import '../../../shared/widgets/product_thumbnail.dart';

Future<void> showQuantitySheet(BuildContext context, Product product) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => QuantitySheet(product: product),
  );
}

class QuantitySheet extends ConsumerStatefulWidget {
  const QuantitySheet({super.key, required this.product});
  final Product product;

  @override
  ConsumerState<QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends ConsumerState<QuantitySheet> {
  late double _value = widget.product.quantity;

  double get _max {
    final m = math.max(widget.product.maxQuantity, widget.product.quantity);
    return m <= 0 ? 1.0 : m;
  }

  double get _step => widget.product.unit.defaultStep;

  int? get _divisions {
    final d = (_max / _step).round();
    return (d < 1 || d > 200) ? null : d;
  }

  double _round(double v) => (v * 100).round() / 100;

  void _save(double v) {
    ref
        .read(productRepositoryProvider)
        .updateQuantity(widget.product.id, _round(v));
  }

  void _nudge(double delta) {
    final v = _round((_value + delta).clamp(0.0, _max).toDouble());
    setState(() => _value = v);
    _save(v);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final status = StockStatusCalculator.calculate(p.copyWith(quantity: _value));
    final color = colors.of(status);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProductThumbnail(product: p, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    p.name,
                    style: theme.textTheme.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                '${formatQuantity(_value)} ${p.unit.label}',
                style: theme.textTheme.displaySmall
                    ?.copyWith(color: color, fontWeight: FontWeight.bold),
              ),
            ),
            Center(
              child: Text(
                '${statusLabel(status)} · cel: ${formatQuantity(p.maxQuantity)} ${p.unit.label}',
                style: theme.textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Mniej',
                  onPressed: _value <= 0 ? null : () => _nudge(-_step),
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: Slider(
                    value: _value.clamp(0.0, _max).toDouble(),
                    min: 0,
                    max: _max,
                    divisions: _divisions,
                    label: formatQuantity(_value),
                    activeColor: color,
                    onChanged: (v) => setState(() => _value = _round(v)),
                    onChangeEnd: _save,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Więcej',
                  onPressed: _value >= _max ? null : () => _nudge(_step),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('0', style: theme.textTheme.bodySmall),
                  Text(formatQuantity(_max), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      router.push('/product/${p.id}/edit');
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edytuj'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Gotowe'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
