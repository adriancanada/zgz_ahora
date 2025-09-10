import 'package:zgz_ahora/data/sources/zgz_events_api.dart';
import 'package:zgz_ahora/data/sources/zgz_mock.dart';

import '../models/event_item.dart';

class EventsRepo {
  final ZgzEventsApi api;
  final ZgzMock mock;
  final bool useMock;
  EventsRepo({required this.api, required this.mock, this.useMock = true});
  Future<List<EventItem>> list() async {
    final raw = useMock ? await mock.events() : await api.list();
    return raw.map((j) => EventItem.fromJson(j)).toList();
  }
}
