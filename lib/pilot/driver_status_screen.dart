import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../referral/referral_screen.dart';

class DriverStatusScreen extends StatefulWidget {
  final AppUser user;
  const DriverStatusScreen({super.key, required this.user});

  @override
  State<DriverStatusScreen> createState() => _DriverStatusScreenState();
}

class _DriverStatusScreenState extends State<DriverStatusScreen> {
  bool _isOnline = false;
  bool _isLoading = true;
  Position? _currentPosition;

  @override
  void initState() {
    super.initState();
    _loadDriverStatus();
    _startLocationUpdates();
  }

  Future<void> _loadDriverStatus() async {
    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('profiles')
          .select('is_online')
          .eq('uid', widget.user.uid)
          .single();

      setState(() {
        _isOnline = response['is_online'] ?? false;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _startLocationUpdates() {
    // Update location every 5 seconds when online
    Future.delayed(Duration.zero, () async {
      while (mounted && _isOnline) {
        await _updateLocation();
        await Future.delayed(const Duration(seconds: 5));
      }
    });
  }

  Future<void> _updateLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition();
      _currentPosition = position;

      final supabase = Supabase.instance.client;
      await supabase.from('profiles').update({
        'current_latitude': position.latitude,
        'current_longitude': position.longitude,
        'last_location_update': DateTime.now().toIso8601String(),
      }).eq('uid', widget.user.uid);

    } catch (e) {
      print('Location update error: $e');
    }
  }

  Future<void> _toggleOnline(bool value) async {
    setState(() => _isOnline = value);

    final supabase = Supabase.instance.client;

    if (value) {
      // Turn on - start location updates
      await _updateLocation();
      await supabase
          .from('profiles')
          .update({'is_online': true})
          .eq('uid', widget.user.uid);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You are now ONLINE. Ride requests will appear here.')),
      );
    } else {
      // Turn off
      await supabase
          .from('profiles')
          .update({'is_online': false})
          .eq('uid', widget.user.uid);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You are now OFFLINE.')),
      );
    }

    // Restart location updates based on new state
    if (value) {
      _startLocationUpdates();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Mode', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.deepPurple,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      _isOnline ? Icons.circle : Icons.circle_outlined,
                      size: 80,
                      color: _isOnline ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isOnline ? 'ONLINE' : 'OFFLINE',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _isOnline ? Colors.green : Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isOnline
                          ? 'You are visible to nearby passengers'
                          : 'Go online to receive ride requests',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 32),
                    Switch(
                      value: _isOnline,
                      onChanged: _toggleOnline,
                      activeColor: Colors.green,
                      activeTrackColor: Colors.green.shade200,
                      inactiveThumbColor: Colors.grey,
                      inactiveTrackColor: Colors.grey.shade300,
                    ),
                  ],
                ),
              ),
            ),
            if (_isOnline)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Text(
                  'Waiting for ride requests...\nRide requests will appear here',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }
}