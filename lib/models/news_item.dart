class NewsItem {
  final String id;
  final String title;
  final String body;
  final DateTime date;
  final String? imageUrl;
  NewsItem({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    this.imageUrl,
  });
  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
    id: j['id'].toString(),
    title: j['title'] ?? '',
    body: j['body'] ?? '',
    date: DateTime.parse(j['date']),
    imageUrl: j['image'],
  );
}
