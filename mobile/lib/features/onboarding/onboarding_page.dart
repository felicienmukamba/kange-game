import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/ui_kit.dart';

/// Remembers whether the first-launch tour was shown.
abstract final class OnboardingStore {
  static const _key = 'onboarding_done';
  static bool seen = false;

  static Future<void> load() async {
    try {
      seen = (await SharedPreferences.getInstance()).getBool(_key) ?? false;
    } catch (_) {
      seen = false;
    }
  }

  static Future<void> markSeen() async {
    seen = true;
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, true);
    } catch (_) {
      // Storage unavailable: the tour shows again next time, which is harmless.
    }
  }
}

/// Three-step tour shown once, before the sign-in screen.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pages = PageController();
  int _index = 0;

  static const _steps = [
    (
      Icons.grid_view_rounded,
      AppColors.volt,
      'Des centaines de défis',
      'Quiz, réflexes, logique, mots, arcade, jeux de société : choisis une collection et lance une partie en une seconde.',
    ),
    (
      Icons.groups_rounded,
      AppColors.sky,
      'Joue avec tes amis',
      'Sur un seul téléphone, en salle privée avec un code, ou en match rapide contre des joueurs connectés.',
    ),
    (
      Icons.sensors_rounded,
      AppColors.ember,
      'Lives et récompenses',
      'Regarde les lives, réponds aux quiz en direct, grimpe au classement et gagne XP et coins à chaque partie.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await OnboardingStore.markSeen();
    if (mounted) context.go('/auth');
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _steps.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                children: [
                  Row(
                    children: [
                      const BrandLogo(height: 34),
                      const Spacer(),
                      if (!last) AppButton.ghost(label: 'Passer', onPressed: _finish, compact: true),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: _steps.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) {
                        final (icon, color, title, text) = _steps[i];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IconTile(icon: icon, color: color, size: 72),
                            const SizedBox(height: 28),
                            Text(
                              '${(i + 1).toString().padLeft(2, '0')} / ${_steps.length.toString().padLeft(2, '0')}',
                              style: AppType.number(14, color: color),
                            ),
                            const SizedBox(height: 10),
                            Text(title, style: Theme.of(context).textTheme.displaySmall),
                            const SizedBox(height: 14),
                            Text(text, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted)),
                          ],
                        );
                      },
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < _steps.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _index ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(color: i == _index ? AppColors.volt : AppColors.lineStrong, borderRadius: BorderRadius.circular(4)),
                        ),
                      const Spacer(),
                      AppButton(
                        label: last ? 'Commencer' : 'Suivant',
                        expand: false,
                        onPressed: last ? _finish : () => _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
