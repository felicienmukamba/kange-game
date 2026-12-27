import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../../core/services/haptics.dart';

final _compact = NumberFormat.compact(locale: 'fr');
final _grouped = NumberFormat.decimalPattern('fr');

String compactNumber(num value) => _compact.format(value);

String groupedNumber(num value) => _grouped.format(value);

// ---------------------------------------------------------------- buttons

enum AppButtonStyle { primary, secondary, ghost, danger }

/// The one button of the app: primary (volt), secondary (outlined), ghost, danger.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = AppButtonStyle.primary,
    this.loading = false,
    this.expand = true,
    this.compact = false,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.compact = false,
  }) : style = AppButtonStyle.secondary;

  const AppButton.ghost({super.key, required this.label, required this.onPressed, this.icon, this.loading = false, this.expand = false, this.compact = false})
    : style = AppButtonStyle.ghost;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonStyle style;
  final bool loading;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final height = compact ? 40.0 : 50.0;
    final fg = switch (style) {
      AppButtonStyle.primary => AppColors.onVolt,
      AppButtonStyle.danger => Colors.white,
      AppButtonStyle.secondary => AppColors.text,
      AppButtonStyle.ghost => AppColors.volt,
    };
    final child = loading
        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          );
    final pressed = loading ? null : onPressed;
    final size = Size(expand ? double.infinity : 64, height);
    final button = switch (style) {
      AppButtonStyle.primary => FilledButton(
        onPressed: pressed,
        style: FilledButton.styleFrom(minimumSize: size),
        child: child,
      ),
      AppButtonStyle.danger => FilledButton(
        onPressed: pressed,
        style: FilledButton.styleFrom(minimumSize: size, backgroundColor: AppColors.danger, foregroundColor: Colors.white),
        child: child,
      ),
      AppButtonStyle.secondary => OutlinedButton(
        onPressed: pressed,
        style: OutlinedButton.styleFrom(minimumSize: size),
        child: child,
      ),
      AppButtonStyle.ghost => TextButton(
        onPressed: pressed,
        style: TextButton.styleFrom(minimumSize: Size(0, height)),
        child: child,
      ),
    };
    return button;
  }
}

// ---------------------------------------------------------------- surfaces

/// Flat card: surface fill, hairline border, optional coloured left edge.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.onTap,
    this.accent,
    this.color = AppColors.surface,
    this.borderColor = AppColors.line,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Draws a 3 px bar on the leading edge (live, streak, highlight…).
  final Color? accent;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpace.radius);
    Widget content = Padding(padding: padding, child: child);
    if (accent != null) {
      content = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: accent),
            Expanded(child: content),
          ],
        ),
      );
    }
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              onTap: () {
                Haptics.selectionClick();
                onTap!();
              },
              child: content,
            ),
    );
  }
}

/// Kept for screens that only need a padded surface with a tap.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpace.lg), this.onTap, this.accent});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) => AppCard(padding: padding, onTap: onTap, accent: accent, child: child);
}

/// Scales its child slightly while pressed — tactile feedback for game tiles.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(scale: _down ? 0.97 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
    );
  }
}

// ---------------------------------------------------------------- labels & badges

/// Compact label: rarity, status, "EN DIRECT"…
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.color = AppColors.textMuted, this.filled = false, this.icon});

  final String label;
  final Color color;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? (color == AppColors.volt || color == AppColors.gold ? AppColors.onVolt : Colors.white) : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: filled ? color : AppColors.tint(color, 0.12), borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
          Text(
            label.toUpperCase(),
            style: TextStyle(fontFamily: AppType.body, color: fg, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
          ),
        ],
      ),
    );
  }
}

/// "EN DIRECT" tag with a pulsing dot.
class LiveTag extends StatefulWidget {
  const LiveTag({super.key, this.label = 'En direct'});

  final String label;

  @override
  State<LiveTag> createState() => _LiveTagState();
}

class _LiveTagState extends State<LiveTag> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: AppColors.ember, borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            widget.label.toUpperCase(),
            style: const TextStyle(fontFamily: AppType.body, color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
          ),
        ],
      ),
    );
  }
}

/// Coin balance: gold glyph + tabular number.
class CoinBadge extends StatelessWidget {
  const CoinBadge({super.key, required this.coins, this.compact = true, this.onTap});

  final num coins;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _Metric(icon: const CoinGlyph(size: 16), value: compact ? compactNumber(coins) : groupedNumber(coins), onTap: onTap);
  }
}

class XpBadge extends StatelessWidget {
  const XpBadge({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) => _Metric(
    icon: const Icon(Icons.bolt_rounded, size: 16, color: AppColors.volt),
    value: 'Niv. $level',
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, this.onTap});

  final Widget icon;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpace.radiusSm),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 6),
          Text(value, style: AppType.number(13.5, weight: FontWeight.w600)),
        ],
      ),
    );
    return onTap == null ? body : GestureDetector(onTap: onTap, child: body);
  }
}

/// A drawn coin (gold disc with an inner ring) — no emoji, crisp at any size.
class CoinGlyph extends StatelessWidget {
  const CoinGlyph({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.56,
        height: size * 0.56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF9A6A10), width: size * 0.09),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- people

/// Avatar: the user's chosen emoji, otherwise initials on a tinted disc.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.avatar, this.size = 40, this.ring});

  final String name;
  final String? avatar;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final hasEmoji = avatar != null && avatar!.isNotEmpty && avatar!.runes.length <= 4;
    final color = AppColors.forSeed(name);
    final initials = name.isEmpty ? '?' : name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').characters.take(2).toString().toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.tint(color, 0.22),
        border: ring == null ? null : Border.all(color: ring!, width: 2),
      ),
      child: hasEmoji
          ? Text(avatar!, style: TextStyle(fontSize: size * 0.48))
          : Text(
              initials.isEmpty ? '?' : initials,
              style: TextStyle(fontFamily: AppType.display, fontSize: size * 0.36, fontWeight: FontWeight.w700, color: color),
            ),
    );
  }
}

// ---------------------------------------------------------------- layout helpers

/// Section title with an optional uppercase overline and a trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.overline,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(16, 28, 8, 12),
  });

  final String title;
  final String? overline;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (overline != null) ...[Text(overline!.toUpperCase(), style: AppType.overline), const SizedBox(height: 4)],
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              child: Row(mainAxisSize: MainAxisSize.min, children: [Text(actionLabel!), const Icon(Icons.chevron_right_rounded, size: 18)]),
            ),
        ],
      ),
    );
  }
}

/// Thin progress bar (XP, quests, tournaments).
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.color = AppColors.volt, this.height = 6});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        backgroundColor: AppColors.line,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// Big number + small label, for profile and result screens.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.icon, this.color = AppColors.text});

  final String value;
  final String label;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpace.radius),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: AppColors.textMuted), const SizedBox(height: 8)],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppType.number(22, color: color)),
          ),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// A row of options rendered as a list item: leading icon tile, title, subtitle, chevron.
class NavRow extends StatelessWidget {
  const NavRow({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.trailing, this.color = AppColors.textMuted});

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          IconTile(icon: icon, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: Theme.of(context).textTheme.bodySmall)],
              ],
            ),
          ),
          trailing ?? Icon(Icons.chevron_right_rounded, color: onTap == null ? AppColors.textFaint : AppColors.textMuted),
        ],
      ),
    );
  }
}

/// Icon on a tinted square — the app's standard leading visual.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.color = AppColors.textMuted, this.size = 40});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.tint(color, 0.16), borderRadius: BorderRadius.circular(size * 0.24)),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

/// Rank number for leaderboards: gold / silver / bronze discs for the podium.
class RankBadge extends StatelessWidget {
  const RankBadge({super.key, required this.rank, this.size = 28});

  final int rank;
  final double size;

  static const _podium = [AppColors.gold, Color(0xFFC9CCD1), Color(0xFFD08A57)];

  @override
  Widget build(BuildContext context) {
    if (rank >= 1 && rank <= 3) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _podium[rank - 1], shape: BoxShape.circle),
        child: Text('$rank', style: AppType.number(size * 0.48, color: AppColors.onVolt)),
      );
    }
    return SizedBox(
      width: size,
      child: Text(
        '$rank',
        textAlign: TextAlign.center,
        style: AppType.number(size * 0.5, color: AppColors.textMuted, weight: FontWeight.w600),
      ),
    );
  }
}
