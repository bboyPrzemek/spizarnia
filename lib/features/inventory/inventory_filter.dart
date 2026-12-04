import 'package:flutter/foundation.dart';

import '../../domain/models/product.dart';
import '../../domain/models/product_type.dart';
import '../../domain/models/stock_status.dart';
import '../../domain/services/stock_status_calculator.dart';

enum TypeFilter { all, food, household }

enum SortMode {
  redFirst('Najpierw kończące się'),
  nameAsc('Nazwa A–Z'),
  expirySoonest('Termin ważności');

  const SortMode(this.label);
  final String label;
}

@immutable
class InventoryFilter {
  const InventoryFilter({
    this.type = TypeFilter.all,
    this.categoryId,
    this.query = '',
    this.sort = SortMode.redFirst,
  });

  final TypeFilter type;
  final String? categoryId;
  final String query;
  final SortMode sort;
}

int _rank(Product p) => switch (StockStatusCalculator.calculate(p)) {
      StockStatus.red => 0,
      StockStatus.yellow => 1,
      StockStatus.green => 2,
    };

int _byName(Product a, Product b) =>
    a.name.toLowerCase().compareTo(b.name.toLowerCase());

int Function(Product, Product) _comparator(SortMode mode) {
  switch (mode) {
    case SortMode.redFirst:
      return (a, b) {
        final r = _rank(a).compareTo(_rank(b));
        if (r != 0) return r;
        final q = StockStatusCalculator.ratio(a)
            .compareTo(StockStatusCalculator.ratio(b));
        return q != 0 ? q : _byName(a, b);
      };
    case SortMode.nameAsc:
      return _byName;
    case SortMode.expirySoonest:
      return (a, b) {
        final ea = a.expiryDate;
        final eb = b.expiryDate;
        if (ea == null && eb == null) return _byName(a, b);
        if (ea == null) return 1; // brak terminu na koniec
        if (eb == null) return -1;
        final c = ea.compareTo(eb);
        return c != 0 ? c : _byName(a, b);
      };
  }
}

List<Product> applyInventoryFilter(List<Product> all, InventoryFilter f) {
  final q = f.query.trim().toLowerCase();
  final list = all.where((p) {
    if (f.type == TypeFilter.food && p.type != ProductType.food) return false;
    if (f.type == TypeFilter.household && p.type != ProductType.household) {
      return false;
    }
    if (f.categoryId != null && p.categoryId != f.categoryId) return false;
    if (q.isNotEmpty && !p.name.toLowerCase().contains(q)) return false;
    return true;
  }).toList();
  list.sort(_comparator(f.sort));
  return list;
}
