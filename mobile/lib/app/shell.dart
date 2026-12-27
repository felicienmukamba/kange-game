import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../app/di.dart';
import '../core/realtime/realtime_client.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/brand.dart';
import '../features/quests/presentation/quests_cubit.dart';

/// Bottom navigation (phones) or navigation rail (tablets / desktop) around the 5 tabs,
/// with a slim banner whenever the real-time connection is lost.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _destinations = [
    (Icons.home_outlined, Icons.home_rounded, 'Accueil'),
    (Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'Jeux'),
    (Icons.sensors_outlined, Icons.sensors_rounded, 'Live'),
    (Icons.forum_outlined, Icons.forum_rounded, 'Social'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
  ];

  void _go(int index) => shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final badge = context.select((QuestsCubit c) => c.state.board?.claimableCount ?? 0);
    Widget icon(int i, bool selected) {
      final (outlined, filled, _) = _destinations[i];
      final child = Icon(selected ? filled : outlined);
      return i == 0 && badge > 0 ? Badge(label: Text('$badge'), child: child) : child;
    }

    final body = Column(
      children: [
        const _ConnectionBanner(),
        Expanded(child: shell),
      ],
    );
    final wide = MediaQuery.sizeOf(context).width >= 840;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _go,
              labelType: NavigationRailLabelType.all,
              leading: const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: BrandMark(size: 36)),
              destinations: [
                for (var i = 0; i < _destinations.length; i++)
                  NavigationRailDestination(icon: icon(i, false), selectedIcon: icon(i, true), label: Text(_destinations[i].$3)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _go,
          destinations: [
            for (var i = 0; i < _destinations.length; i++) NavigationDestination(icon: icon(i, false), selectedIcon: icon(i, true), label: _destinations[i].$3),
          ],
        ),
      ),
    );
  }
}

/// Shown only while the WebSocket is down (multiplayer, lives and chat pause).
class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner();

  @override
  Widget build(BuildContext context) {
    final realtime = sl<RealtimeClient>();
    return StreamBuilder<ConnectionStatus>(
      stream: realtime.statusChanges,
      initialData: realtime.status,
      builder: (context, snap) {
        final down = snap.data == ConnectionStatus.disconnected;
        return AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: !down
              ? const SizedBox(width: double.infinity)
              : Material(
                  color: AppColors.tint(AppColors.warning, 0.18),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.warning),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text('Temps réel indisponible — reconnexion…', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                          ),
                          TextButton(onPressed: realtime.connect, child: const Text('Réessayer')),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
