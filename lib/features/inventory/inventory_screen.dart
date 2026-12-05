import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import 'inventory_filter.dart';
import 'inventory_providers.dart';
import '../pantry/app_drawer.dart';
import 'widgets/product_tile.dart';
import 'widgets/quantity_sheet.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(filteredProductsProvider);
    final filter = ref.watch(inventoryFilterProvider);
    final notifier = ref.read(inventoryFilterProvider.notifier);
    final categoryNames = ref.watch(categoryNamesProvider);

    final pantryName = ref.watch(currentPantryProvider)?.name ?? 'Spiżarnia';

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text(pantryName),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Skanuj kod',
            onPressed: () => context.push('/scan'),
          ),
          PopupMenuButton<SortMode>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sortowanie',
            initialValue: filter.sort,
            onSelected: notifier.setSort,
            itemBuilder: (_) => [
              for (final m in SortMode.values)
                PopupMenuItem(value: m, child: Text(m.label)),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: SearchBar(
              hintText: 'Szukaj produktu…',
              leading: const Icon(Icons.search),
              onChanged: notifier.setQuery,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<TypeFilter>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: TypeFilter.all, label: Text('Wszystkie')),
                  ButtonSegment(
                      value: TypeFilter.food, label: Text('Spożywcze')),
                  ButtonSegment(
                      value: TypeFilter.household, label: Text('Przemysłowe')),
                ],
                selected: {filter.type},
                onSelectionChanged: (s) => notifier.setType(s.first),
              ),
            ),
          ),
          const _CategoryChips(),
          Expanded(
            child: products.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Błąd: $e', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          ref.invalidate(productsStreamProvider);
                          ref.invalidate(categoriesProvider);
                        },
                        child: const Text('Spróbuj ponownie'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  final noProducts =
                      ref.watch(productsStreamProvider).valueOrNull?.isEmpty ??
                          true;
                  return _EmptyState(noProducts: noProducts);
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final p = list[i];
                    return ProductTile(
                      product: p,
                      categoryName: categoryNames[p.categoryId] ?? '—',
                      onTap: () => showQuantitySheet(context, p),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/product/new'),
        icon: const Icon(Icons.add),
        label: const Text('Dodaj'),
      ),
    );
  }
}

class _CategoryChips extends ConsumerWidget {
  const _CategoryChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(visibleCategoriesProvider);
    final selected =
        ref.watch(inventoryFilterProvider.select((f) => f.categoryId));
    final notifier = ref.read(inventoryFilterProvider.notifier);

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Wszystkie kategorie'),
              selected: selected == null,
              onSelected: (_) => notifier.setCategory(null),
            ),
          ),
          for (final c in cats)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(c.name),
                selected: selected == c.id,
                onSelected: (_) => notifier.setCategory(c.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState({required this.noProducts});
  final bool noProducts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              noProducts ? Icons.inventory_2_outlined : Icons.search_off,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              noProducts ? 'Brak produktów' : 'Nic nie pasuje do filtrów',
              style: theme.textTheme.titleMedium,
            ),
            if (noProducts) ...[
              const SizedBox(height: 8),
              Text(
                'Dodaj pierwszy produkt przyciskiem poniżej albo zeskanuj kod kreskowy.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
