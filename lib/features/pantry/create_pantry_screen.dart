import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';

/// isFirst = true: użytkownik nie ma jeszcze żadnej spiżarni (ekran startowy).
class CreatePantryScreen extends ConsumerStatefulWidget {
  const CreatePantryScreen({super.key, this.isFirst = false});
  final bool isFirst;

  @override
  ConsumerState<CreatePantryScreen> createState() => _CreatePantryScreenState();
}

class _CreatePantryScreenState extends ConsumerState<CreatePantryScreen> {
  final _name = TextEditingController(text: 'Moja spiżarnia');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Podaj nazwę spiżarni');
      return;
    }
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id =
          await ref.read(pantryRepositoryProvider).create(name: name, user: user);
      ref.read(selectedPantryIdProvider.notifier).select(id);
      if (!widget.isFirst && mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = 'Nie udało się utworzyć spiżarni: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = ref.watch(authStateProvider).valueOrNull?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isFirst ? 'Witaj w Spiżarni' : 'Nowa spiżarnia'),
        actions: [
          if (widget.isFirst)
            IconButton(
              tooltip: 'Wyloguj',
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (widget.isFirst) ...[
            Text(
              'Utwórz pierwszą spiżarnię albo poproś właściciela innej spiżarni, '
              'żeby dodał Cię po adresie e-mail:',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            SelectableText(email,
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 8),
            Text('Udostępniona spiżarnia pojawi się tutaj automatycznie.',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
          ],
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Nazwa spiżarni', border: OutlineInputBorder()),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _create,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Utwórz spiżarnię'),
          ),
        ],
      ),
    );
  }
}
