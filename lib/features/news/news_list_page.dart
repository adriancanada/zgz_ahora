import 'package:flutter/material.dart';
import 'package:zgz_ahora/models/news_item.dart';
import 'package:zgz_ahora/repositories/news_repo.dart';

import '../../data/sources/zgz_news_api.dart';
import '../../data/sources/zgz_mock.dart';

import 'news_detail_page.dart';
import 'package:intl/intl.dart';

class NewsListPage extends StatefulWidget {
  const NewsListPage({super.key});
  @override
  State<NewsListPage> createState() => _NewsListPageState();
}

class _NewsListPageState extends State<NewsListPage> {
  final repo = NewsRepo(api: ZgzNewsApi(), mock: ZgzMock(), useMock: true);
  List<NewsItem> items = [];
  bool loading = true;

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

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy HH:mm');
    return Scaffold(
      appBar: AppBar(title: const Text('Noticias')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 0),
              itemBuilder: (_, i) {
                final n = items[i];
                return ListTile(
                  title: Text(n.title),
                  subtitle: Text(df.format(n.date)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => NewsDetailPage(item: n)),
                  ),
                );
              },
            ),
    );
  }
}
