import 'package:flutter_test/flutter_test.dart';
import 'package:spizarnia/domain/models/product.dart';
import 'package:spizarnia/domain/models/product_type.dart';
import 'package:spizarnia/domain/models/quantity_unit.dart';
import 'package:spizarnia/features/inventory/inventory_filter.dart';

Product _p(
  String id,
  String name,
  double qty,
  double max, {
  ProductType type = ProductType.food,
  String cat = '1',
  DateTime? expiry,
}) =>
    Product(
      id: id,
      name: name,
      type: type,
      categoryId: cat,
      quantity: qty,
      maxQuantity: max,
      unit: QuantityUnit.pcs,
      expiryDate: expiry,
    );

List<String> _names(List<Product> l) => l.map((p) => p.name).toList();

void main() {
  final green = _p('a', 'Ryż', 9, 10);
  final red = _p('b', 'Masło', 1, 10);
  final yellow = _p('c', 'Makaron', 5, 10);
  final soap = _p('d', 'Mydło', 8, 10, type: ProductType.household, cat: '2');

  test('czerwone najpierw, potem żółte, potem zielone', () {
    final r = applyInventoryFilter([green, red, yellow], const InventoryFilter());
    expect(_names(r), ['Masło', 'Makaron', 'Ryż']);
  });

  test('filtr typu', () {
    final r = applyInventoryFilter(
        [green, soap], const InventoryFilter(type: TypeFilter.household));
    expect(_names(r), ['Mydło']);
  });

  test('filtr kategorii', () {
    final r = applyInventoryFilter(
        [green, red, soap], const InventoryFilter(categoryId: '2'));
    expect(_names(r), ['Mydło']);
  });

  test('wyszukiwanie ignoruje wielkość liter', () {
    final r = applyInventoryFilter(
        [green, red, yellow], const InventoryFilter(query: 'MAK'));
    expect(_names(r), ['Makaron']);
  });

  test('sortowanie po terminie: brak terminu na końcu', () {
    final soon = _p('e', 'Jogurt', 3, 4, expiry: DateTime(2030, 1, 1));
    final later = _p('f', 'Ser', 3, 4, expiry: DateTime(2030, 2, 1));
    final r = applyInventoryFilter([green, later, soon],
        const InventoryFilter(sort: SortMode.expirySoonest));
    expect(_names(r), ['Jogurt', 'Ser', 'Ryż']);
  });
}
