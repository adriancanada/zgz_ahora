import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zgz_ahora/repositories/transport_repo.dart';
import '../../data/sources/zgz_api.dart';
import '../../data/sources/zgz_mock.dart';

class PosteLookupPage extends StatefulWidget {
  const PosteLookupPage({super.key});

  @override
  State<PosteLookupPage> createState() => _PosteLookupPageState();
}

class _PosteLookupPageState extends State<PosteLookupPage> {
  final repo = TransportRepo(
    api: ZgzApi(),
    mock: ZgzMock(),
    useMock: false,
  ); // ya contra API real
  final ctrl = TextEditingController();
  bool loading = false;
  StopConsultaResult? result;
  String? error;

  Future<void> _consultar() async {
    final poste = ctrl.text.trim();
    if (poste.isEmpty) {
      setState(() => error = 'Introduce un nº de poste');
      return;
    }
    setState(() {
      loading = true;
      result = null;
      error = null;
    });
    try {
      final res = await repo.arrivalsByPoste(poste);
      setState(() => result = res);
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Consulta por poste')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Número de poste (ej. 401)',
                hintText: 'Introduce el nº de poste',
                prefixIcon: Icon(Icons.confirmation_number_outlined),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _consultar(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: loading ? null : _consultar,
                icon: const Icon(Icons.search),
                label: const Text('Consultar'),
              ),
            ),
            const SizedBox(height: 16),
            if (loading) const LinearProgressIndicator(),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (result != null) Expanded(child: _ResultView(result: result!)),
          ],
        ),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  final StopConsultaResult result;
  const _ResultView({required this.result});

  @override
  Widget build(BuildContext context) {
    if (result.arrivals.isEmpty) {
      return const Center(child: Text('Sin estimaciones ahora mismo'));
    }
    return ListView(
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              result.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        ...result.arrivals.map((a) => _ArrivalCard(a: a)),
      ],
    );
  }
}

class _ArrivalCard extends StatelessWidget {
  final ArrivalByLine a;
  const _ArrivalCard({required this.a});

  String _fmt(int? m, String raw) {
    if (m == null || m == 0) {
      // si no hay minutos detectables, mostramos el texto original ("En terminal.", etc.)
      final s = raw.trim();
      return s.isEmpty ? '—' : s.replaceAll('.', '');
    }
    return '$m min';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            a.line,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(a.destination.isEmpty ? '—' : a.destination),
        subtitle: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Chip(label: Text('1º: ${_fmt(a.firstMinutes, a.firstRaw)}')),
            Chip(label: Text('2º: ${_fmt(a.secondMinutes, a.secondRaw)}')),
          ],
        ),
      ),
    );
  }
}
