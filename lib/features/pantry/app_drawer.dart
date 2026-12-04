import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final pantries = ref.watch(myPantriesProvider).valueOrNull ?? const [];
    final current = ref.watch(currentPantryProvider);
    final name = (user?.displayName?.isNotEmpty ?? false)
        ? user!.displayName!
        : (user?.email ?? '');

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: CircleAvatar(
                  child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(user?.email ?? '',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const Divider(),
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('Twoje spiżarnie'),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final p in pantries)
                    ListTile(
                      selected: p.id == current?.id,
                      leading: Icon(p.id == current?.id
                          ? Icons.check_circle
                          : Icons.kitchen_outlined),
                      title: Text(p.name),
                      subtitle: Text('Członków: ${p.members.length}'),
                      onTap: () {
                        ref.read(selectedPantryIdProvider.notifier).select(p.id);
                        Navigator.of(context).pop();
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: const Text('Nowa spiżarnia'),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/pantry/new');
                    },
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.group_outlined),
              title: const Text('Udostępnianie i członkowie'),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/pantry/members');
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Wyloguj'),
              onTap: () {
                Navigator.of(context).pop();
                ref.read(selectedPantryIdProvider.notifier).select(null);
                ref.read(authRepositoryProvider).signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}
