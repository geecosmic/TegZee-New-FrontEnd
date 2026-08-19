


import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../legal/privacy_policy_screen.dart';
import '../legal/terms_of_service_screen.dart';
import '../referral/referral_screen.dart';
import '../widgets/theme.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  final AppUser user;
  const SettingsScreen({super.key, required this.user});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      _isDarkMode = prefs.getBool('dark_mode') ?? false;
    });
  }

  Future<void> _toggleNotifications(bool value) async {
    setState(() => _notificationsEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);

    if (value) {
      // Enable notifications
      await OneSignal.Notifications.requestPermission(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Push notifications enabled'), backgroundColor: Colors.green),
      );
    } else {
      // Disable notifications - OneSignal doesn't have a direct disable,
      // so we just show a message (or you can unsubscribe from the dashboard)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Push notifications disabled (app restart may be needed)'), backgroundColor: Colors.orange),
      );
    }
  }

  Future<void> _toggleDarkMode(bool value) async {
    setState(() => _isDarkMode = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);

    // Show restart message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value ? 'Dark mode enabled. Restart app to apply.' : 'Light mode enabled. Restart app to apply.'),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'RESTART',
          onPressed: () {
            // Force restart the app
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => SettingsScreen(user: widget.user),
              ),
            );
          },
        ),
      ),
    );
  }

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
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

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
        content: const Text('Are you sure? This action cannot be undone. All your data will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              // Add delete account logic here
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Account deletion coming soon'), backgroundColor: Colors.orange),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.backgroundGradient,
        ),
        child: ListView(
          children: [
            // Account Section
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('PROFILE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
            ),
            ListTile(
              leading: const Icon(Icons.person, color: Colors.white),
              title: const Text('Edit Profile', style: TextStyle(color: Colors.white)),
              subtitle: Text(widget.user.displayName, style: const TextStyle(color: Colors.white70)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditProfileScreen(user: widget.user),
                  ),
                );
                if (result == true && context.mounted) {
                  Navigator.pop(context, true);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.email, color: Colors.white),
              title: const Text('Email', style: TextStyle(color: Colors.white)),
              subtitle: Text(widget.user.email, style: const TextStyle(color: Colors.white70)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () {
                // Navigate to change email
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock, color: Colors.white),
              title: const Text('Change Password', style: TextStyle(color: Colors.white)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                );
              },
            ),

            const Divider(color: Colors.white24),

            // App Settings Section
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('APP SETTINGS', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
            ),
            ListTile(
              leading: const Icon(Icons.notifications, color: Colors.white),
              title: const Text('Push Notifications', style: TextStyle(color: Colors.white)),
              trailing: Switch(
                value: _notificationsEnabled,
                onChanged: _toggleNotifications,
                activeColor: Colors.green,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dark_mode, color: Colors.white),
              title: const Text('Dark Mode', style: TextStyle(color: Colors.white)),
              trailing: Switch(
                value: _isDarkMode,
                onChanged: _toggleDarkMode,
                activeColor: Colors.deepPurple,
              ),
            ),

            const Divider(color: Colors.white24),

            // Legal Section
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('LEGAL', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
            ),
            ListTile(
              leading: const Icon(Icons.description, color: Colors.white),
              title: const Text('Terms of Service', style: TextStyle(color: Colors.white)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const TermsOfServiceScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.privacy_tip, color: Colors.white),
              title: const Text('Privacy Policy', style: TextStyle(color: Colors.white)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const PrivacyPolicyScreen(),
                  ),
                );
              },
            ),

            const Divider(color: Colors.white24),

            // Danger Zone
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('DANGER ZONE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
              trailing: const Icon(Icons.chevron_right, color: Colors.red),
              onTap: () {
                _showDeleteAccountDialog(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout', style: TextStyle(color: Colors.red)),
              trailing: const Icon(Icons.chevron_right, color: Colors.red),
              onTap: () {
                _logout(context);
              },
            ),

            const SizedBox(height: 20),
            Center(
              child: Text(
                'Version 1.0.0',
                style: TextStyle(color: Colors.grey.shade500),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}


















// import 'package:flutter/material.dart';
// import '../auth/auth_service.dart';
// import '../auth/login_screen.dart';
// import '../legal/privacy_policy_screen.dart';
// import '../legal/terms_of_service_screen.dart';
// import '../referral/referral_screen.dart';
// import '../widgets/theme.dart';
// import 'change_password_screen.dart';
// import 'edit_profile_screen.dart';
//
// class SettingsScreen extends StatelessWidget {
//   final AppUser user;
//   const SettingsScreen({super.key, required this.user});
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       // appBar: AppBar(
//       //   title: const Text('Settings', style: TextStyle(color: Colors.white),),
//       //   backgroundColor: Colors.deepPurple,
//       // ),
//       body: Container(
//         decoration: const BoxDecoration(
//           gradient: AppTheme.backgroundGradient,
//         ),
//         child: ListView(
//           children: [
//             // Account Section
//             const SizedBox(height: 20),
//             const Padding(
//               padding: EdgeInsets.symmetric(horizontal: 16),
//               // child: Text('ACCOUNT', style: TextStyle(fontWeight: FontWeight.bold)),
//               child: Text('PROFILE', style: TextStyle(fontWeight: FontWeight.bold)),
//             ),
//             ListTile(
//               leading: const Icon(Icons.person),
//               title: const Text('Edit Profile'),
//               subtitle: Text(user.displayName),
//               trailing: const Icon(Icons.chevron_right),
//               onTap: () async {
//                 final result = await Navigator.push(
//                   context,
//                   MaterialPageRoute(
//                     builder: (_) => EditProfileScreen(user: user),
//                   ),
//                 );
//                 if (result == true && context.mounted) {
//                   // Refresh the page to show updated name
//                   Navigator.pop(context, true);
//                 }
//               },
//             ),
//             ListTile(
//               leading: const Icon(Icons.email),
//               title: const Text('Email'),
//               subtitle: Text(user.email),
//               trailing: const Icon(Icons.chevron_right),
//               onTap: () {
//                 // Navigate to change email
//               },
//             ),
//             ListTile(
//               leading: const Icon(Icons.lock),
//               title: const Text('Change Password'),
//               trailing: const Icon(Icons.chevron_right),
//               onTap: () {
//                 Navigator.push(
//                   context,
//                   MaterialPageRoute(
//                     builder: (_) => const ChangePasswordScreen(),
//                   ),
//                 );
//               },
//             ),
//
//             const Divider(),
//
//             // App Settings Section
//             const Padding(
//               padding: EdgeInsets.symmetric(horizontal: 16),
//               child: Text('APP SETTINGS', style: TextStyle(fontWeight: FontWeight.bold)),
//             ),
//             ListTile(
//               leading: const Icon(Icons.notifications),
//               title: const Text('Push Notifications'),
//               trailing: Switch(
//                 value: true,
//                 onChanged: (value) {},
//               ),
//             ),
//             ListTile(
//               leading: const Icon(Icons.dark_mode),
//               title: const Text('Dark Mode'),
//               trailing: Switch(
//                 value: false,
//                 onChanged: (value) {},
//               ),
//             ),
//
//             const Divider(),
//
//             // Legal Section
//             const Padding(
//               padding: EdgeInsets.symmetric(horizontal: 16),
//               child: Text('LEGAL', style: TextStyle(fontWeight: FontWeight.bold)),
//             ),
//             ListTile(
//               leading: const Icon(Icons.description, color: Colors.deepPurple),
//               title: const Text('Terms of Service'),
//               trailing: const Icon(Icons.chevron_right, color: Colors.grey),
//               onTap: () {
//                 Navigator.push(
//                   context,
//                   MaterialPageRoute(
//                     builder: (context) => const TermsOfServiceScreen(),
//                   ),
//                 );
//               },
//             ),
//             ListTile(
//               leading: const Icon(Icons.privacy_tip, color: Colors.deepPurple),
//               title: const Text('Privacy Policy'),
//               trailing: const Icon(Icons.chevron_right, color: Colors.grey),
//               onTap: () {
//                 Navigator.push(
//                   context,
//                   MaterialPageRoute(
//                     builder: (context) => const PrivacyPolicyScreen(),
//                   ),
//                 );
//               },
//             ),
//
//             const Divider(),
//
//             // Danger Zone
//             const Padding(
//               padding: EdgeInsets.symmetric(horizontal: 16),
//               child: Text('DANGER ZONE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
//             ),
//             ListTile(
//               leading: const Icon(Icons.delete_forever, color: Colors.red),
//               title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
//               trailing: const Icon(Icons.chevron_right),
//               onTap: () {
//                 _showDeleteAccountDialog(context);
//               },
//             ),
//             ListTile(
//               leading: const Icon(Icons.logout, color: Colors.red),
//               title: const Text('Logout', style: TextStyle(color: Colors.red)),
//               onTap: () {
//                 _logout(context);
//               },
//             ),
//
//             const SizedBox(height: 20),
//             Center(
//               child: Text(
//                 'Version 1.0.0',
//                 style: TextStyle(color: Colors.grey.shade500),
//               ),
//             ),
//             const SizedBox(height: 20),
//           ],
//         ),
//       ),
//     );
//   }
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
//   void _showDeleteAccountDialog(BuildContext context) {
//     showDialog(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
//         content: const Text('Are you sure? This action cannot be undone. All your data will be permanently deleted.'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context),
//             child: const Text('Cancel'),
//           ),
//           TextButton(
//             onPressed: () async {
//               // Add delete account logic here
//               Navigator.pop(context);
//             },
//             child: const Text('Delete', style: TextStyle(color: Colors.red)),
//           ),
//         ],
//       ),
//     );
//   }
// }