class EventItem {
  final String id;
  final String title;
  final String category;
  final DateTime dateStart;
  final DateTime? dateEnd;
  final String place;
  final String? imageUrl;
  EventItem({
    required this.id,
    required this.title,
    required this.category,
    required this.dateStart,
    this.dateEnd,
    required this.place,
    this.imageUrl,
  });
  factory EventItem.fromJson(Map<String, dynamic> j) => EventItem(
    id: j['id'].toString(),
    title: j['title'] ?? '',
    category: j['category'] ?? 'otros',
    dateStart: DateTime.parse(j['dateStart']),
    dateEnd: j['dateEnd'] != null ? DateTime.parse(j['dateEnd']) : null,
    place: j['place'] ?? '-',
    imageUrl: j['image'],
  );
}
