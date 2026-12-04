import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'domain/models/product_prefill.dart';
import 'features/pantry/auth_gate.dart';
import 'features/pantry/create_pantry_screen.dart';
import 'features/pantry/members_screen.dart';
import 'features/product_form/product_form_screen.dart';
import 'features/scanner/scanner_screen.dart';
import 'l10n/app_localizations.dart';

final _router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => const AuthGate(),
    ),
    GoRoute(
      path: '/product/new',
      builder: (_, state) =>
          ProductFormScreen(prefill: state.extra as ProductPrefill?),
    ),
    GoRoute(
      path: '/product/:id/edit',
      builder: (_, state) =>
          ProductFormScreen(productId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/scan',
      builder: (_, state) => ScannerScreen(pickOnly: state.extra == true),
    ),
    GoRoute(
      path: '/pantry/new',
      builder: (_, __) => const CreatePantryScreen(),
    ),
    GoRoute(
      path: '/pantry/members',
      builder: (_, __) => const PantryMembersScreen(),
    ),
  ],
);

class SpizarniaApp extends StatelessWidget {
  const SpizarniaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Spiżarnia',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: _router,
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
