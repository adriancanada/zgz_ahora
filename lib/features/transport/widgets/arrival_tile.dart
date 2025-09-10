// lib/features/transport/widgets/arrival_tile.dart
import 'package:flutter/material.dart';
import 'package:zgz_ahora/models/arrival.dart';

class ArrivalTile extends StatelessWidget {
  final Arrival arrival;
  const ArrivalTile({super.key, required this.arrival});

  String _fmt(int? m) {
    if (m == null) return '—';
    if (m <= 0) return 'Ahora';
    return '$m min';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: cs.primary,
        child: Text(
          arrival.line,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(_fmt(arrival.firstMinutes)),
      subtitle: Text(arrival.destination, overflow: TextOverflow.ellipsis),
      trailing: Text(
        _fmt(arrival.secondMinutes),
        style: TextStyle(color: cs.onSurfaceVariant),
      ),
    );
  }
}
