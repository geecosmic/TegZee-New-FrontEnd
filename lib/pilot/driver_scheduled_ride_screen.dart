import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../referral/referral_screen.dart';
import '../services/pricing_service.dart';
import '../widgets/gradient_scaffold.dart';

class DriverScheduledRideScreen extends StatefulWidget {
  final AppUser user;
  final Map<String, dynamic> rideRequest;

  const DriverScheduledRideScreen({
    super.key,
    required this.user,
    required this.rideRequest,
  });

  @override
  State<DriverScheduledRideScreen> createState() => _ScheduledRideScreenState();
}

class _ScheduledRideScreenState extends State<DriverScheduledRideScreen> {
  GoogleMapController? _mapController;
  Timer? _timer;
  LatLng? _driverLocation;
  String _rideStatus = 'scheduled';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _startLocationUpdates();
    _listenForStatusChanges();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startLocationUpdates() async {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        final position = await Geolocator.getCurrentPosition();
        final supabase = Supabase.instance.client;

        await supabase.rpc('update_driver_location', params: {
          'ride_id': widget.rideRequest['id'],
          'lat': position.latitude,
          'lng': position.longitude,
        });

      } catch (e) {
        print('Location update error: $e');
      }
    });
  }

  void _listenForStatusChanges() {
    final supabase = Supabase.instance.client;

    supabase
        .channel('scheduled_ride_${widget.rideRequest['id']}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'active_rides',
      callback: (payload) {
        final newStatus = payload.newRecord['status'];
        setState(() {
          _rideStatus = newStatus ?? 'scheduled';
        });

        if (newStatus == 'started') {
          _timer?.cancel();
        }
      },
    )
        .subscribe();
  }

  Future<void> _startRide() async {
    final supabase = Supabase.instance.client;

    await supabase
        .from('active_rides')
        .update({
      'status': 'started',
      'started_at': DateTime.now().toIso8601String(),
    })
        .eq('id', widget.rideRequest['id']);

    setState(() => _rideStatus = 'started');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
    );
  }

  Future<void> _completeRide() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete Ride'),
        content: const Text('Have you dropped off the passenger?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;

      await supabase
          .from('active_rides')
          .update({
        'status': 'completed',
        'completed_at': DateTime.now().toIso8601String(),
      })
          .eq('id', widget.rideRequest['id']);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride completed!'), backgroundColor: Colors.green),
      );

      if (!mounted) return;
      Navigator.pop(context);

    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openGoogleMaps() async {
    // ✅ Null safety for pickup address
    final pickup = widget.rideRequest['pickup_address'] as String?;
    if (pickup == null || pickup.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pickup address not available'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final url = 'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(pickup)}';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  Future<void> _callPassenger() async {
    final passengerId = widget.rideRequest['passenger_id'];
    if (passengerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passenger ID not available'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final supabase = Supabase.instance.client;

    // ✅ Use maybeSingle() instead of single()
    final passenger = await supabase
        .from('profiles')
        .select('phone')
        .eq('uid', passengerId)
        .maybeSingle();

    if (passenger == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passenger profile not found'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final phone = passenger['phone'] as String?;
    if (phone != null && phone.isNotEmpty) {
      final uri = Uri(scheme: 'tel', path: phone);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passenger has no phone number'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Null safety for ride request fields
    final pickupAddress = widget.rideRequest['pickup_address'] as String? ?? 'Pickup address not set';
    final dropoffAddress = widget.rideRequest['dropoff_address'] as String? ?? 'Dropoff address not set';
    final passengerName = widget.rideRequest['passenger_name'] as String? ?? 'Passenger';

    return GradientScaffold(
      appBar: AppBar(
        title: Text(_rideStatus == 'started' ? 'Ride Started' : 'Scheduled Ride'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.only(
          top: 82,
          left: 16,
          right: 16,
          bottom: 16,
        ),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('From: $pickupAddress'),
                    const SizedBox(height: 8),
                    Text('To: $dropoffAddress'),
                    const SizedBox(height: 8),
                    Text('Passenger: $passengerName'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_rideStatus == 'scheduled')
              ElevatedButton(
                onPressed: _startRide,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Start Ride'),
              ),
            if (_rideStatus == 'started')
              ElevatedButton(
                onPressed: _completeRide,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Complete Ride'),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _openGoogleMaps,
              icon: const Icon(Icons.directions),
              label: const Text('Navigate to Pickup'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _callPassenger,
              icon: const Icon(Icons.phone),
              label: const Text('Call Passenger'),
            ),
          ],
        ),
      ),
    );
  }
}






// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:url_launcher/url_launcher.dart';
// import '../referral/referral_screen.dart';
// import '../services/pricing_service.dart';
// import '../widgets/gradient_scaffold.dart';
//
// class DriverScheduledRideScreen extends StatefulWidget {
//   final AppUser user;
//   final Map<String, dynamic> rideRequest;
//
//   const DriverScheduledRideScreen({
//     super.key,
//     required this.user,
//     required this.rideRequest,
//   });
//
//   @override
//   State<DriverScheduledRideScreen> createState() => _ScheduledRideScreenState();
// }
//
// class _ScheduledRideScreenState extends State<DriverScheduledRideScreen> {
//   GoogleMapController? _mapController;
//   Timer? _timer;
//   LatLng? _driverLocation;
//   String _rideStatus = 'scheduled';
//   bool _isLoading = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _startLocationUpdates();
//     _listenForStatusChanges();
//   }
//
//   @override
//   void dispose() {
//     _timer?.cancel();
//     super.dispose();
//   }
//
//
//   void _startLocationUpdates() async {
//     _timer = Timer.periodic(const Duration(seconds: 5), (timer) async {
//       try {
//         final position = await Geolocator.getCurrentPosition();
//         final supabase = Supabase.instance.client;
//
//         // Call RPC instead of direct update
//         await supabase.rpc('update_driver_location', params: {
//           'ride_id': widget.rideRequest['id'],
//           'lat': position.latitude,
//           'lng': position.longitude,
//         });
//
//       } catch (e) {
//         print('Location update error: $e');
//       }
//     });
//   }
//
//   void _listenForStatusChanges() {
//     final supabase = Supabase.instance.client;
//
//     supabase
//         .channel('scheduled_ride_${widget.rideRequest['id']}')
//         .onPostgresChanges(
//       event: PostgresChangeEvent.update,
//       schema: 'public',
//       table: 'active_rides',
//       callback: (payload) {
//         final newStatus = payload.newRecord['status'];
//         setState(() {
//           _rideStatus = newStatus;
//         });
//
//         if (newStatus == 'started') {
//           _timer?.cancel();
//         }
//       },
//     )
//         .subscribe();
//   }
//
//   Future<void> _startRide() async {
//     final supabase = Supabase.instance.client;
//
//     await supabase
//         .from('active_rides')
//         .update({
//       'status': 'started',
//       'started_at': DateTime.now().toIso8601String(),
//     })
//         .eq('id', widget.rideRequest['id']);
//
//     setState(() => _rideStatus = 'started');
//
//     ScaffoldMessenger.of(context).showSnackBar(
//       const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
//     );
//   }
//
//   Future<void> _completeRide() async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Complete Ride'),
//         content: const Text('Have you dropped off the passenger?'),
//         actions: [
//           TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
//           TextButton(
//             onPressed: () => Navigator.pop(context, true),
//             child: const Text('Yes', style: TextStyle(color: Colors.green)),
//           ),
//         ],
//       ),
//     );
//
//     if (confirmed != true) return;
//
//     setState(() => _isLoading = true);
//
//     try {
//       final supabase = Supabase.instance.client;
//
//       await supabase
//           .from('active_rides')
//           .update({
//         'status': 'completed',
//         'completed_at': DateTime.now().toIso8601String(),
//       })
//           .eq('id', widget.rideRequest['id']);
//
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ride completed!'), backgroundColor: Colors.green),
//       );
//
//       Navigator.pop(context);
//
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//       );
//     } finally {
//       setState(() => _isLoading = false);
//     }
//   }
//
//   Future<void> _openGoogleMaps() async {
//     final pickup = widget.rideRequest['pickup_address'] as String?;
//     if (pickup == null) return;
//     final url = 'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(pickup)}';
//     if (await canLaunchUrl(Uri.parse(url))) {
//       await launchUrl(Uri.parse(url));
//     }
//   }
//
//   Future<void> _callPassenger() async {
//     final passengerId = widget.rideRequest['passenger_id'];
//     final supabase = Supabase.instance.client;
//     final passenger = await supabase
//         .from('profiles')
//         .select('phone')
//         .eq('uid', passengerId)
//         .single();
//
//     final phone = passenger['phone'];
//     if (phone != null && phone.isNotEmpty) {
//       final uri = Uri(scheme: 'tel', path: phone);
//       if (await canLaunchUrl(uri)) await launchUrl(uri);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return GradientScaffold(
//       appBar: AppBar(
//         title: Text(_rideStatus == 'started' ? 'Ride Started' : 'Scheduled Ride'),
//         // backgroundColor: Colors.deepPurple,
//       ),
//
//       body: _isLoading
//           ? const Center(child: CircularProgressIndicator())
//           : SingleChildScrollView(
//         // padding: const EdgeInsets.all(16),
//         padding: const EdgeInsets.only(
//           top: 82,
//           left: 16,
//           right: 16,
//           bottom: 16,
//         ),
//         child: Column(
//           children: [
//             Card(
//
//               child: Padding(
//                 padding: const EdgeInsets.all(16),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text('From: ${widget.rideRequest['pickup_address']}',style: TextStyle(),),
//                     const SizedBox(height: 8),
//                     Text('To: ${widget.rideRequest['dropoff_address']}'),
//                     const SizedBox(height: 8),
//                     Text('Passenger: ${widget.rideRequest['passenger_name']}'),
//                   ],
//                 ),
//               ),
//             ),
//             const SizedBox(height: 16),
//             if (_rideStatus == 'scheduled')
//               ElevatedButton(
//                 onPressed: _startRide,
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: Colors.purple,
//                   minimumSize: const Size(double.infinity, 50),
//                 ),
//                 child: const Text('Start Ride'),
//               ),
//             if (_rideStatus == 'started')
//               ElevatedButton(
//                 onPressed: _completeRide,
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: Colors.orange,
//                   minimumSize: const Size(double.infinity, 50),
//                 ),
//                 child: const Text('Complete Ride'),
//               ),
//             const SizedBox(height: 12),
//             OutlinedButton.icon(
//               onPressed: _openGoogleMaps,
//               icon: const Icon(Icons.directions),
//               label: const Text('Navigate to Pickup'),
//             ),
//             const SizedBox(height: 12),
//             OutlinedButton.icon(
//               onPressed: _callPassenger,
//               icon: const Icon(Icons.phone),
//               label: const Text('Call Passenger'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }