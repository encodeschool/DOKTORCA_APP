/// Doctor returned by GET /doctors/nearby.
class Doctor {
  Doctor({
    required this.id,
    required this.fullName,
    required this.specialization,
    required this.clinicName,
    required this.rating,
    required this.price,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
  });

  final int id;
  final String fullName;
  final String specialization;
  final String clinicName;
  final double rating;
  final double price;
  final double latitude;
  final double longitude;
  final double distanceKm;

  factory Doctor.fromJson(Map<String, dynamic> j) => Doctor(
        id: (j['id'] as num).toInt(),
        fullName: j['fullName'] as String,
        specialization: j['specialization'] as String,
        clinicName: j['clinicName'] as String,
        rating: (j['rating'] as num).toDouble(),
        price: (j['consultationPrice'] as num).toDouble(),
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        distanceKm: (j['distanceKm'] as num).toDouble(),
      );
}
