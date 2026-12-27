import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/error/failure.dart';
import '../../../core/presentation/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/data_views.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../data/marketplace_repository.dart';

typedef _Shop = ({List<MarketItem> items, Set<int> owned});

String rarityLabel(String rarity) => switch (rarity.toUpperCase()) {
  'LEGENDARY' => 'Légendaire',
  'EPIC' => 'Épique',
  'RARE' => 'Rare',
  _ => 'Commun',
};

String itemTypeLabel(String type) => switch (type.toUpperCase()) {
  'AVATAR' => 'Avatar',
  'BADGE' => 'Badge',
  'FRAME' => 'Cadre',
  'THEME' => 'Thème',
  'BOOST' => 'Boost',
  'EMOTE' => 'Réaction',
  _ => type.isEmpty ? 'Objet' : '${type[0].toUpperCase()}${type.substring(1).toLowerCase()}',
};

class MarketplacePage extends StatefulWidget {
  const MarketplacePage({super.key});

  @override
  State<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends State<MarketplacePage> {
  String? _type;

  @override
  Widget build(BuildContext context) {
    final repo = sl<MarketplaceRepository>();
    return BlocProvider(
      create: (_) => LoadCubit<_Shop>(() async {
        final r = await Future.wait([repo.items(), repo.inventory()]);
        return (items: r[0] as List<MarketItem>, owned: r[1] as Set<int>);
      })..load(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Boutique'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: CoinBadge(coins: context.select((AuthBloc b) => b.state.user?.coins ?? 0), compact: false)),
            ),
          ],
        ),
        body: BlocBuilder<LoadCubit<_Shop>, LoadState<_Shop>>(
          builder: (context, s) {
            final shop = s.data;
            final cubit = context.read<LoadCubit<_Shop>>();
            if (shop == null) return s.loading ? const SkeletonGrid(tileHeight: 210) : ErrorView(message: s.error ?? 'Erreur', onRetry: cubit.load);
            if (shop.items.isEmpty) {
              return const EmptyView(icon: Icons.storefront_outlined, title: 'Boutique vide', message: 'De nouveaux objets arrivent bientôt.');
            }
            final types = {for (final i in shop.items) i.type}.toList()..sort();
            final items = _type == null ? shop.items : shop.items.where((i) => i.type == _type).toList();
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 52,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                        children: [
                          ChoiceChip(label: Text('Tout (${shop.items.length})'), selected: _type == null, onSelected: (_) => setState(() => _type = null)),
                          for (final t in types) ...[
                            const SizedBox(width: 6),
                            ChoiceChip(label: Text(itemTypeLabel(t)), selected: _type == t, onSelected: (_) => setState(() => _type = t)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    sliver: SliverGrid.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        mainAxisExtent: 214,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, i) => _ItemCard(item: items[i], owned: shop.owned.contains(items[i].id)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Square artwork for an item: its glyph on a rarity-tinted tile.
class _ItemArt extends StatelessWidget {
  const _ItemArt({required this.item, this.size = 72});

  final MarketItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.rarity(item.rarity);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.tint(color, 0.12),
        borderRadius: BorderRadius.circular(AppSpace.radius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(item.icon, style: TextStyle(fontSize: size * 0.5, height: 1)),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.owned});

  final MarketItem item;
  final bool owned;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.rarity(item.rarity);
    final cubit = context.read<LoadCubit<_Shop>>();
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => showDetailSheet<void>(
        context,
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: _ItemDetails(item: item, owned: owned),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Tag(rarityLabel(item.rarity), color: color),
              const Spacer(),
              if (owned) const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success),
            ],
          ),
          Expanded(
            child: Center(child: _ItemArt(item: item, size: 68)),
          ),
          Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(itemTypeLabel(item.type), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Row(
            children: [
              if (owned)
                Text('Dans ton inventaire', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.success))
              else ...[
                const CoinGlyph(size: 14),
                const SizedBox(width: 5),
                Text(groupedNumber(item.price), style: AppType.number(15, color: AppColors.gold)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Detail sheet: artwork, key figures, description, balance after purchase.
class _ItemDetails extends StatefulWidget {
  const _ItemDetails({required this.item, required this.owned});

  final MarketItem item;
  final bool owned;

  @override
  State<_ItemDetails> createState() => _ItemDetailsState();
}

class _ItemDetailsState extends State<_ItemDetails> {
  bool _busy = false;

  Future<void> _buy() async {
    final item = widget.item;
    setState(() => _busy = true);
    try {
      final profile = await sl<MarketplaceRepository>().purchase(item.id);
      if (!mounted) return;
      context.read<AuthBloc>().add(AuthProfileUpdated(profile));
      final cubit = context.read<LoadCubit<_Shop>>();
      final shop = cubit.state.data!;
      cubit.replace((items: shop.items, owned: {...shop.owned, item.id}));
      Navigator.pop(context);
      showSnack(context, '${item.name} ajouté à ton inventaire', success: true);
    } on Failure catch (f) {
      if (mounted) showSnack(context, f.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final color = AppColors.rarity(item.rarity);
    final coins = context.select((AuthBloc b) => b.state.user?.coins ?? 0);
    final after = coins - item.price;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailHeader(
          leading: _ItemArt(item: item, size: 76),
          overline: itemTypeLabel(item.type),
          title: item.name,
          tags: [
            Tag(rarityLabel(item.rarity), color: color),
            if (widget.owned) const Tag('Possédé', color: AppColors.success, icon: Icons.check_rounded),
          ],
        ),
        const SizedBox(height: 16),
        Text(item.description, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted, height: 1.5)),
        const SizedBox(height: 20),
        GroupedSection(
          title: 'Achat',
          footer: 'Les objets s\'achètent uniquement avec des coins gagnés en jouant.',
          children: [
            PropertyRow(label: 'Prix', value: groupedNumber(item.price), numeric: true, valueColor: AppColors.gold, icon: Icons.sell_outlined),
            PropertyRow(label: 'Ton solde', value: groupedNumber(coins), numeric: true, icon: Icons.account_balance_wallet_outlined),
            if (!widget.owned)
              PropertyRow(
                label: 'Après achat',
                value: after < 0 ? 'Il manque ${groupedNumber(-after)}' : groupedNumber(after),
                numeric: after >= 0,
                valueColor: after < 0 ? AppColors.danger : null,
                icon: Icons.south_east_rounded,
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (widget.owned)
          const AppButton.secondary(label: 'Déjà dans ton inventaire', icon: Icons.check_rounded, onPressed: null)
        else
          AppButton(
            label: after < 0 ? 'Solde insuffisant' : 'Acheter pour ${groupedNumber(item.price)} coins',
            icon: Icons.shopping_bag_outlined,
            loading: _busy,
            onPressed: after < 0 ? null : _buy,
          ),
      ],
    );
  }
}
