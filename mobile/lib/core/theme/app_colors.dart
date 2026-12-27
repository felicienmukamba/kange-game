import 'package:flutter/material.dart';

/// SOSIDE KANGE colour tokens — "Nuit de stade".
///
/// A near-black, slightly warm base with flat surfaces separated by hairlines,
/// and only two expressive colours: **Volt** (actions, scores, "you") and
/// **Braise** (live, heat, alerts). Gold is reserved for rewards.
/// See docs/CHARTE_GRAPHIQUE.md.
abstract final class AppColors {
  // ---------------------------------------------------------------- neutrals
  static const ink = Color(0xFF0D0E10);
  static const surface = Color(0xFF15171A);
  static const surfaceHigh = Color(0xFF1C1F23);
  static const surfaceHigher = Color(0xFF24272C);
  static const line = Color(0xFF2A2D32);
  static const lineStrong = Color(0xFF3A3E45);

  static const text = Color(0xFFF2F1EC);
  static const textMuted = Color(0xFFA2A29C);
  static const textFaint = Color(0xFF6C6D69);

  // ---------------------------------------------------------------- brand
  /// Signature colour: primary actions, active states, the player's own data.
  static const volt = Color(0xFFD7FF3A);
  static const voltDim = Color(0xFF9DBA2A);

  /// Text and icons placed on [volt].
  static const onVolt = Color(0xFF0D0E10);

  /// Live, streaks, heat.
  static const ember = Color(0xFFFF5B2E);

  /// Coins, prizes, podiums.
  static const gold = Color(0xFFF5B53D);

  // ---------------------------------------------------------------- semantic
  static const success = Color(0xFF34C77B);
  static const warning = Color(0xFFF5B53D);
  static const danger = Color(0xFFF04D4D);
  static const info = Color(0xFF4EA8FF);

  // ---------------------------------------------------------------- game families
  static const sky = Color(0xFF4EA8FF);
  static const lilac = Color(0xFFA88BFF);
  static const mint = Color(0xFF34C77B);
  static const sand = Color(0xFFE2C48F);
  static const rose = Color(0xFFFF6FA8);

  /// Seat colours for multiplayer boards, in seat order.
  static const players = [volt, ember, sky, lilac, mint, gold, rose, sand];

  /// Stable colour for a name (avatars, chat authors).
  static Color forSeed(Object seed) => players[seed.hashCode.abs() % players.length];

  static Color rarity(String rarity) => switch (rarity.toUpperCase()) {
    'LEGENDARY' => gold,
    'EPIC' => lilac,
    'RARE' => sky,
    _ => textMuted,
  };

  /// A tinted, very low-contrast fill for icon tiles and tags.
  static Color tint(Color c, [double amount = 0.14]) => Color.alphaBlend(c.withValues(alpha: amount), surface);
}
