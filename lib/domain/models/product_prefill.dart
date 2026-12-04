import 'product_type.dart';

/// Dane do wstępnego wypełnienia formularza (np. po skanie kodu).
class ProductPrefill {
  const ProductPrefill({this.barcode, this.name, this.imageUrl, this.type});

  final String? barcode;
  final String? name;
  final String? imageUrl;
  final ProductType? type;
}
