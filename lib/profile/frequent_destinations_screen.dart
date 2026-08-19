import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../referral/referral_screen.dart';
import '../ride/ride_request_screen.dart';
import '../services/frequent_destinations_service.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';

class FrequentDestinationsScreen extends StatelessWidget {
  final AppUser user;
  const FrequentDestinationsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Frequent Destinations', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: FutureBuilder(
        future: FrequentDestinationsService.getFrequentDestinations(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
                child: Lottie.asset(
                  'assets/animations/loading.json',
                  width: 80,
                  height: 80,
                ));
                // child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_off, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No frequent destinations yet', style: TextStyle(color: Colors.grey)),
                  Text('Complete more rides to see your frequent places', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          final destinations = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: destinations.length,
            itemBuilder: (context, index) {
              final dest = destinations[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: AppTheme.cardBg,
                child: ListTile(
                  leading: const Icon(Icons.location_on, color: Colors.deepPurple),
                  title: Text(dest['address'], style: const TextStyle(color: Colors.white)),
                  subtitle: Text('Visited ${dest['visit_count']} times', style: const TextStyle(color: Colors.white70)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.white70),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => RideRequestScreen(
                          user: user,
                          prefillPickup: "",
                          prefillDropoff: dest['address'],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}