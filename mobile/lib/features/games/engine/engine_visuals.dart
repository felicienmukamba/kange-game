import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Families group the 42 engines; each family owns one colour of the charter
/// so the catalogue reads at a glance without emoji.
enum GameFamily {
  knowledge('Culture & quiz', AppColors.sky),
  words('Mots', AppColors.lilac),
  logic('Logique & mémoire', AppColors.mint),
  reflex('Réflexes', AppColors.volt),
  arcade('Arcade', AppColors.ember),
  board('Plateau & cartes', AppColors.sand),
  party('Entre amis', AppColors.rose),
  chance('Hasard', AppColors.gold),
  live('Caméra & live', AppColors.ember),
  platform('Plateforme', AppColors.textMuted);

  const GameFamily(this.label, this.color);

  final String label;
  final Color color;
}

class EngineVisual {
  const EngineVisual(this.icon, this.family);

  final IconData icon;
  final GameFamily family;

  Color get color => family.color;
}

abstract final class EngineVisuals {
  static const _map = <String, EngineVisual>{
    'quiz': EngineVisual(Icons.quiz_rounded, GameFamily.knowledge),
    'true_false': EngineVisual(Icons.rule_rounded, GameFamily.knowledge),
    'guess': EngineVisual(Icons.manage_search_rounded, GameFamily.knowledge),
    'pixel_reveal': EngineVisual(Icons.blur_on_rounded, GameFamily.knowledge),
    'hangman': EngineVisual(Icons.text_fields_rounded, GameFamily.words),
    'anagram': EngineVisual(Icons.shuffle_rounded, GameFamily.words),
    'categories': EngineVisual(Icons.view_list_rounded, GameFamily.words),
    'typing': EngineVisual(Icons.keyboard_rounded, GameFamily.words),
    'math': EngineVisual(Icons.calculate_rounded, GameFamily.logic),
    'sequence': EngineVisual(Icons.timeline_rounded, GameFamily.logic),
    'memory': EngineVisual(Icons.grid_view_rounded, GameFamily.logic),
    'sudoku': EngineVisual(Icons.grid_on_rounded, GameFamily.logic),
    'sliding': EngineVisual(Icons.extension_rounded, GameFamily.logic),
    'odd_one_out': EngineVisual(Icons.visibility_rounded, GameFamily.logic),
    'stroop': EngineVisual(Icons.palette_rounded, GameFamily.logic),
    'reaction': EngineVisual(Icons.bolt_rounded, GameFamily.reflex),
    'tap_battle': EngineVisual(Icons.touch_app_rounded, GameFamily.reflex),
    'aim': EngineVisual(Icons.gps_fixed_rounded, GameFamily.reflex),
    'timing': EngineVisual(Icons.timer_rounded, GameFamily.reflex),
    'stack': EngineVisual(Icons.layers_rounded, GameFamily.arcade),
    'snake': EngineVisual(Icons.gesture_rounded, GameFamily.arcade),
    'flappy': EngineVisual(Icons.flight_rounded, GameFamily.arcade),
    'runner': EngineVisual(Icons.directions_run_rounded, GameFamily.arcade),
    'dodge': EngineVisual(Icons.shield_rounded, GameFamily.arcade),
    'tilt': EngineVisual(Icons.screen_rotation_rounded, GameFamily.arcade),
    'shake': EngineVisual(Icons.vibration_rounded, GameFamily.arcade),
    'tic_tac_toe': EngineVisual(Icons.tag_rounded, GameFamily.board),
    'connect_four': EngineVisual(Icons.view_column_rounded, GameFamily.board),
    'checkers': EngineVisual(Icons.radio_button_checked_rounded, GameFamily.board),
    'chess': EngineVisual(Icons.castle_rounded, GameFamily.board),
    'ludo': EngineVisual(Icons.casino_rounded, GameFamily.board),
    'cards': EngineVisual(Icons.style_rounded, GameFamily.board),
    'rps': EngineVisual(Icons.back_hand_rounded, GameFamily.board),
    'poll': EngineVisual(Icons.how_to_vote_rounded, GameFamily.party),
    'truth_dare': EngineVisual(Icons.theater_comedy_rounded, GameFamily.party),
    'bluff': EngineVisual(Icons.masks_rounded, GameFamily.party),
    'story': EngineVisual(Icons.auto_stories_rounded, GameFamily.party),
    'drawing': EngineVisual(Icons.brush_rounded, GameFamily.party),
    'spin_wheel': EngineVisual(Icons.donut_large_rounded, GameFamily.chance),
    'risk': EngineVisual(Icons.trending_up_rounded, GameFamily.chance),
    'performance': EngineVisual(Icons.videocam_rounded, GameFamily.live),
    'feature': EngineVisual(Icons.north_east_rounded, GameFamily.platform),
  };

  static EngineVisual of(String engine) => _map[engine] ?? _map['feature']!;
}

/// The engine's icon on a tile tinted with its family colour.
class EngineGlyph extends StatelessWidget {
  const EngineGlyph({super.key, required this.engine, this.size = 40});

  final String engine;
  final double size;

  @override
  Widget build(BuildContext context) {
    final v = EngineVisuals.of(engine);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.tint(v.color, 0.16), borderRadius: BorderRadius.circular(size * 0.24)),
      child: Icon(v.icon, color: v.color, size: size * 0.52),
    );
  }
}

/// One-paragraph rules shown on each game page.
abstract final class EngineRules {
  static const _rules = <String, String>{
    'quiz': 'Une question, quatre réponses. Réponds juste et vite : la rapidité rapporte jusqu\'à 10 points bonus par question.',
    'true_false': 'Une affirmation : vrai ou faux ? Glisse la carte à droite pour vrai, à gauche pour faux, ou touche les boutons.',
    'guess': 'Trouve la réponse à partir des indices. Moins tu utilises d\'indices, plus tu marques. Les petites fautes de frappe sont tolérées.',
    'pixel_reveal': 'L\'image se précise seconde après seconde. Devine-la le plus tôt possible pour marquer un maximum.',
    'hangman': 'Retrouve le mot lettre par lettre avant d\'épuiser tes six vies.',
    'anagram': 'Remets les lettres dans l\'ordre pour former le mot. Un maximum de mots avant la fin du chrono.',
    'categories': 'Une lettre, quatre catégories : trouve un mot valide pour chacune avant la fin du temps.',
    'typing': 'Recopie le texte le plus vite et le plus précisément possible. Ton score combine vitesse et précision.',
    'math': 'Calcul mental chronométré. Chaque série de trois bonnes réponses augmente la difficulté.',
    'sequence': 'Trouve le nombre qui complète la suite. Les suites se compliquent au fil des bonnes réponses.',
    'memory': 'Retourne les cartes deux par deux et retrouve toutes les paires, ou répète la séquence de couleurs.',
    'sudoku': 'Remplis la grille : chaque chiffre une seule fois par ligne, par colonne et par bloc.',
    'sliding': 'Fais glisser les tuiles pour remettre les nombres dans l\'ordre, la case vide en bas à droite.',
    'odd_one_out': 'Repère l\'élément différent dans la grille. La grille grandit à chaque bonne réponse.',
    'stroop': 'Choisis la couleur de l\'encre, pas le mot écrit. Attention : en mode chaos, la consigne change.',
    'reaction': 'Attends le signal puis touche l\'écran le plus vite possible. Toucher trop tôt coûte une pénalité.',
    'tap_battle': 'Tape le plus de fois possible avant la fin du temps, ou atteins l\'objectif le plus vite.',
    'aim': 'Touche les cibles avant qu\'elles disparaissent. Évite les bombes.',
    'timing': 'Arrête le curseur au centre de la zone, ou maintiens le bouton exactement le temps demandé.',
    'stack': 'Pose chaque bloc sur la tour. Ce qui dépasse est coupé : vise la pose parfaite.',
    'snake': 'Glisse pour diriger le serpent, mange pour grandir. Évite les murs et ta propre queue.',
    'flappy': 'Touche pour battre des ailes et passer entre les obstacles.',
    'runner': 'Touche pour sauter (double saut possible). La vitesse augmente avec la distance.',
    'dodge': 'Glisse pour te déplacer : esquive les obstacles, ou attrape les bons objets selon le mode.',
    'tilt': 'Incline ton téléphone pour guider la bille vers les étoiles. Sans capteur, glisse le doigt.',
    'shake': 'Secoue ton téléphone le plus fort possible pendant 10 secondes.',
    'tic_tac_toe': 'Aligne tes symboles avant ton adversaire. En version géante, il en faut quatre sur une grande grille.',
    'connect_four': 'Fais tomber tes jetons dans les colonnes et aligne-en quatre, horizontalement, verticalement ou en diagonale.',
    'checkers': 'Dames anglaises : prises obligatoires, prises multiples et promotion en dame sur la dernière rangée.',
    'chess': 'Échecs, règles complètes. Mets le roi adverse échec et mat.',
    'ludo': 'Lance le dé, un 6 pour sortir un pion. Capture les adversaires et ramène tes quatre pions à la maison.',
    'cards': 'Pose une carte de même couleur ou de même valeur. Les cartes spéciales font piocher, passer ou changer de sens. Vide ta main en premier.',
    'rps': 'Pierre bat ciseaux, ciseaux battent feuille, feuille bat pierre. Le premier à trois manches gagne.',
    'poll': 'Vote, puis découvre ce que les autres ont choisi. Selon le mode : points pour la majorité ou pour les bonnes prédictions.',
    'truth_dare': 'À ton tour, choisis vérité ou action et relève le défi. Un joker permet de passer.',
    'bluff': 'Écris deux vérités et un mensonge, puis démasque ceux des autres. Tromper les autres rapporte aussi des points.',
    'story': 'Chacun ajoute une phrase à l\'histoire, tour après tour. Seul : écris une histoire avec trois mots imposés.',
    'drawing': 'Un joueur dessine un mot secret, les autres le devinent. Les plus rapides marquent le plus.',
    'spin_wheel': 'Lance la roue, le dé ou les cartes, et tente ta chance. Les points sont virtuels.',
    'risk': 'Continue pour gagner plus, ou encaisse avant de tout perdre. Ici, les points sont virtuels.',
    'performance': 'Un défi à réaliser devant la caméra en temps limité, puis noté par toi ou par ton groupe. Tu peux aussi le relever en live.',
  };

  static String of(String engine) => _rules[engine] ?? '';
}
