import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';
import '../services/wallet_service.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../widgets/gradient_scaffold.dart';



// ========== after Later Ride Screen  =========================================================

class ScheduleRideScreen extends StatefulWidget {
  final AppUser user;
  final String pickupAddress;
  final String dropoffAddress;
  final LatLng pickupLatLng;
  final LatLng dropoffLatLng;
  final double estimatedPrice;

  const ScheduleRideScreen({
    super.key,
    required this.user,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickupLatLng,
    required this.dropoffLatLng,
    required this.estimatedPrice,
  });

  @override
  State<ScheduleRideScreen> createState() => _ScheduleRideScreenState();
}

class _ScheduleRideScreenState extends State<ScheduleRideScreen> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _paymentMethod = 'cash';
  // int _seatsNeeded = 1;
  double _walletBalance = 0;
  bool _isLoading = true;
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _loadWalletBalance();
  }

  Future<void> _loadWalletBalance() async {
    final balance = await WalletService.getBalance(widget.user.uid);
    setState(() {
      _walletBalance = balance;
      _isLoading = false;
    });
  }

  Future<void> _postRide() async {
    setState(() => _isPosting = true);

    try {
      final supabase = Supabase.instance.client;

      await supabase.from('future_rides').insert({
        'passenger_id': widget.user.uid,
        'pickup_address': widget.pickupAddress,
        'dropoff_address': widget.dropoffAddress,
        'pickup_lat': widget.pickupLatLng.latitude,
        'pickup_lng': widget.pickupLatLng.longitude,
        'dropoff_lat': widget.dropoffLatLng.latitude,
        'dropoff_lng': widget.dropoffLatLng.longitude,
        'scheduled_date': _selectedDate.toIso8601String(),
        'scheduled_time': '${_selectedTime.hour}:${_selectedTime.minute}:00',
        'price': widget.estimatedPrice,
        // 'seats_needed': _seatsNeeded,
        'payment_method': _paymentMethod,
        'status': 'open',
        'created_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ride scheduled!'), backgroundColor: Colors.green),
        );
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isPosting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Schedule Ride', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Trip Summary Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Trip Details',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('From: ${widget.pickupAddress}'),
                    Text('To: ${widget.dropoffAddress}'),
                    const Divider(),
                    Text(
                      'Price: ₦${widget.estimatedPrice.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Date & Time Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.calendar_today),
                      title: const Text('Date'),
                      subtitle: Text('${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (picked != null) {
                          setState(() => _selectedDate = picked);
                        }
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.access_time),
                      title: const Text('Time'),
                      subtitle: Text(_selectedTime.format(context)),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _selectedTime,
                        );
                        if (picked != null) {
                          setState(() => _selectedTime = picked);
                        }
                      },
                    ),
                    // const Divider(),
                    // ListTile(
                    //   leading: const Icon(Icons.people),
                    //   title: const Text('Seats Needed'),
                    //   trailing: Row(
                    //     mainAxisSize: MainAxisSize.min,
                    //     children: [
                    //       IconButton(
                    //         icon: const Icon(Icons.remove),
                    //         onPressed: () {
                    //           if (_seatsNeeded > 1) {
                    //             setState(() => _seatsNeeded--);
                    //           }
                    //         },
                    //       ),
                    //       Text('$_seatsNeeded', style: const TextStyle(fontSize: 18)),
                    //       IconButton(
                    //         icon: const Icon(Icons.add),
                    //         onPressed: () {
                    //           if (_seatsNeeded < 4) {
                    //             setState(() => _seatsNeeded++);
                    //           }
                    //         },
                    //       ),
                    //     ],
                    //   ),
                    // ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Payment Method Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('Payment Method', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    RadioListTile(
                      value: 'wallet',
                      groupValue: _paymentMethod,
                      onChanged: (value) => setState(() => _paymentMethod = value.toString()),
                      title: const Text('Wallet'),
                      subtitle: Text('Balance: ₦${_walletBalance.toStringAsFixed(0)}'),
                    ),
                    RadioListTile(
                      value: 'cash',
                      groupValue: _paymentMethod,
                      onChanged: (value) => setState(() => _paymentMethod = value.toString()),
                      title: const Text('Cash'),
                      subtitle: const Text('Pay driver directly'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Post Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isPosting ? null : _postRide,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isPosting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Post Ride', style: TextStyle(fontSize: 18,color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}