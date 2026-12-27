import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Terms of use and privacy notice, readable offline.
class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.privacy});

  final bool privacy;

  static const _terms = [
    (
      'Objet',
      'SOSIDE KANGE est une plateforme de jeux sociaux, de parties multijoueur et de lives. Ces conditions encadrent l\'utilisation de l\'application.',
    ),
    (
      'Compte',
      'Un compte est personnel. Tu es responsable de ton mot de passe et des actions faites avec ton compte. Les pseudos offensants peuvent être refusés.',
    ),
    (
      'Coins et récompenses',
      'Les coins, l\'XP et les objets de la boutique sont virtuels. Ils n\'ont aucune valeur monétaire, ne peuvent pas être achetés avec de l\'argent réel ni convertis en argent.',
    ),
    (
      'Jeux de hasard',
      'Les jeux de roue, de dés et de « quitte ou double » utilisent uniquement des points virtuels et ne constituent pas des jeux d\'argent.',
    ),
    (
      'Comportement',
      'Le harcèlement, les propos haineux, la triche et l\'usurpation d\'identité sont interdits. Le chat et le fil sont modérés automatiquement et par l\'équipe.',
    ),
    ('Lives', 'Le streamer est responsable du contenu qu\'il diffuse. Les défis caméra doivent rester sans danger. Les cadeaux envoyés sont définitifs.'),
    ('Contenus créés', 'En publiant un défi ou un post, tu garantis en détenir les droits et autorises son affichage sur la plateforme.'),
    ('Suspension', 'Un compte qui enfreint ces règles peut être suspendu ou supprimé.'),
  ];

  static const _privacy = [
    ('Données collectées', 'Pseudo, e-mail, mot de passe chiffré, avatar, bio, statistiques de jeu, messages publiés et transactions de coins.'),
    ('Utilisation', 'Ces données servent à faire fonctionner ton compte, les classements, les quêtes, la modération et les récompenses.'),
    ('Caméra et micro', 'Ils ne sont utilisés que lorsque tu actives toi-même un défi caméra ou un live. Rien n\'est enregistré par l\'application.'),
    ('Capteurs', 'L\'accéléromètre n\'est lu que pendant les jeux d\'inclinaison et de secousse, sur ton appareil.'),
    ('Partage', 'Ton pseudo, ton avatar, ton niveau et tes scores sont visibles des autres joueurs. Ton e-mail et ton solde restent privés.'),
    ('Conservation', 'Tes données sont conservées tant que ton compte est actif. Tu peux demander leur suppression à l\'équipe.'),
    ('Sécurité', 'Les mots de passe sont hachés ; ta session est stockée dans l\'espace sécurisé de ton appareil.'),
  ];

  @override
  Widget build(BuildContext context) {
    final sections = privacy ? _privacy : _terms;
    return Scaffold(
      appBar: AppBar(title: Text(privacy ? 'Confidentialité' : 'Conditions d\'utilisation')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text('Dernière mise à jour : octobre 2026', style: Theme.of(context).textTheme.bodySmall),
          for (final (i, (title, body)) in sections.indexed) ...[
            const SizedBox(height: 22),
            Text('${(i + 1).toString().padLeft(2, '0')}  ${title.toUpperCase()}', style: AppType.overline.copyWith(color: AppColors.volt)),
            const SizedBox(height: 6),
            Text(body, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.6, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }
}
