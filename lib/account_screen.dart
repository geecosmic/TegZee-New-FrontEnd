import 'package:flutter/material.dart';
import 'package:ridefi/pilot/become_driver_screen.dart';
import 'package:ridefi/profile/frequent_destinations_screen.dart';
import 'package:ridefi/ride/ride_request_screen.dart';
import 'package:ridefi/services/frequent_destinations_service.dart';

import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../profile/edit_profile_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/ride_history_screen.dart';
import '../profile/settings_screen.dart';
import '../profile/wallet_screen.dart';
import '../referral/referral_screen.dart';
import '../ride/saved_places_screen.dart';
import '../pilot/driver_dashboard.dart';
import '../widgets/theme.dart'; // AppTheme

class AccountScreen extends StatelessWidget {
  final AppUser user;
  const AccountScreen({super.key, required this.user});




  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text('Logout', style: AppTheme.titleLarge),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await AuthService.logout();
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SizedBox(height: 20),

              // Profile Header
              _buildProfileHeader(context),

              const SizedBox(height: 30),

              _buildMenuItem(
                icon: Icons.location_on,
                title: "Frequent Destinations",
                subtitle: "View your most visited places",
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FrequentDestinationsScreen(user:user),
                  ),
                ),
              ),

// =======================================================================================
              _buildMenuItem(
                icon: Icons.place_outlined,
                title: "Saved Places",
                subtitle: "Manage your favorite locations",
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => SavedPlacesScreen(user: user)),
                ),
              ),


              _buildMenuItem(
                icon: Icons.share_outlined,
                title: "Referral Code",
                subtitle: "Invite friends & earn rewards",
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ReferralScreen(user: user)),
                ),
              ),

              _buildMenuItem(
                icon: Icons.account_balance_wallet_outlined,
                title: "Wallet",
                subtitle: "Balance & Transactions",
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => WalletScreen(user: user)),
                ),
              ),

              _buildMenuItem(
                icon: Icons.history_outlined,
                title: "Ride History",
                subtitle: "All your past rides",
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => RideHistoryScreen(user: user)),
                ),
              ),

              // Driver Section
              if (user.isDriver)
                _buildMenuItem(
                  icon: Icons.directions_car_outlined,
                  title: "Driver Dashboard",
                  subtitle: "Manage your rides as driver",
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => DriverDashboard(user: user)),
                  ),
                )
              else
                _buildMenuItem(
                  icon: Icons.drive_eta_outlined,
                  title: "Become a Driver",
                  subtitle: "Start earning by driving",
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BecomeDriverScreen(user:user),
                        ),
                      );
                    },
                ),

              const Divider(height: 40, color: Colors.white24),

              // Logout
              _buildMenuItem(
                icon: Icons.logout,
                title: "Logout",
                subtitle: "",
                iconColor: Colors.red,
                textColor: Colors.red,
                onTap: () => _logout(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfileScreen(user: user)),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.primaryColor.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: AppTheme.primaryColor.withOpacity(0.2),
              child: Text(
                user.displayName.isNotEmpty ? user.displayName[0].toUpperCase() : '?',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.displayName, style: AppTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(user.email, style: AppTheme.bodyMedium),
                  if (user.phone.isNotEmpty)
                    Text(user.phone, style: AppTheme.bodyMedium),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white54),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? iconColor,
    Color? textColor,
  }) {
    return Card(
      color: AppTheme.cardBg,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Icon(
          icon,
          color: iconColor ?? AppTheme.accentTeal,
          size: 28,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: textColor ?? Colors.white,
            fontSize: 16,
          ),
        ),
        subtitle: subtitle.isNotEmpty
            ? Text(subtitle, style: AppTheme.popularPlaceSubtitle)
            : null,
        trailing: const Icon(Icons.chevron_right, color: Colors.white54),
        onTap: onTap,
      ),
    );
  }
}




















// import 'package:flutter/material.dart';
// import 'package:ridefi/pilot/driver_dashboard.dart';
// import 'package:ridefi/profile/profile_screen.dart';
// import 'package:ridefi/ride/saved_places_screen.dart';
// import '../referral/referral_screen.dart';
// import '../profile/edit_profile_screen.dart';
// import '../profile/settings_screen.dart';
// import '../profile/wallet_screen.dart';
// import '../profile/ride_history_screen.dart';
// import '../auth/auth_service.dart';
// import '../auth/login_screen.dart';
// import '../referral/referral_screen.dart';
//
// class AccountScreen extends StatelessWidget {
//   final AppUser user;
//   const AccountScreen({super.key, required this.user});
//
//   void _logout(BuildContext context) {
//     showDialog(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Logout'),
//         content: const Text('Are you sure you want to logout?'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context),
//             child: const Text('Cancel'),
//           ),
//           TextButton(
//             onPressed: () async {
//               await AuthService.logout();
//               if (context.mounted) {
//                 Navigator.pushReplacement(
//                   context,
//                   MaterialPageRoute(builder: (_) => const LoginScreen()),
//                 );
//               }
//             },
//             child: const Text('Logout', style: TextStyle(color: Colors.red)),
//           ),
//         ],
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       // appBar: AppBar(
//       //   title: const Text('Account'),
//       //   backgroundColor: Colors.deepPurple,
//       // ),
//       body: ListView(
//         children: [
//           // Profile
//           ListTile(
//             leading: const Icon(Icons.person, color: Colors.deepPurple),
//             title: const Text('View Profile'),
//             // subtitle: Text(user.displayName),
//             trailing: const Icon(Icons.chevron_right),
//             onTap: () {
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                   builder: (context) => ProfileScreen(user: user),
//                 ),
//               );
//             },
//           ),
//
//           // Saved Places
//           ListTile(
//             leading: const Icon(Icons.place, color: Colors.deepPurple),
//             title: const Text('Saved Places'),
//             subtitle: const Text('View Saved Places'),
//             trailing: const Icon(Icons.chevron_right),
//             onTap: () {
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                   builder: (_) => SavedPlacesScreen(user: user),
//                 ),
//               );
//             },
//           ),
//
//           // Referral Code
//           ListTile(
//             leading: const Icon(Icons.share, color: Colors.deepPurple),
//             title: const Text('Referral Code'),
//             subtitle: const Text('Invite friends and earn'),
//             trailing: const Icon(Icons.chevron_right),
//             onTap: () {
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                   builder: (context) => ReferralScreen(user: user),
//                 ),
//               );
//             },
//           ),
//
//           // Wallet
//           ListTile(
//             leading: const Icon(Icons.account_balance_wallet, color: Colors.deepPurple),
//             title: const Text('Wallet'),
//             subtitle: const Text('View balance and transactions'),
//             trailing: const Icon(Icons.chevron_right),
//             onTap: () {
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                   builder: (context) => WalletScreen(user: user),
//                 ),
//               );
//             },
//           ),
//
//           // Ride History
//           ListTile(
//             leading: const Icon(Icons.history, color: Colors.deepPurple),
//             title: const Text('Ride History'),
//             subtitle: const Text('View all your past rides'),
//             trailing: const Icon(Icons.chevron_right),
//             onTap: () {
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                   builder: (context) => RideHistoryScreen(user: user),
//                 ),
//               );
//             },
//           ),
//
//           // Driver===========
//           // Driver Dashboard (only if user is driver)
//           if (user.isDriver)
//             ListTile(
//               leading: const Icon(Icons.directions_car, color: Colors.deepPurple),
//               title: const Text('Driver Dashboard'),
//               subtitle: const Text('Manage your rides as a driver'),
//               trailing: const Icon(Icons.chevron_right),
//               onTap: () {
//                 Navigator.push(
//                   context,
//                   MaterialPageRoute(
//                     builder: (context) => DriverDashboard(user: user),
//                   ),
//                 );
//               },
//             ),
//
//           // Become a Driver (only if not driver)
//           if (!user.isDriver)
//             ListTile(
//               leading: const Icon(Icons.drive_eta, color: Colors.deepPurple),
//               title: const Text('Become a Driver'),
//               subtitle: const Text('Start earning by driving'),
//               trailing: const Icon(Icons.chevron_right),
//               onTap: () {
//                 // Navigate to become driver screen
//                 // You'll need to create this screen
//               },
//             ),
//
//           // Settings
//           // ListTile(
//           //   leading: const Icon(Icons.settings, color: Colors.deepPurple),
//           //   title: const Text('Settings'),
//           //   subtitle: const Text('App preferences'),
//           //   trailing: const Icon(Icons.chevron_right),
//           //   onTap: () {
//           //     Navigator.push(
//           //       context,
//           //       MaterialPageRoute(
//           //         builder: (context) => SettingsScreen(user: user),
//           //       ),
//           //     );
//           //   },
//           // ),
//
//           const Divider(),
//
//           // Logout
//           ListTile(
//             leading: const Icon(Icons.logout, color: Colors.red),
//             title: const Text('Logout', style: TextStyle(color: Colors.red)),
//             trailing: const Icon(Icons.chevron_right, color: Colors.red),
//             onTap: () => _logout(context),
//           ),
//         ],
//       ),
//     );
//   }
// }