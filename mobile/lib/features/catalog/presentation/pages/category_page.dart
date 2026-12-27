import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/state_views.dart';
import '../catalog_cubit.dart';
import '../widgets/game_tile.dart';

class CategoryPage extends StatelessWidget {
  const CategoryPage({super.key, required this.categoryId});

  final int categoryId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        final catalog = state.catalog;
        final category = catalog?.category(categoryId);
        final games = catalog?.inCategory(categoryId) ?? const [];
        return Scaffold(
          appBar: AppBar(),
          body: catalog == null
              ? const SkeletonGrid()
              : category == null
              ? const EmptyView(icon: Icons.folder_off_rounded, title: 'Collection introuvable')
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('COLLECTION ${categoryNumber(category.id)}', style: AppType.overline.copyWith(color: AppColors.volt)),
                            const SizedBox(height: 6),
                            Text(category.name, style: Theme.of(context).textTheme.headlineMedium),
                            const SizedBox(height: 4),
                            Text('${games.length} défis', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      sliver: SliverGrid.builder(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 220,
                          mainAxisExtent: 140,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                        itemCount: games.length,
                        itemBuilder: (context, i) => GameTile(game: games[i], width: double.infinity),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
