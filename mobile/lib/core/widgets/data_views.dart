import 'package:flutter/material.dart';

import '../services/haptics.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'ui_kit.dart';

// ------------------------------------------------------------------ tables

/// One column of an [AppDataTable].
class TableColumn<T> {
  const TableColumn({required this.label, required this.cell, this.flex = 1, this.width, this.numeric = false, this.sortBy, this.minTableWidth = 0});

  /// Plain-text column: [value] is shown as is (tabular figures when [numeric]).
  factory TableColumn.text({
    required String label,
    required String Function(T row) value,
    int flex = 1,
    double? width,
    bool numeric = false,
    Comparable<Object?> Function(T row)? sortBy,
    double minTableWidth = 0,
    Color? Function(T row)? color,
  }) => TableColumn(
    label: label,
    flex: flex,
    width: width,
    numeric: numeric,
    sortBy: sortBy,
    minTableWidth: minTableWidth,
    cell: (context, row) {
      final style = numeric ? AppType.number(14, weight: FontWeight.w600) : Theme.of(context).textTheme.bodyMedium;
      final c = color?.call(row);
      return Text(
        value(row),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: c == null ? style : style?.copyWith(color: c),
      );
    },
  );

  final String label;
  final Widget Function(BuildContext context, T row) cell;

  /// Share of the remaining width (ignored when [width] is set).
  final int flex;
  final double? width;

  /// Right-aligned, tabular figures.
  final bool numeric;

  /// Makes the header tappable to sort by this key.
  final Comparable<Object?> Function(T row)? sortBy;

  /// The column is hidden when the table is narrower than this (secondary data on phones).
  final double minTableWidth;
}

/// Data table in the app's flat style: overline header, hairline rows,
/// tabular numbers, optional sorting and a highlighted row ("me").
///
/// Rows are laid out with [Row]s rather than [Table] so that long lists stay
/// cheap and each row can be tapped; columns can drop out on narrow screens.
class AppDataTable<T> extends StatefulWidget {
  const AppDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onRowTap,
    this.highlight,
    this.initialSort,
    this.initialAscending = false,
    this.rowHeight = 56,
    this.emptyLabel = 'Aucune donnée',
    this.footer,
  });

  final List<TableColumn<T>> columns;
  final List<T> rows;
  final ValueChanged<T>? onRowTap;
  final bool Function(T row)? highlight;

  /// Index in [columns] of the column sorted on first display (null keeps the given order).
  final int? initialSort;
  final bool initialAscending;
  final double rowHeight;
  final String emptyLabel;

  /// Small caption under the table ("Mis à jour il y a 2 min").
  final String? footer;

  @override
  State<AppDataTable<T>> createState() => _AppDataTableState<T>();
}

class _AppDataTableState<T> extends State<AppDataTable<T>> {
  late int? _sort = widget.initialSort;
  late bool _ascending = widget.initialAscending;

  List<T> get _sorted {
    final key = _sort == null ? null : widget.columns[_sort!].sortBy;
    if (key == null) return widget.rows;
    final list = [...widget.rows]..sort((a, b) => key(a).compareTo(key(b)));
    return _ascending ? list : list.reversed.toList();
  }

  void _toggleSort(int index) {
    Haptics.selectionClick();
    setState(() {
      if (_sort == index) {
        _ascending = !_ascending;
      } else {
        _sort = index;
        _ascending = false;
      }
    });
  }

  Widget _sized(TableColumn<T> c, Widget child) {
    final aligned = Align(alignment: c.numeric ? Alignment.centerRight : Alignment.centerLeft, child: child);
    return c.width != null ? SizedBox(width: c.width, child: aligned) : Expanded(flex: c.flex, child: aligned);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final visible = [
          for (final (i, c) in widget.columns.indexed)
            if (box.maxWidth >= c.minTableWidth) (i, c),
        ];
        final rows = _sorted;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppSpace.radius),
                border: Border.all(color: AppColors.line),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpace.radius - 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header.
                    Container(
                      height: 38,
                      color: AppColors.surfaceHigh,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          for (final (gap, (i, c)) in visible.indexed) ...[
                            if (gap > 0) const SizedBox(width: 10),
                            _sized(
                              c,
                              _HeaderCell(
                                label: c.label,
                                numeric: c.numeric,
                                active: _sort == i,
                                ascending: _ascending,
                                onTap: c.sortBy == null ? null : () => _toggleSort(i),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(widget.emptyLabel, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                      ),
                    for (final (r, row) in rows.indexed) ...[
                      if (r > 0) const Divider(height: 1),
                      _TableRow(
                        height: widget.rowHeight,
                        highlighted: widget.highlight?.call(row) ?? false,
                        onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(row),
                        children: [
                          for (final (gap, (_, c)) in visible.indexed) ...[if (gap > 0) const SizedBox(width: 10), _sized(c, c.cell(context, row))],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (widget.footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(widget.footer!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textFaint)),
              ),
          ],
        );
      },
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({required this.label, required this.numeric, required this.active, required this.ascending, this.onTap});

  final String label;
  final bool numeric;
  final bool active;
  final bool ascending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.text : AppColors.textMuted;
    final text = Text(
      label.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppType.overline.copyWith(color: color),
    );
    if (onTap == null) return text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: text),
            const SizedBox(width: 2),
            Icon(
              active ? (ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded) : Icons.unfold_more_rounded,
              size: 13,
              color: active ? AppColors.volt : AppColors.textFaint,
            ),
          ],
        ),
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({required this.height, required this.highlighted, required this.children, this.onTap});

  final double height;
  final bool highlighted;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: highlighted
          ? BoxDecoration(
              color: AppColors.tint(AppColors.volt, 0.08),
              border: const Border(left: BorderSide(color: AppColors.volt, width: 3)),
            )
          : null,
      child: Row(children: children),
    );
    if (onTap == null) return content;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          Haptics.selectionClick();
          onTap!();
        },
        child: content,
      ),
    );
  }
}

/// Avatar + name (+ caption) cell, used in people tables.
class PersonCell extends StatelessWidget {
  const PersonCell({super.key, required this.name, this.avatar, this.caption, this.highlighted = false});

  final String name;
  final String? avatar;
  final String? caption;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        UserAvatar(name: name, avatar: avatar, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.titleSmall?.copyWith(color: highlighted ? AppColors.volt : null),
              ),
              if (caption != null) Text(caption!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.bodySmall?.copyWith(fontSize: 11.5)),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ detail views

/// Header of a detail screen: visual, overline, title, subtitle and tags.
class DetailHeader extends StatelessWidget {
  const DetailHeader({super.key, required this.leading, required this.title, this.overline, this.subtitle, this.tags = const [], this.trailing});

  final Widget leading;
  final String title;
  final String? overline;
  final String? subtitle;
  final List<Widget> tags;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (overline != null) ...[Text(overline!.toUpperCase(), style: AppType.overline), const SizedBox(height: 4)],
              Text(title, style: theme.headlineSmall),
              if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!, style: theme.bodySmall)],
              if (tags.isNotEmpty) ...[const SizedBox(height: 10), Wrap(spacing: 6, runSpacing: 6, children: tags)],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// A row of key figures separated by hairlines (App Store style):
/// `12 k | 4.8 | #3`, value over label.
class MetricStrip extends StatelessWidget {
  const MetricStrip({super.key, required this.metrics});

  final List<Metric> metrics;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: AppColors.line)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (i, m) in metrics.indexed) ...[
              if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: AppColors.line),
              Expanded(
                child: Column(
                  children: [
                    Text(m.label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline.copyWith(fontSize: 10)),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (m.icon != null) ...[Icon(m.icon, size: 16, color: m.color ?? AppColors.textMuted), const SizedBox(width: 4)],
                        Flexible(
                          child: Text(
                            m.value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.number(19, color: m.color ?? AppColors.text),
                          ),
                        ),
                      ],
                    ),
                    if (m.caption != null) ...[
                      const SizedBox(height: 3),
                      Text(m.caption!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class Metric {
  const Metric(this.value, this.label, {this.icon, this.color, this.caption});

  final String value;
  final String label;
  final IconData? icon;
  final Color? color;
  final String? caption;
}

/// Inset grouped list (iOS Settings style): an overline title, rows in one
/// rounded surface separated by hairlines, an optional footnote.
class GroupedSection extends StatelessWidget {
  const GroupedSection({super.key, this.title, required this.children, this.footer, this.trailing});

  final String? title;
  final List<Widget> children;
  final String? footer;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Row(
              children: [
                Expanded(child: Text(title!.toUpperCase(), style: AppType.overline)),
                ?trailing,
              ],
            ),
          ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(height: 1, indent: 14), c],
            ],
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(footer!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textFaint)),
          ),
      ],
    );
  }
}

/// Label on the left, value on the right; tappable rows get a chevron.
class PropertyRow extends StatelessWidget {
  const PropertyRow({super.key, required this.label, this.value, this.valueWidget, this.icon, this.valueColor, this.onTap, this.numeric = false});

  final String label;
  final String? value;
  final Widget? valueWidget;
  final IconData? icon;
  final Color? valueColor;
  final VoidCallback? onTap;

  /// Shows the value in tabular display figures.
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final valueStyle = numeric
        ? AppType.number(15, color: valueColor ?? AppColors.text, weight: FontWeight.w600)
        : theme.bodyMedium?.copyWith(color: valueColor ?? AppColors.textMuted);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 19, color: AppColors.textMuted), const SizedBox(width: 12)],
            Expanded(
              child: Text(label, style: theme.bodyMedium?.copyWith(color: AppColors.text)),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: valueWidget ?? Text(value ?? '—', textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis, style: valueStyle),
              ),
            ),
            if (onTap != null) ...[const SizedBox(width: 6), const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textFaint)],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: () {
        Haptics.selectionClick();
        onTap!();
      },
      child: row,
    );
  }
}

/// Bottom sheet scaffold for quick detail views (tournament, item, player…).
Future<T?> showDetailSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: builder(context)),
    ),
  );
}
