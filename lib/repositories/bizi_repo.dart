import 'package:zgz_ahora/data/sources/zgz_bizi_api.dart';
import 'package:zgz_ahora/data/sources/zgz_mock.dart';

import '../models/bizi_station.dart';

class BiziRepo {
  final ZgzBiziApi api;
  final ZgzMock mock;
  final bool useMock;
  BiziRepo({required this.api, required this.mock, this.useMock = true});
  Future<List<BiziStation>> stations() async {
    final raw = useMock ? await mock.biziStations() : await api.stations();
    return raw.map((j) => BiziStation.fromJson(j)).toList();
  }
}
