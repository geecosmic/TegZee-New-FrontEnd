// ride_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/ride.dart';
import '../widgets/gradient_scaffold.dart';
import 'ride_service.dart';

class RideDetailScreen extends StatefulWidget {
  final Ride ride;
  const RideDetailScreen({super.key, required this.ride});

  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  bool _isMatching = false;
  bool _isBooked = false;

  Future<void> _matchAndBook() async {
    setState(() => _isMatching = true);

    // Simulate real driver matching
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // final success = await RideService.bookRide(widget.ride.id);
    // final success = await RideService.bookRide(widget.ride.id, selectedPaymentMethod);
    final success = await RideService.bookRide(widget.ride.id, 'wallet');

    if (!mounted) return;

    setState(() => _isMatching = false);

    if (success) {
      setState(() => _isBooked = true);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 Ride confirmed!'),
          backgroundColor: Colors.green,
        ),
      );

      // Auto close and refresh list
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Navigator.pop(context, true);
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ No seats left'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;
    final totalPrice = ride.price;

    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Ride Details'),
        // backgroundColor: Colors.deepPurple,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Route
            Card(
              child: ListTile(
                leading: const Icon(Icons.route, color: Colors.deepPurple, size: 40),
                title: Text('${ride.pickup} → ${ride.dropoff}'),
                subtitle: Text(DateFormat('dd MMM, hh:mm a').format(ride.departureTime)),
              ),
            ),

            const SizedBox(height: 20),

            // Driver Info
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(ride.driverName),
              subtitle: const Text('⭐ 4.9 • 127 trips'),
              trailing: Text('₦${ride.price.toInt()}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            ),

            const Divider(),

            // Price Breakdown
            const Text('Price Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Base fare'), Text('₦${(totalPrice * 0.8).toInt()}')]),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Service fee'), Text('₦${(totalPrice * 0.2).toInt()}')]),
            const Divider(),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('₦${totalPrice.toInt()}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            ]),

            const SizedBox(height: 30),

            // Booking Button
            SizedBox(
              width: double.infinity,
              height: 65,
              child: ElevatedButton(
                onPressed: _isMatching || _isBooked ? null : _matchAndBook,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _isMatching
                    ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white)),
                    SizedBox(width: 12),
                    Text('Finding best driver...', style: TextStyle(fontSize: 18)),
                  ],
                )
                    : _isBooked
                    ? const Text('✅ Ride Booked!', style: TextStyle(fontSize: 20))
                    : const Text('Match & Book Ride', style: TextStyle(fontSize: 20)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}














// // ride_detail_screen.dart
// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import '../models/ride.dart';
// import 'ride_service.dart';
//
// class RideDetailScreen extends StatefulWidget {
//   final Ride ride;
//   const RideDetailScreen({super.key, required this.ride});
//
//   @override
//   State<RideDetailScreen> createState() => _RideDetailScreenState();
// }
//
// class _RideDetailScreenState extends State<RideDetailScreen> {
//   bool _isMatching = false;
//   bool _isBooked = false;
//
//   Future<void> _matchAndBook() async {
//     setState(() => _isMatching = true);
//
//     await Future.delayed(const Duration(seconds: 2));
//
//     if (!mounted) return;
//
//     final success = await RideService.bookRide(widget.ride.id);
//
//     if (!mounted) return;
//
//     setState(() => _isMatching = false);
//
//     if (success) {
//       setState(() => _isBooked = true);
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('🎉 Ride confirmed!'), backgroundColor: Colors.green),
//       );
//       Future.delayed(const Duration(seconds: 2), () {
//         if (mounted) Navigator.pop(context, true); // ← send success flag back
//       });
//     } else {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('❌ Booking failed (check console)'), backgroundColor: Colors.red),
//       );
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final ride = widget.ride;
//     final totalPrice = ride.price;
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Ride Details'), backgroundColor: Colors.deepPurple),
//       body: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Card(
//               child: ListTile(
//                 leading: const Icon(Icons.route, color: Colors.deepPurple, size: 40),
//                 title: Text('${ride.pickup} → ${ride.dropoff}'),
//                 subtitle: Text(DateFormat('dd MMM, hh:mm a').format(ride.departureTime)),
//               ),
//             ),
//             const SizedBox(height: 20),
//             ListTile(
//               leading: const CircleAvatar(child: Icon(Icons.person)),
//               title: Text(ride.driverName),
//               subtitle: const Text('⭐ 4.9 • 127 trips'),
//               trailing: Text('₦${ride.price.toInt()}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
//             ),
//             const Divider(),
//             const Text('Price Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
//             const SizedBox(height: 10),
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Base fare'), Text('₦${(totalPrice * 0.8).toInt()}')]),
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Service fee'), Text('₦${(totalPrice * 0.2).toInt()}')]),
//             const Divider(),
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//               const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
//               Text('₦${totalPrice.toInt()}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//             ]),
//             const SizedBox(height: 30),
//             SizedBox(
//               width: double.infinity,
//               height: 65,
//               child: ElevatedButton(
//                 onPressed: _isMatching || _isBooked ? null : _matchAndBook,
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: Colors.deepPurple,
//                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//                 ),
//                 child: _isMatching
//                     ? const Row(
//                   mainAxisAlignment: MainAxisAlignment.center,
//                   children: [
//                     SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white)),
//                     SizedBox(width: 12),
//                     Text('Finding best driver...', style: TextStyle(fontSize: 18)),
//                   ],
//                 )
//                     : _isBooked
//                     ? const Text('✅ Ride Booked!', style: TextStyle(fontSize: 20))
//                     : const Text('Match & Book Ride', style: TextStyle(fontSize: 20)),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }











