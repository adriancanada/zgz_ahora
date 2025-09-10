import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

class ArrivalRow extends StatelessWidget {
  final String line; // Nº de línea (p.ej. "28")
  final String destination; // Destino (p.ej. "COSO")
  final String firstTime; // antes: firstText
  final String secondTime; // antes: secondText // "42 min" (o "—")
  const ArrivalRow({
    super.key,
    required this.line,
    required this.destination,
    required this.firstTime,
    required this.secondTime,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final tabular = const [FontFeature.tabularFigures()];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          // badge nº de línea redondo
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              line,
              style: text.titleMedium?.copyWith(
                color: cs.onPrimaryContainer,
                fontWeight: FontWeight.w700,
                fontFeatures: tabular,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // destino
          /*Expanded(
            child: Text(
              destination,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),*/
          const SizedBox(width: 12),

          // chips de tiempos (sin "1º"/"2º")
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TimeChip(label: firstTime, filled: true),
              if (secondTime != '—' && secondTime != firstTime) ...[
                const SizedBox(width: 8),
                _TimeChip(label: secondTime),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  final String label;
  final bool filled;
  const _TimeChip({required this.label, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final bg = filled ? cs.primaryContainer : cs.surface;
    final fg = filled ? cs.onPrimaryContainer : cs.onSurfaceVariant;
    final border = filled ? Colors.transparent : cs.outlineVariant;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: text.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
