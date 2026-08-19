import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../referral/referral_screen.dart';
import '../ride/ride_service.dart';
import '../services/wallet_service.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart'; // AppTheme

// Screens
import '../profile/edit_profile_screen.dart';

import '../ride/my_posted_rides_screen.dart';
import '../profile/ride_history_screen.dart';
import '../profile/settings_screen.dart';
import '../profile/wallet_screen.dart';
import '../ride/emergency_contact_screen.dart';


class ProfileScreen extends StatefulWidget {
  final AppUser user;

  const ProfileScreen({super.key, required this.user});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _offeredCount = 0;
  int _bookedCount = 0;
  int _cancelledCount = 0;
  int _tripsCount = 0;
  bool _statsLoading = true;
  double _walletBalance = 0;
  bool _walletLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _loadWalletBalance();
  }

  Future<void> _loadWalletBalance() async {
    setState(() => _walletLoading = true);
    final balance = await WalletService.getBalance(widget.user.uid);
    setState(() {
      _walletBalance = balance;
      _walletLoading = false;
    });
  }

  Future<void> _loadStats() async {
    try {
      final supabase = Supabase.instance.client;

      final completedTrips = await supabase
          .from('active_rides')
          .select('id')
          .or('driver_id.eq.${widget.user.uid},passenger_id.eq.${widget.user.uid}')
          .eq('status', 'completed');

      final allOffers = await RideService.getMyOfferedRides(widget.user.uid);
      final booked = await RideService.getMyBookedRides(widget.user.uid);
      final cancelled = await RideService.getMyCancelledRides(widget.user.uid);

      if (mounted) {
        setState(() {
          _tripsCount = completedTrips.length;
          _offeredCount = allOffers.where((r) => r.status == 'active').length;
          _bookedCount = booked.length;
          _cancelledCount = cancelled.length;
          _statsLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading ride stats: $e");
      if (mounted) setState(() => _statsLoading = false);
    }
  }

  Future<void> _copyReferralCode() async {
    await Clipboard.setData(ClipboardData(text: widget.user.referralCode));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Referral code copied!')),
      );
    }
  }

  void _retryLoadWallet() {
    if (_walletBalance < 0) {
      _loadWalletBalance();
    }
  }

  // void _logout() {
  //   AuthService.logout();
  //   Navigator.pushReplacement(
  //     context,
  //     MaterialPageRoute(builder: (_) => const LoginScreen()),
  //   );
  // }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildWalletCard(),
              const SizedBox(height: 24),
              _buildStatsRow(),
              const SizedBox(height: 24),
              _buildMenuCard(),
              const SizedBox(height: 20),
              _buildReferralCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        CircleAvatar(
          radius: 55,
          backgroundColor: AppTheme.primaryColor.withOpacity(0.3),
          child: CircleAvatar(
            radius: 52,
            backgroundColor: Colors.white,
            child: Text(
              widget.user.displayName.isNotEmpty
                  ? widget.user.displayName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.user.displayName,
          style: AppTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          widget.user.email,
          style: AppTheme.bodyMedium,
        ),
        if (widget.user.phone.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            widget.user.phone,
            style: AppTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => EditProfileScreen(user: widget.user)),
          ),
          icon: const Icon(Icons.edit, size: 18),
          label: const Text('Edit Profile'),
          style: TextButton.styleFrom(foregroundColor: Colors.white70),
        ),
      ],
    );
  }

  Widget _buildWalletCard() {
    return GestureDetector(
      onTap: () {
        if (_walletBalance < 0) {
          _retryLoadWallet();
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => WalletScreen(user: widget.user)),
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            // colors: [Colors.green.shade800, Colors.green.shade600],
            colors: [Colors.purple.shade800, Colors.green.shade600],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.account_balance_wallet, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Wallet Balance',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  if (_walletLoading)
                    const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  else if (_walletBalance < 0)
                    const Text(
                      'Tap to retry',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    )
                  else
                    Text(
                      '₦${_walletBalance.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white70),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        _buildStatItem('Trips', _tripsCount.toString(), Icons.flag_outlined),
        _buildStatItem('Bookings', _bookedCount.toString(), Icons.event_seat),
        _buildStatItem('Cancelled', _cancelledCount.toString(), Icons.cancel_outlined),
      ],
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppTheme.accentTeal, size: 28),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTheme.popularPlaceSubtitle,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard() {
    return Card(
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      child: Column(
        children: [
          _buildMenuTile(
            icon: Icons.history,
            title: 'Ride History',
            subtitle: 'View all your past rides',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => RideHistoryScreen(user: widget.user)),
            ),
          ),
          const Divider(color: Colors.white24, height: 1, thickness: 0.5),
          _buildMenuTile(
            icon: Icons.calendar_today,
            title: 'My Posted Rides',
            subtitle: 'View your future ride requests',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => MyPostedRidesScreen(user: widget.user)),
            ),
          ),
          const Divider(color: Colors.white24, height: 1, thickness: 0.5),
          _buildMenuTile(
            icon: Icons.emergency,
            title: 'Emergency Contacts',
            subtitle: 'Add and manage emergency contacts',
            iconColor: Colors.red,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EmergencyContactScreen(user: widget.user)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Icon(icon, color: iconColor ?? AppTheme.accentTeal, size: 26),
      title: Text(title, style: AppTheme.popularPlaceTitle),
      subtitle: Text(subtitle, style: AppTheme.popularPlaceSubtitle),
      trailing: const Icon(Icons.chevron_right, color: Colors.white54),
      onTap: onTap,
    );
  }

  Widget _buildReferralCard() {
    return Card(
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'Your Referral Code',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Text(
              widget.user.referralCode,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.yellow,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _copyReferralCode,
              icon: const Icon(Icons.copy),
              label: const Text('Copy Code'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}



















// class ProfileScreen extends StatefulWidget {
//   final AppUser user;
//
//   const ProfileScreen({super.key, required this.user});
//
//   @override
//   State<ProfileScreen> createState() => _ProfileScreenState();
// }
//
// class _ProfileScreenState extends State<ProfileScreen> {
//   int _offeredCount = 0;
//   int _bookedCount = 0;
//   int _cancelledCount = 0;
//   int _tripsCount = 0;
//   bool _statsLoading = true;
//
//   @override
//   void initState() {
//     super.initState();
//     _loadStats();
//   }
//
//   Future<void> _loadStats() async {
//     try {
//       final supabase = Supabase.instance.client;
//
//       // Completed trips
//       final completedTrips = await supabase
//           .from('active_rides')
//           .select('id')
//           .or('driver_id.eq.${widget.user.uid},passenger_id.eq.${widget.user.uid}')
//           .eq('status', 'completed');
//
//       final allOffers = await RideService.getMyOfferedRides(widget.user.uid);
//       final booked = await RideService.getMyBookedRides(widget.user.uid);
//       final cancelled = await RideService.getMyCancelledRides(widget.user.uid);
//
//       if (mounted) {
//         setState(() {
//           _tripsCount = completedTrips.length;
//           _offeredCount = allOffers.where((r) => r.status == 'active').length;
//           _bookedCount = booked.length;
//           _cancelledCount = cancelled.length;
//           _statsLoading = false;
//         });
//       }
//     } catch (e) {
//       debugPrint("Error loading ride stats: $e");
//       if (mounted) setState(() => _statsLoading = false);
//     }
//   }
//
//   Future<void> _copyReferralCode() async {
//     await Clipboard.setData(ClipboardData(text: widget.user.referralCode));
//     if (mounted) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('✅ Referral code copied!')),
//       );
//     }
//   }
//
//   void _logout() {
//     AuthService.logout();
//     Navigator.pushReplacement(
//       context,
//       MaterialPageRoute(builder: (_) => const LoginScreen()),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     // return Scaffold(
//     return GradientScaffold(
//       appBar: AppBar(
//         title: const Text('Profile'),
//         // backgroundColor: Colors.transparent,
//         elevation: 0,
//
//       ),
//       body: Container(
//         decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(20),
//           child: Column(
//             children: [
//               _buildHeader(),
//               const SizedBox(height: 24),
//               _buildStatsRow(),
//               const SizedBox(height: 24),
//               _buildMenuCard(),
//               const SizedBox(height: 20),
//               _buildReferralCard(),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   Widget _buildHeader() {
//     return Column(
//       children: [
//         CircleAvatar(
//           radius: 55,
//           backgroundColor: AppTheme.primaryColor.withOpacity(0.3),
//           child: CircleAvatar(
//             radius: 52,
//             backgroundColor: Colors.white,
//             child: Text(
//               widget.user.displayName.isNotEmpty
//                   ? widget.user.displayName[0].toUpperCase()
//                   : '?',
//               style: TextStyle(
//                 fontSize: 48,
//                 fontWeight: FontWeight.bold,
//                 color: AppTheme.primaryColor,
//               ),
//             ),
//           ),
//         ),
//         const SizedBox(height: 16),
//         Text(
//           widget.user.displayName,
//           style: AppTheme.headlineMedium,
//         ),
//         const SizedBox(height: 6),
//         Text(
//           widget.user.email,
//           style: AppTheme.bodyMedium,
//         ),
//         if (widget.user.phone.isNotEmpty) ...[
//           const SizedBox(height: 4),
//           Text(
//             widget.user.phone,
//             style: AppTheme.bodyMedium,
//           ),
//         ],
//         const SizedBox(height: 12),
//         TextButton.icon(
//           onPressed: () => Navigator.push(
//             context,
//             MaterialPageRoute(builder: (_) => EditProfileScreen(user: widget.user)),
//           ),
//           icon: const Icon(Icons.edit, size: 18),
//           label: const Text('Edit Profile'),
//           style: TextButton.styleFrom(foregroundColor: Colors.white70),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildStatsRow() {
//     return Row(
//       children: [
//         _buildStatItem('Trips', _tripsCount.toString(), Icons.flag_outlined),
//         _buildStatItem('Bookings', _bookedCount.toString(), Icons.event_seat),
//         _buildStatItem('Cancelled', _cancelledCount.toString(), Icons.cancel_outlined),
//       ],
//     );
//   }
//
//   Widget _buildStatItem(String label, String value, IconData icon) {
//     return Expanded(
//       child: Container(
//         margin: const EdgeInsets.symmetric(horizontal: 6),
//         padding: const EdgeInsets.symmetric(vertical: 16),
//         decoration: BoxDecoration(
//           color: AppTheme.cardBg,
//           borderRadius: BorderRadius.circular(16),
//           border: Border.all(color: Colors.white.withOpacity(0.1)),
//         ),
//         child: Column(
//           children: [
//             Icon(icon, color: AppTheme.accentTeal, size: 28),
//             const SizedBox(height: 10),
//             Text(
//               value,
//               style: const TextStyle(
//                 fontSize: 22,
//                 fontWeight: FontWeight.bold,
//                 color: Colors.white,
//               ),
//             ),
//             const SizedBox(height: 4),
//             Text(
//               label,
//               style: AppTheme.popularPlaceSubtitle,
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Widget _buildMenuCard() {
//     return Card(
//       color: AppTheme.cardBg,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//       elevation: 0,
//       child: Column(
//         children: [
//           _buildMenuTile(
//             icon: Icons.history,
//             title: 'Ride History',
//             subtitle: 'View all your past rides',
//             onTap: () => Navigator.push(
//               context,
//               MaterialPageRoute(builder: (_) => RideHistoryScreen(user: widget.user)),
//             ),
//           ),
//           const Divider(color: Colors.white24, height: 1, thickness: 0.5),
//           _buildMenuTile(
//             icon: Icons.calendar_today,
//             title: 'My Posted Rides',
//             subtitle: 'View your future ride requests',
//             onTap: () => Navigator.push(
//               context,
//               MaterialPageRoute(builder: (_) => MyPostedRidesScreen(user: widget.user)),
//             ),
//           ),
//           const Divider(color: Colors.white24, height: 1, thickness: 0.5),
//           _buildMenuTile(
//             icon: Icons.emergency,
//             title: 'Emergency Contacts',
//             subtitle: 'Add and manage emergency contacts',
//             iconColor: Colors.red,
//             onTap: () => Navigator.push(
//               context,
//               MaterialPageRoute(builder: (_) => EmergencyContactScreen(user: widget.user)),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildMenuTile({
//     required IconData icon,
//     required String title,
//     required String subtitle,
//     Color? iconColor,
//     required VoidCallback onTap,
//   }) {
//     return ListTile(
//       contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//       leading: Icon(icon, color: iconColor ?? AppTheme.accentTeal, size: 26),
//       title: Text(title, style: AppTheme.popularPlaceTitle),
//       subtitle: Text(subtitle, style: AppTheme.popularPlaceSubtitle),
//       trailing: const Icon(Icons.chevron_right, color: Colors.white54),
//       onTap: onTap,
//     );
//   }
//
//   Widget _buildReferralCard() {
//     return Card(
//       color: AppTheme.cardBg,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           children: [
//             const Text(
//               'Your Referral Code',
//               style: TextStyle(color: Colors.white70, fontSize: 14),
//             ),
//             const SizedBox(height: 10),
//             Text(
//               widget.user.referralCode,
//               style: const TextStyle(
//                 fontSize: 32,
//                 fontWeight: FontWeight.bold,
//                 color: Colors.yellow,
//                 letterSpacing: 6,
//               ),
//             ),
//             const SizedBox(height: 16),
//             ElevatedButton.icon(
//               onPressed: _copyReferralCode,
//               icon: const Icon(Icons.copy),
//               label: const Text('Copy Code'),
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: AppTheme.primaryColor,
//                 foregroundColor: Colors.white,
//                 padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
//                 shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

































