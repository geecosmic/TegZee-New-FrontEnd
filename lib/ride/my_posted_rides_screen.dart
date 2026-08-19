import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';
import '../widgets/gradient_scaffold.dart';

class MyPostedRidesScreen extends StatefulWidget {
  final AppUser user;
  const MyPostedRidesScreen({super.key, required this.user});

  @override
  State<MyPostedRidesScreen> createState() => _MyPostedRidesScreenState();
}

class _MyPostedRidesScreenState extends State<MyPostedRidesScreen> {
  List<Map<String, dynamic>> _rides = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMyPostedRides();
  }

  Future<void> _loadMyPostedRides() async {
    setState(() => _loading = true);

    try {
      final supabase = Supabase.instance.client;

      final response = await supabase
          .from('future_rides')
          .select()
          .eq('passenger_id', widget.user.uid)
          .order('scheduled_date', ascending: true);

      // Fetch driver names separately
      List<Map<String, dynamic>> ridesWithDriver = [];
      for (var ride in response) {
        Map<String, dynamic> rideData = Map.from(ride);
        if (ride['driver_id'] != null) {
          final driver = await supabase
              .from('profiles')
              .select('displayName, phone')
              .eq('uid', ride['driver_id'])
              .maybeSingle();
          rideData['driver'] = driver;
        }
        ridesWithDriver.add(rideData);
      }

      setState(() {
        _rides = ridesWithDriver;
        _loading = false;
      });
    } catch (e) {
      print('Error loading posted rides: $e');
      setState(() => _loading = false);
    }
  }
  Future<void> _cancelRide(String rideId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ride'),
        content: const Text('Are you sure you want to cancel this ride request?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () async {
              final supabase = Supabase.instance.client;
              await supabase
                  .from('future_rides')
                  .update({'status': 'cancelled'})
                  .eq('id', rideId);
              Navigator.pop(context, true);
            },
            child: const Text('Yes', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _loadMyPostedRides();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride cancelled'), backgroundColor: Colors.orange),
      );
    }
  }

  String getStatusText(String status) {
    switch (status) {
      case 'open': return 'Waiting for driver';
      case 'accepted': return 'Driver accepted';
      case 'completed': return 'Completed';
      case 'cancelled': return 'Cancelled';
      default: return status;
    }
  }

  Color getStatusColor(String status) {
    switch (status) {
      case 'open': return Colors.orange;
      case 'accepted': return Colors.green;
      case 'completed': return Colors.blue;
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('My Posted Rides', style: TextStyle(color: Colors.white)),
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
            Text('No posted rides yet'),
            Text('Tap "Later" on home to schedule a ride'),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: _loadMyPostedRides,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _rides.length,
          itemBuilder: (context, index) {
            final ride = _rides[index];
            final driver = ride['driver'];
            final date = DateTime.parse(ride['scheduled_date']);
            final time = ride['scheduled_time'].toString().substring(0, 5);
            final status = ride['status'];

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: getStatusColor(status).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            getStatusText(status),
                            style: TextStyle(color: getStatusColor(status), fontSize: 12),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '₦${ride['price'].toInt()}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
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
                    if (driver != null && status == 'accepted') ...[
                      const SizedBox(height: 8),
                      const Divider(),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.deepPurple.shade100,
                            child: Text(driver['displayName']?[0]?.toUpperCase() ?? 'D'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(driver['displayName'] ?? 'Driver'),
                                Text(driver['phone'] ?? 'No phone', style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (status == 'open')
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => _cancelRide(ride['id']),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                            child: const Text('Cancel Request'),
                          ),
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