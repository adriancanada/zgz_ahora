import 'package:zgz_ahora/data/sources/zgz_bikepark_api.dart';
import 'package:zgz_ahora/data/sources/zgz_mock.dart';

import '../models/bike_parking.dart';

class BikeparkRepo {
  final ZgzBikeparkApi api;
  final ZgzMock mock;
  final bool useMock;
  BikeparkRepo({required this.api, required this.mock, this.useMock = true});
  Future<List<BikeParking>> all() async {
    final raw = useMock ? await mock.bikeParkings() : await api.all();
    return raw.map((j) => BikeParking.fromJson(j)).toList();
  }
}
