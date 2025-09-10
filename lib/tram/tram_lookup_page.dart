import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// ------------------ Modelos ------------------
class TramDestination {
  final String linea; // "L1"
  final String destino; // "MAGO DE OZ"
  final int minutos; // 0..n
  TramDestination({
    required this.linea,
    required this.destino,
    required this.minutos,
  });
  factory TramDestination.fromJson(Map<String, dynamic> j) => TramDestination(
    linea: (j['linea'] ?? '').toString(),
    destino: (j['destino'] ?? '').toString(),
    minutos: (j['minutos'] ?? 0) is int
        ? j['minutos'] as int
        : int.tryParse((j['minutos'] ?? '0').toString()) ?? 0,
  );
}

class TramStop {
  final String id;
  final String title;
  final Uri uri;
  final DateTime? lastUpdated;
  final List<String> mensajes;
  final List<TramDestination> destinos;
  final double? lat;
  final double? lon;
  TramStop({
    required this.id,
    required this.title,
    required this.uri,
    required this.lastUpdated,
    required this.mensajes,
    required this.destinos,
    required this.lat,
    required this.lon,
  });
  factory TramStop.fromJson(Map<String, dynamic> j) {
    final geometry = j['geometry'] as Map<String, dynamic>?;
    final coords = (geometry?['coordinates'] as List?) ?? const [];
    final lon = (coords.isNotEmpty ? (coords[0] as num?)?.toDouble() : null);
    final lat = (coords.length > 1 ? (coords[1] as num?)?.toDouble() : null);
    final updated = j['lastUpdated'] != null
        ? DateTime.tryParse(j['lastUpdated'].toString())
        : null;
    final destinos = ((j['destinos'] as List?) ?? const [])
        .map((e) => TramDestination.fromJson(e as Map<String, dynamic>))
        .toList();
    return TramStop(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      uri: Uri.parse((j['uri'] ?? 'https://www.zaragoza.es/').toString()),
      lastUpdated: updated,
      mensajes: ((j['mensajes'] ?? []) as List)
          .map((e) => e.toString())
          .toList(),
      destinos: destinos,
      lat: lat,
      lon: lon,
    );
  }
}

// ------------------ Servicio ------------------
class TramService {
  static const _url =
      'https://www.zaragoza.es/sede/servicio/urbanismo-infraestructuras/transporte-urbano/parada-tranvia.json';
  List<TramStop>? _cache;
  DateTime? _cacheAt;
  Future<List<TramStop>> fetchStops({
    Duration ttl = const Duration(seconds: 60),
  }) async {
    final now = DateTime.now();
    if (_cache != null && _cacheAt != null && now.difference(_cacheAt!) < ttl)
      return _cache!;
    final res = await http.get(
      Uri.parse(_url),
      headers: {'Accept': 'application/json'},
    );
    if (res.statusCode != 200) throw Exception('Error ${res.statusCode}');
    final body =
        json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final results = (body['result'] as List?) ?? const [];
    final stops = results
        .map((e) => TramStop.fromJson(e as Map<String, dynamic>))
        .toList();
    _cache = stops;
    _cacheAt = now;
    return stops;
  }
}

// ------------------ Fuzzy matching ------------------
String _normalize(String s) {
  final lower = s.toLowerCase().trim();
  final replaced = lower
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');
  final cleaned = replaced.replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ');
  final tokens = cleaned
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  const stop = {'de', 'del', 'la', 'el', 'los', 'las', 'y'};
  final filtered = tokens.where((t) => !stop.contains(t)).toList()..sort();
  return filtered.join(' ');
}

int _lev(String a, String b) {
  final m = a.length, n = b.length;
  if (m == 0) return n;
  if (n == 0) return m;
  final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) dp[i][0] = i;
  for (var j = 0; j <= n; j++) dp[0][j] = j;
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      dp[i][j] = math.min(
        math.min(dp[i - 1][j] + 1, dp[i][j - 1] + 1),
        dp[i - 1][j - 1] + cost,
      );
    }
  }
  return dp[m][n];
}

double _sim(String a, String b) {
  final an = _normalize(a), bn = _normalize(b);
  if (an.isEmpty || bn.isEmpty) return 0.0;
  final d = _lev(an, bn).toDouble();
  final maxLen = math.max(an.length, bn.length).toDouble();
  return 1.0 - (d / maxLen);
}

class BestMatch {
  final String canonicalTitle;
  final double score;
  final List<TramStop> stops;
  BestMatch(this.canonicalTitle, this.score, this.stops);
}

BestMatch? bestTitleMatch(
  String query,
  List<TramStop> all, {
  double threshold = 0.6,
}) {
  if (query.trim().isEmpty) return null;
  final Map<String, List<TramStop>> byTitle = {};
  for (final s in all) {
    byTitle.putIfAbsent(s.title, () => []).add(s);
  }
  BestMatch? best;
  byTitle.forEach((title, stops) {
    final sc = _sim(query, title);
    if (best == null || sc > best!.score) best = BestMatch(title, sc, stops);
  });
  return (best != null && best!.score >= threshold) ? best : null;
}

List<String> topTitleSuggestions(
  String query,
  List<TramStop> all, {
  int limit = 6,
}) {
  final titles = all.map((e) => e.title).toSet().toList();
  titles.sort((a, b) => _sim(query, b).compareTo(_sim(query, a)));
  return titles.take(limit).toList();
}

// ------------------ UI ------------------
class TramLookupPage extends StatefulWidget {
  const TramLookupPage({super.key});
  @override
  State<TramLookupPage> createState() => _TramLookupPageState();
}

class _TramLookupPageState extends State<TramLookupPage> {
  final _svc = TramService();
  final TextEditingController _controller = TextEditingController();
  Future<List<TramStop>>? _future;
  BestMatch? _match;
  List<String> _suggestions = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _future = _svc.fetchStops();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() async {
    final q = _controller.text;
    final stops = await _future;
    if (!mounted || stops == null) return;

    // ¿coincide exactamente con algún título? (case-insensitive, trim)
    final exact = stops.any(
      (s) => s.title.toLowerCase().trim() == q.toLowerCase().trim(),
    );

    // ¿coincidencia casi exacta por similitud?
    final bm = bestTitleMatch(q, stops);
    final nearExact = (bm != null && bm.score >= 0.98); // umbral alto

    setState(() {
      if (q.trim().isEmpty || exact || nearExact) {
        _suggestions = []; // ⬅️ no mostramos sugerencias
      } else {
        _suggestions = topTitleSuggestions(q, stops, limit: 6);
      }
    });
  }

  Future<void> _search() async {
    // Oculta teclado y sugerencias al iniciar búsqueda
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _match = null;
      _suggestions = []; // ⬅️ limpia sugerencias
    });

    try {
      final stops = await _svc.fetchStops();
      final q = _controller.text;
      final m = bestTitleMatch(q, stops);
      setState(() {
        _match = m;
        if (m == null) {
          _error = 'No encuentro ninguna parada parecida a "$q".';
        }
      });
    } catch (_) {
      setState(
        () => _error = 'No se han podido cargar los datos. Inténtalo de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tranvía — Buscar parada')),
      body: FutureBuilder<List<TramStop>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(child: Text('Error al cargar datos'));
          }

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Buscador editable (simple y fiable)
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        hintText: 'Buscar parada de tranvía…',
                        border: InputBorder.none,
                        icon: Icon(Icons.search),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Sugerencias debajo
                if (_suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _suggestions.map((s) {
                      return ActionChip(
                        label: Text(s),
                        onPressed: () {
                          _controller.text = s;
                          _controller.selection = TextSelection.fromPosition(
                            TextPosition(offset: _controller.text.length),
                          );
                          FocusScope.of(context).unfocus(); // ⬅️ cierra teclado
                          setState(
                            () => _suggestions = [],
                          ); // ⬅️ limpia sugerencias
                          _search();
                        },
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 12),

                if (_error != null) ...[
                  Card(
                    color: cs.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _error!,
                        style: text.bodyMedium?.copyWith(
                          color: cs.onErrorContainer,
                        ),
                      ),
                    ),
                  ),
                ] else if (_match != null) ...[
                  _ResultBlock(match: _match!),
                ] else ...[
                  Expanded(
                    child: Center(
                      child: Text(
                        'Busca una parada por su nombre.\nTe sugeriremos la más parecida aunque te equivoques al escribir.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

// ------------------ Resultados ------------------
class _ResultBlock extends StatelessWidget {
  final BestMatch match;
  const _ResultBlock({required this.match});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(match.canonicalTitle, style: text.titleMedium),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Confianza de coincidencia',
                child: Chip(
                  label: Text('${(match.score * 100).toStringAsFixed(0)}%'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Builder(
              builder: (context) {
                final stops = [...match.stops];

                int _minMinutes(TramStop s) => s.destinos.isEmpty
                    ? 999
                    : s.destinos
                          .map((d) => d.minutos)
                          .reduce((a, b) => a < b ? a : b);

                String _sentido(TramStop s) =>
                    s.destinos.isNotEmpty ? s.destinos.first.destino : '—';

                stops.sort((a, b) {
                  final byMin = _minMinutes(a).compareTo(_minMinutes(b));
                  if (byMin != 0) return byMin;
                  return _sentido(a).compareTo(_sentido(b));
                });

                return ListView.separated(
                  itemCount: stops.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _StopCard(stop: stops[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StopCard extends StatelessWidget {
  final TramStop stop;
  const _StopCard({required this.stop});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final sentido = stop.destinos.isNotEmpty
        ? stop.destinos.first.destino
        : '—';

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.tram, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sentido $sentido · Parada ${stop.id}',
                    style: text.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (stop.lat != null && stop.lon != null)
                  IconButton(
                    tooltip: 'Abrir en mapas',
                    icon: const Icon(Icons.map_outlined),
                    onPressed: () async {
                      final uri = Uri.parse(
                        'https://maps.google.com/?q=${stop.lat},${stop.lon}',
                      );
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (stop.destinos.isNotEmpty) ...[
              ...stop.destinos.map(
                (d) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          d.linea,
                          style: text.labelSmall?.copyWith(
                            color: cs.onSecondaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(d.destino, style: text.bodyMedium)),
                      Text(
                        d.minutos == 0 ? 'En parada' : '${d.minutos} min',
                        style: text.labelLarge?.copyWith(color: cs.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              Text(
                'Sin tiempos publicados ahora mismo',
                style: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.update, size: 16),
                const SizedBox(width: 4),
                Text(
                  _fmtUpdated(stop.lastUpdated),
                  style: text.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    if (await canLaunchUrl(stop.uri)) {
                      await launchUrl(
                        stop.uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                  child: const Text('Ficha'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _fmtUpdated(DateTime? dt) {
    if (dt == null) return '—';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return 'Actualizado: $hh:$mm';
  }
}
