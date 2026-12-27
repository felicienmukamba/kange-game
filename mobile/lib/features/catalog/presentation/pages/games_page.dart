import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/state_views.dart';
import '../catalog_cubit.dart';
import '../widgets/game_tile.dart';

/// The "Jeux" tab: search and filters over the 1000 challenges, browsed by numbered collection.
class GamesPage extends StatefulWidget {
  const GamesPage({super.key});

  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () => context.read<CatalogCubit>().search(value));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<CatalogCubit, CatalogState>(
          builder: (context, state) {
            if (state.status == CatalogStatus.error) {
              return ErrorView(message: state.error ?? 'Erreur', onRetry: () => context.read<CatalogCubit>().load());
            }
            final catalog = state.catalog;
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Jeux', style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 2),
                        Text(
                          catalog == null ? 'Chargement du catalogue…' : '${catalog.games.length} défis · ${catalog.categories.length} collections',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _search,
                          onChanged: _onSearch,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Rechercher un jeu, une collection…',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: state.query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Effacer',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      _search.clear();
                                      context.read<CatalogCubit>().search('');
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 50,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      children: [
                        for (final f in CatalogFilter.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              avatar: Icon(f.icon, size: 16, color: state.filter == f ? AppColors.onVolt : AppColors.textMuted),
                              label: Text(f.label, style: TextStyle(color: state.filter == f ? AppColors.onVolt : AppColors.text)),
                              selected: state.filter == f,
                              onSelected: (_) => context.read<CatalogCubit>().setFilter(f),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (catalog == null)
                  const SliverFillRemaining(child: SkeletonGrid())
                else if (state.searching) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: Text('${state.results.length} RÉSULTAT${state.results.length > 1 ? 'S' : ''}', style: AppType.overline),
                    ),
                  ),
                  if (state.results.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyView(icon: Icons.search_off_rounded, title: 'Aucun jeu trouvé', message: 'Essaie un autre mot-clé ou retire le filtre.'),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      sliver: SliverGrid.builder(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 210,
                          mainAxisExtent: 136,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                        itemCount: state.results.length,
                        itemBuilder: (context, i) {
                          final g = state.results[i];
                          return GameTile(game: g, width: double.infinity, category: catalog.category(g.categoryId));
                        },
                      ),
                    ),
                ] else
                  SliverList.builder(
                    itemCount: catalog.categories.length,
                    itemBuilder: (context, i) {
                      final category = catalog.categories[i];
                      final games = catalog.inCategory(category.id);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => context.push('/categories/${category.id}'),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 22, 12, 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(categoryNumber(category.id), style: AppType.number(13, color: AppColors.volt)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                                  ),
                                  Text('${games.length}', style: AppType.number(13, color: AppColors.textMuted)),
                                  const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
                                ],
                              ),
                            ),
                          ),
                          GameCarousel(games: games),
                        ],
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          },
        ),
      ),
    );
  }
}
