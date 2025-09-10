import 'package:flutter/material.dart';
import 'package:zgz_ahora/models/news_item.dart';

import 'package:intl/intl.dart';

class NewsDetailPage extends StatelessWidget {
  final NewsItem item;
  const NewsDetailPage({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy HH:mm');
    return Scaffold(
      appBar: AppBar(title: Text(item.title)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(
              df.format(item.date),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            if (item.imageUrl != null)
              Image.network(item.imageUrl!, fit: BoxFit.cover),
            const SizedBox(height: 12),
            Text(item.body),
          ],
        ),
      ),
    );
  }
}
