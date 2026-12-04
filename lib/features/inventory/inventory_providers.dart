import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/models/category.dart';
import '../../domain/models/product.dart';
import '../../domain/models/product_type.dart';
import 'inventory_filter.dart';

class InventoryFilterNotifier extends Notifier<InventoryFilter> {
  @override
  InventoryFilter build() => const InventoryFilter();

  /// Zmiana typu zeruje wybraną kategorię.
  void setType(TypeFilter t) =>
      state = InventoryFilter(type: t, query: state.query, sort: state.sort);

  void setCategory(String? id) => state = InventoryFilter(
      type: state.type, categoryId: id, query: state.query, sort: state.sort);

  void setQuery(String q) => state = InventoryFilter(
      type: state.type, categoryId: state.categoryId, query: q, sort: state.sort);

  void setSort(SortMode s) => state = InventoryFilter(
      type: state.type,
      categoryId: state.categoryId,
      query: state.query,
      sort: s);
}

final inventoryFilterProvider =
    NotifierProvider<InventoryFilterNotifier, InventoryFilter>(
        InventoryFilterNotifier.new);

final filteredProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final filter = ref.watch(inventoryFilterProvider);
  return ref
      .watch(productsStreamProvider)
      .whenData((all) => applyInventoryFilter(all, filter));
});

/// Kategorie widoczne w pasku chipów (zależnie od wybranego typu).
final visibleCategoriesProvider = Provider<List<Category>>((ref) {
  final type = ref.watch(inventoryFilterProvider.select((f) => f.type));
  final all = ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
  return all.where((c) {
    return switch (type) {
      TypeFilter.all => true,
      TypeFilter.food => c.type == ProductType.food,
      TypeFilter.household => c.type == ProductType.household,
    };
  }).toList();
});

final categoryNamesProvider = Provider<Map<String, String>>((ref) {
  final all = ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
  return {for (final c in all) c.id: c.name};
});
