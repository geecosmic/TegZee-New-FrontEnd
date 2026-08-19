import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CacheService {
  static final CacheService _instance = CacheService._internal();

  factory CacheService() => _instance;

  CacheService._internal();

  static const String _userProfileKey = 'user_profile';
  static const String _ridesKey = 'cached_rides';
  static const String _lastFetchKey = 'last_fetch_time';

  // Save user profile to cache
  Future<void> cacheUserProfile(Map<String, dynamic> profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userProfileKey, jsonEncode(profile));
  }

  // Get cached user profile
  Future<Map<String, dynamic>?> getCachedUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_userProfileKey);
    if (data != null) {
      return jsonDecode(data);
    }
    return null;
  }

  // Save rides with timestamp
  Future<void> cacheRides(List<dynamic> rides) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ridesKey, jsonEncode(rides));
    await prefs.setInt(_lastFetchKey, DateTime
        .now()
        .millisecondsSinceEpoch);
  }

  // Get cached rides if less than 30 seconds old
  Future<List<dynamic>?> getCachedRides() async {
    final prefs = await SharedPreferences.getInstance();

    final lastFetch = prefs.getInt(_lastFetchKey);
    if (lastFetch == null) return null;

    final now = DateTime
        .now()
        .millisecondsSinceEpoch;
    final isExpired = (now - lastFetch) > 30000; // 30 seconds

    if (isExpired) return null;

    final String? data = prefs.getString(_ridesKey);
    if (data != null) {
      return jsonDecode(data);
    }
    return null;
  }

  // Clear cache on logout
  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userProfileKey);
    await prefs.remove(_ridesKey);
    await prefs.remove(_lastFetchKey);
  }

// ====================RECENT LOCATIONS=============================================

  static const String _recentLocationsKey = 'recent_locations_';

  Future<void> cacheRecentLocations(String userId,
      List<Map<String, dynamic>> locations) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        '${_recentLocationsKey}$userId', jsonEncode(locations));
    await prefs.setInt('${_recentLocationsKey}${userId}_time', DateTime
        .now()
        .millisecondsSinceEpoch);
  }

  Future<List<Map<String, dynamic>>?> getCachedRecentLocations(
      String userId) async {
    final prefs = await SharedPreferences.getInstance();

    final lastFetch = prefs.getInt('${_recentLocationsKey}${userId}_time');
    if (lastFetch == null) return null;

    // Cache expires after 5 minutes
    final isExpired = DateTime
        .now()
        .millisecondsSinceEpoch - lastFetch > 300000;
    if (isExpired) return null;

    final String? data = prefs.getString('${_recentLocationsKey}$userId');
    if (data != null) {
      return List<Map<String, dynamic>>.from(jsonDecode(data));
    }
    return null;
  }

  void clearRecentLocationsCache(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('${_recentLocationsKey}$userId');
    await prefs.remove('${_recentLocationsKey}${userId}_time');
  }


// ===============CAROUSEL CACHING========================================================

  static const String _carouselCacheKey = 'cached_carousel';

  Future<void> cacheCarouselItems(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(items);
    await prefs.setString(_carouselCacheKey, jsonString);
  }

  Future<List<Map<String, dynamic>>?> getCachedCarouselItems() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_carouselCacheKey);
    if (jsonString != null) {
      return List<Map<String, dynamic>>.from(jsonDecode(jsonString));
    }
    return null;
  }

  void clearCarouselCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_carouselCacheKey);
  }


// Popular Places =====================================================


// Add to cache_service.dart
  static const String _popularPlacesKey = 'popular_places';
  static const String _popularPlacesTimeKey = 'popular_places_time';

  Future<void> cachePopularPlaces(List<Map<String, dynamic>> places) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_popularPlacesKey, jsonEncode(places));
    await prefs.setInt(_popularPlacesTimeKey, DateTime
        .now()
        .millisecondsSinceEpoch);
  }

  Future<List<Map<String, dynamic>>?> getCachedPopularPlaces() async {
    final prefs = await SharedPreferences.getInstance();

    final lastFetch = prefs.getInt(_popularPlacesTimeKey);
    if (lastFetch == null) return null;

    // Cache expires after 30 minutes
    final isExpired = DateTime
        .now()
        .millisecondsSinceEpoch - lastFetch > 1800000;
    if (isExpired) return null;

    final String? data = prefs.getString(_popularPlacesKey);
    if (data != null) {
      return List<Map<String, dynamic>>.from(jsonDecode(data));
    }
    return null;
  }

  void clearPopularPlacesCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_popularPlacesKey);
    await prefs.remove(_popularPlacesTimeKey);
  }

}