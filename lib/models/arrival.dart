// lib/models/arrival.dart
class Arrival {
  final String line;
  final String destination;
  final int? firstMinutes;
  final int? secondMinutes;

  Arrival({
    required this.line,
    required this.destination,
    this.firstMinutes,
    this.secondMinutes,
  });
}
