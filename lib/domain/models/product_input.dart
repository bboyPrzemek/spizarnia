import 'product_type.dart';
import 'quantity_unit.dart';

/// Dane z formularza (dodawanie i edycja).
class ProductInput {
  const ProductInput({
    this.id,
    required this.name,
    required this.type,
    required this.categoryId,
    required this.quantity,
    required this.maxQuantity,
    required this.unit,
    this.expiryDate,
    this.imageBase64,
    this.imageUrl,
    this.barcode,
    this.previousBarcode,
  });

  final String? id;
  final String name;
  final ProductType type;
  final String categoryId;
  final double quantity;
  final double maxQuantity;
  final QuantityUnit unit;
  final DateTime? expiryDate;
  final String? imageBase64;
  final String? imageUrl;
  final String? barcode;
  final String? previousBarcode;
}
