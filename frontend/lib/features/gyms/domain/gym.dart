class Gym {
  const Gym({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    required this.disciplines,
    required this.hasSupervisor,
    required this.openHours,
    this.distanceKm,
  });

  final String id;
  final String name;
  final String address;
  final String city;
  final List<String> disciplines;
  final bool hasSupervisor;
  final String openHours;
  final double? distanceKm;

  factory Gym.fromJson(Map<String, dynamic> j) => Gym(
        id: j['id'] as String,
        name: j['name'] as String,
        address: j['address'] as String,
        city: j['city'] as String,
        disciplines: List<String>.from(j['disciplines'] as List? ?? const []),
        hasSupervisor: j['has_supervisor'] as bool? ?? false,
        openHours: j['open_hours'] as String? ?? '',
        distanceKm: (j['distance_km'] as num?)?.toDouble(),
      );
}
