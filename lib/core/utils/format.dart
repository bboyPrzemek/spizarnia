import '../../domain/models/product_type.dart';
import '../../domain/models/stock_status.dart';

/// 2.0 -> "2", 2.5 -> "2,5", 0.25 -> "0,25"
String formatQuantity(double v) {
  final r = (v * 100).round() / 100;
  if (r == r.roundToDouble()) return r.toInt().toString();
  return r
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll('.', ',');
}

String statusLabel(StockStatus s) => switch (s) {
      StockStatus.green => 'Dużo',
      StockStatus.yellow => 'Średnio',
      StockStatus.red => 'Kończy się',
    };

String typeLabel(ProductType t) => switch (t) {
      ProductType.food => 'Spożywcze',
      ProductType.household => 'Przemysłowe',
    };
