import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:ridefi/services/notification_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';
import '../widgets/gradient_scaffold.dart';
import 'waiting_for_driver_screen.dart';

class NearbyDriversScreen extends StatefulWidget {
  final String pickupAddress;
  final String dropoffAddress;
  final LatLng pickupLatLng;
  final LatLng dropoffLatLng;
  final AppUser user;
  final double estimatedPrice;
  final String paymentMethod;
  // final String passengerId;

  const NearbyDriversScreen({
    super.key,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickupLatLng,
    required this.dropoffLatLng,
    required this.user,
    required this.estimatedPrice,
    required this.paymentMethod,
  });

  @override
  State<NearbyDriversScreen> createState() => _NearbyDriversScreenState();
}

class _NearbyDriversScreenState extends State<NearbyDriversScreen> {
  List<Map<String, dynamic>> _nearbyDrivers = [];
  bool _loading = true;
  bool _isRequesting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _findNearbyDrivers();
  }

  Future<void> _findNearbyDrivers() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final supabase = Supabase.instance.client;

      final response = await supabase
          .from('profiles')
          .select('''
            uid, displayName, phone, car_model, car_color, license_plate,
            current_latitude, current_longitude, is_online, vehicle_image,
            brand, vehicle_type
          ''')
          .eq('is_online', true);

      print('🔍 Total online drivers: ${response.length}');

      List<Map<String, dynamic>> driversWithEta = [];

      for (var driver in response) {
        final lat = driver['current_latitude'];
        final lng = driver['current_longitude'];

        print('📍 Driver ${driver['displayName']} → lat: $lat, lng: $lng');

        if (lat != null && lng != null) {
          final distance = _calculateDistance(
            widget.pickupLatLng.latitude,
            widget.pickupLatLng.longitude,
            lat as double,
            lng as double,
          );

          double getAverageSpeed() {
            final hour = DateTime.now().hour;
            // Rush hour: 6-9am, 4-7pm
            if ((hour >= 6 && hour <= 9) || (hour >= 16 && hour <= 19)) {
              return 12; // Slow traffic
            }
            // Late night: 10pm - 5am
            if (hour >= 22 || hour <= 5) {
              return 25; // Fast traffic
            }
            return 18; // Normal traffic
          }

          final etaMinutes = (distance / getAverageSpeed()) * 60;

          // final etaMinutes = (distance / 15) * 60;

          driver['distance_km'] = distance < 1
              ? '${(distance * 1000).round()} m'
              : distance.toStringAsFixed(1);

          driver['eta_minutes'] = etaMinutes.round();
          driver['eta_unit'] = etaMinutes > 60 ? 'hour' : 'min';

          print('✅ Success: ${driver['distance_km']} km | ${driver['eta_minutes']} ${driver['eta_unit']}');
        } else {
          driver['distance_km'] = '?';
          driver['eta_minutes'] = null;
          driver['eta_unit'] = null;
          print('❌ No location data for this driver');
        }

        driversWithEta.add(driver);
      }

      driversWithEta.sort((a, b) {
        final aDist = a['distance_km'] == '?' ? 9999 : double.tryParse(a['distance_km'].toString()) ?? 9999;
        final bDist = b['distance_km'] == '?' ? 9999 : double.tryParse(b['distance_km'].toString()) ?? 9999;
        return aDist.compareTo(bDist);
      });

      setState(() {
        _nearbyDrivers = driversWithEta;
        _loading = false;
      });
    } catch (e) {
      print('❌ Error: $e');
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) * sin(dLon / 2) * sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * (pi / 180);

  // ================== REQUEST RIDE ==================
  Future<void> _requestRide(Map<String, dynamic> driver) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Ride Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ride Details:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('From: ${widget.pickupAddress}'),
            Text('To: ${widget.dropoffAddress}'),
            const SizedBox(height: 12),
            const Text('Driver Details:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('Name: ${driver['displayName'] ?? 'Unknown'}'),
            Text('Car: ${driver['brand'] ?? ''} ${driver['car_model'] ?? ''} ${driver['car_color'] ?? ''}'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm', style: TextStyle(color: Colors.green))),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isRequesting = true);

    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      final response = await supabase.from('ride_requests').insert({
        'passenger_id': user.id,
        'driver_id': driver['uid'],
        'pickup_address': widget.pickupAddress,
        'dropoff_address': widget.dropoffAddress,
        'pickup_lat': widget.pickupLatLng.latitude,
        'pickup_lng': widget.pickupLatLng.longitude,
        'dropoff_lat': widget.dropoffLatLng.latitude,
        'dropoff_lng': widget.dropoffLatLng.longitude,
        'price': widget.estimatedPrice,
        'status': 'confirmed',
        'payment_method': widget.paymentMethod,
        'created_at': DateTime.now().toIso8601String(),
      }).select();

      final rideRequestId = response[0]['id'];

      await NotificationService.sendToUser(
        driver['uid'],
        'New Ride Request',
        '${widget.user.displayName} wants to ride with you',
      );

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => WaitingForDriverScreen(
              user: widget.user,
              rideRequestId: rideRequestId,
              pickupAddress: widget.pickupAddress,
              dropoffAddress: widget.dropoffAddress,
              driverId: driver['uid'],
              driverName: driver['displayName'] ?? 'Driver',
              driverPhone: driver['phone'] ?? '',
              driverCarModel: driver['car_model'] ?? '',
              driverCarColor: driver['car_color'] ?? '',
              driverLicensePlate: driver['license_plate'] ?? '',
              driverLat: driver['current_latitude'] ?? 0.0,
              driverLng: driver['current_longitude'] ?? 0.0,
              price: widget.estimatedPrice,
              paymentMethod: widget.paymentMethod,
              driverVehicleImage: driver['vehicle_image'] ?? '',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isRequesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Nearby Drivers', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Error: $_error'))
          : _nearbyDrivers.isEmpty
          ? const Center(child: Text('No drivers available nearby'))
          : RefreshIndicator(
        onRefresh: _findNearbyDrivers,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _nearbyDrivers.length,
          itemBuilder: (context, index) {
            final driver = _nearbyDrivers[index];


            final carModel = (driver['car_model'] ?? '').toString().trim();
            final carColor = (driver['car_color'] ?? '').toString().trim();

            String carDisplay = carModel.isNotEmpty ? carModel : 'Standard Car';
            if (carColor.isNotEmpty && carDisplay.isNotEmpty) {
              carDisplay = '$carColor $carDisplay';
            }

            
            final distance = driver['distance_km'] ?? '?';
            final eta = driver['eta_minutes'];
            final etaUnit = driver['eta_unit'] ?? 'min';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade300, width: 1),
              ),
              child: Padding(



                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundImage: driver['vehicle_image']?.toString().isNotEmpty == true
                              ? NetworkImage(driver['vehicle_image'])
                              : null,
                          backgroundColor: Colors.deepPurple.shade100,
                          child: driver['vehicle_image']?.toString().isEmpty ?? true
                              ? const Icon(Icons.directions_car, color: Colors.deepPurple, size: 34)
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              /// DRIVER NAME
                              Text(
                                driver['displayName'] ?? 'Driver',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),

                              /// CAR INFO
                              Text(
                                carDisplay.isNotEmpty ? carDisplay : 'Standard Car',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    /// DISTANCE ROW
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            // 'Distance: $distance away',
                            'Distance: ${driver['distance_km']} km away',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    /// ETA ROW
                    if (eta != null)
                      Row(
                        children: [
                          const Icon(Icons.access_time, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              etaUnit == 'hour'
                                  ? 'Arrival Time: $eta hr away'
                                  : 'Arrival Time: $eta min away',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 12),

                    /// REQUEST BUTTON - FULL WIDTH
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isRequesting ? null : () => _requestRide(driver),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Request Ride', style: TextStyle(fontSize: 14)),
                      ),
                    ),
                  ],
                ),



              ),
            );
          },
        ),
      ),
    );
  }
}