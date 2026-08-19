import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart'; // keep if needed
import '../widgets/gradient_scaffold.dart';
import '../widgets/rating_dialog.dart';

class RideHistoryScreen extends StatefulWidget {
  final AppUser user;
  const RideHistoryScreen({super.key, required this.user});

  @override
  State<RideHistoryScreen> createState() => _RideHistoryScreenState();
}

class _RideHistoryScreenState extends State<RideHistoryScreen> {
  List<Map<String, dynamic>> _rides = [];
  bool _loading = true;

  // Simple in-memory cache (lasts while the screen is open)
  // You can later replace this with your CacheService.dart
  static List<Map<String, dynamic>>? _cachedRides;

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
  }

  Future<void> _loadRideHistory({bool forceRefresh = false}) async {
    // Use cache if available and not forcing refresh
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

      // === ONE QUERY FOR ALL RIDES (driver OR passenger) ===
      final allRidesData = await supabase
          .from('active_rides')
          .select()
          .or('driver_id.eq.${widget.user.uid},passenger_id.eq.${widget.user.uid}')
          .eq('status', 'completed')
          .order('completed_at', ascending: false);

      List<Map<String, dynamic>> processedRides = [];

      // Collect all other user IDs for bulk fetch
      final Set<String> otherUserIds = {};
      for (var ride in allRidesData) {
        final bool isDriver = ride['driver_id'] == widget.user.uid;
        final String otherId = isDriver ? ride['passenger_id'] : ride['driver_id'];
        otherUserIds.add(otherId);
      }

      // === ONE BULK QUERY FOR ALL NAMES ===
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

      // Build final ride list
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
          'otherId': otherId,
          'rated': isDriver
              ? (ride['driver_rated'] ?? false)
              : (ride['passenger_rated'] ?? false),
        });
      }

      // Cache it
      _cachedRides = processedRides;

      setState(() {
        _rides = processedRides;
        _loading = false;
      });
    } catch (e) {
      print('Error loading ride history: $e');
      setState(() => _loading = false);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} • ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<int> _getUserRatingForRide(String rideId, String userId) async {
    final supabase = Supabase.instance.client;

    final response = await supabase
        .from('ratings')
        .select('rating')
        .eq('ride_id', rideId)
        .eq('from_user_id', userId)
        .maybeSingle();

    return response != null ? (response['rating'] as int) : 0;
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Ride History', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: _loading
          ? Center(
        child: SizedBox(
          height: 210,
          width: 260,
          child: Lottie.asset('assets/animations/animation.json'),
        ),
      )
      // body: _loading
      //     ? const Center(child: CircularProgressIndicator())
          : _rides.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No ride history yet'),
            Text('Your completed rides will appear here'),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: () => _loadRideHistory(forceRefresh: true),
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
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.location_on,
                            size: 16, color: Colors.blue),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ride['pickup'])),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.flag,
                            size: 16, color: Colors.red),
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

                    if (!ride['rated'])
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => RatingDialog(
                                rideId: ride['id'],
                                fromUserId: widget.user.uid,
                                toUserId: ride['otherId'],
                                toUserName: ride['otherName'],
                              ),
                            ).then((rated) {
                              if (rated == true) {
                                _loadRideHistory(forceRefresh: true);
                              }
                            });
                          },
                          icon: const Icon(Icons.star, size: 18),
                          label: const Text('Rate this ride'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber,
                            foregroundColor: Colors.black,
                          ),
                        ),
                      ),

                    if (ride['rated'])
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: FutureBuilder<int>(
                          future: _getUserRatingForRide(
                            ride['id'],
                            widget.user.uid,
                          ),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.amber,
                                ),
                              );
                            }

                            final rating = snapshot.data ?? 0;
                            if (rating == 0) {
                              return const SizedBox.shrink(); // Changed: show nothing
                            }

                            return Row(
                              children: List.generate(
                                5,
                                    (index) => Icon(
                                  index < rating ? Icons.star : Icons.star_border,
                                  size: 16,
                                  color: Colors.amber,
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    // if (ride['rated'])
                    //   Padding(
                    //     padding: const EdgeInsets.only(top: 8),
                    //     child: FutureBuilder<int>(
                    //       future: _getUserRatingForRide(
                    //         ride['id'],
                    //         widget.user.uid,
                    //       ),
                    //       builder: (context, snapshot) {
                    //         if (snapshot.connectionState ==
                    //             ConnectionState.waiting) {
                    //           return const SizedBox(
                    //             width: 20,
                    //             height: 20,
                    //             child: CircularProgressIndicator(
                    //               strokeWidth: 2,
                    //               color: Colors.amber,
                    //             ),
                    //           );
                    //         }
                    //
                    //         final rating = snapshot.data ?? 0;
                    //         if (rating == 0) {
                    //           return const Text(
                    //             'Rating submitted',
                    //             style: TextStyle(color: Colors.grey),
                    //           );
                    //         }
                    //
                    //         return Row(
                    //           children: [
                    //             Row(
                    //               children: List.generate(
                    //                 5,
                    //                     (index) => Icon(
                    //                   index < rating
                    //                       ? Icons.star
                    //                       : Icons.star_border,
                    //                   size: 16,
                    //                   color: Colors.amber,
                    //                 ),
                    //               ),
                    //             ),
                    //             const SizedBox(width: 8),
                    //             Text(
                    //               'You rated this ride $rating stars',
                    //               style:
                    //               const TextStyle(color: Colors.grey),
                    //             ),
                    //           ],
                    //         );
                    //       },
                    //     ),
                    //   ),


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