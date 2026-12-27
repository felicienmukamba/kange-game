import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/brand.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../domain/user_profile.dart';
import '../bloc/auth_bloc.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _obscure = true;
  UserRole _role = UserRole.player;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final bloc = context.read<AuthBloc>();
    if (_register) {
      bloc.add(AuthRegisterRequested(username: _username.text, email: _email.text, password: _password.text, role: _role));
    } else {
      bloc.add(AuthLoginRequested(_username.text, _password.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (a, b) => b.error != null && a.error != b.error,
      listener: (context, state) => showSnack(context, state.error!, error: true),
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: BlocBuilder<AuthBloc, AuthState>(
                  buildWhen: (a, b) => a.busy != b.busy || a.fieldErrors != b.fieldErrors,
                  builder: (context, state) => Form(
                    key: _formKey,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Align(alignment: Alignment.centerLeft, child: BrandLogo(height: 34)),
                          const SizedBox(height: 40),
                          Text(_register ? 'Crée ton compte.' : 'Content de te revoir.', style: theme.textTheme.displaySmall),
                          const SizedBox(height: 8),
                          Text(
                            _register
                                ? '1 000 défis, des parties en ligne et des lives. 100 coins offerts à l\'inscription.'
                                : 'Reprends là où tu t\'es arrêté : quêtes, classement et parties en cours.',
                            style: theme.textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 28),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: false, label: Text('Connexion')),
                              ButtonSegment(value: true, label: Text('Inscription')),
                            ],
                            selected: {_register},
                            onSelectionChanged: (s) => setState(() => _register = s.first),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _username,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.username],
                            decoration: InputDecoration(
                              labelText: 'Pseudo',
                              prefixIcon: const Icon(Icons.person_outline_rounded),
                              errorText: state.fieldErrors['username'],
                            ),
                            validator: (v) {
                              final s = v?.trim() ?? '';
                              if (s.length < 3) return 'Au moins 3 caractères';
                              if (_register && !RegExp(r'^[A-Za-z0-9_]{3,20}$').hasMatch(s)) return 'Lettres, chiffres et _ uniquement (20 max)';
                              return null;
                            },
                          ),
                          if (_register) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              decoration: InputDecoration(
                                labelText: 'E-mail',
                                prefixIcon: const Icon(Icons.alternate_email_rounded),
                                errorText: state.fieldErrors['email'],
                              ),
                              validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'E-mail invalide',
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: 'Mot de passe',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              errorText: state.fieldErrors['password'],
                              suffixIcon: IconButton(
                                tooltip: _obscure ? 'Afficher' : 'Masquer',
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            validator: (v) => (v?.length ?? 0) < 6 ? 'Au moins 6 caractères' : null,
                          ),
                          if (_register) ...[
                            const SizedBox(height: 24),
                            const Text('TON PROFIL', style: AppType.overline),
                            const SizedBox(height: 10),
                            for (final role in const [UserRole.player, UserRole.streamer, UserRole.creator])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _RoleOption(role: role, selected: _role == role, onTap: () => setState(() => _role = role)),
                              ),
                          ],
                          const SizedBox(height: 24),
                          AppButton(label: _register ? 'Créer mon compte' : 'Se connecter', loading: state.busy, onPressed: _submit),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(_register ? 'En créant un compte, tu acceptes les ' : 'Voir les ', style: Theme.of(context).textTheme.bodySmall),
                              GestureDetector(
                                onTap: () => context.push('/legal/terms'),
                                child: Text('conditions', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.volt)),
                              ),
                              Text(' et la ', style: Theme.of(context).textTheme.bodySmall),
                              GestureDetector(
                                onTap: () => context.push('/legal/privacy'),
                                child: Text('confidentialité', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.volt)),
                              ),
                              Text('.', style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                          if (kDebugMode && !_register) ...[
                            const SizedBox(height: 20),
                            _DemoAccounts(
                              onPick: (u, p) {
                                _username.text = u;
                                _password.text = p;
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({required this.role, required this.selected, required this.onTap});

  final UserRole role;
  final bool selected;
  final VoidCallback onTap;

  (IconData, String) get _info => switch (role) {
    UserRole.streamer => (Icons.sensors_rounded, 'Lance des lives et joue avec ton audience.'),
    UserRole.creator => (Icons.construction_rounded, 'Crée tes défis, quiz et cagnottes.'),
    _ => (Icons.sports_esports_rounded, 'Joue, grimpe au classement, gagne des coins.'),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, text) = _info;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: selected ? AppColors.volt : AppColors.line,
      color: selected ? AppColors.tint(AppColors.volt, 0.06) : AppColors.surface,
      child: Row(
        children: [
          IconTile(icon: icon, color: selected ? AppColors.volt : AppColors.textMuted, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role.label, style: Theme.of(context).textTheme.titleSmall),
                Text(text, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? AppColors.volt : AppColors.textFaint),
        ],
      ),
    );
  }
}

/// Seeded development accounts (see backend DataInitializer). Debug builds only.
class _DemoAccounts extends StatelessWidget {
  const _DemoAccounts({required this.onPick});

  final void Function(String username, String password) onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('COMPTES DE DÉMONSTRATION', style: AppType.overline),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            children: [
              for (final (u, p) in const [('gamer_pro', 'gamer123'), ('stream_queen', 'stream123'), ('admin', 'admin123')])
                TextButton(onPressed: () => onPick(u, p), child: Text(u)),
            ],
          ),
        ],
      ),
    );
  }
}
