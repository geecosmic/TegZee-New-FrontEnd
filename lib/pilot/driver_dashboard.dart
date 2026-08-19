import 'package:ridefi/pilot/vehicle_screen.dart';
import 'package:ridefi/profile/wallet_screen.dart';
import '../auth/completed_trips_screen.dart';
import '../profile/my_cancelled_rides_screen.dart';
import 'package:geolocator/geolocator.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ride/available_future_rides_screen.dart';
import '../ride/ride_service.dart';
import '../referral/referral_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/wallet_service.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';
import 'bank_account_screen.dart';
import 'driver_active_ride_screen.dart';
import 'driver_scheduled_ride_screen.dart';



// ==================Driver Dashboard==================================

class DriverDashboard extends StatefulWidget {
  final AppUser user;
  const DriverDashboard({super.key, required this.user});

  @override
  State<DriverDashboard> createState() => _DriverDashboardState();
}

bool? _cachedIsOnline;

class _DriverDashboardState extends State<DriverDashboard> {
  int _offeredCount = 0;
  int _bookedCount = 0;
  int _cancelledCount = 0;
  bool _statsLoading = true;
  int _tripsCount = 0;
  bool _isOnline = false;
  bool _isToggling = false;
  String _carModel = '';
  String _carColor = '';
  String _licensePlate = '';

  static bool? _cachedIsOnline;

  // RealtimeChannel? _rideRequestsChannel;

  // Current active ride
  Map<String, dynamic>? _currentRide;
  bool _loadingCurrentRide = true;

  // Pending ride request
  Map<String, dynamic>? _pendingRequest;
  bool _loadingRequest = true;

  // All ride requests list
  List<Map<String, dynamic>> _allRequests = [];
  bool _loadingAllRequests = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _loadDriverStatus();
    _loadVehicleInfo();
    _loadCurrentRide();
    _loadPendingRequest();
    _listenForUpdates();
    _listenToDriverStatus();
    _listenToScheduledRides();
  }



  Future<void> _loadCurrentRide() async {
    setState(() => _loadingCurrentRide = true);
    final ride = await _getCurrentRide();
    print('📦 Current ride loaded: ${ride != null ? 'YES' : 'NO'}');
    setState(() {
      _currentRide = ride;
      _loadingCurrentRide = false;
    });
  }

  Future<Map<String, dynamic>?> _getCurrentRide() async {
    final supabase = Supabase.instance.client;

    final response = await supabase
        .from('active_rides')
        .select()
        .eq('driver_id', widget.user.uid)
        .inFilter('status', ['active', 'started'])
        // .inFilter('status', ['active', 'started', 'scheduled'])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (response == null) return null;

    final passenger = await supabase
        .from('profiles')
        .select('displayName, phone')
        .eq('uid', response['passenger_id'])
        .maybeSingle();

    return {
      ...response,
      'pickup_address': response['pickup_address'],
      'dropoff_address': response['dropoff_address'],
      'passenger_id': response['passenger_id'],
      'passenger': passenger ?? {'displayName': 'Passenger', 'phone': ''},
    };
  }


  void _listenToScheduledRides() {
    final supabase = Supabase.instance.client;

    supabase
        .channel('scheduled_rides_${widget.user.uid}')
        .onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'active_rides',
      callback: (payload) {
        final newRide = payload.newRecord;
        if (newRide['driver_id'] == widget.user.uid && newRide['status'] == 'scheduled') {
          setState(() {}); // Refresh the UI
        }
      },
    )
        .subscribe();
  }




  Future<void> _loadPendingRequest() async {
    setState(() => _loadingRequest = true);
    final request = await _getPendingRequest();
    setState(() {
      _pendingRequest = request;
      _loadingRequest = false;
    });
  }

  Future<Map<String, dynamic>?> _getPendingRequest() async {
    final supabase = Supabase.instance.client;

    final response = await supabase
        .from('ride_requests')
        .select('*')
        .eq('driver_id', widget.user.uid)
        .eq('status', 'confirmed')
        .order('created_at', ascending: false)
        .maybeSingle();

    if (response == null) return null;

    // Fetch passenger details
    final passenger = await supabase
        .from('profiles')
        .select('displayName, phone')
        .eq('uid', response['passenger_id'])
        .maybeSingle();

    return {
      ...response,
      'passenger': passenger ?? {'displayName': 'Unknown', 'phone': 'No phone'},
      'pickup_address': response['pickup_address'],
      'dropoff_address': response['dropoff_address'],
    };
  }

  Future<void> _loadAllRequests() async {
    setState(() => _loadingAllRequests = true);
    final supabase = Supabase.instance.client;

    final response = await supabase
        .from('ride_requests')
        .select('*')
        .eq('driver_id', widget.user.uid)
        .eq('status', 'confirmed')
        .order('created_at', ascending: false);

    List<Map<String, dynamic>> requests = [];
    for (var req in response) {
      final passenger = await supabase
          .from('profiles')
          .select('displayName, phone')
          .eq('uid', req['passenger_id'])
          .maybeSingle();
      requests.add({
        ...req,
        'passenger': passenger ?? {'displayName': 'Unknown', 'phone': 'No phone'},
      });
    }

    setState(() {
      _allRequests = requests;
      _loadingAllRequests = false;
    });
  }

  void _listenToDriverStatus() {
    final supabase = Supabase.instance.client;

    supabase
        .channel('driver_status_${widget.user.uid}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'profiles',
      callback: (payload) {
        if (payload.newRecord['uid'] == widget.user.uid) {
          final newStatus = payload.newRecord['is_online'] as bool? ?? false;
          print('🔔 Driver status changed to: $newStatus');
          setState(() {
            _isOnline = newStatus;
          });
        }
      },
    )
        .subscribe();
  }

  void _listenForUpdates() {
    final supabase = Supabase.instance.client;

    // Listen for new ride requests
    supabase
        .channel('driver_requests_${widget.user.uid}')
        .onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'ride_requests',
      callback: (payload) {
        print('🔔 New ride request detected');
        final newRequest = payload.newRecord;

        // Refresh regardless of driver_id first
        _loadPendingRequest();
        _loadAllRequests();

        // Then check if it's for this driver and show notification
        if (newRequest['driver_id'] == widget.user.uid && newRequest['status'] == 'confirmed') {
          _showNewRequestNotification();
        }
      },
    )
        .subscribe();

    // Listen for active ride status changes
    supabase
        .channel('driver_active_rides_${widget.user.uid}')
        .onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'active_rides',
      callback: (payload) {
        _loadCurrentRide();
      },
    )

        .subscribe();
  }

  void _showNewRequestNotification() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('New ride request received!'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  void _showAllRequestsDialog() async {
    await _loadAllRequests();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('All Ride Requests'),
        content: SizedBox(
          width: double.maxFinite,
          child: _loadingAllRequests
              ? const Center(child: CircularProgressIndicator())
              : _allRequests.isEmpty
              ? const Center(child: Text('No pending requests'))
              : ListView.builder(
            shrinkWrap: true,
            itemCount: _allRequests.length,
            itemBuilder: (context, index) {
              final req = _allRequests[index];
              final passenger = req['passenger'];
              return ListTile(
                leading: CircleAvatar(
                  child: Text(passenger['displayName']?[0]?.toUpperCase() ?? 'P'),
                ),
                title: Text(passenger['displayName'] ?? 'Passenger'),
                subtitle: Text('${req['pickup_address']} → ${req['dropoff_address']}'),
                trailing: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DriverActiveRideScreen(
                          user: widget.user,
                          rideRequest: req,
                          driverInfo: {},
                        ),
                      ),
                    ).then((_) {
                      _loadCurrentRide();
                      _loadPendingRequest();
                      _loadAllRequests();
                    });
                  },
                  child: const Text('View'),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // Add this at the top of _DriverDashboardState

  Future<void> _loadDriverStatus() async {
    // Use cached value instantly if available
    if (_cachedIsOnline != null) {
      setState(() {
        _isOnline = _cachedIsOnline!;
      });
      return;
    }

    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('profiles')
          .select('is_online')
          .eq('uid', widget.user.uid)
          .maybeSingle();

      if (mounted && response != null) {
        final online = response['is_online'] ?? false;
        _cachedIsOnline = online;
        setState(() {
          _isOnline = online;
        });
      }
    } catch (e) {
      print('Error loading driver status: $e');
    }
  }

  // Future<void> _loadDriverStatus() async {
  //   try {
  //     final supabase = Supabase.instance.client;
  //     final response = await supabase
  //         .from('profiles')
  //         .select('is_online')
  //         .eq('uid', widget.user.uid)
  //         .maybeSingle();
  //
  //     if (mounted && response != null) {
  //       setState(() {
  //         _isOnline = response['is_online'] ?? false;
  //       });
  //     }
  //   } catch (e) {
  //     print('Error loading driver status: $e');
  //   }
  // }

  Future<void> _loadVehicleInfo() async {
    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('profiles')
          .select('model, car_color, license_plate')
          .eq('uid', widget.user.uid)
          .maybeSingle();
      // .single();

      setState(() {
        _carModel = response?['model'] ?? '';
        _carColor = response?['car_color'] ?? '';
        _licensePlate = response?['license_plate'] ?? '';
      });
    } catch (e) {
      print('Error loading vehicle info: $e');
    }
  }

  Future<void> _toggleOnline(bool value) async {
    setState(() {
      _isToggling = true;
    });

    try {
      final supabase = Supabase.instance.client;

      if (value) {
        try {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );

          await supabase.from('profiles').update({
            'is_online': true,
            'current_latitude': position.latitude,
            'current_longitude': position.longitude,
            'last_location_update': DateTime.now().toIso8601String(),
          }).eq('uid', widget.user.uid);

        } catch (locError) {
          print('Location error: $locError');
          await supabase.from('profiles').update({
            'is_online': true,
          }).eq('uid', widget.user.uid);
        }

        setState(() {
          _isOnline = true;
          // Inside _toggleOnline, after successful update, add:
          _cachedIsOnline = value;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are now ONLINE. Ride requests will appear here.'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        await supabase.from('profiles').update({
          'is_online': false,
          'current_latitude': null,
          'current_longitude': null,
        }).eq('uid', widget.user.uid);

        setState(() {
          _isOnline = false;
          _cachedIsOnline = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are now OFFLINE.'),
            backgroundColor: Colors.grey,
          ),
        );
      }
    } catch (e) {
      print('Error toggling driver status: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isToggling = false;
        });
      }
    }
  }

  Future<void> _loadStats() async {
    try {
      final allOffers = await RideService.getMyOfferedRides(widget.user.uid);
      final completed = allOffers.where((r) => r.status == 'completed').toList();
      final active = allOffers.where((r) => r.status == 'active').toList();
      final booked = await RideService.getMyBookedRides(widget.user.uid);
      final cancelled = await RideService.getMyCancelledRides(widget.user.uid);

      if (mounted) {
        setState(() {
          _tripsCount = completed.length;
          _offeredCount = active.length;
          _bookedCount = booked.length;
          _cancelledCount = cancelled.length;
          _statsLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading ride stats: $e");
      if (mounted) setState(() => _statsLoading = false);
    }
  }

  Future<void> _copyReferralCode() async {
    await Clipboard.setData(ClipboardData(text: widget.user.referralCode));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Referral code copied!')),
      );
    }
  }



  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      // appBar: AppBar(
      //   // title: const Text('', style: TextStyle(color: Colors.white)),
      //   // backgroundColor: Color(0xFF16213E),
      //   // automaticallyImplyLeading: false,
      //
      // ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.backgroundGradient,
        ),
        child: RefreshIndicator(
          onRefresh: () async {
            await _loadCurrentRide();
            await _loadPendingRequest();
            await _loadAllRequests();
          },
          child: Padding(
            // padding: const EdgeInsets.only(top: 23.0),
            padding: EdgeInsets.only(
              top: 23.0, // Your top spacing
              bottom: MediaQuery.of(context).padding.bottom + 10.0, // 👈 Pushes content up above the bar
            ),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Current Active Ride (if any) - stays until completed
                  _buildCurrentRideCard(),
                  const SizedBox(height: 16),

                  _buildScheduledRidesSection(),
                  const SizedBox(height: 16),

                  // Pending Ride Request (most recent)
                  _buildRideRequestCard(),
                  const SizedBox(height: 16),

                  // wallet Balance ====================
                  // Wallet Balance Card
                  Card(
                    color: Colors.purple.shade800,
                    margin: const EdgeInsets.only(bottom: 16),
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => WalletScreen(user: widget.user),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(Icons.account_balance_wallet, size: 32, color: Colors.green),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Wallet Balance',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                  FutureBuilder<double>(
                                    future: WalletService.getBalance(widget.user.uid),
                                    builder: (context, snapshot) {
                                      final balance = snapshot.data ?? 0;
                                      return Text(
                                        '₦${balance.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // View All Requests Button
                  _buildViewAllRequestsButton(),
                  const SizedBox(height: 16),


                  _buildDriverStatusCard(),
                  const SizedBox(height: 16),
                  _buildVehicleInfoButton(),
                  const SizedBox(height: 16),

                  // ✅ Add Future Rides Button
                  ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AvailableFutureRidesScreen(user: widget.user),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('View Future Rides',style: TextStyle(color: Colors.white),
                      )
                  ),
                  const SizedBox(height: 30),
                  _buildHeader(),
                  // const SizedBox(height: 30),
                  // _buildReferralCard(),
                  const SizedBox(height: 18),


                  Card(
                    color: AppTheme.cardBorder,
                    child: ListTile(
                      leading: const Icon(Icons.account_balance, color: Colors.white),
                      title: const Text('Add Bank Accounts', style: TextStyle(color: Colors.white)),
                      trailing: const Icon(Icons.chevron_right, color: Colors.white),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BankAccountScreen(user: widget.user),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildStatsSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScheduledRidesSection() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getScheduledRides(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }

        final rides = snapshot.data!;


        return Padding(
          // padding: const EdgeInsets.all(8.0),
          padding: const EdgeInsets.fromLTRB(16, 56, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            // spacing: 4,
            children: [
              const Text(
                'Scheduled Rides',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              ...rides.map((ride) => Card(
                // color: Colors.blue.shade50,
                color: AppTheme.cardBg,
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 16, color: Colors.blue),
                          const SizedBox(width: 8),
                          Text(
                            '${ride['scheduled_date']}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('To: ${ride['pickup_address']} → ${ride['dropoff_address']}'),
                      const SizedBox(height: 8),
                      Text('Passenger: ${ride['passenger_name']}'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => DriverScheduledRideScreen(
                                user: widget.user,
                                rideRequest: ride,
                              ),
                            ),
                          ).then((_) {
                            setState(() {}); // Refresh the section
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                        ),
                        child: const Text('View Details'),
                      ),
                    ],
                  ),
                ),
              )),
            ],
          ),
        );


      },
    );
  }

  Future<List<Map<String, dynamic>>> _getScheduledRides() async {
    final supabase = Supabase.instance.client;

    // Get scheduled rides first
    final response = await supabase
        .from('active_rides')
        .select()
        .eq('driver_id', widget.user.uid)
        .eq('status', 'scheduled')
        .order('scheduled_date', ascending: true);

    // Fetch passenger names separately
    List<Map<String, dynamic>> ridesWithPassenger = [];
    for (var ride in response) {
      final passenger = await supabase
          .from('profiles')
          .select('displayName')
          .eq('uid', ride['passenger_id'])
          .maybeSingle();

      ridesWithPassenger.add({
        ...ride,
        'passenger_name': passenger?['displayName'] ?? 'Passenger',
      });
    }

    return ridesWithPassenger;
  }

  Widget _buildCurrentRideCard() {
    if (_loadingCurrentRide) {
      return const SizedBox.shrink();
    }

    if (_currentRide == null) {
      return const SizedBox.shrink();
    }

    final passenger = _currentRide!['passenger'];

    return Card(
      // color: Colors.green.shade50,

      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        // padding: const EdgeInsets.all(16),
        padding: const EdgeInsets.only(top: 76, left: 16, right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.car_rental, color: Colors.green),
                const SizedBox(width: 8),
                const Text(
                  'CURRENT RIDE',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_currentRide!['pickup_address']} → ${_currentRide!['dropoff_address']}',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Passenger: ${passenger?['displayName'] ?? 'Unknown'}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DriverActiveRideScreen(
                        user: widget.user,
                        rideRequest: _currentRide!,
                        driverInfo: {},
                      ),
                    ),
                  ).then((_) {
                    _loadCurrentRide();
                    _loadPendingRequest();
                  });
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text('CONTINUE RIDE'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRideRequestCard() {
    if (_loadingRequest) {
      return const SizedBox.shrink();
    }

    if (_pendingRequest == null) {
      return const SizedBox.shrink();
    }

    final passenger = _pendingRequest!['passenger'];

    return Card(
      color: Colors.orange.shade50,
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications_active, color: Colors.orange),
                const SizedBox(width: 8),
                const Text(
                  'NEW RIDE REQUEST',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'To: ${_pendingRequest!['pickup_address']} → ${_pendingRequest!['dropoff_address']}',
              style: const TextStyle(fontSize: 14, color: Colors.black),
            ),
            const SizedBox(height: 8),
            Text(
              'Passenger: ${passenger?['displayName'] ?? 'Unknown'}',
              style: const TextStyle(fontSize: 13, color: Colors.black),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DriverActiveRideScreen(
                        user: widget.user,
                        rideRequest: _pendingRequest!,
                        driverInfo: {},
                      ),
                    ),
                  ).then((_) {
                    _loadCurrentRide();
                    _loadPendingRequest();
                  });
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text('VIEW REQUEST'),

            ),


            ),

          ],
        ),
      ),
    );
  }

  Widget _buildViewAllRequestsButton() {
    return TextButton.icon(
      onPressed: _showAllRequestsDialog,
      icon: const Icon(Icons.list_alt, size: 18),
      label: const Text('View all ride requests'),
      style: TextButton.styleFrom(foregroundColor: Colors.purple),
    );
  }

  Widget _buildDriverStatusCard() {
    return Card(
      color: Color(0xFF6A1B9A).withOpacity(0.2),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      _isOnline ? Icons.circle : Icons.circle_outlined,
                      color: _isOnline ? Colors.green : Colors.grey,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _isOnline ? 'ON DUTY' : 'OFF DUTY',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _isOnline ? Colors.green : Colors.grey,
                      ),
                    ),
                  ],
                ),
                _isToggling
                    ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : Switch(
                  value: _isOnline,
                  onChanged: _toggleOnline,
                  activeColor: Colors.green,
                  activeTrackColor: Colors.green.shade200,
                  inactiveThumbColor: Colors.grey,
                  inactiveTrackColor: Colors.grey.shade300,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _isOnline
                  ? 'You are visible to passengers. Ride requests will appear here.'
                  : 'Go online to receive ride requests from passengers.',
              style: const TextStyle(color: Colors.grey, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleInfoButton() {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.directions_car, color: Colors.deepPurple),
        title: const Text('Vehicle Information'),
        subtitle: Text(_carModel.isEmpty ? 'Not added yet' : '$_carColor $_carModel'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VehicleScreen(user: widget.user),
            ),
          );
          if (result == true) {
            _loadVehicleInfo();
          }
        },
      ),



    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: Colors.deepPurple.shade100,
          child: Text(
            widget.user.displayName[0].toUpperCase(),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        Text(widget.user.displayName,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Text(widget.user.email, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 4),
        Text(widget.user.phone, style: const TextStyle(color: Colors.grey)),
      ],
    );
  }



  Widget _buildStatsSection() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildStatCard(
              label: 'Referrals',
              value: widget.user.totalReferrals.toString(),
              icon: Icons.people,
            ),
            _buildStatCard(
              label: 'Rewards',
              value: '₦${widget.user.rewardsEarned.toInt()}',
              icon: Icons.monetization_on,
            ),
            // _buildStatCard(
            //   label: 'Trips',
            //   value: _tripsCount.toString(),
            //   icon: Icons.flag,
            // ),
            _buildInteractiveStatCard(
              label: 'Trips',
              value: _tripsCount.toString(),
              icon: Icons.flag,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CompletedTripsScreen(user: widget.user),
                  ),
                );
              },
              isLoading: _statsLoading,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [


            _buildInteractiveStatCard(
              label: 'Cancelled',
              value: _cancelledCount.toString(),
              icon: Icons.cancel,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MyCancelledRidesScreen(user: widget.user),
                  ),
                );
              },
              isLoading: _statsLoading,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Flexible(
      flex: 1,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: Colors.deepPurple, size: 32),
              const SizedBox(height: 8),
              Text(value,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              Text(label, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInteractiveStatCard({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    required bool isLoading,
  }) {
    return Flexible(
      flex: 1,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Card(
          // color: Colors.deepPurple.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(icon, color: Colors.deepPurple, size: 32),
                const SizedBox(height: 8),
                isLoading
                    ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(label, style: const TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}