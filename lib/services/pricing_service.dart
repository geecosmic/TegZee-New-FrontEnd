import 'dart:math';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PricingService {
  static Map<String, dynamic>? _cachedRules;
  static DateTime? _cacheTime;
  static const int _cacheDurationMinutes = 5;

  // Get pricing rules from database (with caching)
  static Future<Map<String, dynamic>> _getRules() async {
    if (_cachedRules != null && _cacheTime != null) {
      if (DateTime.now().difference(_cacheTime!).inMinutes < _cacheDurationMinutes) {
        print('📦 Using cached pricing rules: $_cachedRules');

        return _cachedRules!;
      }
    }



    final supabase = Supabase.instance.client;
    final response = await supabase
        .from('pricing_rules')
        .select()
        .maybeSingle();  // ✅ Use maybeSingle() instead of limit(1).single()

    print('📊 Database response: $response');


    if (response == null) {
      // Return default values if no rules found
      return {
        'base_fare': 500,
        'per_km': 150,
        'per_minute': 30,
        'surge_multiplier': 1.0,
      };
    }


    _cachedRules = response;
    _cacheTime = DateTime.now();
    return response;
  }



  // Automatic surge based on time and day
  static double _getTimeBasedSurge() {
    final now = DateTime.now();
    final hour = now.hour;
    final isWeekend = now.weekday == 6 || now.weekday == 7; // Friday or Saturday

    // Morning rush hour (6am - 9am)
    if (hour >= 6 && hour <= 9) {
      return 1.3;
    }

    // Evening rush hour (5pm - 8pm)
    if (hour >= 17 && hour <= 20) {
      return 1.3;
    }

    // Late night weekends (Friday/Saturday 8pm - 2am)
    if (isWeekend && ((hour >= 20) || (hour <= 2))) {
      return 1.5;
    }

    // Late night weekdays (10pm - 5am)
    if (!isWeekend && (hour >= 22 || hour <= 5)) {
      return 1.2;
    }

    // Off-peak (mid-morning 9:30am - 11:30am, mid-afternoon 1pm - 3pm)
    if ((hour >= 9 && hour <= 11) || (hour >= 13 && hour <= 15)) {
      return 0.9; // Discount during slow hours
    }

    return 1.0; // Normal price
  }

  // Calculate price for a ride
  static Future<double> calculatePrice({
    required double distanceKm,
    required int estimatedMinutes,
  }) async {
    final rules = await _getRules();

    final baseFare = (rules['base_fare'] ?? 500).toDouble();
    final perKm = (rules['per_km'] ?? 150).toDouble();
    final perMinute = (rules['per_minute'] ?? 30).toDouble();
    final manualSurge = (rules['surge_multiplier'] ?? 1.0).toDouble();
    final timeSurge = _getTimeBasedSurge();

    // Use the higher of manual or time-based surge
    final finalSurge = manualSurge > timeSurge ? manualSurge : timeSurge;

    double price = baseFare + (distanceKm * perKm) + (estimatedMinutes * perMinute);
    return price * finalSurge;
  }

  // Calculate distance between two coordinates (Haversine formula)
  static double calculateDistance(LatLng pickup, LatLng dropoff) {
    const double earthRadius = 6371;

    double dLat = _toRadians(dropoff.latitude - pickup.latitude);
    double dLon = _toRadians(dropoff.longitude - pickup.longitude);

    double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(pickup.latitude)) * cos(_toRadians(dropoff.latitude)) *
            sin(dLon / 2) * sin(dLon / 2);

    double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  // Estimate travel time in minutes
  static int estimateMinutes(double distanceKm) {
    const double averageSpeedKmh = 20;
    return ((distanceKm / averageSpeedKmh) * 60).round();
  }

  static double _toRadians(double degrees) {
    return degrees * (pi / 180);
  }
}











