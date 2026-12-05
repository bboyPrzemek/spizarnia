import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/category.dart';
import '../domain/models/pantry.dart';
import '../domain/models/product.dart';
import 'remote/open_facts_client.dart';
import 'retry_stream.dart';
import 'repositories/auth_repository.dart';
import 'repositories/category_repository.dart';
import 'repositories/pantry_repository.dart';
import 'repositories/product_repository.dart';
import 'services/image_service.dart';

// ---------- Firebase / logowanie ----------
final firestoreProvider = Provider((ref) => FirebaseFirestore.instance);
final firebaseAuthProvider = Provider((ref) => FirebaseAuth.instance);

final authRepositoryProvider = Provider((ref) =>
    AuthRepository(ref.watch(firebaseAuthProvider), ref.watch(firestoreProvider)));

final authStateProvider = StreamProvider<User?>(
    (ref) => ref.watch(authRepositoryProvider).authChanges());

/// True w trakcie logowania/rejestracji, żeby bramka nie przełączała ekranów w połowie.
class AuthBusy extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool value) => state = value;
}

final authBusyProvider = NotifierProvider<AuthBusy, bool>(AuthBusy.new);

// ---------- spiżarnie ----------
final pantryRepositoryProvider =
    Provider((ref) => PantryRepository(ref.watch(firestoreProvider)));

final myPantriesProvider = StreamProvider<List<Pantry>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const <Pantry>[]);
  final repo = ref.watch(pantryRepositoryProvider);
  return retryingStream(() => repo.watchMine(uid));
});

class SelectedPantryId extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

final selectedPantryIdProvider =
    NotifierProvider<SelectedPantryId, String?>(SelectedPantryId.new);

/// Tworzenie spiżarni. `state == true` w trakcie zapisu. Dopóki trwa, bramka
/// nie otwiera listy produktów, żeby nie czytać danych, których serwer jeszcze nie ma.
class PantryCreation extends Notifier<bool> {
  @override
  bool build() => false;

  Future<String> create(String name) async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) throw StateError('Brak zalogowanego użytkownika');
    state = true;
    try {
      final id = await ref
          .read(pantryRepositoryProvider)
          .create(name: name, user: user);
      ref.read(selectedPantryIdProvider.notifier).select(id);
      return id;
    } finally {
      state = false;
    }
  }
}

final pantryCreationProvider =
    NotifierProvider<PantryCreation, bool>(PantryCreation.new);

/// Aktualnie wybrana spiżarnia (domyślnie pierwsza z listy).
final currentPantryProvider = Provider<Pantry?>((ref) {
  final list = ref.watch(myPantriesProvider).valueOrNull ?? const <Pantry>[];
  if (list.isEmpty) return null;
  final sel = ref.watch(selectedPantryIdProvider);
  return list.firstWhere((p) => p.id == sel, orElse: () => list.first);
});

final currentPantryIdProvider =
    Provider<String?>((ref) => ref.watch(currentPantryProvider)?.id);

// ---------- produkty i kategorie wybranej spiżarni ----------
final productRepositoryProvider = Provider((ref) => ProductRepository(
    ref.watch(firestoreProvider), ref.watch(currentPantryIdProvider) ?? '_none'));

final categoryRepositoryProvider = Provider((ref) => CategoryRepository(
    ref.watch(firestoreProvider), ref.watch(currentPantryIdProvider) ?? '_none'));

final productsStreamProvider = StreamProvider<List<Product>>((ref) {
  if (ref.watch(currentPantryIdProvider) == null) {
    return Stream.value(const <Product>[]);
  }
  final repo = ref.watch(productRepositoryProvider);
  return retryingStream(() => repo.watchAll());
});

final categoriesProvider = StreamProvider<List<Category>>((ref) {
  if (ref.watch(currentPantryIdProvider) == null) {
    return Stream.value(const <Category>[]);
  }
  final repo = ref.watch(categoryRepositoryProvider);
  return retryingStream(() => repo.watchAll());
});

/// Pojedynczy produkt (z kodami) do edycji. autoDispose = zawsze świeże dane.
final productByIdProvider = FutureProvider.autoDispose.family<Product?, String>(
    (ref, id) => ref.watch(productRepositoryProvider).getById(id));

// ---------- reszta ----------
final dioProvider = Provider<Dio>((ref) => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
      headers: {'User-Agent': 'Spizarnia/0.1 (Flutter; home inventory app)'},
    )));

final openFactsClientProvider =
    Provider((ref) => OpenFactsClient(ref.watch(dioProvider)));

final imageServiceProvider = Provider((ref) => ImageService());
