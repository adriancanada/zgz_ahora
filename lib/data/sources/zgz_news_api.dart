import 'dart:convert';
import 'package:http/http.dart' as http;

class ZgzNewsApi {
  final String url = 'https://TU_DOMINIO.firebaseapp.com/news.json'; // TODO
  Future<List<Map<String, dynamic>>> list() async {
    final r = await http.get(Uri.parse(url));
    if (r.statusCode != 200) throw Exception('News error');
    return (json.decode(r.body) as List).cast<Map<String, dynamic>>();
  }
}
