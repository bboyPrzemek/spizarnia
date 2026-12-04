import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/utils/format.dart';
import '../../data/providers.dart';
import '../../data/repositories/product_repository.dart';
import '../../domain/models/category.dart';
import '../../domain/models/product.dart';
import '../../domain/models/product_input.dart';
import '../../domain/models/product_prefill.dart';
import '../../domain/models/product_type.dart';
import '../../domain/models/quantity_unit.dart';
import '../../shared/widgets/product_thumbnail.dart';

/// Nowy produkt (productId == null) albo edycja istniejącego.
class ProductFormScreen extends ConsumerWidget {
  const ProductFormScreen({super.key, this.productId, this.prefill});

  final String? productId;
  final ProductPrefill? prefill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (productId == null) return _ProductForm(prefill: prefill);

    final async = ref.watch(productByIdProvider(productId!));
    return async.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Edytuj produkt')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Edytuj produkt')),
        body: Center(child: Text('Błąd: $e')),
      ),
      data: (p) => p == null
          ? Scaffold(
              appBar: AppBar(title: const Text('Edytuj produkt')),
              body: const Center(child: Text('Nie znaleziono produktu')),
            )
          : _ProductForm(initial: p),
    );
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({this.initial, this.prefill});
  final Product? initial;
  final ProductPrefill? prefill;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _qty;
  late final TextEditingController _max;
  late final TextEditingController _barcode;

  late ProductType _type;
  String? _categoryId;
  late QuantityUnit _unit;
  DateTime? _expiry;
  String? _imageBase64;
  String? _imageUrl;
  String? _originalBarcode;
  String? _barcodeError;
  bool _saving = false;
  bool _lookingUp = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    final pre = widget.prefill;
    _name = TextEditingController(text: p?.name ?? pre?.name ?? '');
    _qty = TextEditingController(
        text: p == null ? '' : formatQuantity(p.quantity));
    _max = TextEditingController(
        text: p == null ? '' : formatQuantity(p.maxQuantity));
    _originalBarcode =
        (p != null && p.barcodes.isNotEmpty) ? p.barcodes.first : null;
    _barcode =
        TextEditingController(text: _originalBarcode ?? pre?.barcode ?? '');
    _type = p?.type ?? pre?.type ?? ProductType.food;
    _categoryId = p?.categoryId;
    _unit = p?.unit ?? QuantityUnit.pcs;
    _expiry = p?.expiryDate;
    _imageBase64 = p?.imageBase64;
    _imageUrl = p?.imageUrl ?? pre?.imageUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    _max.dispose();
    _barcode.dispose();
    super.dispose();
  }

  double? _parse(String? s) =>
      double.tryParse((s ?? '').trim().replaceAll(',', '.'));

  String? _qtyValidator(String? v) {
    final q = _parse(v);
    if (q == null) return 'Podaj liczbę';
    if (q < 0) return 'Nie może być ujemna';
    final m = _parse(_max.text);
    if (m != null && q > m) return 'Więcej niż maksimum';
    return null;
  }

  String? _maxValidator(String? v) {
    final m = _parse(v);
    if (m == null || m <= 0) return 'Podaj wartość > 0';
    return null;
  }

  Future<void> _pickImage() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Zrób zdjęcie'),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Wybierz z galerii'),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            if (_imageBase64 != null || _imageUrl != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Usuń zdjęcie'),
                onTap: () => Navigator.of(ctx).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (action == null) return;
    if (action == 'remove') {
      setState(() {
        _imageBase64 = null;
        _imageUrl = null;
      });
      return;
    }
    try {
      final path = await ref.read(imageServiceProvider).pick(
          action == 'camera' ? ImageSource.camera : ImageSource.gallery);
      if (path != null && mounted) {
        setState(() {
          _imageBase64 = path;
          _imageUrl = null;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Nie udało się pobrać zdjęcia. Sprawdź uprawnienia.')));
      }
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 20),
    );
    if (d != null) setState(() => _expiry = d);
  }

  Future<void> _scanBarcode() async {
    final code = await context.push<String>('/scan', extra: true);
    if (code != null && mounted) {
      setState(() {
        _barcode.text = code;
        _barcodeError = null;
      });
      await _lookupBarcode(code);
    }
  }

  /// Szuka kodu w lokalnej bazie i w Open Food / Beauty / Products Facts,
  /// a następnie uzupełnia nazwę (oraz zdjęcie i typ, jeśli jeszcze nie ustawione).
  Future<void> _lookupBarcode(String code) async {
    if (code.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);

    // Kod już przypisany do innego produktu?
    final existing =
        await ref.read(productRepositoryProvider).findByBarcode(code);
    if (!mounted) return;
    if (existing != null && existing.id != widget.initial?.id) {
      messenger.showSnackBar(SnackBar(
          content: Text('Ten kod ma już produkt „${existing.name}”.')));
      return;
    }

    setState(() => _lookingUp = true);
    final found = await ref.read(openFactsClientProvider).lookup(code);
    if (!mounted) return;
    setState(() => _lookingUp = false);

    if (found == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Nie znaleziono produktu w bazach online (albo brak internetu) — wpisz nazwę ręcznie.')));
      return;
    }

    final hadName = _name.text.trim().isNotEmpty;
    setState(() {
      if (_categoryId == null && found.type != _type) _type = found.type;
      if (_imageBase64 == null && _imageUrl == null) _imageUrl = found.imageUrl;
      if (!hadName) _name.text = found.name;
    });

    if (!hadName) {
      messenger.showSnackBar(
          SnackBar(content: Text('Uzupełniono nazwę: ${found.name}')));
    } else if (_name.text.trim().toLowerCase() != found.name.toLowerCase()) {
      messenger.showSnackBar(SnackBar(
        content: Text('Znaleziono: ${found.name}'),
        action: SnackBarAction(
          label: 'Użyj nazwy',
          onPressed: () {
            if (mounted) setState(() => _name.text = found.name);
          },
        ),
      ));
    }
  }

  Future<void> _addCategory() async {
    final tops = (ref.read(categoriesProvider).valueOrNull ?? const <Category>[])
        .where((c) => c.type == _type && c.parentId == null)
        .toList();
    final nameCtrl = TextEditingController();
    String? parentId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Nowa kategoria (${typeLabel(_type).toLowerCase()})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nazwa'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                value: parentId,
                decoration: const InputDecoration(
                    labelText: 'Podkategoria w… (opcjonalnie)'),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('— brak (główna kategoria)')),
                  for (final c in tops)
                    DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setLocal(() => parentId = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Anuluj')),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Dodaj')),
          ],
        ),
      ),
    );

    final name = nameCtrl.text.trim();
    if (ok != true || name.isEmpty) return;
    final id = await ref
        .read(categoryRepositoryProvider)
        .add(name: name, type: _type, parentId: parentId);
    if (mounted) setState(() => _categoryId = id);
  }

  Future<void> _save() async {
    _barcodeError = null;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(productRepositoryProvider).save(ProductInput(
            id: widget.initial?.id,
            name: _name.text.trim(),
            type: _type,
            categoryId: _categoryId!,
            quantity: _parse(_qty.text)!,
            maxQuantity: _parse(_max.text)!,
            unit: _unit,
            expiryDate: _expiry,
            imageBase64: _imageBase64,
            imageUrl: _imageUrl,
            barcode: _barcode.text.trim(),
            previousBarcode: _originalBarcode,
          ));
      if (mounted) context.pop();
    } on BarcodeTakenException catch (e) {
      setState(() => _barcodeError =
          'Ten kod ma już produkt „${e.productName}”');
      _formKey.currentState!.validate();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usunąć produkt?'),
        content: Text('„${widget.initial!.name}” zostanie usunięty z zapasów.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Anuluj')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Usuń')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(productRepositoryProvider).delete(widget.initial!.id);
      if (mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final catsAsync = ref.watch(categoriesProvider);
    final allCats = catsAsync.valueOrNull ?? const <Category>[];
    final cats =
        _orderCategories(allCats.where((c) => c.type == _type).toList());
    final catById = {for (final c in cats) c.id: c};
    String catLabel(Category c) {
      final parent = c.parentId == null ? null : catById[c.parentId];
      return parent == null ? c.name : '${parent.name} › ${c.name}';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edytuj produkt' : 'Nowy produkt'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Usuń',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickImage,
                    child: ProductThumbnail.raw(
                      imageBase64: _imageBase64,
                      imageUrl: _imageUrl,
                      type: _type,
                      size: 112,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Dotknij, aby dodać lub zmienić zdjęcie',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Nazwa', border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Podaj nazwę' : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ProductType>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                      value: ProductType.food, label: Text('Spożywcze')),
                  ButtonSegment(
                      value: ProductType.household, label: Text('Przemysłowe')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _categoryId = null;
                }),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              // klucz zmienia się przy zmianie typu / wyboru / liczby kategorii
              key: ValueKey('$_type|$_categoryId|${cats.length}'),
              value: cats.any((c) => c.id == _categoryId) ? _categoryId : null,
              decoration: const InputDecoration(
                  labelText: 'Kategoria', border: OutlineInputBorder()),
              items: [
                for (final c in cats)
                  DropdownMenuItem(value: c.id, child: Text(catLabel(c))),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? 'Wybierz kategorię' : null,
            ),
            if (catsAsync.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text('Nie udało się wczytać kategorii: ${catsAsync.error}',
                    style: TextStyle(color: theme.colorScheme.error)),
              )
            else if (cats.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text('Brak kategorii tego typu — dodaj pierwszą.',
                    style: theme.textTheme.bodySmall),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _addCategory,
                icon: const Icon(Icons.add),
                label: const Text('Nowa kategoria'),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _qty,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Ilość teraz',
                        border: OutlineInputBorder()),
                    validator: _qtyValidator,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _max,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Docelowa (max)',
                        border: OutlineInputBorder()),
                    validator: _maxValidator,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Ilość docelowa to pełny zapas (100%). Na jej podstawie liczony jest kolor statusu.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<QuantityUnit>(
              value: _unit,
              decoration: const InputDecoration(
                  labelText: 'Jednostka', border: OutlineInputBorder()),
              items: [
                for (final u in QuantityUnit.values)
                  DropdownMenuItem(value: u, child: Text(u.label)),
              ],
              onChanged: (v) => setState(() => _unit = v ?? _unit),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Termin ważności (opcjonalnie)',
                  border: const OutlineInputBorder(),
                  suffixIcon: _expiry == null
                      ? const Icon(Icons.calendar_today)
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() => _expiry = null),
                        ),
                ),
                child: Text(_expiry == null
                    ? 'Brak'
                    : DateFormat('dd.MM.yyyy').format(_expiry!)),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _barcode,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (v) => _lookupBarcode(v.trim()),
              decoration: InputDecoration(
                labelText: 'Kod kreskowy (opcjonalnie)',
                helperText:
                    'Po zeskanowaniu lub wpisaniu kodu nazwa uzupełni się automatycznie',
                border: const OutlineInputBorder(),
                suffixIcon: _lookingUp
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Pobierz dane produktu',
                            icon: const Icon(Icons.cloud_download_outlined),
                            onPressed: () =>
                                _lookupBarcode(_barcode.text.trim()),
                          ),
                          IconButton(
                            tooltip: 'Skanuj',
                            icon: const Icon(Icons.qr_code_scanner),
                            onPressed: _scanBarcode,
                          ),
                        ],
                      ),
              ),
              validator: (_) => _barcodeError,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: Text(_isEdit ? 'Zapisz zmiany' : 'Dodaj produkt'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kolejność: kategoria główna, zaraz po niej jej podkategorie.
List<Category> _orderCategories(List<Category> cats) {
  final ids = cats.map((c) => c.id).toSet();
  final result = <Category>[];
  for (final top in cats
      .where((c) => c.parentId == null || !ids.contains(c.parentId))) {
    result.add(top);
    result.addAll(cats.where((c) => c.parentId == top.id));
  }
  return result;
}
