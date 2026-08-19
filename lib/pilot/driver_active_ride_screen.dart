import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../referral/referral_screen.dart';
import '../services/notification_service.dart';
import '../services/pricing_service.dart';
import '../services/wallet_service.dart';
import '../widgets/gradient_scaffold.dart';

class DriverActiveRideScreen extends StatefulWidget {
  final AppUser user;
  final Map<String, dynamic> rideRequest;
  final Map<String, dynamic> driverInfo;

  const DriverActiveRideScreen({
    super.key,
    required this.user,
    required this.rideRequest,
    required this.driverInfo,
  });

  @override
  State<DriverActiveRideScreen> createState() => _DriverActiveRideScreenState();
}

class _DriverActiveRideScreenState extends State<DriverActiveRideScreen> {
  String _rideStatus = 'pending';
  bool _isLoading = false;
  late String _rideRequestId;
  Timer? _cancellationTimer;
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();

    _rideRequestId = (widget.rideRequest['ride_request_id'] as String?) ??
        (widget.rideRequest['id'] as String?) ??
        '';

    debugPrint('Ride Request ID: $_rideRequestId');

    _loadInitialStatus();
    _listenForStatusChanges();

    // _cancellationTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
    //   if (_rideRequestId.isEmpty) return;
    //   try {
    //     final supabase = Supabase.instance.client;
    //     final response = await supabase
    //         .from('ride_requests')
    //         .select('status')
    //         .eq('id', _rideRequestId)
    //         .maybeSingle();
    //
    //     if (response?['status'] == 'cancelled') {
    //       timer.cancel();
    //       if (mounted) _showRideCancelledDialog();
    //     }
    //   } catch (e) {
    //     debugPrint('Cancellation timer error: $e');
    //   }
    // });
  }

  @override
  void dispose() {
    // _cancellationTimer?.cancel();
    super.dispose();
  }

  String _mapToUIStatus(String? dbStatus) {
    switch (dbStatus) {
      case 'confirmed':
        return 'pending';
      case 'active':
        return 'accepted';
      default:
        return dbStatus ?? 'pending';
    }
  }

  Future<void> _loadInitialStatus() async {
    if (_rideRequestId.isEmpty) return;
    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;

      final activeRide = await supabase
          .from('active_rides')
          .select('status')
          .eq('ride_request_id', _rideRequestId)
          .maybeSingle();

      if (activeRide != null) {
        setState(() => _rideStatus = _mapToUIStatus(activeRide['status'] as String?));
        return;
      }

      final request = await supabase
          .from('ride_requests')
          .select('status')
          .eq('id', _rideRequestId)
          .maybeSingle();

      if (request != null) {
        setState(() => _rideStatus = _mapToUIStatus(request['status'] as String?));
      }
    } catch (e) {
      debugPrint('Error loading initial ride status: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _listenForStatusChanges() {
    if (_rideRequestId.isEmpty) return;
    final supabase = Supabase.instance.client;

    // Listen to ride_requests
    supabase
        .channel('driver_ride_req_${_rideRequestId}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'ride_requests',
      callback: (payload) {
        if (payload.newRecord['id'] == _rideRequestId) {
          final dbStatus = payload.newRecord['status'] as String?;
          setState(() => _rideStatus = _mapToUIStatus(dbStatus));
          if (dbStatus == 'cancelled' && mounted) {
            _showRideCancelledDialog();
          }
        }
      },
    )
        .subscribe();

    // Listen to active_rides
    supabase
        .channel('driver_active_ride_${_rideRequestId}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'active_rides',
      callback: (payload) {
        if (payload.newRecord['ride_request_id'] == _rideRequestId) {
          final dbStatus = payload.newRecord['status'] as String?;
          setState(() => _rideStatus = _mapToUIStatus(dbStatus));

          if (dbStatus == 'completed' && mounted) {
            // Navigator.pop(context);
          } else if (dbStatus == 'cancelled' && mounted) {
            _showRideCancelledDialog();
          }
        }
      },
    )
        .subscribe();
  }

  // ====================== BUTTON ACTIONS ======================

  Future<void> _acceptRide() async {
    setState(() => _isLoading = true);
    try {
      final supabase = Supabase.instance.client;

      await supabase
          .from('ride_requests')
          .update({'status': 'accepted'})
          .eq('id', _rideRequestId);

      await NotificationService.sendToUser(
        widget.rideRequest['passenger_id'] as String? ?? '',
        'Ride Accepted',
        'Your driver is on the way',
      );

      await supabase.from('active_rides').insert({
        'ride_request_id': _rideRequestId,
        'driver_id': widget.user.uid,
        'passenger_id': widget.rideRequest['passenger_id'],
        'pickup_address': widget.rideRequest['pickup_address'],
        'dropoff_address': widget.rideRequest['dropoff_address'],
        'pickup_lat': widget.rideRequest['pickup_lat'],
        'pickup_lng': widget.rideRequest['pickup_lng'],
        'dropoff_lat': widget.rideRequest['dropoff_lat'],
        'dropoff_lng': widget.rideRequest['dropoff_lng'],
        'driver_lat': widget.driverInfo['current_latitude'],
        'driver_lng': widget.driverInfo['current_longitude'],
        // 'price': widget.estimatedPrice,
        'price': widget.rideRequest['price'],
        'payment_method': widget.rideRequest['payment_method'],
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ride accepted!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _startRide() async {
    final supabase = Supabase.instance.client;

    final pickup = LatLng(
      (widget.rideRequest['pickup_lat'] as num?)?.toDouble() ?? 0.0,
      (widget.rideRequest['pickup_lng'] as num?)?.toDouble() ?? 0.0,
    );
    final dropoff = LatLng(
      (widget.rideRequest['dropoff_lat'] as num?)?.toDouble() ?? 0.0,
      (widget.rideRequest['dropoff_lng'] as num?)?.toDouble() ?? 0.0,
    );

    final distance = PricingService.calculateDistance(pickup, dropoff);
    final estimatedMinutes = PricingService.estimateMinutes(distance);

    await supabase
        .from('active_rides')
        .update({
      'status': 'started',
      'started_at': DateTime.now().toIso8601String(),
      'distance_km': distance,
      'estimated_minutes': estimatedMinutes,
    })
        .eq('ride_request_id', _rideRequestId);

    setState(() => _rideStatus = 'started');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
    );
  }

  Future<void> _cancelRide() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ride'),
        content: const Text('Are you sure you want to cancel this ride?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;

      await supabase
          .from('ride_requests')
          .update({'status': 'cancelled'})
          .eq('id', _rideRequestId);

      await supabase
          .from('active_rides')
          .update({'status': 'cancelled'})
          .eq('ride_request_id', _rideRequestId);

      setState(() => _rideStatus = 'cancelled');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride cancelled'), backgroundColor: Colors.orange),
      );

      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  Future<void> _completeRide() async {

    if (_isCompleting) {
      print('⚠️ Already completing ride, skipping...');
      return;
    }
    setState(() => _isCompleting = true);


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

      final activeRide = await supabase
          .from('active_rides')
          .select('started_at, price, distance_km, estimated_minutes, passenger_id, payment_method')
          .eq('ride_request_id', _rideRequestId)
          .single();


      final startedAt = DateTime.parse(activeRide['started_at'] as String);
      final completedAt = DateTime.now();
      final actualMinutes = completedAt.difference(startedAt).inMinutes;

      final distanceKm = (activeRide['distance_km'] as num?)?.toDouble() ?? 10.0;

      final estimatedMinutes = (activeRide['estimated_minutes'] as num?)?.toInt() ??
          PricingService.estimateMinutes(distanceKm).toInt();

      print('🔍 activeRide price: ${activeRide['price']}');
      print('🔍 widget.rideRequest price: ${widget.rideRequest['price']}');

      // Get price with fallback
      double finalPrice = (activeRide['price'] as num?)?.toDouble() ??
          (widget.rideRequest['price'] as num?)?.toDouble() ??
          5000.0;   // Temporary fallback for testing

      int extraMinutes = 0;
      const perMinuteRate = 30;
      const graceMinutes = 10;

      if (actualMinutes > estimatedMinutes + graceMinutes) {
        extraMinutes = actualMinutes - (estimatedMinutes + graceMinutes);
        finalPrice += extraMinutes * perMinuteRate;
      }

      // final passengerId = activeRide['passenger_id'] as String?;

      final passengerId = activeRide['passenger_id'] as String?;
      if (passengerId == null) {
        print('❌ Passenger ID is null');
        return;
      }
      final driverId = widget.user.uid;

      final balance = await WalletService.getBalance(passengerId);
      print('💰 Passenger balance: $balance');
      print('💰 Ride amount: $finalPrice');

      // === TEMPORARY FORCE FOR TESTING ===
      final paymentMethod = activeRide['payment_method'] ?? 'cash';
      // String paymentMethod = 'wallet';

      print('🔍 Final Price: ₦$finalPrice');
      print('🔍 Passenger ID: $passengerId');
      print('🔍 Driver ID: $driverId');



      // ====================== PAYMENT PROCESSING ==============================
      bool paymentProcessed = false;

      if (paymentMethod == 'wallet' && passengerId != null && finalPrice > 0) {
        print('✅ Starting Wallet Debit via Django...');
        print('   Payment Method: $paymentMethod');
        print('   Passenger ID: $passengerId');
        print('   Amount: $finalPrice');

        final deductSuccess = await WalletService.deductFunds(
          passengerId,
          finalPrice,
          'Ride payment - Ride #$_rideRequestId',
        );

        print('💰 Passenger debit result: $deductSuccess');

        if (deductSuccess) {
          // Calculate commission (10%)
          final commissionRate = 0.10;
          final commission = finalPrice * commissionRate;
          final driverEarnings = finalPrice - commission;

          print('💰 Commission (10%): ₦$commission');
          print('💰 Driver earnings: ₦$driverEarnings');

          // Credit driver with earnings after commission
          final addSuccess = await WalletService.addFunds(
            driverId,
            driverEarnings,
            'Ride earnings (after 10% commission) - Ride #$_rideRequestId',
          );
          print('💰 Driver credit result: $addSuccess');

          // Add commission to platform wallet
          final platformSuccess = await WalletService.addPlatformFunds(
            commission,
            'Commission from ride #$_rideRequestId',
          );
          print('💰 Platform commission recorded: $platformSuccess');

          paymentProcessed = addSuccess;
        } else {
          print('❌ Debit failed - Insufficient funds or error');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Passenger has insufficient wallet balance'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }
      } else if (paymentMethod == 'cash' && passengerId != null && finalPrice > 0) {
        print('💰 Cash payment - recording cash collected and debt');

        final commissionRate = 0.10;
        final commission = finalPrice * commissionRate;
        final driverEarnings = finalPrice - commission;

        final supabase = Supabase.instance.client;

        // Get current values
        final profile = await supabase
            .from('profiles')
            .select('cash_collected, debt, cash_earnings')
            .eq('uid', driverId)
            .single();

        final currentCash = (profile['cash_collected'] as num?)?.toDouble() ?? 0;
        final currentDebt = (profile['debt'] as num?)?.toDouble() ?? 0;

        // Update: driver collected full price in cash, owes platform commission
        await supabase
            .from('profiles')
            .update({
          'cash_earnings': (currentCash + finalPrice) - (currentDebt + commission),
          'cash_collected': currentCash + finalPrice,
          'debt': currentDebt + commission,
        })
            .eq('uid', driverId);

        print('💰 Cash collected: ₦${currentCash + finalPrice}');
        print('💰 Debt (commission owed): ₦${currentDebt + commission}');

        paymentProcessed = true;
      } else {
        print('💰 Unknown payment method or missing data');
        print('🔍 Payment method from rideRequest: ${widget.rideRequest['payment_method']}');
      }
// =================================================================

// Update Supabase
      await supabase
          .from('ride_requests')
          .update({'status': 'completed'})
          .eq('id', _rideRequestId);

      await supabase
          .from('active_rides')
          .update({
        'status': 'completed',
        'completed_at': completedAt.toIso8601String(),
        'actual_minutes': actualMinutes,
        'extra_charge_minutes': extraMinutes,
        'final_price': finalPrice,
      })
          .eq('ride_request_id', _rideRequestId);

      if (mounted) {
        String message = 'Ride completed!';
        if (paymentMethod == 'wallet') {
          if (paymentProcessed) {
            message += ' Wallet payment successful!';
          } else {
            message += ' Wallet payment failed.';
          }
        } else if (paymentMethod == 'cash') {
          message += ' Cash payment recorded.';
        } else {
          message += ' Thank you for riding with us!';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.green),
        );
        await Future.delayed(Duration(milliseconds: 500));
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }



    } catch (e) {
      debugPrint('Complete ride error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }


  }


  Future<void> _openGoogleMaps() async {
    final pickup = (widget.rideRequest['pickup_address'] as String?)?.trim();
    if (pickup == null || pickup.isEmpty) return;

    final encodedPickup = Uri.encodeComponent(pickup);
    final url = 'https://www.google.com/maps/dir/?api=1&destination=$encodedPickup';

    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps'), backgroundColor: Colors.red),
      );
    }
  }

  void _showRideCancelledDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Ride Cancelled'),
        content: const Text('Ride cancelled by passenger.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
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
          content: const Text(
            'You can continue this ride later from the Dashboard → CURRENT RIDE card.\n\nAre you sure you want to leave?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
      return shouldPop ?? false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final passenger = widget.rideRequest['passenger'] as Map<String, dynamic>? ?? {};

    return WillPopScope(
      onWillPop: _onWillPop,
      child: GradientScaffold(
        appBar: AppBar(
          title: Text(
            _rideStatus == 'started'
                ? 'Ride Started'
                : (_rideStatus == 'accepted' ? 'Active Ride' : 'Ride Request'),
            style: const TextStyle(color: Colors.white),
          ),
          // backgroundColor: Colors.deepPurple,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Status Card
              Card(
                color: _rideStatus == 'started'
                    ? Colors.orange.shade50
                    : (_rideStatus == 'accepted' ? Colors.green.shade50 : Colors.orange.shade50),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        _rideStatus == 'started'
                            ? Icons.play_circle
                            : (_rideStatus == 'accepted' ? Icons.check_circle : Icons.access_time),
                        color: _rideStatus == 'started'
                            ? Colors.orange
                            : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _rideStatus == 'started'
                              ? 'Ride in progress'
                              : (_rideStatus == 'accepted'
                              ? 'Drive to pickup location.'
                              : 'Pending acceptance'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _rideStatus == 'started'
                                ? Colors.orange
                                : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Passenger Details
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Passenger Details',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.deepPurple.shade100,
                            child: Text(
                              (passenger['displayName'] as String?)?.isNotEmpty == true
                                  ? (passenger['displayName'] as String?)![0].toUpperCase()
                                  : 'P',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (passenger['displayName'] as String?)?.trim() ?? 'Passenger',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  (passenger['phone'] as String?)?.trim() ?? 'No phone',
                                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                                const SizedBox(height: 4),
                                Builder(
                                  builder: (context) {
                                    final paymentMethod =
                                        (widget.rideRequest['payment_method'] as String?)?.toLowerCase() ?? 'cash';
                                    final isWallet = paymentMethod == 'wallet';
                                    return Row(
                                      children: [
                                        Icon(
                                          isWallet ? Icons.account_balance_wallet : Icons.money,
                                          size: 14,
                                          color: isWallet ? Colors.deepPurple : Colors.green,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Payment: ${isWallet ? 'Wallet' : 'Cash'}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          if (_rideStatus == 'pending')
                            IconButton(
                              icon: const Icon(Icons.phone, color: Colors.green),
                              onPressed: () async {
                                final phone = (passenger['phone'] as String?)?.trim();
                                if (phone != null && phone.isNotEmpty) {
                                  final uri = Uri(scheme: 'tel', path: phone);
                                  if (await canLaunchUrl(uri)) await launchUrl(uri);
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Trip Details
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Trip Details',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 20, color: Colors.blue),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              (widget.rideRequest['pickup_address'] as String?)?.trim() ?? 'Not available',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.flag, size: 20, color: Colors.red),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              (widget.rideRequest['dropoff_address'] as String?)?.trim() ?? 'Not available',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ==================== BUTTONS ====================

              if (_rideStatus == 'pending')
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _acceptRide,
                            icon: const Icon(Icons.check_circle),
                            label: const Text('Accept Ride'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _cancelRide,
                            icon: const Icon(Icons.cancel),
                            label: const Text('Cancel'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

              if (_rideStatus == 'accepted')
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _startRide,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Start Ride'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _openGoogleMaps,
                      icon: const Icon(Icons.directions, size: 16),
                      label: const Text('Need directions? Tap here'),
                      style: TextButton.styleFrom(foregroundColor: Colors.blue),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: Colors.blue),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Make sure passenger is in your car before tapping Start Ride',
                              style: TextStyle(color: Colors.blue, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _cancelRide,
                            icon: const Icon(Icons.cancel),
                            label: const Text('Cancel Ride'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

              if (_rideStatus == 'started')
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _completeRide,
                        icon: const Icon(Icons.flag),
                        label: const Text('Complete Ride'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}














































//
//
//
//
//
//
//
//
//
// import 'dart:async';
//
// import 'package:flutter/material.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:url_launcher/url_launcher.dart';
//
// import '../referral/referral_screen.dart';
// import '../services/notification_service.dart';
// import '../services/pricing_service.dart';
//
// class DriverActiveRideScreen extends StatefulWidget {
//   final AppUser user;
//   final Map<String, dynamic> rideRequest;
//   final Map<String, dynamic> driverInfo;
//
//   const DriverActiveRideScreen({
//     super.key,
//     required this.user,
//     required this.rideRequest,
//     required this.driverInfo,
//   });
//
//   @override
//   State<DriverActiveRideScreen> createState() => _DriverActiveRideScreenState();
// }
//
// class _DriverActiveRideScreenState extends State<DriverActiveRideScreen> {
//   String _rideStatus = 'pending';
//   bool _isLoading = false;
//   late String _rideRequestId;
//   Timer? _cancellationTimer;
//
//   @override
//   void initState() {
//     super.initState();
//
//     // Safe extraction of ride ID
//     _rideRequestId = (widget.rideRequest['ride_request_id'] as String?) ??
//         (widget.rideRequest['id'] as String?) ??
//         '';
//
//     debugPrint('Ride Request ID: $_rideRequestId');
//
//     _loadInitialStatus();
//     _listenForStatusChanges();
//
//     // Timer to detect cancellation
//     _cancellationTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
//       if (_rideRequestId.isEmpty) return;
//
//       try {
//         final supabase = Supabase.instance.client;
//         final response = await supabase
//             .from('ride_requests')
//             .select('status')
//             .eq('id', _rideRequestId)
//             .maybeSingle();
//
//         if (response?['status'] == 'cancelled') {
//           timer.cancel();
//           if (mounted) _showRideCancelledDialog();
//         }
//       } catch (e) {
//         debugPrint('Cancellation timer error: $e');
//       }
//     });
//   }
//
//   @override
//   void dispose() {
//     _cancellationTimer?.cancel();
//     super.dispose();
//   }
//
//   String _mapToUIStatus(String? dbStatus) {
//     switch (dbStatus) {
//       case 'confirmed':
//         return 'pending';
//       case 'active':
//         return 'accepted';
//       default:
//         return dbStatus ?? 'pending';
//     }
//   }
//
//   Future<void> _loadInitialStatus() async {
//     if (_rideRequestId.isEmpty) return;
//
//     setState(() => _isLoading = true);
//
//     try {
//       final supabase = Supabase.instance.client;
//
//       // Check active_rides first
//       final activeRide = await supabase
//           .from('active_rides')
//           .select('status')
//           .eq('ride_request_id', _rideRequestId)
//           .maybeSingle();
//
//       if (activeRide != null) {
//         final dbStatus = activeRide['status'] as String?;
//         setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//         return;
//       }
//
//       // Fallback to ride_requests
//       final request = await supabase
//           .from('ride_requests')
//           .select('status')
//           .eq('id', _rideRequestId)
//           .maybeSingle();
//
//       if (request != null) {
//         final dbStatus = request['status'] as String?;
//         setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//       }
//     } catch (e) {
//       debugPrint('Error loading initial ride status: $e');
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   void _listenForStatusChanges() {
//     final supabase = Supabase.instance.client;
//     final rideId = _rideRequestId;
//
//     if (rideId.isEmpty) return;
//
//     // Listen to ride_requests table
//     supabase
//         .channel('driver_ride_req_$rideId')
//         .onPostgresChanges(
//       event: PostgresChangeEvent.update,
//       schema: 'public',
//       table: 'ride_requests',
//       callback: (payload) {
//         if (payload.newRecord['id'] == rideId) {
//           final dbStatus = payload.newRecord['status'] as String?;
//           setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//
//           if (dbStatus == 'cancelled' && mounted) {
//             _showRideCancelledDialog();
//           }
//         }
//       },
//     )
//         .subscribe();
//
//     // Listen to active_rides table
//     supabase
//         .channel('driver_active_ride_$rideId')
//         .onPostgresChanges(
//       event: PostgresChangeEvent.update,
//       schema: 'public',
//       table: 'active_rides',
//       callback: (payload) {
//         if (payload.newRecord['ride_request_id'] == rideId) {
//           final dbStatus = payload.newRecord['status'] as String?;
//           setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//
//           if (dbStatus == 'completed' && mounted) {
//             Navigator.pop(context);
//           } else if (dbStatus == 'cancelled' && mounted) {
//             _showRideCancelledDialog();
//           }
//         }
//       },
//     )
//         .subscribe();
//   }
//
//   // ==================== YOUR ACTION METHODS ====================
//
//   Future<void> _acceptRide() async { /* unchanged - kept as is */
//     // ... your existing _acceptRide code (it's mostly fine)
//     setState(() => _isLoading = true);
//     try {
//       final supabase = Supabase.instance.client;
//
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'accepted'})
//           .eq('id', _rideRequestId);
//
//       await NotificationService.sendToUser(
//         widget.rideRequest['passenger_id'] as String? ?? '',
//         'Ride Accepted',
//         'Your driver is on the way',
//       );
//
//       await supabase.from('active_rides').insert({
//         'ride_request_id': _rideRequestId,
//         'driver_id': widget.user.uid,
//         'passenger_id': widget.rideRequest['passenger_id'],
//         'pickup_address': widget.rideRequest['pickup_address'],
//         'dropoff_address': widget.rideRequest['dropoff_address'],
//         'pickup_lat': widget.rideRequest['pickup_lat'],
//         'pickup_lng': widget.rideRequest['pickup_lng'],
//         'dropoff_lat': widget.rideRequest['dropoff_lat'],
//         'dropoff_lng': widget.rideRequest['dropoff_lng'],
//         'driver_lat': widget.driverInfo['current_latitude'],
//         'driver_lng': widget.driverInfo['current_longitude'],
//         'status': 'active',
//         'created_at': DateTime.now().toIso8601String(),
//       });
//
//       if (mounted) {
//         Navigator.pop(context);
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Ride accepted!'), backgroundColor: Colors.green),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   Future<void> _startRide() async {
//     final supabase = Supabase.instance.client;
//
//     final pickup = LatLng(
//       (widget.rideRequest['pickup_lat'] as num?)?.toDouble() ?? 0.0,
//       (widget.rideRequest['pickup_lng'] as num?)?.toDouble() ?? 0.0,
//     );
//     final dropoff = LatLng(
//       (widget.rideRequest['dropoff_lat'] as num?)?.toDouble() ?? 0.0,
//       (widget.rideRequest['dropoff_lng'] as num?)?.toDouble() ?? 0.0,
//     );
//
//     final distance = PricingService.calculateDistance(pickup, dropoff);
//     final estimatedMinutes = PricingService.estimateMinutes(distance);
//
//     await supabase
//         .from('active_rides')
//         .update({
//       'status': 'started',
//       'started_at': DateTime.now().toIso8601String(),
//       'distance_km': distance,
//       'estimated_minutes': estimatedMinutes,
//     })
//         .eq('ride_request_id', _rideRequestId);   // Fixed: using _rideRequestId
//
//     setState(() => _rideStatus = 'started');
//
//     ScaffoldMessenger.of(context).showSnackBar(
//       const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
//     );
//   }
//
//   Future<void> _cancelRide() async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Cancel Ride'),
//         content: const Text('Are you sure you want to cancel this ride?'),
//         actions: [
//           TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
//           TextButton(
//             onPressed: () => Navigator.pop(context, true),
//             child: const Text('Yes', style: TextStyle(color: Colors.red)),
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
//           .from('ride_requests')
//           .update({'status': 'cancelled'})
//           .eq('id', _rideRequestId);
//
//       await supabase
//           .from('active_rides')
//           .update({'status': 'cancelled'})
//           .eq('ride_request_id', _rideRequestId);
//
//       setState(() => _rideStatus = 'cancelled');
//
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ride cancelled'), backgroundColor: Colors.orange),
//       );
//
//       Navigator.pop(context);
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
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
//       final activeRide = await supabase
//           .from('active_rides')
//           .select('started_at, price, distance_km, estimated_minutes')
//           .eq('ride_request_id', _rideRequestId)
//           .single();
//
//       final startedAt = DateTime.parse(activeRide['started_at'] as String);
//       final completedAt = DateTime.now();
//       final actualMinutes = completedAt.difference(startedAt).inMinutes;
//
//       final estimatedMinutes = (activeRide['estimated_minutes'] as num?)?.toInt() ??
//           PricingService.estimateMinutes(activeRide['distance_km'] as num? ?? 10).toInt();
//
//       final originalPrice = (activeRide['price'] as num? ?? 0).toDouble();
//
//       const perMinuteRate = 30;
//       const graceMinutes = 10;
//
//       double finalPrice = originalPrice;
//       int extraMinutes = 0;
//
//       if (actualMinutes > estimatedMinutes + graceMinutes) {
//         extraMinutes = actualMinutes - (estimatedMinutes + graceMinutes);
//         final extraCharge = extraMinutes * perMinuteRate;
//         finalPrice = originalPrice + extraCharge;
//       }
//
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'completed'})
//           .eq('id', _rideRequestId);
//
//       await supabase
//           .from('active_rides')
//           .update({
//         'status': 'completed',
//         'completed_at': completedAt.toIso8601String(),
//         'actual_minutes': actualMinutes,
//         'extra_charge_minutes': extraMinutes,
//         'final_price': finalPrice,
//       })
//           .eq('ride_request_id', _rideRequestId);
//
//       if (mounted) {
//         if (extraMinutes > 0) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text('Ride completed! Extra ₦${extraMinutes * perMinuteRate} charged'),
//               backgroundColor: Colors.orange,
//             ),
//           );
//         } else {
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(content: Text('Ride completed!'), backgroundColor: Colors.green),
//           );
//         }
//         Navigator.pop(context);
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   void _showRideCancelledDialog() {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (context) => AlertDialog(
//         title: const Text('Ride Cancelled'),
//         content: const Text('Ride cancelled by passenger.'),
//         actions: [
//           TextButton(
//             onPressed: () {
//               Navigator.pop(context); // close dialog
//               Navigator.pop(context); // close screen
//             },
//             child: const Text('OK'),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Future<void> _openGoogleMaps() async {
//     final pickup = (widget.rideRequest['pickup_address'] as String?)?.trim();
//     if (pickup == null || pickup.isEmpty) return;
//
//     final encodedPickup = Uri.encodeComponent(pickup);
//     final url = 'https://www.google.com/maps/dir/?api=1&destination=$encodedPickup';
//
//     if (await canLaunchUrl(Uri.parse(url))) {
//       await launchUrl(Uri.parse(url));
//     } else {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Could not open Google Maps'), backgroundColor: Colors.red),
//         );
//       }
//     }
//   }
//
//   Future<bool> _onWillPop() async {
//     if (_rideStatus == 'accepted' || _rideStatus == 'started') {
//       final shouldPop = await showDialog<bool>(
//         context: context,
//         builder: (context) => AlertDialog(
//           title: const Text('Leave Ride?'),
//           content: const Text(
//             'You can continue this ride later from the Dashboard → CURRENT RIDE card.\n\nAre you sure you want to leave?',
//           ),
//           actions: [
//             TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
//             TextButton(
//               onPressed: () => Navigator.pop(context, true),
//               child: const Text('Yes', style: TextStyle(color: Colors.red)),
//             ),
//           ],
//         ),
//       );
//       return shouldPop ?? false;
//     }
//     return true;
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final passenger = widget.rideRequest['passenger'] as Map<String, dynamic>? ?? {};
//
//     return WillPopScope(
//       onWillPop: _onWillPop,
//       child: Scaffold(
//         appBar: AppBar(
//           title: Text(
//             _rideStatus == 'started'
//                 ? 'Ride Started'
//                 : (_rideStatus == 'accepted' ? 'Active Ride' : 'Ride Request'),
//             style: const TextStyle(color: Colors.white),
//           ),
//           backgroundColor: Colors.deepPurple,
//         ),
//         body: _isLoading
//             ? const Center(child: CircularProgressIndicator())
//             : SingleChildScrollView(
//           padding: const EdgeInsets.all(16),
//           child: Column(
//             children: [
//               // Status Card
//               Card(
//                 color: _rideStatus == 'started'
//                     ? Colors.orange.shade50
//                     : (_rideStatus == 'accepted' ? Colors.green.shade50 : Colors.orange.shade50),
//                 child: Padding(
//                   padding: const EdgeInsets.all(16),
//                   child: Row(
//                     children: [
//                       Icon(
//                         _rideStatus == 'started'
//                             ? Icons.play_circle
//                             : (_rideStatus == 'accepted' ? Icons.check_circle : Icons.access_time),
//                         color: _rideStatus == 'started'
//                             ? Colors.orange
//                             : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
//                         size: 32,
//                       ),
//                       const SizedBox(width: 12),
//                       Expanded(
//                         child: Text(
//                           _rideStatus == 'started'
//                               ? 'Ride in progress'
//                               : (_rideStatus == 'accepted'
//                               ? 'Ride accepted. Drive to pickup location.'
//                               : 'Pending acceptance'),
//                           style: TextStyle(
//                             fontWeight: FontWeight.bold,
//                             color: _rideStatus == 'started'
//                                 ? Colors.orange
//                                 : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//               const SizedBox(height: 16),
//
//               // Passenger Details Card
//               Card(
//                 child: Padding(
//                   padding: const EdgeInsets.all(16),
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const Text('Passenger Details',
//                           style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
//                       const SizedBox(height: 12),
//                       Row(
//                         children: [
//                           CircleAvatar(
//                             backgroundColor: Colors.deepPurple.shade100,
//                             child: Text(
//                               ((passenger['displayName'] as String?)?.isNotEmpty ?? false)
//                                   ? (passenger['displayName'] as String?)![0].toUpperCase()
//                                   : 'P',
//                             ),
//                           ),
//                           const SizedBox(width: 12),
//                           Expanded(
//                             child: Column(
//                               crossAxisAlignment: CrossAxisAlignment.start,
//                               children: [
//                                 Text(
//                                   (passenger['displayName'] as String?)?.trim() ?? 'Passenger',
//                                   style: const TextStyle(fontWeight: FontWeight.bold),
//                                 ),
//                                 Text(
//                                   (passenger['phone'] as String?)?.trim() ?? 'No phone',
//                                   style: const TextStyle(fontSize: 12, color: Colors.grey),
//                                 ),
//                                 const SizedBox(height: 4),
//                                 Builder(
//                                   builder: (context) {
//                                     final paymentMethod =
//                                         (widget.rideRequest['payment_method'] as String?)?.toLowerCase() ?? 'cash';
//                                     final isWallet = paymentMethod == 'wallet';
//
//                                     return Row(
//                                       children: [
//                                         Icon(
//                                           isWallet ? Icons.account_balance_wallet : Icons.money,
//                                           size: 14,
//                                           color: isWallet ? Colors.deepPurple : Colors.green,
//                                         ),
//                                         const SizedBox(width: 4),
//                                         Text(
//                                           'Payment: ${isWallet ? 'Wallet' : 'Cash'}',
//                                           style: const TextStyle(fontSize: 12),
//                                         ),
//                                       ],
//                                     );
//                                   },
//                                 ),
//                               ],
//                             ),
//                           ),
//                           if (_rideStatus == 'pending')
//                             IconButton(
//                               icon: const Icon(Icons.phone, color: Colors.green),
//                               onPressed: () async {
//                                 final phone = (passenger['phone'] as String?)?.trim();
//                                 if (phone != null && phone.isNotEmpty) {
//                                   final phoneUri = Uri(scheme: 'tel', path: phone);
//                                   if (await canLaunchUrl(phoneUri)) {
//                                     await launchUrl(phoneUri);
//                                   }
//                                 }
//                               },
//                             ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//               const SizedBox(height: 16),
//
//               // Trip Details Card
//               Card(
//                 child: Padding(
//                   padding: const EdgeInsets.all(16),
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const Text('Trip Details',
//                           style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
//                       const SizedBox(height: 12),
//                       Row(
//                         children: [
//                           const Icon(Icons.location_on, size: 20, color: Colors.blue),
//                           const SizedBox(width: 12),
//                           Expanded(
//                             child: Text(
//                               (widget.rideRequest['pickup_address'] as String?)?.trim() ?? 'Not available',
//                             ),
//                           ),
//                         ],
//                       ),
//                       const SizedBox(height: 12),
//                       Row(
//                         children: [
//                           const Icon(Icons.flag, size: 20, color: Colors.red),
//                           const SizedBox(width: 12),
//                           Expanded(
//                             child: Text(
//                               (widget.rideRequest['dropoff_address'] as String?)?.trim() ?? 'Not available',
//                             ),
//                           ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//               const SizedBox(height: 24),
//
//               // Action Buttons based on status
//               if (_rideStatus == 'pending') ...[
//                 // Accept & Cancel buttons (your existing code)
//               ],
//
//               if (_rideStatus == 'accepted') ...[
//                 // Start Ride, Google Maps, Cancel buttons
//               ],
//
//               if (_rideStatus == 'started')
//                 ElevatedButton.icon(
//                   onPressed: _completeRide,
//                   icon: const Icon(Icons.flag),
//                   label: const Text('Complete Ride'),
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: Colors.green,
//                     foregroundColor: Colors.white,
//                     padding: const EdgeInsets.symmetric(vertical: 14),
//                   ),
//                 ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
//















// import 'dart:async';
//
// import 'package:flutter/material.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:url_launcher/url_launcher.dart';
//
// import '../referral/referral_screen.dart';
// import '../services/notification_service.dart';
// import '../services/pricing_service.dart';
//
// class DriverActiveRideScreen extends StatefulWidget {
//   final AppUser user;
//   final Map<String, dynamic> rideRequest;
//   final Map<String, dynamic> driverInfo;
//
//   const DriverActiveRideScreen({
//     super.key,
//     required this.user,
//     required this.rideRequest,
//     required this.driverInfo,
//   });
//
//   @override
//   State<DriverActiveRideScreen> createState() => _DriverActiveRideScreenState();
// }
//
// class _DriverActiveRideScreenState extends State<DriverActiveRideScreen> {
//   String _rideStatus = 'pending';
//   bool _isLoading = false;
//   late String _rideRequestId;
//   Timer? _cancellationTimer;
//
//   // @override
//   // void initState() {
//   //   super.initState();
//   //   _rideRequestId = widget.rideRequest['ride_request_id'] ?? widget.rideRequest['id'] ?? '';
//   //
//   //   _loadInitialStatus();
//   //   _listenForStatusChanges();
//   // }
//
//   @override
//   void initState() {
//     super.initState();
//     _rideRequestId = widget.rideRequest['ride_request_id'] ?? widget.rideRequest['id'] ?? '';
//
//     _loadInitialStatus();
//     _listenForStatusChanges();
//
//     // ✅ Add timer fallback for cancellation detection
//     _cancellationTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
//       if (_rideRequestId.isEmpty) return;
//
//       final supabase = Supabase.instance.client;
//       final response = await supabase
//           .from('ride_requests')
//           .select('status')
//           .eq('id', _rideRequestId)
//           .maybeSingle();
//
//       if (response?['status'] == 'cancelled') {
//         timer.cancel();
//         if (mounted) {
//           _showRideCancelledDialog();
//         }
//       }
//     });
//   }
//
//   @override
//   void dispose() {
//     _cancellationTimer?.cancel();
//     super.dispose();
//   }
//
//   String _mapToUIStatus(String dbStatus) {
//     switch (dbStatus) {
//       case 'confirmed':
//         return 'pending';
//       case 'active':
//         return 'accepted';
//       default:
//         return dbStatus;
//     }
//   }
//
//   Future<void> _loadInitialStatus() async {
//     if (_rideRequestId.isEmpty) return;
//     setState(() => _isLoading = true);
//
//     try {
//       final supabase = Supabase.instance.client;
//
//       final activeRide = await supabase
//           .from('active_rides')
//           .select('status')
//           .eq('ride_request_id', _rideRequestId)
//           .maybeSingle();
//
//       if (activeRide != null) {
//         final dbStatus = activeRide['status'] as String? ?? 'active';
//         setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//         return;
//       }
//
//       final request = await supabase
//           .from('ride_requests')
//           .select('status')
//           .eq('id', _rideRequestId)
//           .maybeSingle();
//
//       if (request != null) {
//         final dbStatus = request['status'] as String? ?? 'pending';
//         setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//       }
//     } catch (e) {
//       debugPrint('Error loading initial ride status: $e');
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   void _listenForStatusChanges() {
//     final supabase = Supabase.instance.client;
//     final rideId = _rideRequestId;
//
//     // Listen to ride_requests table (catches passenger cancellation)
//     supabase
//         .channel('driver_ride_req_$rideId')
//         .onPostgresChanges(
//       event: PostgresChangeEvent.update,
//       schema: 'public',
//       table: 'ride_requests',
//       callback: (payload) {
//         print('🔔 Driver: Update received for ride_requests');
//         print('🔔 New status: ${payload.newRecord['status']}');
//         if (payload.newRecord['id'] == rideId) {
//           final dbStatus = payload.newRecord['status'] as String?;
//           print('🔔 Status matches, dbStatus = $dbStatus');
//           if (dbStatus != null) {
//             setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//             if (dbStatus == 'cancelled') {
//               print('🔔 Showing cancelled dialog');
//               _showRideCancelledDialog();
//             }
//           }
//         }
//       },
//     )
//         .subscribe();
//
//     // Listen to active_rides table (also catches passenger cancellation)
//     supabase
//         .channel('driver_active_ride_$rideId')
//         .onPostgresChanges(
//       event: PostgresChangeEvent.update,
//       schema: 'public',
//       table: 'active_rides',
//       callback: (payload) {
//         if (payload.newRecord['ride_request_id'] == rideId) {
//           final dbStatus = payload.newRecord['status'] as String? ?? 'active';
//           setState(() => _rideStatus = _mapToUIStatus(dbStatus));
//
//           if (dbStatus == 'completed' && mounted) {
//             Navigator.pop(context);
//           } else if (dbStatus == 'cancelled') {
//             _showRideCancelledDialog();   // ← This is the important line
//           }
//         }
//       },
//     )
//         .subscribe();
//   }
//
//   // === ALL YOUR METHODS (unchanged except _cancelRide now updates both tables) ===
//   Future<void> _acceptRide() async {
//     setState(() => _isLoading = true);
//     try {
//       final supabase = Supabase.instance.client;
//
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'accepted'})
//           .eq('id', _rideRequestId);
//
//       await NotificationService.sendToUser(
//         widget.rideRequest['passenger_id'],
//         'Ride Accepted',
//         'Your driver is on the way',
//       );
//
//       await supabase.from('active_rides').insert({
//         'ride_request_id': _rideRequestId,
//         'driver_id': widget.user.uid,
//         'passenger_id': widget.rideRequest['passenger_id'],
//         'pickup_address': widget.rideRequest['pickup_address'],
//         'dropoff_address': widget.rideRequest['dropoff_address'],
//         'pickup_lat': widget.rideRequest['pickup_lat'],
//         'pickup_lng': widget.rideRequest['pickup_lng'],
//         'dropoff_lat': widget.rideRequest['dropoff_lat'],
//         'dropoff_lng': widget.rideRequest['dropoff_lng'],
//         'driver_lat': widget.driverInfo['current_latitude'],
//         'driver_lng': widget.driverInfo['current_longitude'],
//         'status': 'active',
//         'created_at': DateTime.now().toIso8601String(),
//       });
//
//       if (mounted) {
//         Navigator.pop(context);
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Ride accepted!'), backgroundColor: Colors.green),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   Future<void> _startRide() async {
//     final supabase = Supabase.instance.client;
//
//     // Calculate distance and estimated time
//     final pickup = LatLng(
//       widget.rideRequest['pickup_lat'] ?? 0,
//       widget.rideRequest['pickup_lng'] ?? 0,
//     );
//     final dropoff = LatLng(
//       widget.rideRequest['dropoff_lat'] ?? 0,
//       widget.rideRequest['dropoff_lng'] ?? 0,
//     );
//
//     final distance = PricingService.calculateDistance(pickup, dropoff);
//     final estimatedMinutes = PricingService.estimateMinutes(distance);
//
//     await supabase
//         .from('active_rides')
//         .update({
//       'status': 'started',
//       'started_at': DateTime.now().toIso8601String(),
//       'distance_km': distance,
//       'estimated_minutes': estimatedMinutes,
//     })
//         // .eq('ride_request_id', widget.rideRequest['id']);
//            .eq('ride_request_id', _rideRequestId);
//
//
//     setState(() => _rideStatus = 'started');
//
//     ScaffoldMessenger.of(context).showSnackBar(
//       const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
//     );
//   }
//
//   // Future<void> _startRide() async {
//   //   final supabase = Supabase.instance.client;
//   //   await supabase
//   //       .from('active_rides')
//   //       .update({
//   //     'status': 'started',
//   //     'started_at': DateTime.now().toIso8601String(),
//   //   })
//   //       .eq('ride_request_id', _rideRequestId);
//   //
//   //   setState(() => _rideStatus = 'started');
//   //
//   //   ScaffoldMessenger.of(context).showSnackBar(
//   //     const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
//   //   );
//   // }
//
//   Future<void> _cancelRide() async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Cancel Ride'),
//         content: const Text('Are you sure you want to cancel this ride?'),
//         actions: [
//           TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
//           TextButton(
//             onPressed: () => Navigator.pop(context, true),
//             child: const Text('Yes', style: TextStyle(color: Colors.red)),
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
//       // Update BOTH tables so passenger gets instant notification
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'cancelled'})
//           .eq('id', _rideRequestId);
//
//       await supabase
//           .from('active_rides')
//           .update({'status': 'cancelled'})
//           .eq('ride_request_id', _rideRequestId);
//
//       setState(() => _rideStatus = 'cancelled');
//
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ride cancelled'), backgroundColor: Colors.orange),
//       );
//
//       Navigator.pop(context);
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//       );
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   Future<void> _openGoogleMaps() async {
//     final pickup = widget.rideRequest['pickup_address'] as String?;
//     if (pickup == null) return;
//     final encodedPickup = Uri.encodeComponent(pickup);
//     final url = 'https://www.google.com/maps/dir/?api=1&destination=$encodedPickup';
//
//     if (await canLaunchUrl(Uri.parse(url))) {
//       await launchUrl(Uri.parse(url));
//     } else {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Could not open Google Maps'), backgroundColor: Colors.red),
//       );
//     }
//   }
//
//
//
//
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
//       final activeRide = await supabase
//           .from('active_rides')
//           .select('started_at, price, distance_km, estimated_minutes')
//           .eq('ride_request_id', _rideRequestId)
//           .single();
//
//       final startedAt = DateTime.parse(activeRide['started_at']);
//       final completedAt = DateTime.now();
//       final actualMinutes = completedAt.difference(startedAt).inMinutes;
//
//       final estimatedMinutes = (activeRide['estimated_minutes'] as num?)?.toInt() ??
//           PricingService.estimateMinutes(activeRide['distance_km'] ?? 10).toInt();
//
//       final originalPrice = (activeRide['price'] ?? 0).toDouble();
//
//       const perMinuteRate = 30;
//       const graceMinutes = 10;
//
//       double finalPrice = originalPrice;
//       int extraMinutes = 0;
//
//       if (actualMinutes > estimatedMinutes + graceMinutes) {
//         extraMinutes = actualMinutes - (estimatedMinutes + graceMinutes);
//         final extraCharge = extraMinutes * perMinuteRate;
//         finalPrice = originalPrice + extraCharge;
//       }
//
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'completed'})
//           .eq('id', _rideRequestId);
//
//       await supabase
//           .from('active_rides')
//           .update({
//         'status': 'completed',
//         'completed_at': completedAt.toIso8601String(),
//         'actual_minutes': actualMinutes,
//         'extra_charge_minutes': extraMinutes,
//         'final_price': finalPrice,
//       })
//           .eq('ride_request_id', _rideRequestId);
//
//       if (extraMinutes > 0) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Ride completed! Extra ₦${extraMinutes * perMinuteRate} charged for $extraMinutes extra minutes'),
//             backgroundColor: Colors.orange,
//           ),
//         );
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Ride completed!'), backgroundColor: Colors.green),
//         );
//       }
//
//       Navigator.pop(context);
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//       );
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   void _showRideCancelledDialog() {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (context) => AlertDialog(
//         title: const Text('Ride Cancelled'),
//         content: const Text('Ride cancelled by passenger.'),
//         actions: [
//           TextButton(
//             onPressed: () {
//               Navigator.pop(context);   // close dialog
//               Navigator.pop(context);   // close ride screen
//             },
//             child: const Text('OK'),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Future<bool> _onWillPop() async {
//     if (_rideStatus == 'accepted' || _rideStatus == 'started') {
//       final shouldPop = await showDialog<bool>(
//         context: context,
//         builder: (context) => AlertDialog(
//           title: const Text('Leave Ride?'),
//           content: const Text(
//             'You can continue this ride later from the Dashboard → CURRENT RIDE card.\n\nAre you sure you want to leave?',
//           ),
//           actions: [
//             TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
//             TextButton(
//               onPressed: () => Navigator.pop(context, true),
//               child: const Text('Yes', style: TextStyle(color: Colors.red)),
//             ),
//           ],
//         ),
//       );
//       return shouldPop ?? false;
//     }
//     return true;
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final passenger = widget.rideRequest['passenger'] ?? {};
//
//     return WillPopScope(
//       onWillPop: _onWillPop,
//       child: Scaffold(
//         appBar: AppBar(
//           title: Text(
//             _rideStatus == 'started'
//                 ? 'Ride Started'
//                 : (_rideStatus == 'accepted' ? 'Active Ride' : 'Ride Request'),
//             style: const TextStyle(color: Colors.white),
//           ),
//           backgroundColor: Colors.deepPurple,
//         ),
//         body: _isLoading
//             ? const Center(child: CircularProgressIndicator())
//             : SingleChildScrollView(
//           padding: const EdgeInsets.all(16),
//           child: Column(
//             children: [
//               // Status Card, Passenger Card, Trip Details... (unchanged)
//               Card(
//                 color: _rideStatus == 'started'
//                     ? Colors.orange.shade50
//                     : (_rideStatus == 'accepted' ? Colors.green.shade50 : Colors.orange.shade50),
//                 child: Padding(
//                   padding: const EdgeInsets.all(16),
//                   child: Row(
//                     children: [
//                       Icon(
//                         _rideStatus == 'started' ? Icons.play_circle : (_rideStatus == 'accepted' ? Icons.check_circle : Icons.access_time),
//                         color: _rideStatus == 'started' ? Colors.orange : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
//                         size: 32,
//                       ),
//                       const SizedBox(width: 12),
//                       Expanded(
//                         child: Text(
//                           _rideStatus == 'started'
//                               ? 'Ride in progress'
//                               : (_rideStatus == 'accepted' ? 'Ride accepted. Drive to pickup location.' : 'Pending acceptance'),
//                           style: TextStyle(
//                             fontWeight: FontWeight.bold,
//                             color: _rideStatus == 'started'
//                                 ? Colors.orange
//                                 : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//               const SizedBox(height: 16),
//
//               Card(
//                 child: Padding(
//                   padding: const EdgeInsets.all(16),
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const Text('Passenger Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
//                       const SizedBox(height: 12),
//                       Row(
//                         children: [
//                           CircleAvatar(
//                             backgroundColor: Colors.deepPurple.shade100,
//                             child: Text(passenger['displayName']?[0]?.toUpperCase() ?? 'P'),
//                           ),
//                           const SizedBox(width: 12),
//                           Expanded(
//                             child: Column(
//                               crossAxisAlignment: CrossAxisAlignment.start,
//
//                               children: [
//                             Text(passenger['displayName']?.toString() ?? 'Passenger',
//                                 style: const TextStyle(fontWeight: FontWeight.bold)),
//                             Text(passenger['phone']?.toString() ?? 'No phone',
//                                 style: const TextStyle(fontSize: 12, color: Colors.grey)),
//                                 const SizedBox(height: 4),
//
//                                 // ✅ Payment Method Row (completely safe)
//                                 Builder(
//                                   builder: (context) {
//                                     final paymentMethod = widget.rideRequest['payment_method'] as String? ?? 'cash';
//                                     final isWallet = paymentMethod == 'wallet';
//
//                                     return Row(
//                                       children: [
//                                         Icon(
//                                           isWallet ? Icons.account_balance_wallet : Icons.money,
//                                           size: 14,
//                                           color: isWallet ? Colors.deepPurple : Colors.green,
//                                         ),
//                                         const SizedBox(width: 4),
//                                         Text(
//                                           'Payment: ${isWallet ? 'Wallet' : 'Cash'}',
//                                           style: const TextStyle(fontSize: 12),
//                                         ),
//                                       ],
//                                     );
//                                   },
//                                 ),
//                               ],
//                             ),
//                           ),
//                           if (_rideStatus == 'pending')
//                             IconButton(
//                               icon: const Icon(Icons.phone, color: Colors.green),
//                               onPressed: () async {
//                                 final phoneUri = Uri(scheme: 'tel', path: passenger['phone'] ?? '');
//                                 if (await canLaunchUrl(phoneUri)) await launchUrl(phoneUri);
//                               },
//                             ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//
//               const SizedBox(height: 16),
//
//               Card(
//                 child: Padding(
//                   padding: const EdgeInsets.all(16),
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const Text('Trip Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
//                       const SizedBox(height: 12),
//                       Row(children: [
//                         const Icon(Icons.location_on, size: 20, color: Colors.blue),
//                         const SizedBox(width: 12),
//                         Expanded(child: Text(widget.rideRequest['pickup_address']?.toString() ?? 'Not available')),
//                       ]),
//                       const SizedBox(height: 12),
//                       Row(children: [const Icon(Icons.flag, size: 20, color: Colors.red),
//                         const SizedBox(width: 12), Expanded(child: Text(widget.rideRequest
//                         ['dropoff_address']?.toString() ?? 'Not available')
//                         ),
//                       ]
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//
//               const SizedBox(height: 24),
//
//               if (_rideStatus == 'pending')
//                 Column(
//                   children: [
//                     Row(
//                       children: [
//                         Expanded(
//                           child: ElevatedButton.icon(
//                             onPressed: _acceptRide,
//                             icon: const Icon(Icons.check_circle),
//                             label: const Text('Accept Ride'),
//                             style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 12),
//                     Row(
//                       children: [
//                         Expanded(
//                           child: OutlinedButton.icon(
//                             onPressed: _cancelRide,
//                             icon: const Icon(Icons.cancel),
//                             label: const Text('Cancel'),
//                             style: OutlinedButton.styleFrom(foregroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 14), side: const BorderSide(color: Colors.red)),
//                           ),
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//
//               if (_rideStatus == 'accepted')
//                 Column(
//                   children: [
//                     Row(
//                       children: [
//                         Expanded(
//                           child: ElevatedButton(
//                             onPressed: _startRide,
//                             style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
//                             child: const Text('Start Ride'),
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 8),
//                     TextButton.icon(
//                       onPressed: _openGoogleMaps,
//                       icon: const Icon(Icons.directions, size: 16),
//                       label: const Text('Need directions? Tap here'),
//                       style: TextButton.styleFrom(foregroundColor: Colors.blue),
//                     ),
//                     const SizedBox(height: 8),
//                     Container(
//                       padding: const EdgeInsets.all(10),
//                       decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
//                       child: Row(
//                         children: [
//                           Icon(Icons.info_outline, size: 16, color: Colors.blue.shade700),
//                           const SizedBox(width: 8),
//                           Expanded(child: Text('Make sure passenger is in your car before tapping Start Ride', style: TextStyle(color: Colors.blue.shade700, fontSize: 12))),
//                         ],
//                       ),
//                     ),
//                     const SizedBox(height: 12),
//                     Row(
//                       children: [
//                         Expanded(
//                           child: OutlinedButton.icon(
//                             onPressed: _cancelRide,
//                             icon: const Icon(Icons.cancel),
//                             label: const Text('Cancel Ride'),
//                             style: OutlinedButton.styleFrom(foregroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 14), side: const BorderSide(color: Colors.red)),
//                           ),
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//
//               if (_rideStatus == 'started')
//                 Row(
//                   children: [
//                     Expanded(
//                       child: ElevatedButton.icon(
//                         onPressed: _completeRide,
//                         icon: const Icon(Icons.flag),
//                         label: const Text('Complete Ride'),
//                         style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
//                       ),
//                     ),
//                   ],
//                 ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }


















// import 'package:flutter/material.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:url_launcher/url_launcher.dart';
// import '../referral/referral_screen.dart';
// import '../services/notification_service.dart';
// import '../services/pricing_service.dart';
//
// class DriverActiveRideScreen extends StatefulWidget {
//   final AppUser user;
//   final Map<String, dynamic> rideRequest;
//   final Map<String, dynamic> driverInfo;
//
//   const DriverActiveRideScreen({
//     super.key,
//     required this.user,
//     required this.rideRequest,
//     required this.driverInfo,
//   });
//
//   @override
//   State<DriverActiveRideScreen> createState() => _DriverActiveRideScreenState();
// }
//
// class _DriverActiveRideScreenState extends State<DriverActiveRideScreen> {
//   String _rideStatus = 'pending';
//   bool _isLoading = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _listenForStatusChanges();
//   }
//
//   void _listenForStatusChanges() {
//     final supabase = Supabase.instance.client;
//
//     supabase
//         .channel('driver_ride_${widget.rideRequest['id']}')
//         .onPostgresChanges(
//       event: PostgresChangeEvent.update,
//       schema: 'public',
//       table: 'ride_requests',
//       callback: (payload) {
//         final newStatus = payload.newRecord['status'];
//         setState(() {
//           _rideStatus = newStatus;
//         });
//
//         if (newStatus == 'cancelled') {
//           _showRideCancelledDialog();
//         }
//       },
//     )
//         .subscribe();
//   }
//
//   Future<void> _acceptRide() async {
//     setState(() => _isLoading = true);
//
//     try {
//       final supabase = Supabase.instance.client;
//
//       // Update ride request status
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'accepted'})
//           .eq('id', widget.rideRequest['id']);
//
//       // After accepting, send notification to passenger
//       await NotificationService.sendToUser(
//           widget.rideRequest['passenger_id'],
//           'Ride Accepted',
//           'Your driver is on the way'
//       );
//
//       // Create active ride record
//       await supabase.from('active_rides').insert({
//         'ride_request_id': widget.rideRequest['id'],
//         'driver_id': widget.user.uid,
//         'passenger_id': widget.rideRequest['passenger_id'],
//         'pickup_address': widget.rideRequest['pickup_address'],
//         'dropoff_address': widget.rideRequest['dropoff_address'],
//         'pickup_lat': widget.rideRequest['pickup_lat'],
//         'pickup_lng': widget.rideRequest['pickup_lng'],
//         'dropoff_lat': widget.rideRequest['dropoff_lat'],
//         'dropoff_lng': widget.rideRequest['dropoff_lng'],
//         'driver_lat': widget.driverInfo['current_latitude'],
//         'driver_lng': widget.driverInfo['current_longitude'],
//         'status': 'active',
//         'created_at': DateTime.now().toIso8601String(),
//       });
//
//       Navigator.pop(context);
//       // setState(() {
//       //   _rideStatus = 'accepted';
//       // });
//
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ride accepted!'), backgroundColor: Colors.green),
//       );
//
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
//       );
//     } finally {
//       setState(() => _isLoading = false);
//     }
//
//   }
//
//   Future<void> _startRide() async {
//     final supabase = Supabase.instance.client;
//     await supabase
//         .from('active_rides')
//         .update({
//       'status': 'started',
//       'started_at': DateTime.now().toIso8601String(),
//     })
//         .eq('ride_request_id', widget.rideRequest['id']);
//
//     setState(() {
//       _rideStatus = 'started';
//     });
//
//     ScaffoldMessenger.of(context).showSnackBar(
//       const SnackBar(content: Text('Ride started!'), backgroundColor: Colors.green),
//     );
//   }
//
//
//   Future<void> _cancelRide() async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Cancel Ride'),
//         content: const Text('Are you sure you want to cancel this ride?'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context, false),
//             child: const Text('No'),
//           ),
//           TextButton(
//             onPressed: () => Navigator.pop(context, true),
//             child: const Text('Yes', style: TextStyle(color: Colors.red)),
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
//           .from('ride_requests')
//           .update({'status': 'cancelled'})
//           .eq('id', widget.rideRequest['id']);
//
//       setState(() {
//         _rideStatus = 'cancelled';
//       });
//
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ride cancelled'), backgroundColor: Colors.orange),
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
//     final pickup = widget.rideRequest['pickup_address'];
//     final encodedPickup = Uri.encodeComponent(pickup);
//     final url = 'https://www.google.com/maps/dir/?api=1&destination=$encodedPickup';
//
//     if (await canLaunchUrl(Uri.parse(url))) {
//       await launchUrl(Uri.parse(url));
//     } else {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Could not open Google Maps'), backgroundColor: Colors.red),
//       );
//     }
//   }
//


//   Future<void> _completeRide() async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Complete Ride'),
//         content: const Text('Have you dropped off the passenger?'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context, false),
//             child: const Text('No'),
//           ),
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
//       // Get ride details including start time and original price
//       final activeRide = await supabase
//           .from('active_rides')
//           .select('started_at, price, distance_km, estimated_minutes')
//           .eq('ride_request_id', widget.rideRequest['id'])
//           .single();
//
//       final startedAt = DateTime.parse(activeRide['started_at']);
//       final completedAt = DateTime.now();
//       // final actualMinutes = completedAt.difference(startedAt).inMinutes;
//       final actualMinutes = completedAt.difference(startedAt).inMinutes.toInt();
//
//       final estimatedMinutes = activeRide['estimated_minutes'] ??
//           PricingService.estimateMinutes(activeRide['distance_km'] ?? 10);
//
//       final originalPrice = (activeRide['price'] ?? 0).toDouble();
//
//       // Calculate extra charge (₦30 per minute after 10 min grace)
//       const perMinuteRate = 30;
//       const graceMinutes = 10;
//
//       double finalPrice = originalPrice;
//       int extraMinutes = 0;
//
//       if (actualMinutes > estimatedMinutes + graceMinutes) {
//         // extraMinutes = actualMinutes - (estimatedMinutes + graceMinutes);
//         extraMinutes = (actualMinutes - (estimatedMinutes + graceMinutes)).toInt();
//         final extraCharge = extraMinutes * perMinuteRate;
//         finalPrice = originalPrice + extraCharge;
//       }
//
//       // Update ride request
//       await supabase
//           .from('ride_requests')
//           .update({'status': 'completed'})
//           .eq('id', widget.rideRequest['id']);
//
//       // Update active ride with final price
//       await supabase
//           .from('active_rides')
//           .update({
//         'status': 'completed',
//         'completed_at': completedAt.toIso8601String(),
//         'actual_minutes': actualMinutes,
//         'extra_charge_minutes': extraMinutes,
//         'final_price': finalPrice,
//       })
//           .eq('ride_request_id', widget.rideRequest['id']);
//
//       // Show extra charge information if applied
//       if (extraMinutes > 0) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Ride completed! Extra ₦${(extraMinutes * perMinuteRate)} charged for ${extraMinutes} extra minutes'),
//             backgroundColor: Colors.orange,
//           ),
//         );
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Ride completed!'), backgroundColor: Colors.green),
//         );
//       }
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
//
//
//   void _showRideCancelledDialog() {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (context) => AlertDialog(
//         title: const Text('Ride Cancelled'),
//         content: const Text('The passenger cancelled the ride.'),
//         actions: [
//           TextButton(
//             onPressed: () {
//               Navigator.pop(context);
//               Navigator.pop(context);
//             },
//             child: const Text('OK'),
//           ),
//         ],
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final passenger = widget.rideRequest['passenger'] ?? {};
//     final isAccepted = _rideStatus == 'accepted';
//     final isCompleted = _rideStatus == 'completed';
//     final isCancelled = _rideStatus == 'cancelled';
//
//     return Scaffold(
//       appBar: AppBar(
//         title: Text(
//           _rideStatus == 'started' ? 'Ride Started' : (_rideStatus == 'accepted' ? 'Active Ride' : 'Ride Request'),
//           style: const TextStyle(color: Colors.white),
//         ),
//         backgroundColor: Colors.deepPurple,
//       ),
//       body: _isLoading
//           ? const Center(child: CircularProgressIndicator())
//           : SingleChildScrollView(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           children: [
//             // Status Card
//             Card(
//               color: _rideStatus == 'started'
//                   ? Colors.orange.shade50
//                   : (_rideStatus == 'accepted' ? Colors.green.shade50 : Colors.orange.shade50),
//               child: Padding(
//                 padding: const EdgeInsets.all(16),
//                 child: Row(
//                   children: [
//                     Icon(
//                       _rideStatus == 'started'
//                           ? Icons.play_circle
//                           : (_rideStatus == 'accepted' ? Icons.check_circle : Icons.access_time),
//                       color: _rideStatus == 'started'
//                           ? Colors.orange
//                           : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
//                       size: 32,
//                     ),
//                     const SizedBox(width: 12),
//                     Expanded(
//                       child: Text(
//                         _rideStatus == 'started'
//                             ? 'Ride in progress'
//                             : (_rideStatus == 'accepted'
//                             ? 'Ride accepted. Drive to pickup location.'
//                             : 'Pending acceptance'),
//                         style: TextStyle(
//                           fontWeight: FontWeight.bold,
//                           color: _rideStatus == 'started'
//                               ? Colors.orange
//                               : (_rideStatus == 'accepted' ? Colors.green : Colors.orange),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//
//             const SizedBox(height: 16),
//
//             // Passenger Info Card
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(16),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       'Passenger Details',
//                       style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
//                     ),
//                     const SizedBox(height: 12),
//                     Row(
//                       children: [
//                         CircleAvatar(
//                           backgroundColor: Colors.deepPurple.shade100,
//                           child: Text(
//                             passenger['displayName']?[0]?.toUpperCase() ?? 'P',
//                           ),
//                         ),
//                         const SizedBox(width: 12),
//                         Expanded(
//                           child: Column(
//                             crossAxisAlignment: CrossAxisAlignment.start,
//                             children: [
//                               Text(
//                                 passenger['displayName'] ?? 'Passenger',
//                                 style: const TextStyle(fontWeight: FontWeight.bold),
//                               ),
//                               Text(
//                                 passenger['phone'] ?? 'No phone',
//                                 style: const TextStyle(fontSize: 12, color: Colors.grey),
//                               ),
//                             ],
//                           ),
//                         ),
//                         if (_rideStatus == 'pending')
//                           IconButton(
//                             icon: const Icon(Icons.phone, color: Colors.green),
//                             onPressed: () async {
//                               final phoneUri = Uri(scheme: 'tel', path: passenger['phone'] ?? '');
//                               if (await canLaunchUrl(phoneUri)) {
//                                 await launchUrl(phoneUri);
//                               }
//                             },
//                           ),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//
//             const SizedBox(height: 16),
//
//             // Trip Details Card
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(16),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       'Trip Details',
//                       style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
//                     ),
//                     const SizedBox(height: 12),
//                     Row(
//                       children: [
//                         const Icon(Icons.location_on, size: 20, color: Colors.blue),
//                         const SizedBox(width: 12),
//                         Expanded(child: Text(widget.rideRequest['pickup_address'])),
//                       ],
//                     ),
//                     const SizedBox(height: 12),
//                     Row(
//                       children: [
//                         const Icon(Icons.flag, size: 20, color: Colors.red),
//                         const SizedBox(width: 12),
//                         Expanded(child: Text(widget.rideRequest['dropoff_address'])),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//
//             const SizedBox(height: 24),
//
//             // ACCEPT RIDE BUTTON (only when pending)
//             if (_rideStatus == 'pending')
//               Column(
//                 children: [
//                   Row(
//                     children: [
//                       Expanded(
//                         child: ElevatedButton.icon(
//                           onPressed: _acceptRide,
//                           icon: const Icon(Icons.check_circle),
//                           label: const Text('Accept Ride'),
//                           style: ElevatedButton.styleFrom(
//                             backgroundColor: Colors.green,
//                             foregroundColor: Colors.white,
//                             padding: const EdgeInsets.symmetric(vertical: 14),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 12),
//                   Row(
//                     children: [
//                       Expanded(
//                         child: OutlinedButton.icon(
//                           onPressed: _cancelRide,
//                           icon: const Icon(Icons.cancel),
//                           label: const Text('Cancel'),
//                           style: OutlinedButton.styleFrom(
//                             foregroundColor: Colors.red,
//                             padding: const EdgeInsets.symmetric(vertical: 14),
//                             side: const BorderSide(color: Colors.red),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ],
//               ),
//
//             // START RIDE BUTTON (only when accepted - replaces Accept button)
//             if (_rideStatus == 'accepted')
//               Column(
//                 children: [
//                   Row(
//                     children: [
//                       Expanded(
//                         child: ElevatedButton(
//                           onPressed: _startRide,
//                           style: ElevatedButton.styleFrom(
//                             backgroundColor: Colors.orange,
//                             foregroundColor: Colors.white,
//                             padding: const EdgeInsets.symmetric(vertical: 14),
//                           ),
//                           child: const Text('Start Ride'),
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 8),
//                   // Navigate to Pickup (optional helper)
//                   TextButton.icon(
//                     onPressed: _openGoogleMaps,
//                     icon: const Icon(Icons.directions, size: 16),
//                     label: const Text('Need directions? Tap here'),
//                     style: TextButton.styleFrom(
//                       foregroundColor: Colors.blue,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   // Reminder text
//                   Container(
//                     padding: const EdgeInsets.all(10),
//                     decoration: BoxDecoration(
//                       color: Colors.blue.shade50,
//                       borderRadius: BorderRadius.circular(8),
//                     ),
//                     child: Row(
//                       children: [
//                         Icon(Icons.info_outline, size: 16, color: Colors.blue.shade700),
//                         const SizedBox(width: 8),
//                         Expanded(
//                           child: Text(
//                             'Make sure passenger is in your car before tapping Start Ride',
//                             style: TextStyle(color: Colors.blue.shade700, fontSize: 12),
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                   const SizedBox(height: 12),
//                   Row(
//                     children: [
//                       Expanded(
//                         child: OutlinedButton.icon(
//                           onPressed: _cancelRide,
//                           icon: const Icon(Icons.cancel),
//                           label: const Text('Cancel Ride'),
//                           style: OutlinedButton.styleFrom(
//                             foregroundColor: Colors.red,
//                             padding: const EdgeInsets.symmetric(vertical: 14),
//                             side: const BorderSide(color: Colors.red),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ],
//               ),
//
//             // COMPLETE RIDE BUTTON (only when started)
//             if (_rideStatus == 'started')
//               Column(
//                 children: [
//                   Row(
//                     children: [
//                       Expanded(
//                         child: ElevatedButton.icon(
//                           onPressed: _completeRide,
//                           icon: const Icon(Icons.flag),
//                           label: const Text('Complete Ride'),
//                           style: ElevatedButton.styleFrom(
//                             backgroundColor: Colors.green,
//                             foregroundColor: Colors.white,
//                             padding: const EdgeInsets.symmetric(vertical: 14),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ],
//               ),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
