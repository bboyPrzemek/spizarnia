import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models/product.dart';
import '../../domain/models/product_input.dart';
import '../../domain/models/product_type.dart';
import '../../domain/models/quantity_unit.dart';

class BarcodeTakenException implements Exception {
  BarcodeTakenException(this.productName);
  final String productName;
}

/// Zapis czeka na potwierdzenie serwera maksymalnie kilka sekund.
/// Bez internetu Firestore zapamiętuje zmianę i wyśle ją później,
/// więc timeout nie jest błędem.
Future<void> commitWrite(Future<void> write) async {
  try {
    await write.timeout(const Duration(seconds: 3));
  } on TimeoutException {
    // zapis w kolejce offline
  }
}

class ProductRepository {
  ProductRepository(this._fs, this._pantryId);
  final FirebaseFirestore _fs;
  final String _pantryId;

  DocumentReference<Map<String, dynamic>> get _pantry =>
      _fs.collection('pantries').doc(_pantryId);
  CollectionReference<Map<String, dynamic>> get _col =>
      _pantry.collection('products');

  Stream<List<Product>> watchAll() =>
      _col.snapshots().map((s) => s.docs.map(_fromDoc).toList());

  Future<Product?> getById(String id) async {
    final d = await _col.doc(id).get();
    return d.exists ? _fromDoc(d) : null;
  }

  Future<Product?> findByBarcode(String code) async {
    final q = await _col.where('barcodes', arrayContains: code).limit(1).get();
    return q.docs.isEmpty ? null : _fromDoc(q.docs.first);
  }

  Future<void> updateQuantity(String id, double quantity) {
    return commitWrite(_col.doc(id).update({
      'quantity': quantity,
      'updatedAt': FieldValue.serverTimestamp(),
    }));
  }

  /// Zapis z formularza (nowy lub edycja). Rzuca [BarcodeTakenException],
  /// gdy kod należy już do innego produktu.
  Future<String> save(ProductInput i) async {
    final code = i.barcode?.trim();
    final hasCode = code != null && code.isNotEmpty;

    if (hasCode) {
      final q =
          await _col.where('barcodes', arrayContains: code).limit(1).get();
      if (q.docs.isNotEmpty && q.docs.first.id != i.id) {
        throw BarcodeTakenException(
            (q.docs.first.data()['name'] as String?) ?? '?');
      }
    }

    final ref = i.id == null ? _col.doc() : _col.doc(i.id);

    var barcodes = <String>[];
    if (i.id != null) {
      final snap = await ref.get();
      barcodes = List<String>.from(snap.data()?['barcodes'] ?? const []);
    }
    final prev = i.previousBarcode;
    if (prev != null && prev != code) barcodes.remove(prev);
    if (hasCode && !barcodes.contains(code)) barcodes.add(code);

    final data = <String, Object?>{
      'name': i.name,
      'type': i.type.name,
      'categoryId': i.categoryId,
      'quantity': i.quantity,
      'maxQuantity': i.maxQuantity,
      'unit': i.unit.name,
      'expiryDate':
          i.expiryDate == null ? null : Timestamp.fromDate(i.expiryDate!),
      'imageBase64': i.imageBase64,
      'imageUrl': i.imageUrl,
      'barcodes': barcodes,
      'updatedAt': FieldValue.serverTimestamp(),
      if (i.id == null) 'createdAt': FieldValue.serverTimestamp(),
    };
    await commitWrite(ref.set(data, SetOptions(merge: true)));
    return ref.id;
  }

  Future<void> addBarcode(String productId, String code) {
    return commitWrite(_col.doc(productId).update({
      'barcodes': FieldValue.arrayUnion([code]),
    }));
  }

  Future<void> delete(String id) => commitWrite(_col.doc(id).delete());

  /// Przykładowe dane do szybkiego przetestowania listy.
  Future<void> seedDemoData() async {
    final cats = await _pantry.collection('categories').get();
    final byName = {
      for (final c in cats.docs) (c.data()['name'] as String? ?? ''): c.id
    };
    final now = DateTime.now();

    final demo = <(String, String, ProductType, double, double, QuantityUnit, int?)>[
      ('Mleko 2%', 'Nabiał', ProductType.food, 5.0, 6.0, QuantityUnit.l, 5),
      ('Masło', 'Nabiał', ProductType.food, 1.0, 4.0, QuantityUnit.pcs, 2),
      ('Jogurt naturalny', 'Nabiał', ProductType.food, 3.0, 8.0, QuantityUnit.pcs, -1),
      ('Mąka pszenna', 'Sypkie i makarony', ProductType.food, 0.4, 2.0, QuantityUnit.kg, null),
      ('Makaron spaghetti', 'Sypkie i makarony', ProductType.food, 2.0, 5.0, QuantityUnit.pack, null),
      ('Ryż', 'Sypkie i makarony', ProductType.food, 900.0, 1000.0, QuantityUnit.g, null),
      ('Płyn do naczyń', 'Środki czystości', ProductType.household, 300.0, 750.0, QuantityUnit.ml, null),
      ('Proszek do prania', 'Chemia gospodarcza', ProductType.household, 200.0, 3000.0, QuantityUnit.g, null),
      ('Papier toaletowy', 'Papier i artykuły papiernicze', ProductType.household, 12.0, 16.0, QuantityUnit.roll, null),
      ('Szampon', 'Kosmetyki i higiena', ProductType.household, 150.0, 400.0, QuantityUnit.ml, null),
    ];

    final batch = _fs.batch();
    for (final d in demo) {
      final catId = byName[d.$2];
      if (catId == null) continue;
      final days = d.$7;
      batch.set(_col.doc(), {
        'name': d.$1,
        'type': d.$3.name,
        'categoryId': catId,
        'quantity': d.$4,
        'maxQuantity': d.$5,
        'unit': d.$6.name,
        'expiryDate':
            days == null ? null : Timestamp.fromDate(now.add(Duration(days: days))),
        'barcodes': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await commitWrite(batch.commit());
  }

  Product _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};
    final exp = m['expiryDate'];
    return Product(
      id: d.id,
      name: (m['name'] as String?) ?? '',
      type: ProductType.values.byName((m['type'] as String?) ?? 'food'),
      categoryId: (m['categoryId'] as String?) ?? '',
      quantity: ((m['quantity'] as num?) ?? 0).toDouble(),
      maxQuantity: ((m['maxQuantity'] as num?) ?? 1).toDouble(),
      unit: QuantityUnit.values.byName((m['unit'] as String?) ?? 'pcs'),
      expiryDate: exp is Timestamp ? exp.toDate() : null,
      imageBase64: m['imageBase64'] as String?,
      imageUrl: m['imageUrl'] as String?,
      lowThresholdPct: (m['lowThresholdPct'] as num?)?.toDouble(),
      mediumThresholdPct: (m['mediumThresholdPct'] as num?)?.toDouble(),
      barcodes: List<String>.from(m['barcodes'] ?? const []),
    );
  }
}
