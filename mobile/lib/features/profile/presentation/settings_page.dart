import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../core/config/env.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';

const appVersion = '1.0.0';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _haptics = Haptics.enabled;

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Tu pourras te reconnecter à tout moment avec ton pseudo et ton mot de passe.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Se déconnecter')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    sl<RealtimeClient>().disconnect();
    context.read<AuthBloc>().add(const AuthLogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final realtime = sl<RealtimeClient>();
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (user != null) ...[
            const Text('COMPTE', style: AppType.overline),
            const SizedBox(height: 8),
            AppCard(
              child: Row(
                children: [
                  UserAvatar(name: user.username, avatar: user.avatar, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.username, style: Theme.of(context).textTheme.titleSmall),
                        Text(user.email, style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Tag(user.role.label),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          const Text('PRÉFÉRENCES', style: AppType.overline),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _haptics,
              onChanged: (v) {
                setState(() => _haptics = v);
                Haptics.setEnabled(v);
              },
              secondary: const IconTile(icon: Icons.vibration_rounded),
              title: const Text('Vibrations'),
              subtitle: const Text('Retour haptique pendant les jeux'),
            ),
          ),
          const SizedBox(height: 8),
          StreamBuilder<ConnectionStatus>(
            stream: realtime.statusChanges,
            initialData: realtime.status,
            builder: (context, snap) {
              final status = snap.data ?? ConnectionStatus.disconnected;
              final (label, color) = switch (status) {
                ConnectionStatus.connected => ('Connecté', AppColors.success),
                ConnectionStatus.connecting => ('Connexion en cours…', AppColors.warning),
                ConnectionStatus.disconnected => ('Hors ligne', AppColors.danger),
              };
              return NavRow(
                icon: Icons.bolt_rounded,
                color: color,
                title: 'Temps réel : $label',
                subtitle: Env.apiBaseUrl,
                trailing: status == ConnectionStatus.disconnected
                    ? TextButton(onPressed: realtime.connect, child: const Text('Reconnecter'))
                    : const SizedBox.shrink(),
              );
            },
          ),
          const SizedBox(height: 24),
          const Text('INFORMATIONS', style: AppType.overline),
          const SizedBox(height: 8),
          NavRow(icon: Icons.description_outlined, title: 'Conditions d\'utilisation', onTap: () => context.push('/legal/terms')),
          const SizedBox(height: 8),
          NavRow(icon: Icons.privacy_tip_outlined, title: 'Confidentialité', onTap: () => context.push('/legal/privacy')),
          const SizedBox(height: 8),
          NavRow(
            icon: Icons.info_outline_rounded,
            title: 'À propos et licences',
            subtitle: 'Version $appVersion',
            onTap: () => showLicensePage(
              context: context,
              applicationName: Env.appName,
              applicationVersion: appVersion,
              applicationIcon: const Padding(padding: EdgeInsets.all(12), child: BrandMark(size: 48)),
            ),
          ),
          const SizedBox(height: 28),
          AppButton(label: 'Se déconnecter', icon: Icons.logout_rounded, style: AppButtonStyle.danger, onPressed: _logout),
        ],
      ),
    );
  }
}
