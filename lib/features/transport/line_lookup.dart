import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'package:zgz_ahora/data/line_stop.dart';
import 'package:zgz_ahora/repositories/transport_repo.dart';
import '../../data/sources/zgz_api.dart';
import '../../data/sources/zgz_mock.dart';

// ✅ usa el mismo row que en StopDetail
import 'package:zgz_ahora/features/transport/widgets/arrival_row.dart';

/// Página de consulta por Nº de línea con selector de sentido (destino)
class LineLookupPage extends StatefulWidget {
  const LineLookupPage({super.key});

  @override
  State<LineLookupPage> createState() => _LineLookupPageState();
}

class _LineLookupPageState extends State<LineLookupPage> {
  // Config
  static const int kBatchSize = 3; // nº postes por tanda
  static const int kMaxStops = 12; // tope duro por búsqueda
  static const int kProbeEnds = 4; // postes para sondear sentidos en extremos

  final repo = TransportRepo(api: ZgzApi(), mock: ZgzMock(), useMock: false);
  final ctrl = TextEditingController();

  bool loading = false;
  String? error;
  Position? _pos;

  // estado búsqueda
  String? _linea;
  List<LineStop> _allStops = [];
  int _loadedCount = 0;

  // resultados en UI
  final List<_StopWithArrivals> _items = [];

  // sentidos (destinos) detectados y selección del usuario
  final Set<String> _directions = {};
  String? _selectedDirection; // null = ambos sentidos

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _ensureLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        perm = await Geolocator.requestPermission();
      }
      _pos = await Geolocator.getCurrentPosition();
    } catch (_) {
      _pos = null;
    }
  }

  Future<void> _consultar() async {
    final linea = ctrl.text.trim();
    if (linea.isEmpty) {
      setState(() => error = 'Introduce un nº de línea (ej. 52)');
      return;
    }

    setState(() {
      loading = true;
      error = null;
      _items.clear();
      _directions.clear();
      _selectedDirection = null;
      _allStops = [];
      _loadedCount = 0;
      _linea = linea;
    });

    try {
      await _ensureLocation();

      // 1) Paradas de la línea
      var stops = await repo.lineStops(linea);

      // 2) Orden por distancia si hay ubicación
      if (_pos != null) {
        stops = repo.sortByDistance(stops, _pos!.latitude, _pos!.longitude);
      }

      // 3) Tope duro
      if (stops.length > kMaxStops) {
        stops = stops.sublist(0, kMaxStops);
      }

      _allStops = stops;
      _loadedCount = 0;

      // 4) Detectar sentidos (sondeo en extremos)
      await _inferDirections();

      // 5) Cargar primera tanda
      await _loadMore();
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  // Sondeo de sentidos: toma postes cercanos y del otro extremo para cubrir ambos finales de línea
  Future<void> _inferDirections() async {
    if (_linea == null || _allStops.isEmpty) return;
    final linea = _linea!;

    final head = _allStops.take(kProbeEnds);
    final tail = _allStops.reversed.take(kProbeEnds);
    final probe = [...head, ...tail];

    final counts = <String, int>{};

    await Future.wait(
      probe.map((s) async {
        final raw = await repo.rawDestinationsForPosteAndLine(s.poste, linea);
        for (final d in raw) {
          final key = _normDest(d);
          if (key.isEmpty) continue;
          counts[key] = (counts[key] ?? 0) + 1;
        }
      }),
    );

    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    setState(() {
      _directions
        ..clear()
        ..addAll(sorted.map((e) => e.key).take(2)); // máximo 2 sentidos
      _selectedDirection = null; // por defecto: ambos
    });
  }

  Future<void> _loadMore() async {
    if (_linea == null) return;
    final linea = _linea!;

    final start = _loadedCount;
    final end = (_loadedCount + kBatchSize).clamp(0, _allStops.length);
    if (start >= end) return;

    setState(() => loading = true);

    // Peticiones en paralelo de la tanda
    final futures = <Future<_StopWithArrivals>>[];
    for (final s in _allStops.sublist(start, end)) {
      futures.add(() async {
        final det = await repo.arrivalsByPosteDetailed(s.poste, linea);

        final norms = det.allDestinations
            .map(_normDest)
            .where((d) => d.isNotEmpty)
            .toSet();

        return _StopWithArrivals(
          stop: s,
          arrivals: det.arrivals.map((a) => _ArrivalVM.from(a)).toList(),
          destinations: norms,
        );
      }());
    }

    try {
      final newItems = await Future.wait(futures);
      setState(() {
        _items.addAll(newItems);
        _loadedCount = end;
        for (final it in newItems) {
          _directions.addAll(it.destinations);
        }
      });

      // Si aún no hay 2 sentidos detectados, reintenta el sondeo
      if (_directions.length < 2) {
        await _inferDirections();
      }
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  String _normDest(String s) {
    return s.trim().toUpperCase().replaceAll('.', '').replaceAll(',', '');
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (_allStops.length - _loadedCount).clamp(
      0,
      _allStops.length,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Consulta por línea')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // entrada de línea
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Número de línea (ej. 52)',
                hintText: 'Introduce p.ej. 52',
                prefixIcon: Icon(Icons.directions_bus),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _consultar(),
            ),
            const SizedBox(height: 12),

            // botón consultar
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: loading ? null : _consultar,
                icon: const Icon(Icons.search),
                label: const Text('Consultar'),
              ),
            ),

            const SizedBox(height: 12),

            // desplegable de sentido (con "Ambos sentidos")
            if (_directions.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: _selectedDirection,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Sentido',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Ambos sentidos'),
                  ),
                  ..._directions.map(
                    (d) => DropdownMenuItem<String?>(value: d, child: Text(d)),
                  ),
                ],
                onChanged: (val) => setState(() => _selectedDirection = val),
              ),
              const SizedBox(height: 8),
              if (_directions.length >= 2)
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Fin de línea: ${_directions.elementAt(0)}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Fin de línea: ${_directions.elementAt(1)}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ],
                ),
            ],

            const SizedBox(height: 8),
            if (loading) const LinearProgressIndicator(),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),

            // resultados + ver más
            Expanded(
              child: (_items.isEmpty && !loading)
                  ? const Center(child: Text('Sin resultados todavía'))
                  : Column(
                      children: [
                        Expanded(
                          child: ListView.builder(
                            itemCount: _items.length,
                            itemBuilder: (_, i) => _StopTile(
                              item: _items[i],
                              selectedDirection: _selectedDirection,
                            ),
                          ),
                        ),
                        if (remaining > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.expand_more),
                              label: Text('Ver más ($remaining)'),
                              onPressed: loading ? null : _loadMore,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ======== Tipos internos para la UI ========

class _StopWithArrivals {
  final LineStop stop;
  final List<_ArrivalVM> arrivals;
  final Set<String> destinations; // destinos normalizados en esa parada
  _StopWithArrivals({
    required this.stop,
    required this.arrivals,
    required this.destinations,
  });
}

/// View-model local (independiente de tipos internos del repo)
class _ArrivalVM {
  final String line; // 👈 añadido para el badge
  final String destination; // texto destino (normalizado)
  final int? firstMinutes;
  final int? secondMinutes;
  final String firstRaw;
  final String secondRaw;

  _ArrivalVM({
    required this.line,
    required this.destination,
    required this.firstMinutes,
    required this.secondMinutes,
    required this.firstRaw,
    required this.secondRaw,
  });

  factory _ArrivalVM.from(dynamic a) {
    String norm(String s) =>
        s.trim().toUpperCase().replaceAll('.', '').replaceAll(',', '');
    return _ArrivalVM(
      line: (a.line as String?) ?? '-', // 👈
      destination: norm(a.destination as String),
      firstMinutes: a.firstMinutes as int?,
      secondMinutes: a.secondMinutes as int?,
      firstRaw: a.firstRaw as String,
      secondRaw: a.secondRaw as String,
    );
  }
}

/// ======== helpers ========

String fmtMinutes(int? m, String raw) {
  if (m != null) return m <= 0 ? 'Ahora' : '$m min';
  // quita "1º:" "2º:" "Primero:" …
  var s = raw.trim();
  s = s.replaceFirst(
    RegExp(r'^\s*(\d+[ºª]?|primero|segundo)\s*:\s*', caseSensitive: false),
    '',
  );
  final n = RegExp(r'(\d{1,3})').firstMatch(s)?.group(1);
  return n != null ? '$n min' : '—';
}

/// ======== Tile de parada (unificado con StopDetail) ========

class _StopTile extends StatelessWidget {
  final _StopWithArrivals item;
  final String? selectedDirection; // null => ambos
  const _StopTile({required this.item, required this.selectedDirection});

  @override
  Widget build(BuildContext context) {
    // filtra por sentido si se ha elegido
    final arrivals = (selectedDirection == null)
        ? item.arrivals
        : item.arrivals
              .where((a) => a.destination == selectedDirection)
              .toList();

    if (arrivals.isEmpty) return const SizedBox.shrink();

    // Ordena por el primer tiempo ascendente
    arrivals.sort(
      (a, b) => (a.firstMinutes ?? 999).compareTo(b.firstMinutes ?? 999),
    );

    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Título de parada
          Text(
            item.stop.title,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),

          // Lista de llegadas (mismo componente ArrivalRow)
          ...arrivals.map(
            (a) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ArrivalRow(
                line: a.line,
                destination: a.destination,
                firstTime: fmtMinutes(a.firstMinutes, a.firstRaw),
                secondTime: fmtMinutes(a.secondMinutes, a.secondRaw),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
