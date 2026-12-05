import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../auth/login_screen.dart';
import '../auth/verify_email_screen.dart';
import '../inventory/inventory_screen.dart';
import 'create_pantry_screen.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    return auth.when(
      loading: () => const _Splash(),
      error: (e, _) => _ErrorScreen(message: '$e'),
      data: (user) {
        if (user == null) return const LoginScreen();
        if (!user.emailVerified) {
          // W trakcie logowania/rejestracji zostajemy na ekranie logowania,
          // bo niepotwierdzony użytkownik za chwilę zostanie wylogowany.
          return ref.watch(authBusyProvider)
              ? const LoginScreen()
              : const VerifyEmailScreen();
        }
        return const _PantryGate();
      },
    );
  }
}

class _PantryGate extends ConsumerWidget {
  const _PantryGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pantries = ref.watch(myPantriesProvider);
    final creating = ref.watch(pantryCreationProvider);
    return pantries.when(
      loading: () => const _Splash(),
      error: (e, _) => _ErrorScreen(
        message:
            'Nie udało się wczytać spiżarni.\n$e\n\nSprawdź reguły Firestore (plik firestore.rules).',
        onRetry: () => ref.invalidate(myPantriesProvider),
      ),
      data: (list) => (list.isEmpty || creating)
          ? const CreatePantryScreen(isFirst: true)
          : const InventoryScreen(),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _ErrorScreen extends ConsumerWidget {
  const _ErrorScreen({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              if (onRetry != null) ...[
                FilledButton(
                    onPressed: onRetry, child: const Text('Spróbuj ponownie')),
                const SizedBox(height: 8),
              ],
              OutlinedButton(
                onPressed: () => ref.read(authRepositoryProvider).signOut(),
                child: const Text('Wyloguj'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
