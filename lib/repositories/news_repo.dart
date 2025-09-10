import 'package:zgz_ahora/data/sources/zgz_mock.dart';
import 'package:zgz_ahora/data/sources/zgz_news_api.dart';

import '../models/news_item.dart';

class NewsRepo {
  final ZgzNewsApi api;
  final ZgzMock mock;
  final bool useMock;
  NewsRepo({required this.api, required this.mock, this.useMock = true});
  Future<List<NewsItem>> list() async {
    final raw = useMock ? await mock.news() : await api.list();
    return raw.map((j) => NewsItem.fromJson(j)).toList();
  }
}
