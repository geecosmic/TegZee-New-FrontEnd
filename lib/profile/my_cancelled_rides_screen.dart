import 'package:flutter/material.dart';
import '../auth/auth_service.dart';
import '../models/ride.dart';
import '../referral/referral_screen.dart';
import '../ride/ride_service.dart';

class MyCancelledRidesScreen extends StatefulWidget {
  final AppUser user;
  const MyCancelledRidesScreen({super.key, required this.user});

  @override
  State<MyCancelledRidesScreen> createState() => _MyCancelledRidesScreenState();
}

class _MyCancelledRidesScreenState extends State<MyCancelledRidesScreen> {
  List<Ride> _rides = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRides();
  }

  Future<void> _loadRides() async {
    try {
      final rides = await RideService.getMyCancelledRides(widget.user.uid);
      if (mounted) {
        setState(() {
          _rides = rides;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading cancelled rides: $e");
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Cancelled Rides'),
        backgroundColor: Colors.deepPurple,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rides.isEmpty
          ? const Center(child: Text('You have no cancelled rides'))
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _rides.length,
        itemBuilder: (context, index) {
          final ride = _rides[index];
          return Card(
            color: Colors.red.shade50,
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading:
              const Icon(Icons.cancel, color: Colors.redAccent),
              title: Text('${ride.pickup} → ${ride.dropoff}'),
              subtitle:
              Text('₦${ride.price.toInt()} • ${ride.seatsAvailable} seats'),
              trailing: Text(
                '${ride.departureTime.hour}:${ride.departureTime.minute.toString().padLeft(2, '0')}',
              ),
            ),
          );
        },
      ),
    );
  }
}
