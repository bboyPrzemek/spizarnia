import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/providers.dart';
import '../../domain/models/product.dart';
import '../../domain/models/product_prefill.dart';
import '../../shared/widgets/product_thumbnail.dart';
import '../inventory/widgets/quantity_sheet.dart';

enum _ScanChoice { addNew, assign }

/// pickOnly = true: skaner tylko zwraca kod (używany w formularzu).
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, this.pickOnly = false});
  final bool pickOnly;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
    ],
  );
  bool _busy = false;
  String _busyText = 'Szukam produktu…';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final code = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .where((c) => c.isNotEmpty)
        .firstOrNull;
    if (code == null) return;

    setState(() {
      _busy = true;
      _busyText = 'Szukam produktu…';
    });

    if (widget.pickOnly) {
      context.pop(code);
      return;
    }

    final repo = ref.read(productRepositoryProvider);

    // 1) Kod znany → szybka zmiana ilości.
    final existing = await repo.findByBarcode(code);
    if (!mounted) return;
    if (existing != null) {
      setState(() => _busy = false);
      await showQuantitySheet(context, existing);
      return;
    }

    // 2) Kod nieznany → próba pobrania danych z Open *Facts.
    setState(() => _busyText = 'Pobieram dane z internetu…');
    final found = await ref.read(openFactsClientProvider).lookup(code);
    if (!mounted) return;
    setState(() => _busy = false);

    final choice = await showDialog<_ScanChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nowy kod kreskowy'),
        content: Text(found != null
            ? 'Kod $code\nZnaleziono: ${found.name}'
            : 'Kod $code\nNie znaleziono produktu w bazach online (albo brak internetu).'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Anuluj')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(_ScanChoice.assign),
              child: const Text('Przypisz do istniejącego')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(_ScanChoice.addNew),
              child: const Text('Dodaj nowy')),
        ],
      ),
    );
    if (!mounted || choice == null) return;

    if (choice == _ScanChoice.addNew) {
      context.pushReplacement(
        '/product/new',
        extra: ProductPrefill(
          barcode: code,
          name: found?.name,
          imageUrl: found?.imageUrl,
          type: found?.type,
        ),
      );
      return;
    }

    // 3) Przypisanie kodu do istniejącego produktu.
    final chosen = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ProductPickerSheet(),
    );
    if (!mounted || chosen == null) return;
    await repo.addBarcode(chosen.id, code);
    final updated = await repo.getById(chosen.id);
    if (!mounted) return;
    _snack('Kod przypisany do „${chosen.name}”');
    if (updated != null) await showQuantitySheet(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(widget.pickOnly ? 'Zeskanuj kod' : 'Skanuj kod'),
        actions: [
          IconButton(
            tooltip: 'Latarka',
            icon: const Icon(Icons.flashlight_on_outlined),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error, child) => const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Brak dostępu do aparatu. Zezwól na użycie aparatu w ustawieniach telefonu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 280,
              height: 160,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: Text(
              'Skieruj aparat na kod kreskowy',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
          if (_busy)
            ColoredBox(
              color: Colors.black54,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(_busyText,
                        style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProductPickerSheet extends ConsumerStatefulWidget {
  const _ProductPickerSheet();

  @override
  ConsumerState<_ProductPickerSheet> createState() =>
      _ProductPickerSheetState();
}

class _ProductPickerSheetState extends ConsumerState<_ProductPickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(productsStreamProvider).valueOrNull ?? const <Product>[];
    final q = _q.toLowerCase();
    final list = all.where((p) => p.name.toLowerCase().contains(q)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Wybierz produkt…',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('Brak pasujących produktów'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final p = list[i];
                        return ListTile(
                          leading: ProductThumbnail(product: p, size: 40),
                          title: Text(p.name),
                          onTap: () => Navigator.of(context).pop(p),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
