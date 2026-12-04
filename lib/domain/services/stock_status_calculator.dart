import '../models/product.dart';
import '../models/stock_status.dart';

class StockStatusCalculator {
  static const defaultLow = 0.25;
  static const defaultMedium = 0.60;

  static StockStatus calculate(
    Product p, {
    double globalLow = defaultLow,
    double globalMedium = defaultMedium,
  }) {
    final low = p.lowThresholdPct ?? globalLow;
    final medium = p.mediumThresholdPct ?? globalMedium;

    if (p.quantity <= 0) return StockStatus.red;
    if (p.maxQuantity <= 0) return StockStatus.green;

    final ratio = (p.quantity / p.maxQuantity).clamp(0.0, 1.0).toDouble();
    if (ratio <= low) return StockStatus.red;
    if (ratio <= medium) return StockStatus.yellow;
    return StockStatus.green;
  }

  /// Procent wypełnienia 0..1 (do paska/wskaźnika na kafelku).
  static double ratio(Product p) => p.maxQuantity <= 0
      ? 0.0
      : (p.quantity / p.maxQuantity).clamp(0.0, 1.0).toDouble();
}
