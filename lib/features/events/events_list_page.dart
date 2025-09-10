import 'package:flutter/material.dart';
import 'package:zgz_ahora/models/event_item.dart';
import 'package:zgz_ahora/repositories/events_repor.dart';

import '../../data/sources/zgz_events_api.dart';
import '../../data/sources/zgz_mock.dart';

import 'filters_sheet.dart';
import 'package:intl/intl.dart';

class EventsListPage extends StatefulWidget {
  const EventsListPage({super.key});
  @override
  State<EventsListPage> createState() => _EventsListPageState();
}

class _EventsListPageState extends State<EventsListPage> {
  final repo = EventsRepo(api: ZgzEventsApi(), mock: ZgzMock(), useMock: true);
  List<EventItem> items = [];
  bool loading = true;
  String? categoryFilter;
  DateTime? dayFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await repo.list();
    if (mounted) {
      setState(() {
        items = data;
        loading = false;
      });
    }
  }

  List<EventItem> get filtered {
    return items.where((e) {
      final okCat = categoryFilter == null || e.category == categoryFilter;
      final okDay =
          dayFilter == null ||
          (e.dateStart.year == dayFilter!.year &&
              e.dateStart.month == dayFilter!.month &&
              e.dateStart.day == dayFilter!.day);
      return okCat && okDay;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('EEE d/MM • HH:mm', 'es');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cultura / Agenda'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () async {
              final res = await showModalBottomSheet<EventsFiltersResult>(
                context: context,
                showDragHandle: true,
                builder: (_) => EventsFiltersSheet(
                  selectedCategory: categoryFilter,
                  selectedDay: dayFilter,
                  categories: {for (var e in items) e.category}.toList()
                    ..sort(),
                ),
              );
              if (res != null) {
                setState(() {
                  categoryFilter = res.category;
                  dayFilter = res.day;
                });
              }
            },
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 0),
              itemBuilder: (_, i) {
                final e = filtered[i];
                return ListTile(
                  title: Text(e.title),
                  subtitle: Text('${e.place} • ${df.format(e.dateStart)}'),
                );
              },
            ),
    );
  }
}
