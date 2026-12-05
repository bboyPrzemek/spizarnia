import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/models/pantry.dart';
import 'product_repository.dart' show commitWrite;

class UserNotFoundException implements Exception {
  UserNotFoundException(this.email);
  final String email;
}

class AlreadyMemberException implements Exception {}

class PantryRepository {
  PantryRepository(this._fs);
  final FirebaseFirestore _fs;

  CollectionReference<Map<String, dynamic>> get _col =>
      _fs.collection('pantries');

  /// Spiżarnie, do których należy użytkownik (własne i udostępnione).
  Stream<List<Pantry>> watchMine(String uid) {
    return _col.where('memberIds', arrayContains: uid).snapshots().map((s) {
      final list = s.docs.map(_fromDoc).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Czeka na potwierdzenie zapisu przez serwer. Jest to potrzebne, zanim ktokolwiek
  /// zacznie czytać podkolekcje nowej spiżarni: reguły sprawdzają jej istnienie
  /// na serwerze, więc odczyt przed zapisem kończy się błędem permission-denied.
  Future<void> _acked(Future<void> write) async {
    try {
      await write.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw Exception(
          'Brak połączenia z serwerem. Spróbuj ponownie, gdy będziesz online.');
    }
  }

  Future<String> create({required String name, required User user}) async {
    final ref = _col.doc();
    final email = (user.email ?? '').toLowerCase();

    await _acked(ref.set({
      'name': name.trim(),
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'members': {
        user.uid: {
          'email': email,
          'name': user.displayName ?? email,
          'role': 'owner',
        },
      },
      'createdAt': FieldValue.serverTimestamp(),
    }));

    // Kategorie startowe (osobny zapis, bo reguły sprawdzają członkostwo).
    const food = [
      'Nabiał', 'Pieczywo', 'Mięso i ryby', 'Warzywa i owoce',
      'Sypkie i makarony', 'Konserwy', 'Przyprawy', 'Napoje', 'Słodycze',
    ];
    const household = [
      'Chemia gospodarcza', 'Środki czystości', 'Kosmetyki i higiena',
      'Papier i artykuły papiernicze', 'Akcesoria domowe',
    ];
    final batch = _fs.batch();
    var i = 0;
    for (final n in food) {
      batch.set(ref.collection('categories').doc(),
          {'name': n, 'type': 'food', 'parentId': null, 'sortOrder': i++});
    }
    for (final n in household) {
      batch.set(ref.collection('categories').doc(),
          {'name': n, 'type': 'household', 'parentId': null, 'sortOrder': i++});
    }
    await _acked(batch.commit());
    return ref.id;
  }

  /// Dodaje istniejącego użytkownika (po adresie e-mail) do spiżarni.
  Future<void> addMemberByEmail(Pantry pantry, String email) async {
    final e = email.trim().toLowerCase();
    final q = await _fs
        .collection('users')
        .where('email', isEqualTo: e)
        .limit(1)
        .get();
    if (q.docs.isEmpty) throw UserNotFoundException(e);

    final u = q.docs.first;
    final uid = u.id;
    if (pantry.members.any((m) => m.uid == uid)) throw AlreadyMemberException();

    final name = (u.data()['displayName'] as String?) ?? e;
    await commitWrite(_col.doc(pantry.id).update({
      'memberIds': FieldValue.arrayUnion([uid]),
      'members.$uid': {'email': e, 'name': name, 'role': 'member'},
    }));
  }

  /// Usunięcie członka (właściciel) albo opuszczenie spiżarni (członek).
  Future<void> removeMember(String pantryId, String uid) {
    return commitWrite(_col.doc(pantryId).update({
      'memberIds': FieldValue.arrayRemove([uid]),
      'members.$uid': FieldValue.delete(),
    }));
  }

  /// Usuwa spiżarnię razem z produktami i kategoriami (tylko właściciel).
  Future<void> delete(String pantryId) async {
    final ref = _col.doc(pantryId);
    for (final sub in ['products', 'categories']) {
      final snap = await ref.collection(sub).get();
      final docs = snap.docs;
      for (var i = 0; i < docs.length; i += 400) {
        final batch = _fs.batch();
        for (final d in docs.skip(i).take(400)) {
          batch.delete(d.reference);
        }
        await commitWrite(batch.commit());
      }
    }
    await commitWrite(ref.delete());
  }

  Pantry _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};
    final raw = (m['members'] as Map?) ?? const {};
    final members = raw.entries.map((e) {
      final v = (e.value as Map?) ?? const {};
      return PantryMember(
        uid: e.key as String,
        email: (v['email'] as String?) ?? '',
        name: (v['name'] as String?) ?? '',
        role: (v['role'] as String?) ?? 'member',
      );
    }).toList()
      ..sort((a, b) {
        if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return Pantry(
      id: d.id,
      name: (m['name'] as String?) ?? 'Spiżarnia',
      ownerId: (m['ownerId'] as String?) ?? '',
      members: members,
    );
  }
}
