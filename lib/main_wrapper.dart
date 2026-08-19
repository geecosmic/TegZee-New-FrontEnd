import 'package:flutter/material.dart';
import 'package:ridefi/pilot/driver_dashboard.dart';
import 'package:ridefi/profile/settings_screen.dart';
import 'package:ridefi/ride/saved_places_screen.dart';
import 'package:ridefi/widgets/theme.dart';
import 'account_screen.dart';
import 'auth/auth_service.dart';
import 'home.dart';
import 'referral/referral_screen.dart';
import 'profile/profile_screen.dart';

class MainWrapper extends StatefulWidget {
  final AppUser user;
  const MainWrapper({super.key, required this.user});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _selectedIndex = 0;





  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(user: widget.user),
      SettingsScreen(user: widget.user),
      AccountScreen(user: widget.user),
      // ProfileScreen(user: widget.user),
      if (widget.user.userType == 'driver') DriverDashboard(user: widget.user),

    ];

    // Fix: Reset index if out of bounds
    if (_selectedIndex >= pages.length) {
      _selectedIndex = 0;
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      extendBodyBehindAppBar: true,
      extendBody: true,
      appBar: AppBar(
          title:
          Text('TegZee'),
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.bookmark_border, color: Colors.white),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SavedPlacesScreen(user: widget.user),
                  ),
                );
              },
              tooltip: 'Saved Places',
            ),
          ],
      ),

      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppTheme.backgroundGradient,
        ),
        child: pages[_selectedIndex],
      ),




      bottomNavigationBar: Padding(
        padding: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF16213E),

            borderRadius: BorderRadius.circular(30),

            // ✅ BORDER ADDED HERE
            border: Border.all(
              // color: Colors.purple,
              color:Color(0xFF9F67FF),
              width: 1.5,
            ),

            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.25),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),

          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BottomNavigationBar(
              currentIndex: _selectedIndex,
              backgroundColor: Colors.transparent,
              elevation: 0,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: Colors.white,
              unselectedItemColor: Colors.purple,
              onTap: (index) => setState(() => _selectedIndex = index),
              items: [
                const BottomNavigationBarItem(
                  icon: Icon(Icons.home),
                  label: 'Home',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.settings_applications_sharp),
                  label: 'Settings',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.account_circle),
                  label: 'Account',
                ),

                if (widget.user.userType == 'driver')
                const BottomNavigationBarItem(
                  icon: Icon(Icons.manage_accounts_sharp),
                  label: 'Dashboard',
                ),
              ],
            ),
          ),
        ),
      ),

      );
  }}




