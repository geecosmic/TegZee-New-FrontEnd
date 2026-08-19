import 'dart:math';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PopularPlacesService {
  static final supabase = Supabase.instance.client;

  static Future<List<Map<String, dynamic>>> getPopularPlaces(LatLng userLocation) async {
    try {
      print('🔍 Fetching closest popular places...');
      print('📍 User location: ${userLocation.latitude}, ${userLocation.longitude}');

      // Use PostGIS query to get 3 closest places within 50km
      final response = await supabase.rpc('get_nearby_popular_places', params: {
        'user_lat': userLocation.latitude,
        'user_lng': userLocation.longitude,
        'radius_km': 50,
      });

      print('🔍 Database returned: ${response.length} places');

      if (response.isEmpty) {
        print('⚠️ No places found within 50km!');
        return [];
      }

      for (var place in response) {
        print('📍 ${place['name']} - ${place['distance'].toStringAsFixed(2)} km away');
      }

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('❌ Error fetching popular places: $e');
      return [];
    }
  }
}