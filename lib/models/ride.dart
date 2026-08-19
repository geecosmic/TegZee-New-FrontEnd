import 'package:uuid/uuid.dart';

class Ride {
  final String id;
  final String driverUid;
  final String driverName;
  final String pickup;
  final String dropoff;
  final double price;
  final int seatsAvailable;
  final DateTime departureTime;
  final bool isBooked;
  final String status;

  const Ride({
    required this.id,
    required this.driverUid,
    required this.driverName,
    required this.pickup,
    required this.dropoff,
    required this.price,
    required this.seatsAvailable,
    required this.departureTime,
    this.isBooked = false,
    this.status = 'active',
  });

  // Create new ride
  factory Ride.create({
    required String driverUid,
    required String driverName,
    required String pickup,
    required String dropoff,
    required double price,
    required int seats,
    required DateTime departure,
  }) {
    return Ride(
      id: const Uuid().v4(),
      driverUid: driverUid,
      driverName: driverName,
      pickup: pickup,
      dropoff: dropoff,
      price: price,
      seatsAvailable: seats,
      departureTime: departure,
      isBooked: false,
      status: 'active',
    );
  }

  // From Supabase
  factory Ride.fromMap(Map<String, dynamic> map) {
    return Ride(
      id: map['id'],
      driverUid: map['driverUid'],
      driverName: map['driverName'],
      pickup: map['pickup'],
      dropoff: map['dropoff'],
      price: (map['price'] as num).toDouble(),
      seatsAvailable: map['seatsAvailable'],
      departureTime: DateTime.parse(map['departureTime']),
      isBooked: map['isBooked'] ?? false,
      status: map['status'] ?? 'active',
    );
  }

  // To Supabase
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'driverUid': driverUid,
      'driverName': driverName,
      'pickup': pickup,
      'dropoff': dropoff,
      'price': price,
      'seatsAvailable': seatsAvailable,
      'departureTime': departureTime.toIso8601String(),
      'isBooked': isBooked,
      'status': status,
    };
  }


}














