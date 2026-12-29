import 'package:flutter/material.dart';

import '../theme/mousumi_colors.dart';
import 'status_chip.dart';

class DetailRow extends StatelessWidget {
  const DetailRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: Text(label, style: theme.bodyMedium)),
          const SizedBox(width: 12),
          Expanded(flex: 6, child: SelectableText(value, textAlign: TextAlign.end, style: theme.bodyMedium?.copyWith(color: MousumiColors.textPrimary, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

/// A titled group of values. Lines separate it, not a box.
class DetailCard extends StatelessWidget {
  const DetailCard({super.key, required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
          for (final (label, value) in rows)
            DecoratedBox(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: MousumiColors.border))),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: DetailRow(label: label, value: value)),
            ),
        ],
      );
}

/// A number with its label underneath.
class MetricTile extends StatelessWidget {
  const MetricTile({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleMedium),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class NoticeBanner extends StatelessWidget {
  const NoticeBanner({super.key, required this.message, this.tone = StatusTone.info});

  final String message;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: tone.color.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(tone.icon, color: tone.color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: MousumiColors.textPrimary))),
          ],
        ),
      );
}

/// Bottom bar that keeps the main decision within thumb reach.
class ActionBarSurface extends StatelessWidget {
  const ActionBarSurface({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
        color: MousumiColors.surface,
        shape: const Border(top: BorderSide(color: MousumiColors.border)),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: children.length == 2
                ? Row(children: [Expanded(child: children.first), const SizedBox(width: 12), Expanded(child: children.last)])
                : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 8), child]]),
          ),
        ),
      );
}
