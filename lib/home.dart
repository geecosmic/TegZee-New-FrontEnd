import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lottie/lottie.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:ridefi/referral/referral_screen.dart';
import 'package:ridefi/ride/later_ride_request_screen.dart';
import 'package:ridefi/ride/ride_request_screen.dart';
import 'package:ridefi/ride/track_ride_screen.dart';
import 'package:ridefi/services/cache_service.dart';
import 'package:ridefi/services/notification_service.dart';
import 'package:ridefi/services/popular_places_service.dart';
import 'package:ridefi/webview_screen.dart';
import 'package:ridefi/widgets/snackbar_screen.dart';
import 'package:ridefi/widgets/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'help_screen.dart';

class HomePage extends StatefulWidget {
  final AppUser user;
  const HomePage({super.key, required this.user});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static List<Map<String, dynamic>>? _cachedCarouselItems;
  static DateTime? _carouselCacheTimestamp;
  static const Duration _cacheDuration = Duration(minutes: 30);
  static Future<List<Map<String, dynamic>>>? _cachedRecentLocationsFuture;

  @override
  void initState() {
    super.initState();
    _listenForCarouselUpdates();
    _listenToRecentLocationsChanges();
  }

  bool get _isCarouselCacheValid {
    if (_cachedCarouselItems == null || _carouselCacheTimestamp == null)
      return false;
    return DateTime.now().difference(_carouselCacheTimestamp!) < _cacheDuration;
  }

  Future<List<Map<String, dynamic>>> _getCarouselItems() async {
    if (_isCarouselCacheValid) {
      print('🎠 Using cached carousel items');
      return _cachedCarouselItems!;
    }
    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('carousel_items')
          .select()
          .eq('is_active', true)
          .order('sort_order');
      _cachedCarouselItems = List<Map<String, dynamic>>.from(response);
      _carouselCacheTimestamp = DateTime.now();
      print('🎠 Carousel items loaded: ${_cachedCarouselItems!.length}');
      return _cachedCarouselItems!;
    } catch (e) {
      print('Error loading carousel: $e');
      rethrow;
    }
  }

  void _listenForCarouselUpdates() {
    Supabase.instance.client
        .channel('carousel_updates')
        .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'carousel_items',
      callback: (payload) {
        print('🔄 Carousel updated, clearing cache...');
        _cachedCarouselItems = null;
        _carouselCacheTimestamp = null;
        if (mounted) setState(() {});
      },
    )
        .subscribe();
  }

  void _listenToRecentLocationsChanges() {
    Supabase.instance.client
        .channel('recent_locations_${widget.user.uid}')
        .onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'recent_locations',
      callback: (payload) {
        print('🔄 New recent location added');
        _cachedRecentLocationsFuture = null;
        CacheService().clearRecentLocationsCache(widget.user.uid);
        if (mounted) setState(() {});
      },
    )
        .subscribe();
  }

  Future<List<Map<String, dynamic>>> _getRecentLocationsWithCache() async {
    if (_cachedRecentLocationsFuture == null) {
      _cachedRecentLocationsFuture = _getRecentLocations();
    }
    return _cachedRecentLocationsFuture!;
  }

  Future<List<Map<String, dynamic>>> _getRecentLocations() async {
    final cached = await CacheService().getCachedRecentLocations(
        widget.user.uid);
    if (cached != null) {
      print('📦 Using cached recent locations');
      return cached;
    }
    print('🌐 Fetching recent locations from database');
    final supabase = Supabase.instance.client;
    final response = await supabase
        .from('recent_locations')
        .select('pickup_address, dropoff_address')
        .eq('user_id', widget.user.uid)
        .order('created_at', ascending: false)
        .limit(2);
    final locations = List<Map<String, dynamic>>.from(response);
    await CacheService().cacheRecentLocations(widget.user.uid, locations);
    return locations;
  }

  Future<String> _getCurrentLocationAddress() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude);
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        String address = place.street?.isNotEmpty == true
            ? place.street!
            : place.subLocality?.isNotEmpty == true
            ? place.subLocality!
            : place.locality?.isNotEmpty == true
            ? place.locality!
            : 'Current Location';
        return address;
      }
      return 'Current Location';
    } catch (e) {
      print('Error getting current location: $e');
      return 'Current Location';
    }
  }

  void _prefillLocations(BuildContext context,
      {required String pickup, required String dropoff}) async {
    String finalPickup = pickup;
    if (finalPickup.isEmpty) {
      finalPickup = await _getCurrentLocationAddress();
    }
    if (finalPickup.isNotEmpty && finalPickup != 'Current Location') {
      _saveRecentLocation(finalPickup);
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            RideRequestScreen(
              user: widget.user,
              prefillPickup: finalPickup,
              prefillDropoff: dropoff,
            ),
      ),
    );
  }

  Widget _buildPopularPlace(String title, String subtitle,
      {required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),

      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      // Reduced padding
      // padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppTheme.cardBg,
        border: Border.all(color: Colors.deepPurple.shade200),
      ),
      child: ListTile(
        leading: const Icon(Icons.star, color: Colors.orange),
        title: Text(title, style: const TextStyle(
            fontWeight: FontWeight.bold, color: Colors.white)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white70)),
        trailing: const Icon(
            Icons.arrow_forward_ios, size: 16, color: Colors.white),
        onTap: onTap,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _getPopularPlaces() async {
    final cached = await CacheService().getCachedPopularPlaces();
    if (cached != null) {
      print('📦 Using cached popular places');
      return cached;
    }
    print('📍 Getting user location...');
    final location = await _getCurrentLocation();
    final places = await PopularPlacesService.getPopularPlaces(location);
    await CacheService().cachePopularPlaces(places);
    return places;
  }

  Future<LatLng> _getCurrentLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition();
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      return const LatLng(6.5244, 3.3792);
    }
  }


  Future<void> _saveRecentLocation(String location) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> recentLocations = prefs.getStringList('recent_locations') ??
        [];
    recentLocations.remove(location);
    recentLocations.insert(0, location);
    if (recentLocations.length > 5) {
      recentLocations = recentLocations.sublist(0, 5);
    }
    await prefs.setStringList('recent_locations', recentLocations);
  }

  void refreshRecentLocations() {
    _cachedRecentLocationsFuture = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  // Search Bar
                  GestureDetector(
                    onTap: () =>
                        Navigator.push(context,
                            MaterialPageRoute(builder: (_) =>
                                RideRequestScreen(user: widget.user))),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: AppTheme.primaryColor
                            .withOpacity(0.4),
                            blurRadius: 15,
                            offset: const Offset(0, 6))
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search, color: Colors.white,
                              size: 26),
                          const SizedBox(width: 12),
                          const Expanded(child: Text("Let's Go!",
                              style: TextStyle(fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white))),
                          GestureDetector(
                            onTap: () =>
                                Navigator.push(context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            LaterRideRequestScreen(
                                                user: widget.user))),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(color: Colors.white,
                                  borderRadius: BorderRadius.circular(30)),
                              child: const Row(
                                children: [
                                  Icon(Icons.calendar_today, size: 18,
                                      color: Color(0xFF4C1D95)),
                                  SizedBox(width: 6),
                                  Text("Later", style: TextStyle(
                                      color: Color(0xFF4C1D95),
                                      fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ===============Recent Locations==============================================================

                  Text("Recent Locations", style: AppTheme.titleLarge),
                  const SizedBox(height: 12),
                  FutureBuilder(
                    future: _getRecentLocationsWithCache(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          _cachedRecentLocationsFuture == null) {
                        return const SizedBox.shrink();
                      }
                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return _buildEmptyRecentLocations();
                      }
                      final locations = snapshot.data!;
                      return Column(
                        children: locations.map((loc) =>
                            _buildRecentLocation(
                              loc['pickup_address']
                                  ?.split(',')
                                  .first ?? 'Pickup',
                              loc['dropoff_address'] ?? 'Destination',
                              onTap: () =>
                                  _prefillLocations(
                                      context, pickup: "",
                                      dropoff: loc['dropoff_address'] ?? ''),
                            )).toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  // =========================first carousel display ===============================
                  const Text(
                    "Move freely. Arrive simply",
                    style:AppTheme.titleLarge ,
                  ),
                  const SizedBox(height: 12),
                  _buildImageCarousel(),
                  const SizedBox(height: 24),

                  // ========================================Popular Places ==============================
                  const Text("Popular Places", style: AppTheme.titleLarge),

                  const SizedBox(height: 10),
                  FutureBuilder(
                    future: _getPopularPlaces(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      final places = snapshot.data!;
                      return Column(
                        children: places.map((place) =>
                            _buildPopularPlace(
                              place['name'],
                              place['address'],
                              onTap: () =>
                                  _prefillLocations(
                                      context, pickup: "",
                                      dropoff: place['address']),
                            )).toList(),
                      );
                    },
                  ),
                  // Second Carousel - Local content
                  const SizedBox(height: 24),
                  // Second Carousel



                  // Carousel
                  // Text("Explore TegZee", style: AppTheme.headlineMedium),
                  Text("Explore TegZee", style: AppTheme.titleLarge),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 160,
                    child: FutureBuilder(
                      future: _getCarouselItems(),
                      builder: (context, snapshot) {
                        // if (snapshot.connectionState == ConnectionState.waiting &&
                        //     _cachedCarouselItems == null) {
                        //   return const Center(child: CircularProgressIndicator());
                        // }

                        if (snapshot.connectionState == ConnectionState.waiting &&
                            _cachedCarouselItems == null) {
                          return Center(
                            child: Lottie.asset(
                              'assets/animations/loading.json',
                              width: 80,
                              height: 80,
                            ),
                          );
                        }

                        if (snapshot.hasError) {
                          return const Center(child: Text('Failed to load explore items'));
                        }
                        final items = snapshot.data ?? _cachedCarouselItems ?? [];
                        return ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return _buildDynamicCarouselCard(
                              item['title'] ?? '',
                              item['image_url'] ?? '',
                              onTap: () async {
                                final actionType = item['action_type'];
                                final actionData = item['action_data'] ?? '';

                                if (actionType == 'webview') {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => WebViewScreen(url: actionData)
                                    ),
                                  );
                                } else if (actionType == 'url') {
                                  final Uri url = Uri.parse(actionData);
                                  if (await canLaunchUrl(url)) {
                                    await launchUrl(url);
                                  }
                                } else if (actionType == 'push_notification') {
                                  // Trigger notification permission or send test
                                  await NotificationService.requestPermission();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Notifications enabled!'))
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Coming soon!'))
                                  );
                                }
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),

                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyRecentLocations() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Icon(Icons.history, color: AppTheme.accentTeal, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('No recent trips yet', style: AppTheme.popularPlaceTitle),
                Text('Complete a ride to see your destinations here',
                    style: AppTheme.popularPlaceSubtitle),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentLocation(String title, String subtitle,
      {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.primaryColor.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.access_time, color: AppTheme.accentTeal, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.popularPlaceTitle),
                  Text(subtitle, style: AppTheme.popularPlaceSubtitle),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 18,
                color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildImageCarousel() {
    final List<Map<String, dynamic>> items = [


      {
        'title': 'Track Your Rides',
        'subtitle': 'Live driver location',
        'image': 'assets/images/track.png',
        'onTap': () async {
          final supabase = Supabase.instance.client;
          final activeRide = await supabase
              .from('active_rides')
              .select('*, ride_request_id')
              .eq('passenger_id', widget.user.uid)
              .neq('status', 'completed')
              .neq('status', 'cancelled')
              .maybeSingle();

          if (activeRide == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No active ride to track'),
                backgroundColor: Colors.orange,
              ),
            );
            return;
          }

          final driver = await supabase
              .from('profiles')
              .select('displayName, phone, car_model, car_color, license_plate')
              .eq('uid', activeRide['driver_id'])
              // .single();
              .maybeSingle();

          if (!context.mounted) return;

          if (driver == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Driver not found'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TrackRideScreen(
                user: widget.user,  // ✅ Pass the user
                rideRequestId: activeRide['ride_request_id'],
                pickupAddress: activeRide['pickup_address'] ?? '',
                dropoffAddress: activeRide['dropoff_address'] ?? '',
                driverId: activeRide['driver_id'] ?? '',
                driverName: driver['displayName'] ?? 'Driver',
                driverPhone: driver['phone'] ?? '',
                driverCarModel: driver['car_model'] ?? 'Standard Car',
                driverCarColor: driver['car_color'] ?? '',
                driverLicensePlate: driver['license_plate'] ?? '',
                pickupLat: (activeRide['pickup_lat'] ?? 0).toDouble(),
                pickupLng: (activeRide['pickup_lng'] ?? 0).toDouble(),
              ),
            ),
          );
        },
      },




      {
        'title': 'Book Rides',
        'subtitle': 'Drivers near you',
        'image': 'assets/images/book.png',
        'onTap': () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => LaterRideRequestScreen(user: widget.user)),
          );
        },
      },

      {
        'title': 'Rate Our App',
        'subtitle': 'You rate, we iterate.',
        'image': 'assets/images/rate.png',
        'onTap': () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => LaterRideRequestScreen(user: widget.user)),
          );
        },
      },

      {
        'title': 'Help Center',
        'subtitle': 'FAQs & Support',
        'image': 'assets/images/help_center.png',
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => HelpScreen())),
      },


      {
        'title': 'Notifications',
        'subtitle': 'Stay updated',
        'image': 'assets/images/notifications.png',
        'onTap': () async {
          final status = await OneSignal.Notifications.permission;

          if (status == true) {
            SnackbarScreen.showInfo(context, message: 'Notifications already enabled');

          } else {
            final result = await OneSignal.Notifications.requestPermission(true);
            if (result == true) {
              SnackbarScreen.showSuccess(context, message: 'Notifications enabled!');
            } else {
              SnackbarScreen.showError(context, message: 'Permission denied');
            }
          }
        },
      },

      // {
      //   'title': 'Fast Pickup',
      //   'subtitle': 'Drivers near you',
      //   'image': 'assets/images/send.png',
      //   'onTap': () {
      //     Navigator.push(
      //       context,
      //       MaterialPageRoute(builder: (context) => SendPackageScreen()),
      //     );
      //   },
      // },




    ];

    return SizedBox(
      height: 100,
      // width:100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return GestureDetector(
            onTap: item['onTap'],
            child: Container(
              width: 150,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                image: DecorationImage(
                  // image: NetworkImage(item['image']),
                  image: AssetImage(item['image']),
                  fit: BoxFit.cover,
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black.withOpacity(0.7), Colors.transparent],
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title'],
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item['subtitle'],
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDynamicCarouselCard(String text, String imageUrl,
      {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 250,
        margin: const EdgeInsets.only(right: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Image.asset(
                    'assets/images/logo_ish.png',
                    fit: BoxFit.cover,
                  );
                },
                errorBuilder: (_, __, ___) => Image.asset(
                  'assets/images/logo-ish.png',
                  fit: BoxFit.cover,
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 12,
                right: 12,
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget _buildDynamicCarouselCard(String text, String imageUrl,
  //     {required VoidCallback onTap}) {
  //   return GestureDetector(
  //     onTap: onTap,
  //     child: Container(
  //       width: 250,
  //       margin: const EdgeInsets.only(right: 12),
  //       child: ClipRRect(
  //         borderRadius: BorderRadius.circular(16),
  //         child: Stack(
  //           fit: StackFit.expand,
  //           children: [
  //             Image.network(imageUrl, fit: BoxFit.cover,
  //                 errorBuilder: (_, __, ___) =>
  //                     Container(color: Colors.grey[800])),
  //             Container(decoration: const BoxDecoration(
  //                 gradient: LinearGradient(begin: Alignment.bottomCenter,
  //                     end: Alignment.topCenter,
  //                     colors: [Colors.black87, Colors.transparent]))),
  //             Positioned(bottom: 12,
  //                 left: 12,
  //                 right: 12,
  //                 child: Text(text, style: const TextStyle(color: Colors.white,
  //                     fontSize: 16,
  //                     fontWeight: FontWeight.bold))),
  //           ],
  //         ),
  //       ),
  //     ),
  //   );
  // }
}
