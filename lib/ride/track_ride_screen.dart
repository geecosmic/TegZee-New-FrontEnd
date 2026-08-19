
 import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../referral/referral_screen.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/gradient_scaffold.dart';

class TrackRideScreen extends StatefulWidget {
  final AppUser user;
  final String rideRequestId;
  final String pickupAddress;
  final String dropoffAddress;
  final String driverId;
  final String driverName;
  final String driverPhone;
  final String driverCarModel;
  final String driverCarColor;
  final String driverLicensePlate;
  final double pickupLat;  // ✅ Add pickup coordinates
  final double pickupLng;

  const TrackRideScreen({
    super.key,
    required this.user,
    required this.rideRequestId,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
    required this.driverCarModel,
    required this.driverCarColor,
    required this.driverLicensePlate,
    required this.pickupLat,
    required this.pickupLng,
  });

  @override
  State<TrackRideScreen> createState() => _TrackRideScreenState();
}

class _TrackRideScreenState extends State<TrackRideScreen> {
  GoogleMapController? _mapController;
  RealtimeChannel? _channel;

  LatLng? _driverLocation;
  double _distanceToDriver = 0;
  String _rideStatus = 'accepted';
  double _ridePrice = 0;

  @override
  void initState() {
    super.initState();
    _listenForRideUpdates();
    _fetchRideDetails();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _fetchRideDetails() async {
    final supabase = Supabase.instance.client;
    final response = await supabase
        .from('active_rides')
        .select('status, price, driver_lat, driver_lng')
        .eq('ride_request_id', widget.rideRequestId)
        .maybeSingle();

    if (response != null) {
      setState(() {
        _rideStatus = response['status'] ?? 'accepted';
        _ridePrice = (response['price'] ?? 0).toDouble();
        if (response['driver_lat'] != null && response['driver_lng'] != null) {
          _driverLocation = LatLng(
            response['driver_lat'],
            response['driver_lng'],
          );
          _calculateDistance();
        }
      });
    }
  }

  void _listenForRideUpdates() {
    final supabase = Supabase.instance.client;

    _channel = supabase.channel('active_ride_${widget.rideRequestId}');

    _channel!
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'active_rides',
      callback: (payload) {
        final newData = payload.newRecord;

        if (newData['status'] != null) {
          setState(() {
            _rideStatus = newData['status'];
          });
        }

        if (newData['driver_lat'] != null && newData['driver_lng'] != null) {
          setState(() {
            _driverLocation = LatLng(
              newData['driver_lat'],
              newData['driver_lng'],
            );
            _calculateDistance();
          });
          _mapController?.animateCamera(
            CameraUpdate.newLatLng(_driverLocation!),
          );
        }
      },
    )
        .subscribe();
  }

  void _calculateDistance() {
    if (_driverLocation != null) {
      final pickupLocation = LatLng(widget.pickupLat, widget.pickupLng);
      final distance = _calculateDistanceBetween(
        _driverLocation!.latitude,
        _driverLocation!.longitude,
        pickupLocation.latitude,
        pickupLocation.longitude,
      );
      setState(() {
        _distanceToDriver = distance;
      });
    }
  }

  double _calculateDistanceBetween(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371;

    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
            sin(dLon / 2) * sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  double _toRadians(double degrees) {
    return degrees * (pi / 180);
  }

  Future<void> _callDriver() async {
    final Uri phoneUri = Uri(scheme: 'tel', path: widget.driverPhone);
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not call driver'), backgroundColor: Colors.red),
      );
    }
  }

  String getStatusText() {
    switch (_rideStatus) {
      case 'started':
        return 'Ride Started';
      case 'completed':
        return 'Ride Completed';
      default:
        return 'Driver on the way';
    }
  }

  @override
  Widget build(BuildContext context) {
    final carDisplay = widget.driverCarColor.isNotEmpty
        ? '${widget.driverCarColor} ${widget.driverCarModel}'
        : widget.driverCarModel;

    return GradientScaffold(
      appBar: AppBar(
        title: Text(getStatusText(), style: const TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.phone),
            onPressed: _callDriver,
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _driverLocation ?? LatLng(widget.pickupLat, widget.pickupLng),
              zoom: 14,
            ),
            onMapCreated: (controller) => _mapController = controller,
            markers: {
              if (_driverLocation != null)
                Marker(
                  markerId: const MarkerId('driver'),
                  position: _driverLocation!,
                  infoWindow: const InfoWindow(title: 'Your driver'),
                  icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                ),
              Marker(
                markerId: const MarkerId('pickup'),
                position: LatLng(widget.pickupLat, widget.pickupLng),
                infoWindow: const InfoWindow(title: 'Pickup'),
                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
              ),
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
          ),

          // Bottom info card
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.deepPurple.shade100,
                          child: Icon(
                            Icons.person,
                            size: 20,
                            color: Colors.deepPurple,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.driverName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Text(
                          carDisplay,
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.location_on, size: 14, color: Colors.blue),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            widget.pickupAddress,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(Icons.flag, size: 14, color: Colors.red),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            widget.dropoffAddress,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (_distanceToDriver > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Icon(Icons.directions_car, size: 14, color: Colors.orange),
                            const SizedBox(width: 4),
                            Text(
                              '${_distanceToDriver.toStringAsFixed(1)} km away',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          getStatusText(),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple,
                          ),
                        ),
                        Text(
                          '₦${_ridePrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}