import 'product_type.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.type,
    this.parentId,
  });

  final String id;
  final String name;
  final ProductType type;
  final String? parentId;
}
