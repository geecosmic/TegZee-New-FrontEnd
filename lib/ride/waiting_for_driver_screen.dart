import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ridefi/widgets/theme.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../referral/referral_screen.dart';
import '../services/cache_service.dart';
import '../services/ride_tracking_service.dart';
import '../widgets/gradient_scaffold.dart';
// import '../widgets/rating_dialog.dart';

import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

class WaitingForDriverScreen extends StatefulWidget {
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
  final double driverLat;
  final double driverLng;
  final double price;
  final String paymentMethod;
  final String driverVehicleImage;

  const WaitingForDriverScreen({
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
    required this.driverLat,
    required this.driverLng,
    required this.price,
    required this.paymentMethod,
    required this.driverVehicleImage,
  });

  @override
  State<WaitingForDriverScreen> createState() => _WaitingForDriverScreenState();
}

class _WaitingForDriverScreenState extends State<WaitingForDriverScreen> {
  GoogleMapController? _mapController;
  RealtimeChannel? _channel;
  Timer? _timer;

  LatLng? _driverLocation;
  double _distanceToDriver = 0;
  String _rideStatus = 'accepted';
  double _ridePrice = 0;

  @override
  void initState() {
    super.initState();
    _driverLocation = LatLng(widget.driverLat, widget.driverLng);
    _ridePrice = widget.price;

    _loadInitialStatus();
    _listenForRideUpdates();

    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      _checkRideStatus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _loadInitialStatus() async {
    final supabase = Supabase.instance.client;
    try {
      final response = await supabase
          .from('active_rides')
          .select('status, price')
          .eq('ride_request_id', widget.rideRequestId)
          .maybeSingle();

      if (response != null) {
        setState(() {
          _rideStatus = response['status'] ?? 'accepted';
          _ridePrice = (response['price'] ?? widget.price).toDouble();
        });
      }else {
        // No active ride yet - driver hasn't accepted
        setState(() {
          _rideStatus = 'pending';
        });
      }
    } catch (e) {
      debugPrint('Error loading initial status: $e');
    }
  }

  void _listenForRideUpdates() {
    final supabase = Supabase.instance.client;

    supabase
        .channel('active_rides_${widget.rideRequestId}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'active_rides',
      callback: (payload) {
        print('🔔 Received update: ${payload.newRecord}');
        // Check if this update is for this ride
        if (payload.newRecord['ride_request_id'] != widget.rideRequestId) return;

        final newStatus = payload.newRecord['status'];
        if (newStatus != null) {
          setState(() => _rideStatus = newStatus);
          if (newStatus == 'completed') {
            _timer?.cancel();
            _showRideCompleteDialog();
          } else if (newStatus == 'cancelled') {
            _timer?.cancel();
            _showRideCancelledDialog();
          }
        }
      },
    )
        .subscribe();
    // NEW LISTENER - for ride_requests (to detect when driver accepts)
    supabase
        .channel('ride_requests_${widget.rideRequestId}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'ride_requests',
      callback: (payload) {
        print('🔔 Ride request update: ${payload.newRecord}');
        if (payload.newRecord['id'] != widget.rideRequestId) return;

        final newStatus = payload.newRecord['status'];
        if (newStatus != null) {
          setState(() => _rideStatus = newStatus);
          if (newStatus == 'accepted') {
            print('✅ Ride accepted by driver!');
          }
        }
      },
    )
        .subscribe();

  }

  // void _listenForRideUpdates() {
  //   final supabase = Supabase.instance.client;
  //   final rideId = widget.rideRequestId;
  //
  //   _channel = supabase.channel('passenger_ride_$rideId');
  //
  //   // Listen to active_rides (main table for ongoing ride)
  //   _channel!
  //       .onPostgresChanges(
  //     event: PostgresChangeEvent.update,
  //     schema: 'public',
  //     table: 'active_rides',
  //     callback: (payload) {
  //       final newData = payload.newRecord;
  //       _handleStatusUpdate(newData);
  //     },
  //   )
  //       .subscribe();
  //
  //   // Also listen to ride_requests (catches cancellation even if active_rides update is delayed)
  //   supabase
  //       .channel('passenger_ride_req_$rideId')
  //       .onPostgresChanges(
  //     event: PostgresChangeEvent.update,
  //     schema: 'public',
  //     table: 'ride_requests',
  //     callback: (payload) {
  //       if (payload.newRecord['id'] == rideId) {
  //         final newData = payload.newRecord;
  //         _handleStatusUpdate(newData);
  //       }
  //     },
  //   )
  //       .subscribe();
  // }

  void _handleStatusUpdate(Map<String, dynamic> newData) {
    print('🔔 Status update received: ${newData['status']}');
    print('Full data: $newData');
    if (newData['status'] != null) {
      setState(() {
        _rideStatus = newData['status'];
      });

      print('✅ Updated _rideStatus to: $_rideStatus');

      if (newData['status'] == 'completed') {
        _timer?.cancel();
        _showRideCompleteDialog();
      } else if (newData['status'] == 'cancelled') {
        _timer?.cancel();
        _showRideCancelledDialog();
      }
    }

    // Update driver location if available
    if (newData['driver_lat'] != null && newData['driver_lng'] != null) {
      setState(() {
        _driverLocation = LatLng(
          (newData['driver_lat'] as num).toDouble(),
          (newData['driver_lng'] as num).toDouble(),
        );
        _calculateDistance();
      });
      _mapController?.animateCamera(CameraUpdate.newLatLng(_driverLocation!));
    }
  }

  Future<void> _checkRideStatus() async {
    final supabase = Supabase.instance.client;
    try {
      // Only check active_rides
      final active = await supabase
          .from('active_rides')
          .select('status')
          .eq('ride_request_id', widget.rideRequestId)
          .maybeSingle();

      if (active != null) {
        if (active['status'] == 'completed') {
          _timer?.cancel();
          _showRideCompleteDialog();
        } else if (active['status'] == 'cancelled') {
          _timer?.cancel();
          _showRideCancelledDialog();
        }
      }
    } catch (e) {
      debugPrint('Polling error: $e');
    }
  }

  // Future<void> _checkRideStatus() async {
  //   final supabase = Supabase.instance.client;
  //   try {
  //     // Check active_rides first
  //     final active = await supabase
  //         .from('active_rides')
  //         .select('status')
  //         .eq('ride_request_id', widget.rideRequestId)
  //         .maybeSingle();
  //
  //     if (active != null) {
  //       if (active['status'] == 'completed' || active['status'] == 'cancelled') {
  //         _timer?.cancel();
  //         if (active['status'] == 'completed') _showRideCompleteDialog();
  //         else _showRideCancelledDialog();
  //       }
  //       return;
  //     }
  //
  //     // Fallback check ride_requests
  //     final req = await supabase
  //         .from('ride_requests')
  //         .select('status')
  //         .eq('id', widget.rideRequestId)
  //         .maybeSingle();
  //
  //     if (req != null && (req['status'] == 'completed' || req['status'] == 'cancelled')) {
  //       _timer?.cancel();
  //       if (req['status'] == 'completed') _showRideCompleteDialog();
  //       else _showRideCancelledDialog();
  //     }
  //   } catch (e) {
  //     debugPrint('Polling error: $e');
  //   }
  // }

  void _calculateDistance() {
    if (_driverLocation != null) {
      final distance = _calculateDistanceBetween(
        widget.driverLat,
        widget.driverLng,
        _driverLocation!.latitude,
        _driverLocation!.longitude,
      );
      setState(() => _distanceToDriver = distance);
    }
  }

  double _calculateDistanceBetween(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371;
    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);
    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * (pi / 180);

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

  Future<void> _cancelRide() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ride'),
        content: const Text('Are you sure you want to cancel this ride?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed != true) return;

    final supabase = Supabase.instance.client;

    await supabase
        .from('active_rides')
        .update({'status': 'cancelled'})
        .eq('ride_request_id', widget.rideRequestId);

    await supabase
        .from('ride_requests')
        .update({'status': 'cancelled'})
        .eq('id', widget.rideRequestId);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride cancelled'), backgroundColor: Colors.orange),
      );
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }




  void _showRideCompleteDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Ride Completed'),
        content: const Text('Thank you for riding with us!'),
        actions: [
          TextButton(
            onPressed: () async {
              print('🔵 1: OK clicked');

              final supabase = Supabase.instance.client;
              print('🔵 2: Saving to recent_locations');
              print('🔵 pickup: ${widget.pickupAddress}');
              print('🔵 dropoff: ${widget.dropoffAddress}');

              await supabase.from('recent_locations').insert({
                'user_id': widget.user.uid,
                'pickup_address': widget.pickupAddress,
                'dropoff_address': widget.dropoffAddress,
                'address': widget.dropoffAddress,
                'created_at': DateTime.now().toIso8601String(),
              });

              print('🔵 3: Saved successfully');

              CacheService().clearRecentLocationsCache(widget.user.uid);
              print('🔵 4: Cache cleared');

              print('🔵 5: Navigating home');
              Navigator.popUntil(context, (route) => route.isFirst);
              print('🔵 6: Done');
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }




  // void _showRideCompleteDialog() {
  //   showDialog(
  //     context: context,
  //     barrierDismissible: false,
  //     builder: (context) => AlertDialog(
  //       title: const Text('Ride Completed'),
  //       content: const Text('Thank you for riding with us!'),
  //       actions: [
  //         TextButton(
  //           onPressed: () async {
  //             final supabase = Supabase.instance.client;
  //             await supabase.from('recent_locations').insert({
  //               'user_id': widget.user.uid,
  //               'address': widget.dropoffAddress,
  //               'created_at': DateTime.now().toIso8601String(),
  //             });
  //
  //             CacheService().clearRecentLocationsCache(widget.user.uid);
  //
  //             Navigator.pop(context);
  //
  //             showDialog(
  //               context: context,
  //               builder: (context) => RatingDialog(
  //                 rideId: widget.rideRequestId,
  //                 fromUserId: widget.user.uid,
  //                 toUserId: widget.driverId,
  //                 toUserName: widget.driverName,
  //               ),
  //             ).then((_) => Navigator.popUntil(context, (route) => route.isFirst));
  //           },
  //           child: const Text('OK'),
  //         ),
  //       ],
  //     ),
  //   );
  // }


  void _showRideCancelledDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Ride Cancelled'),
        content: const Text('The driver has cancelled this ride.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.popUntil(context, (route) => route.isFirst);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _onWillPop() async {
    if (_rideStatus == 'accepted' || _rideStatus == 'started') {
      final shouldPop = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Leave Ride?'),
          content: const Text('You can continue tracking this ride from your passenger dashboard → Current Trip card.\n\nAre you sure you want to leave?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes', style: TextStyle(color: Colors.red))),
          ],
        ),
      );
      return shouldPop ?? false;
    }
    return true;
  }

  String getDistanceText() {
    switch (_rideStatus) {
      case 'started':
        return 'Ride in progress';
      case 'completed':
        return 'Ride completed';
      case 'cancelled':
        return 'Ride cancelled by driver';
      default:
        if (_rideStatus == 'pending') {
          return 'Waiting for driver...';
        }
        return _distanceToDriver > 0
            ? '${_distanceToDriver.toStringAsFixed(1)} km away'
            : 'On the way';

      // default:
      //   return _distanceToDriver > 0
      //       ? '${_distanceToDriver.toStringAsFixed(1)} km away'
      //       : 'On the way';
    }
  }

  @override
  Widget build(BuildContext context) {
    final carDisplay = widget.driverCarColor.isNotEmpty
        ? '${widget.driverCarColor} ${widget.driverCarModel}'
        : widget.driverCarModel;

    return WillPopScope(
      onWillPop: _onWillPop,
      child: GradientScaffold(
        appBar: AppBar(
          title: Text(
            _rideStatus == 'started' ? 'Ride Started' : (_rideStatus == 'completed' ? 'Ride Completed' : 'Driver on the way'),
            style: const TextStyle(color: Colors.white),
          ),
          // backgroundColor: Colors.deepPurple,
          automaticallyImplyLeading: false,


          actions: [

        IconButton(
        icon: const Icon(Icons.share, color: Colors.white),
        onPressed: () async {
          try {
            final trackingLink = await RideTrackingService.generateTrackingLink(
              widget.rideRequestId,
            );

            await Share.share(
              'Track my ride live with TegZee.\n\n$trackingLink',
            );
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Unable to generate tracking link.\n$e'),
              ),
            );
          }
        },
      ),

          ],
        ),

        body: Column(
          children: [
            SizedBox(
              height: 200,
              child: GoogleMap(
                initialCameraPosition: CameraPosition(target: _driverLocation ?? const LatLng(6.5244, 3.3792), zoom: 14),
                onMapCreated: (controller) => _mapController = controller,
                markers: {
                  Marker(
                    markerId: const MarkerId('driver'),
                    position: _driverLocation ?? const LatLng(6.5244, 3.3792),
                    infoWindow: const InfoWindow(title: 'Your driver'),
                    icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                  ),
                },
                myLocationEnabled: true,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [

                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            // CircleAvatar(radius: 40, backgroundColor: Colors.deepPurple.shade100, child: const Icon(Icons.person, size: 40, color: Colors.deepPurple)),
                            CircleAvatar(
                              radius: 40,
                              backgroundImage: widget.driverVehicleImage.isNotEmpty
                                  ? NetworkImage(widget.driverVehicleImage)
                                  : null,
                              backgroundColor: Colors.deepPurple.shade100,
                              child: widget.driverVehicleImage.isEmpty
                                  ? Icon(Icons.person, size: 40, color: Colors.deepPurple)
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            Text(widget.driverName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.directions_car, size: 16, color: Colors.grey[600]), const SizedBox(width: 4), Text(carDisplay)]),
                            if (widget.driverLicensePlate.isNotEmpty)
                              Padding(padding: const EdgeInsets.only(top: 4), child: Text('Plate: ${widget.driverLicensePlate}', style: TextStyle(fontSize: 12, color: Colors.grey[600]))),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: Colors.deepPurple.shade50, borderRadius: BorderRadius.circular(12)),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.access_time, color: Colors.deepPurple),
                                  const SizedBox(width: 8),
                                  Text(getDistanceText(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Call / Chat buttons (same as before)
                    Row(
                      children: [
                        Expanded(child: ElevatedButton.icon(onPressed: _callDriver, icon: const Icon(Icons.phone), label: const Text('Call Driver'), style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                        const SizedBox(width: 12),
                        Expanded(child: OutlinedButton.icon(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chat feature coming soon'))), icon: const Icon(Icons.chat), label: const Text('Chat'), style: OutlinedButton.styleFrom(foregroundColor: Colors.deepPurple, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                      ],
                    ),

                    const SizedBox(height: 16),

                    OutlinedButton.icon(onPressed: _cancelRide, icon: const Icon(Icons.cancel), label: const Text('Cancel Ride'), style: OutlinedButton.styleFrom(foregroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 14), minimumSize: const Size(double.infinity, 0), side: const BorderSide(color: Colors.red), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),

                    const SizedBox(height: 16),

                    // Trip Details Card (same)
                    Card(
                      // color: Colors.grey.shade50,
                      color: AppTheme.cardBg,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Trip Details', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Row(children: [const Icon(Icons.location_on, size: 16, color: Colors.blue), const SizedBox(width: 8), Expanded(child: Text(widget.pickupAddress))]),
                            const SizedBox(height: 8),
                            Row(children: [const Icon(Icons.flag, size: 16, color: Colors.red), const SizedBox(width: 8), Expanded(child: Text(widget.dropoffAddress))]),
                            const SizedBox(height: 8),
                            const Divider(),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Price:', style: TextStyle(fontWeight: FontWeight.bold)),
                                Text('₦${_ridePrice.toStringAsFixed(0)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                              ],
                            ),
                         // ✅ Add payment method here
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  widget.paymentMethod == 'wallet'
                                      ? Icons.account_balance_wallet
                                      : Icons.money,
                                  size: 14,
                                  color: widget.paymentMethod == 'wallet'
                                      ? Colors.deepPurple
                                      : Colors.green,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Payment: ${widget.paymentMethod == 'wallet' ? 'Wallet' : 'Cash'}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}











