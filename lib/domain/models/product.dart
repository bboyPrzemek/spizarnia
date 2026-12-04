import 'product_type.dart';
import 'quantity_unit.dart';

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.type,
    required this.categoryId,
    required this.quantity,
    required this.maxQuantity,
    required this.unit,
    this.expiryDate,
    this.imageBase64,
    this.imageUrl,
    this.lowThresholdPct,
    this.mediumThresholdPct,
    this.barcodes = const [],
  });

  final String id;
  final String name;
  final ProductType type;
  final String categoryId;
  final double quantity;
  final double maxQuantity;
  final QuantityUnit unit;
  final DateTime? expiryDate;

  /// Mała miniatura zapisana w dokumencie (dzięki temu widzą ją wszyscy członkowie).
  final String? imageBase64;
  final String? imageUrl;
  final double? lowThresholdPct;
  final double? mediumThresholdPct;
  final List<String> barcodes;

  Product copyWith({double? quantity}) => Product(
        id: id,
        name: name,
        type: type,
        categoryId: categoryId,
        quantity: quantity ?? this.quantity,
        maxQuantity: maxQuantity,
        unit: unit,
        expiryDate: expiryDate,
        imageBase64: imageBase64,
        imageUrl: imageUrl,
        lowThresholdPct: lowThresholdPct,
        mediumThresholdPct: mediumThresholdPct,
        barcodes: barcodes,
      );
}
