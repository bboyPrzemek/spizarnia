import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/repositories/auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hidePassword = true;
  bool _needsVerification = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final busyFlag = ref.read(authBusyProvider.notifier);
    final auth = ref.read(authRepositoryProvider);
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
      _needsVerification = false;
    });
    busyFlag.set(true);
    try {
      if (_register) {
        await auth.register(_name.text, _email.text, _password.text);
        if (mounted) {
          setState(() {
            _register = false;
            _password.clear();
            _info =
                'Konto utworzone. Wysłaliśmy link potwierdzający na adres ${_email.text.trim()}. '
                'Kliknij go (sprawdź też folder Spam), a potem zaloguj się.';
          });
        }
      } else {
        await auth.signIn(_email.text, _password.text);
        // Po zalogowaniu ekran zmieni się automatycznie (AuthGate).
      }
    } on EmailNotVerifiedException catch (e) {
      if (mounted) {
        setState(() {
          _needsVerification = true;
          _error =
              'Adres ${e.email} nie został jeszcze potwierdzony. Kliknij link z e-maila, który wysłaliśmy po rejestracji.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } finally {
      busyFlag.set(false);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendVerification() async {
    if (!_formKey.currentState!.validate()) return;
    final busyFlag = ref.read(authBusyProvider.notifier);
    final auth = ref.read(authRepositoryProvider);
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    busyFlag.set(true);
    try {
      final sent = await auth.resendVerification(_email.text, _password.text);
      if (sent && mounted) {
        setState(() {
          _needsVerification = false;
          _info =
              'Wysłaliśmy nowy link na adres ${_email.text.trim()}. Sprawdź skrzynkę i folder Spam.';
        });
      }
      // sent == false: adres już potwierdzony, użytkownik jest zalogowany.
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } finally {
      busyFlag.set(false);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error =
          'Wpisz adres e-mail, na który wysłać link do zmiany hasła.');
      return;
    }
    try {
      await ref.read(authRepositoryProvider).resetPassword(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Wysłano link do zmiany hasła na $email')));
      }
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.kitchen_outlined,
                        size: 64, color: theme.colorScheme.primary),
                    const SizedBox(height: 8),
                    Text('Spiżarnia',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      _register ? 'Załóż konto' : 'Zaloguj się',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    if (_info != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(_info!,
                            style: TextStyle(
                                color: theme.colorScheme.onPrimaryContainer)),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_register) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                            labelText: 'Imię lub pseudonim',
                            border: OutlineInputBorder()),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Podaj imię'
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(
                          labelText: 'Adres e-mail',
                          border: OutlineInputBorder()),
                      validator: (v) => (v == null || !v.contains('@'))
                          ? 'Podaj poprawny adres e-mail'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      onFieldSubmitted: (_) => _busy ? null : _submit(),
                      decoration: InputDecoration(
                        labelText: 'Hasło',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_hidePassword
                              ? Icons.visibility
                              : Icons.visibility_off),
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'Hasło musi mieć co najmniej 6 znaków'
                          : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!,
                          style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_register ? 'Załóż konto' : 'Zaloguj się'),
                    ),
                    if (_needsVerification) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _resendVerification,
                        icon: const Icon(Icons.mark_email_unread_outlined),
                        label: const Text('Wyślij link potwierdzający ponownie'),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _register = !_register;
                                _error = null;
                                _info = null;
                                _needsVerification = false;
                              }),
                      child: Text(_register
                          ? 'Mam już konto — zaloguj się'
                          : 'Nie mam konta — załóż je'),
                    ),
                    if (!_register)
                      TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('Nie pamiętam hasła'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
