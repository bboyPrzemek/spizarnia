import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/repositories/auth_repository.dart';

/// Pokazywany, gdy zalogowane jest konto z niepotwierdzonym adresem
/// (np. założone przed wprowadzeniem potwierdzania).
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _busy = false;
  DateTime? _lastSent;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _resend() async {
    final last = _lastSent;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 30)) {
      _snack('Poczekaj chwilę przed ponownym wysłaniem.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).sendVerificationToCurrent();
      _lastSent = DateTime.now();
      _snack('Wysłaliśmy nowy link. Sprawdź skrzynkę i folder Spam.');
    } catch (e) {
      _snack(authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      final ok = await ref.read(authRepositoryProvider).refreshCurrentUser();
      if (ok) {
        ref.invalidate(authStateProvider); // bramka odczyta potwierdzony adres
      } else {
        _snack('Adres nadal nie jest potwierdzony. Kliknij link z e-maila.');
      }
    } catch (e) {
      _snack(authErrorMessage(e));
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
        title: const Text('Potwierdź adres e-mail'),
        actions: [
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
          Icon(Icons.mark_email_unread_outlined,
              size: 64, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            'Żeby korzystać ze Spiżarni, potwierdź adres e-mail:',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 8),
          SelectableText(email,
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: theme.colorScheme.primary)),
          const SizedBox(height: 8),
          Text(
            'Kliknij link w wiadomości od Firebase (sprawdź też folder Spam), '
            'a potem stuknij „Już potwierdziłem”.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _check,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Już potwierdziłem'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _resend,
            child: const Text('Wyślij link ponownie'),
          ),
        ],
      ),
    );
  }
}
