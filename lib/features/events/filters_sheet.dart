import 'package:flutter/material.dart';

class EventsFiltersResult {
  final String? category;
  final DateTime? day;
  EventsFiltersResult({this.category, this.day});
}

class EventsFiltersSheet extends StatefulWidget {
  final List<String> categories;
  final String? selectedCategory;
  final DateTime? selectedDay;
  const EventsFiltersSheet({
    super.key,
    required this.categories,
    this.selectedCategory,
    this.selectedDay,
  });

  @override
  State<EventsFiltersSheet> createState() => _EventsFiltersSheetState();
}

class _EventsFiltersSheetState extends State<EventsFiltersSheet> {
  String? category;
  DateTime? day;

  @override
  void initState() {
    super.initState();
    category = widget.selectedCategory;
    day = widget.selectedDay;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todas')),
                ...widget.categories.map(
                  (c) => DropdownMenuItem(value: c, child: Text(c)),
                ),
              ],
              onChanged: (v) => setState(() => category = v),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.today),
              title: Text(
                day == null
                    ? 'Cualquier día'
                    : '${day!.day}/${day!.month}/${day!.year}',
              ),
              trailing: TextButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: now.subtract(const Duration(days: 365)),
                    lastDate: now.add(const Duration(days: 365)),
                    initialDate: day ?? now,
                  );
                  if (picked != null) setState(() => day = picked);
                },
                child: const Text('Elegir'),
              ),
              onLongPress: () => setState(() => day = null),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      EventsFiltersResult(category: null, day: null),
                    ),
                    child: const Text('Limpiar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(
                      context,
                      EventsFiltersResult(category: category, day: day),
                    ),
                    child: const Text('Aplicar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
