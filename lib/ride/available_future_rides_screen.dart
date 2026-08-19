import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';
import '../widgets/gradient_scaffold.dart';

class AvailableFutureRidesScreen extends StatefulWidget {
  final AppUser user;
  const AvailableFutureRidesScreen({super.key, required this.user});

  @override
  State<AvailableFutureRidesScreen> createState() => _AvailableFutureRidesScreenState();
}

class _AvailableFutureRidesScreenState extends State<AvailableFutureRidesScreen> {
  List<Map<String, dynamic>> _rides = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadFutureRides();
  }

  Future<void> _loadFutureRides() async {
    setState(() => _loading = true);

    try {
      final supabase = Supabase.instance.client;

      // First, get all open future rides
      final response = await supabase
          .from('future_rides')
          .select()
          .eq('status', 'open')
          .order('scheduled_date', ascending: true);

      // Then fetch passenger names separately (no join)
      List<Map<String, dynamic>> ridesWithPassenger = [];
      for (var ride in response) {
        final passenger = await supabase
            .from('profiles')
            .select('displayName, phone')
            .eq('uid', ride['passenger_id'])
            .maybeSingle();

        ridesWithPassenger.add({
          ...ride,
          'passenger': passenger ?? {'displayName': 'Unknown', 'phone': 'No phone'},
        });
      }

      setState(() {
        _rides = ridesWithPassenger;
        _loading = false;
      });
    } catch (e) {
      print('Error loading future rides: $e');
      setState(() => _loading = false);
    }
  }

  Future<void> _acceptRide(Map<String, dynamic> ride) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Accept Ride'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to accept this ride?'),
            const SizedBox(height: 8),
            Text('From: ${ride['pickup_address']}'),
            Text('To: ${ride['dropoff_address']}'),
            Text('Passenger: ${ride['passenger']['displayName']}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Accept', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final supabase = Supabase.instance.client;

      // 1. Update future_rides status
      await supabase
          .from('future_rides')
          .update({
        'status': 'accepted',
        'driver_id': widget.user.uid,
      })
          .eq('id', ride['id']);

      // 2. Create active ride record
      await supabase.from('active_rides').insert({
        // 'ride_request_id': 'scheduled_${ride['id']}',
        'driver_id': widget.user.uid,
        'passenger_id': ride['passenger_id'],
        'pickup_address': ride['pickup_address'],
        'dropoff_address': ride['dropoff_address'],
        'pickup_lat': ride['pickup_lat'],
        'pickup_lng': ride['pickup_lng'],
        'dropoff_lat': ride['dropoff_lat'],
        'dropoff_lng': ride['dropoff_lng'],
        'status': 'scheduled',
        'scheduled_date': ride['scheduled_date'],
        'created_at': DateTime.now().toIso8601String(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride accepted!'), backgroundColor: Colors.green),
      );

      _loadFutureRides();

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // Future<void> _acceptRide(Map<String, dynamic> ride) async {
  //   final confirmed = await showDialog<bool>(
  //     context: context,
  //     builder: (context) => AlertDialog(
  //       title: const Text('Accept Ride'),
  //       content: Column(
  //         mainAxisSize: MainAxisSize.min,
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           const Text('Are you sure you want to accept this ride?'),
  //           const SizedBox(height: 8),
  //           Text('From: ${ride['pickup_address']}'),
  //           Text('To: ${ride['dropoff_address']}'),
  //           Text('Passenger: ${ride['passenger']['displayName']}'),
  //         ],
  //       ),
  //       actions: [
  //         TextButton(
  //           onPressed: () => Navigator.pop(context, false),
  //           child: const Text('Cancel'),
  //         ),
  //         TextButton(
  //           onPressed: () => Navigator.pop(context, true),
  //           child: const Text('Accept', style: TextStyle(color: Colors.green)),
  //         ),
  //       ],
  //     ),
  //   );
  //
  //   if (confirmed != true) return;
  //
  //   try {
  //     final supabase = Supabase.instance.client;
  //
  //     await supabase
  //         .from('future_rides')
  //         .update({
  //       'status': 'accepted',
  //       'driver_id': widget.user.uid,
  //     })
  //         .eq('id', ride['id']);
  //
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(content: Text('Ride accepted!'), backgroundColor: Colors.green),
  //     );
  //
  //     _loadFutureRides();
  //
  //   } catch (e) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
  //     );
  //   }
  // }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Available Future Rides', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rides.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No future rides available'),
            Text('Check back later for passenger requests'),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: _loadFutureRides,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _rides.length,
          itemBuilder: (context, index) {
            final ride = _rides[index];
            final passenger = ride['passenger'];
            final date = DateTime.parse(ride['scheduled_date']);
            final time = ride['scheduled_time'].toString().substring(0, 5);

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.deepPurple.shade100,
                          child: Text(
                            passenger['displayName']?[0]?.toUpperCase() ?? 'P',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                passenger['displayName'] ?? 'Passenger',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                passenger['phone'] ?? 'No phone',
                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '₦${ride['price'].toInt()}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 16, color: Colors.blue),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ride['pickup_address'])),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.flag, size: 16, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ride['dropoff_address'])),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
                        const SizedBox(width: 8),
                        Text('${date.day}/${date.month}/${date.year} at $time'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.people, size: 14, color: Colors.grey),
                        const SizedBox(width: 8),
                        // Text('${ride['seats_needed']} seat(s) needed'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _acceptRide(ride),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                        ),
                        child: const Text('Accept Ride'),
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