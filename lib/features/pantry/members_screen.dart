import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/repositories/pantry_repository.dart';
import '../../domain/models/pantry.dart';

class PantryMembersScreen extends ConsumerStatefulWidget {
  const PantryMembersScreen({super.key});

  @override
  ConsumerState<PantryMembersScreen> createState() =>
      _PantryMembersScreenState();
}

class _PantryMembersScreenState extends ConsumerState<PantryMembersScreen> {
  final _email = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String title, String text, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Anuluj')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _add(Pantry pantry) async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      _snack('Podaj poprawny adres e-mail');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(pantryRepositoryProvider).addMemberByEmail(pantry, email);
      _email.clear();
      _snack('Dodano $email do spiżarni');
    } on UserNotFoundException {
      _snack(
          'Nie ma konta z adresem $email. Poproś tę osobę o założenie konta w aplikacji, a potem dodaj ją ponownie.');
    } on AlreadyMemberException {
      _snack('Ta osoba już jest w spiżarni.');
    } catch (e) {
      _snack('Nie udało się dodać osoby: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Pantry pantry, PantryMember m) async {
    final ok = await _confirm('Usunąć osobę?',
        '${m.name} straci dostęp do spiżarni „${pantry.name}”.', 'Usuń');
    if (!ok) return;
    try {
      await ref.read(pantryRepositoryProvider).removeMember(pantry.id, m.uid);
    } catch (e) {
      _snack('Nie udało się usunąć: $e');
    }
  }

  Future<void> _leave(Pantry pantry, String uid) async {
    final ok = await _confirm('Opuścić spiżarnię?',
        'Stracisz dostęp do spiżarni „${pantry.name}”. Właściciel może Cię dodać ponownie.',
        'Opuść');
    if (!ok) return;
    try {
      await ref.read(pantryRepositoryProvider).removeMember(pantry.id, uid);
      ref.read(selectedPantryIdProvider.notifier).select(null);
      if (mounted) context.pop();
    } catch (e) {
      _snack('Nie udało się opuścić spiżarni: $e');
    }
  }

  Future<void> _deletePantry(Pantry pantry) async {
    final ok = await _confirm(
        'Usunąć spiżarnię?',
        'Spiżarnia „${pantry.name}” wraz ze wszystkimi produktami zostanie usunięta dla wszystkich członków. Tej operacji nie da się cofnąć.',
        'Usuń na stałe');
    if (!ok) return;
    try {
      await ref.read(pantryRepositoryProvider).delete(pantry.id);
      ref.read(selectedPantryIdProvider.notifier).select(null);
      if (mounted) context.pop();
    } catch (e) {
      _snack('Nie udało się usunąć spiżarni: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pantry = ref.watch(currentPantryProvider);
    final user = ref.watch(authStateProvider).valueOrNull;
    if (pantry == null || user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Członkowie')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final isOwner = pantry.isOwner(user.uid);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('Spiżarnia: ${pantry.name}')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Członkowie (${pantry.members.length})',
                style: theme.textTheme.titleMedium),
          ),
          for (final m in pantry.members)
            ListTile(
              leading: CircleAvatar(
                child: Text(m.name.isEmpty ? '?' : m.name[0].toUpperCase()),
              ),
              title: Text(m.uid == user.uid ? '${m.name} (Ty)' : m.name),
              subtitle: Text(m.email),
              trailing: m.isOwner
                  ? const Chip(label: Text('Właściciel'))
                  : (isOwner
                      ? IconButton(
                          tooltip: 'Usuń z spiżarni',
                          icon: const Icon(Icons.person_remove_outlined),
                          onPressed: () => _remove(pantry, m),
                        )
                      : null),
            ),
          const Divider(height: 32),
          if (isOwner)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dodaj osobę', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Wpisz adres e-mail, którego ta osoba użyła przy zakładaniu konta. '
                    'Dodana osoba może dodawać, edytować i usuwać produkty oraz kategorie.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    onSubmitted: (_) => _busy ? null : _add(pantry),
                    decoration: InputDecoration(
                      labelText: 'Adres e-mail',
                      border: const OutlineInputBorder(),
                      suffixIcon: _busy
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2)),
                            )
                          : IconButton(
                              tooltip: 'Dodaj',
                              icon: const Icon(Icons.person_add_alt_1),
                              onPressed: () => _add(pantry),
                            ),
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Osoby w spiżarni dodaje i usuwa jej właściciel. '
                'Ty możesz zarządzać produktami i kategoriami.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: isOwner
                ? OutlinedButton.icon(
                    onPressed: () => _deletePantry(pantry),
                    icon: Icon(Icons.delete_forever,
                        color: theme.colorScheme.error),
                    label: Text('Usuń spiżarnię',
                        style: TextStyle(color: theme.colorScheme.error)),
                  )
                : OutlinedButton.icon(
                    onPressed: () => _leave(pantry, user.uid),
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text('Opuść spiżarnię'),
                  ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
