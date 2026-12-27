import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Centered spinner for short, blocking waits (joining a room, starting a live).
/// Lists and pages use [SkeletonList] instead so the layout doesn't jump.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5)),
          if (message != null) ...[const SizedBox(height: 14), Text(message!, style: Theme.of(context).textTheme.bodySmall)],
        ],
      ),
    );
  }
}

/// Shared layout for empty / error / offline states: icon, title, explanation, action.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.icon, required this.title, this.message, this.action, this.color = AppColors.textMuted});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: AppColors.tint(color, 0.14), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(height: 18),
              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 22), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry, this.title = 'Un problème est survenu'});

  final String message;
  final String title;
  final VoidCallback? onRetry;

  bool get _offline => message.toLowerCase().contains('réseau') || message.toLowerCase().contains('connexion');

  @override
  Widget build(BuildContext context) {
    return StateMessage(
      icon: _offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      color: _offline ? AppColors.warning : AppColors.danger,
      title: _offline ? 'Pas de connexion' : title,
      message: message,
      action: onRetry == null ? null : AppButton.secondary(label: 'Réessayer', icon: Icons.refresh_rounded, onPressed: onRetry, expand: false),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => StateMessage(icon: icon, title: title, message: message, action: action);
}

/// Shimmering placeholder block.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = AppSpace.radiusSm});

  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: AppColors.surfaceHigher, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// A list of row-shaped skeletons matching [NavRow] / list tiles.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 6, this.padding = const EdgeInsets.all(16), this.itemHeight = 64});

  final int count;
  final EdgeInsetsGeometry padding;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Container(
        height: itemHeight,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpace.radius),
          border: Border.all(color: AppColors.line),
        ),
        child: const Row(
          children: [
            Skeleton(width: 40, height: 40, radius: 10),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Skeleton(width: 160), SizedBox(height: 8), Skeleton(width: 100, height: 10)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grid of card-shaped skeletons matching game tiles.
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 8, this.tileHeight = 132});

  final int count;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisExtent: tileHeight, mainAxisSpacing: 10, crossAxisSpacing: 10),
      itemCount: count,
      itemBuilder: (_, _) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpace.radius),
          border: Border.all(color: AppColors.line),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Skeleton(width: 36, height: 36, radius: 9), Spacer(), Skeleton(width: 110), SizedBox(height: 6), Skeleton(width: 70, height: 10)],
        ),
      ),
    );
  }
}

/// Floating notice: neutral by default, red for errors, green for success.
void showSnack(BuildContext context, String message, {bool error = false, bool success = false}) {
  final color = error ? AppColors.danger : (success ? AppColors.success : AppColors.volt);
  final icon = error ? Icons.error_outline_rounded : (success ? Icons.check_circle_rounded : Icons.info_outline_rounded);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}
