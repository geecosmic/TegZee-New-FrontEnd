



import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:math';

import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';

// ==================== APPUSER MODEL (Supabase Ready) ====================
class AppUser {
  final String uid;
  final String displayName;
  final String email;
  final String phone;
  final String userType;
  final String referralCode;
  final int totalReferrals;
  final double rewardsEarned;
  final String? fcmToken;
  final bool isDriver;

  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.phone,
    required this.userType,
    required this.referralCode,
    required this.totalReferrals,
    required this.rewardsEarned,
    this.fcmToken,
    this.isDriver = false,

  });

  // Create new user (with auto-generated referral code)
  factory AppUser.create({
    required String uid,
    required String displayName,
    required String email,
    required String phone,
    String? fcmToken,
    bool isDriver = false,
  }) {
    return AppUser(
      uid: uid,
      displayName: displayName,
      email: email,
      phone: phone,
      userType: 'passenger',
      referralCode: _generateReferralCode(displayName),
      totalReferrals: 0,
      rewardsEarned: 0.0,
      fcmToken: fcmToken,
      isDriver: isDriver,
    );
  }

  // Convert from Supabase data
  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      uid: map['uid'],
      displayName: map['displayName'],
      email: map['email'],
      phone: map['phone'] ?? '',
      userType: map['user_type'] ?? 'passenger',
      referralCode: map['referralCode'],
      totalReferrals: map['totalReferrals'] ?? 0,
      rewardsEarned: (map['rewardsEarned'] ?? 0.0).toDouble(),
      fcmToken: map['fcm_token'],
      isDriver: map['is_driver'] ?? false,
    );
  }

  // Convert to Supabase format
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'phone': phone,
      'referralCode': referralCode,
      'totalReferrals': totalReferrals,
      'rewardsEarned': rewardsEarned,
      if (fcmToken != null) 'fcm_token': fcmToken,
      'is_driver': isDriver,
    };
  }

  static String _generateReferralCode(String name) {
    final random = Random();
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final randomPart = String.fromCharCodes(
      List.generate(6, (_) => chars.codeUnitAt(random.nextInt(chars.length))),
    );
    final prefix = name.length >= 3
        ? name.substring(0, 3).toUpperCase()
        : name.toUpperCase().padRight(3, 'X');
    return '$prefix$randomPart';
  }
}

// ==================== REFERRAL SCREEN (Unchanged - Looks Great) ====================
class ReferralScreen extends StatelessWidget {
  final AppUser user;

  const ReferralScreen({
    super.key,
    required this.user,
  });

  String _generateLink() {
    return 'Join me on TegZee! Use my code: ${user.referralCode} to get a bonus.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Refer & Earn'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 20),

              // Icon
              Icon(Icons.card_giftcard, size: 100, color: AppTheme.primaryColor),

              const SizedBox(height: 16),

              // Title
              Text(
                'Refer & Earn',
                style: AppTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Share your code • Earn rewards',
                style: AppTheme.bodyMedium,
              ),

              const SizedBox(height: 40),

              // Referral Code Box
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: AppTheme.cardGradient, // or use AppTheme.cardBg
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primaryColor.withOpacity(0.4)),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryColor.withOpacity(0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      'YOUR CODE',
                      style: AppTheme.labelLarge.copyWith(letterSpacing: 2),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user.referralCode,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 6,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: user.referralCode));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('✅ Code copied!')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => Share.share(_generateLink(), subject: 'Join TegZee!'),
                      icon: const Icon(Icons.share),
                      label: const Text('Share'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        backgroundColor: AppTheme.accentTeal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 50),

              // Stats Card
              Card(
                color: AppTheme.cardBg,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      leading: Icon(Icons.people, color: AppTheme.accentTeal, size: 28),
                      title: Text('Total Referrals', style: AppTheme.popularPlaceTitle),
                      trailing: Text(
                        '${user.totalReferrals}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const Divider(height: 1, color: Colors.white24),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      leading: Icon(Icons.monetization_on, color: Colors.amber, size: 28),
                      title: Text('Rewards Earned', style: AppTheme.popularPlaceTitle),
                      trailing: Text(
                        '\$${user.rewardsEarned.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

}






//
// @override
// Widget build(BuildContext context) {
//   return GradientScaffold(
//     appBar: AppBar(
//       // title: const Text('Refer & Earn', style: TextStyle(color: Colors.brown
//       // ),
//       // ),
//       // centerTitle: true,
//       // backgroundColor: Colors.deepPurple,
//     ),
//     body: SingleChildScrollView(
//       padding: const EdgeInsets.all(24),
//       child: Column(
//         children: [
//           const Icon(Icons.card_giftcard, size: 90, color: Colors.deepPurple),
//           const SizedBox(height: 16),
//           Text(
//             'Refer & Earn',
//             style: Theme.of(context).textTheme.headlineMedium!.copyWith(fontWeight: FontWeight.bold),
//           ),
//           const Text(
//             'Share your code • Earn rewards',
//             style: TextStyle(color: Colors.grey, fontSize: 16),
//           ),
//
//           const SizedBox(height: 40),
//
//           Container(
//             padding: const EdgeInsets.all(24),
//             decoration: BoxDecoration(
//               borderRadius: BorderRadius.circular(12),
//               color: Color(0xFF6A1B9A).withOpacity(0.3),
//               border: Border.all(color: Color(0xFF9C27B0).withOpacity(0.9)),
//             ),
//             child: Column(
//               children: [
//                 const Text('YOUR CODE', style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: 2)),
//                 const SizedBox(height: 12),
//                 Text(
//                   user.referralCode,
//                   style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 4, color: Colors.deepPurple),
//                 ),
//               ],
//             ),
//           ),
//
//           const SizedBox(height: 20),
//
//           Row(
//             children: [
//               Expanded(
//                 child: ElevatedButton.icon(
//                   onPressed: () async {
//                     await Clipboard.setData(ClipboardData(text: user.referralCode));
//                     if (context.mounted) {
//                       ScaffoldMessenger.of(context).showSnackBar(
//                         const SnackBar(content: Text('✅ Code copied!')),
//                       );
//                     }
//                   },
//                   icon: const Icon(Icons.copy, color: Colors.white),
//                   label: const Text('Copy', style: TextStyle(color: Colors.white)),
//                   style: ElevatedButton.styleFrom(
//                     padding: const EdgeInsets.symmetric(vertical: 18),
//                     backgroundColor: Colors.deepPurple,
//                   ),
//                 ),
//               ),
//               const SizedBox(width: 16),
//               Expanded(
//                 child: ElevatedButton.icon(
//                   onPressed: () => Share.share(_generateLink(), subject: 'Join RideFi!'),
//                   icon: const Icon(Icons.share, color: Colors.white),
//                   label: const Text('Share', style: TextStyle(color: Colors.white)),
//                   style: ElevatedButton.styleFrom(
//                     padding: const EdgeInsets.symmetric(vertical: 18),
//                     backgroundColor: Colors.green,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//
//           const SizedBox(height: 50),
//
//           Card(
//             elevation: 2,
//             shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//             child: Column(
//               children: [
//                 ListTile(
//                   leading: const Icon(Icons.people, color: Colors.blue),
//                   title: const Text('Total Referrals'),
//                   trailing: Text('${user.totalReferrals}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//                 ),
//                 const Divider(height: 1),
//                 ListTile(
//                   leading: const Icon(Icons.monetization_on, color: Colors.green),
//                   title: const Text('Rewards Earned'),
//                   trailing: Text('\$${user.rewardsEarned.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     ),
//   );
// }


















