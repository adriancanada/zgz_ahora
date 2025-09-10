// repositories/pharmacy_repo.dart
import 'package:intl/intl.dart';
import 'package:zgz_ahora/data/sources/zgz_api.dart';
import 'package:zgz_ahora/models/pharmacy.dart';

class PharmacyRepo {
  final ZgzApi api;
  PharmacyRepo({required this.api});

  Future<List<Pharmacy>> guardToday() async {
    final fecha = DateFormat('dd-MM-yyyy').format(DateTime.now());
    final rows = await api.guardPharmaciesCsv(fecha);
    return rows.map((r) => Pharmacy.fromCsv(r)).toList();
  }

  Future<List<Pharmacy>> horarioAmpliado() async {
    final raw = await api.guardPharmacies();
    return raw
        .map((j) => Pharmacy.fromJson(j as Map<String, dynamic>))
        .toList();
  }
}
