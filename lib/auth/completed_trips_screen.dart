import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';

class CompletedTripsScreen extends StatefulWidget {
  final AppUser user;
  const CompletedTripsScreen({super.key, required this.user});

  @override
  State<CompletedTripsScreen> createState() => _CompletedTripsScreenState();
}

class _CompletedTripsScreenState extends State<CompletedTripsScreen> {
  List<Map<String, dynamic>> _rides = [];
  bool _loading = true;
  static List<Map<String, dynamic>>? _cachedRides;

  @override
  void initState() {
    super.initState();
    _loadCompletedTrips();
  }

  Future<void> _loadCompletedTrips({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedRides != null) {
      setState(() {
        _rides = _cachedRides!;
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);

    try {
      final supabase = Supabase.instance.client;

      final allRidesData = await supabase
          .from('active_rides')
          .select()
          .or('driver_id.eq.${widget.user.uid},passenger_id.eq.${widget.user.uid}')
          .eq('status', 'completed')
          .order('completed_at', ascending: false);

      List<Map<String, dynamic>> processedRides = [];

      final Set<String> otherUserIds = {};
      for (var ride in allRidesData) {
        final bool isDriver = ride['driver_id'] == widget.user.uid;
        final String otherId = isDriver ? ride['passenger_id'] : ride['driver_id'];
        otherUserIds.add(otherId);
      }

      Map<String, String> nameMap = {};
      if (otherUserIds.isNotEmpty) {
        final profiles = await supabase
            .from('profiles')
            .select('uid, displayName')
            .inFilter('uid', otherUserIds.toList());

        for (var p in profiles) {
          nameMap[p['uid']] = p['displayName'] ?? 'Unknown';
        }
      }

      for (var ride in allRidesData) {
        final bool isDriver = ride['driver_id'] == widget.user.uid;
        final String otherId = isDriver ? ride['passenger_id'] : ride['driver_id'];
        final String otherName = nameMap[otherId] ?? 'Unknown User';

        processedRides.add({
          'id': ride['id'],
          'type': isDriver ? 'driver' : 'passenger',
          'pickup': ride['pickup_address'],
          'dropoff': ride['dropoff_address'],
          'date': DateTime.parse(ride['completed_at']),
          'otherName': otherName,
        });
      }

      _cachedRides = processedRides;

      setState(() {
        _rides = processedRides;
        _loading = false;
      });
    } catch (e) {
      print('Error loading completed trips: $e');
      setState(() => _loading = false);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} • ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Completed Trips', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.deepPurple,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rides.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No completed trips yet'),
            Text('Your completed rides will appear here'),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: () => _loadCompletedTrips(forceRefresh: true),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _rides.length,
          itemBuilder: (context, index) {
            final ride = _rides[index];
            final isDriver = ride['type'] == 'driver';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isDriver ? Icons.drive_eta : Icons.person,
                          color: isDriver ? Colors.green : Colors.blue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isDriver ? 'You drove' : 'You rode',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDriver ? Colors.green : Colors.blue,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _formatDate(ride['date']),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 16, color: Colors.blue),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ride['pickup'])),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.flag, size: 16, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ride['dropoff'])),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),
                    Text(
                      isDriver
                          ? 'Passenger: ${ride['otherName']}'
                          : 'Driver: ${ride['otherName']}',
                      style: const TextStyle(color: Colors.grey),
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