import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models/category.dart';
import '../../domain/models/product_type.dart';
import 'product_repository.dart' show commitWrite;

class CategoryRepository {
  CategoryRepository(this._fs, this._pantryId);
  final FirebaseFirestore _fs;
  final String _pantryId;

  CollectionReference<Map<String, dynamic>> get _col =>
      _fs.collection('pantries').doc(_pantryId).collection('categories');

  Stream<List<Category>> watchAll() => _col
      .orderBy('sortOrder')
      .snapshots()
      .map((s) => s.docs.map(_fromDoc).toList());

  /// Dodaje kategorię (lub podkategorię). Jeśli taka już istnieje
  /// (ta sama nazwa, typ i rodzic), zwraca id istniejącej.
  Future<String> add({
    required String name,
    required ProductType type,
    String? parentId,
  }) async {
    final clean = name.trim();
    final all = await _col.get();

    var maxOrder = 0;
    for (final d in all.docs) {
      final m = d.data();
      final order = (m['sortOrder'] as num?)?.toInt() ?? 0;
      if (order > maxOrder) maxOrder = order;
      if ((m['name'] as String? ?? '').toLowerCase() == clean.toLowerCase() &&
          m['type'] == type.name &&
          (m['parentId'] as String?) == parentId) {
        return d.id;
      }
    }

    final ref = _col.doc();
    await commitWrite(ref.set({
      'name': clean,
      'type': type.name,
      'parentId': parentId,
      'sortOrder': maxOrder + 1,
    }));
    return ref.id;
  }

  Category _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};
    return Category(
      id: d.id,
      name: (m['name'] as String?) ?? '',
      type: ProductType.values.byName((m['type'] as String?) ?? 'food'),
      parentId: m['parentId'] as String?,
    );
  }
}
