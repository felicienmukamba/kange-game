import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/data_views.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../data/live_repository.dart';
import 'live_page.dart';

/// Streamer setup: title + category, then straight into the live room.
class GoLivePage extends StatefulWidget {
  const GoLivePage({super.key, this.initialTitle});

  final String? initialTitle;

  @override
  State<GoLivePage> createState() => _GoLivePageState();
}

class _GoLivePageState extends State<GoLivePage> {
  static const _categories = ['Jeux', 'Quiz', 'Défis', 'Musique', 'Talk', 'Sport', 'Manga', 'Création'];

  late final _title = TextEditingController(text: widget.initialTitle == null ? '' : 'Défi live : ${widget.initialTitle}');
  String _category = 'Jeux';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      final live = await sl<LiveRepository>().goLive(title: _title.text.trim(), category: _category);
      if (mounted) context.pushReplacement('/live/${live.room}?host=1');
    } on Failure catch (f) {
      if (mounted) showSnack(context, f.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _title.text.trim().length >= 3;
    return Scaffold(
      appBar: AppBar(title: const Text('Lancer un live')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          // Preview of the card viewers will see in the "En direct" tab.
          AppCard(
            accent: AppColors.ember,
            child: Row(
              children: [
                IconTile(icon: liveCategoryIcon(_category), color: AppColors.ember, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('APERÇU', style: AppType.overline),
                      const SizedBox(height: 4),
                      Text(
                        ready ? _title.text.trim() : 'Titre de ton live',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: ready ? AppColors.text : AppColors.textFaint),
                      ),
                      Text(_category, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('TITRE', style: AppType.overline),
          const SizedBox(height: 8),
          TextField(
            controller: _title,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Ex. Quiz foot avec vous ce soir'),
          ),
          const SizedBox(height: 6),
          const Text('CATÉGORIE', style: AppType.overline),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in _categories)
                ChoiceChip(
                  avatar: Icon(liveCategoryIcon(c), size: 16, color: _category == c ? AppColors.onVolt : AppColors.textMuted),
                  label: Text(c),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 24),
          const GroupedSection(
            title: 'Pendant le live',
            footer: 'La caméra et le micro s\'activent au démarrage. Tu peux les couper à tout moment.',
            children: [
              PropertyRow(label: 'Sondages en direct', icon: Icons.poll_outlined, value: 'Oui'),
              PropertyRow(label: 'Quiz pour l\'audience', icon: Icons.quiz_outlined, value: 'Oui'),
              PropertyRow(label: 'Réactions et cadeaux', icon: Icons.redeem_outlined, value: 'Oui'),
              PropertyRow(label: 'Chat modéré', icon: Icons.shield_outlined, value: 'Automatique'),
            ],
          ),
          const SizedBox(height: 24),
          AppButton(label: 'Passer en direct', icon: Icons.sensors_rounded, style: AppButtonStyle.danger, loading: _busy, onPressed: ready ? _start : null),
          if (!ready)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Donne un titre d\'au moins 3 caractères.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}
