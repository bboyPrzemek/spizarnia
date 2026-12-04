import 'package:flutter_test/flutter_test.dart';
import 'package:spizarnia/domain/models/product.dart';
import 'package:spizarnia/domain/models/product_type.dart';
import 'package:spizarnia/domain/models/quantity_unit.dart';
import 'package:spizarnia/domain/models/stock_status.dart';
import 'package:spizarnia/domain/services/stock_status_calculator.dart';

Product _p(double qty, double max, {double? low, double? med}) => Product(
      id: '1',
      name: 'Test',
      type: ProductType.food,
      categoryId: '1',
      quantity: qty,
      maxQuantity: max,
      unit: QuantityUnit.pcs,
      lowThresholdPct: low,
      mediumThresholdPct: med,
    );

void main() {
  group('StockStatusCalculator', () {
    test('zero → czerwony', () {
      expect(StockStatusCalculator.calculate(_p(0, 10)), StockStatus.red);
    });

    test('granice domyślnych progów', () {
      expect(StockStatusCalculator.calculate(_p(2.5, 10)), StockStatus.red);
      expect(StockStatusCalculator.calculate(_p(2.6, 10)), StockStatus.yellow);
      expect(StockStatusCalculator.calculate(_p(6, 10)), StockStatus.yellow);
      expect(StockStatusCalculator.calculate(_p(6.1, 10)), StockStatus.green);
    });

    test('ilość powyżej maksimum → zielony (clamp)', () {
      expect(StockStatusCalculator.calculate(_p(15, 10)), StockStatus.green);
    });

    test('brak maksimum: >0 → zielony, 0 → czerwony', () {
      expect(StockStatusCalculator.calculate(_p(3, 0)), StockStatus.green);
      expect(StockStatusCalculator.calculate(_p(0, 0)), StockStatus.red);
    });

    test('progi produktu nadpisują globalne', () {
      expect(StockStatusCalculator.calculate(_p(4, 10, low: 0.45)),
          StockStatus.red);
    });
  });
}
