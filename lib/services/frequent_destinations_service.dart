import 'package:supabase_flutter/supabase_flutter.dart';

class FrequentDestinationsService {
  static final supabase = Supabase.instance.client;

  static Future<List<Map<String, dynamic>>> getFrequentDestinations(String userId) async {
    try {
      final response = await supabase
          .from('frequent_destinations')
          .select()
          .eq('user_id', userId)
          .order('visit_count', ascending: false)
          .limit(3);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error fetching frequent destinations: $e');
      return [];
    }
  }

  static Future<void> incrementVisitCount(String userId, String address, double lat, double lng) async {
    try {
      // Check if exists
      final existing = await supabase
          .from('frequent_destinations')
          .select()
          .eq('user_id', userId)
          .eq('address', address)
          .maybeSingle();

      if (existing != null) {
        // Update existing
        await supabase
            .from('frequent_destinations')
            .update({
          'visit_count': (existing['visit_count'] as int) + 1,
          'last_visited': DateTime.now().toIso8601String(),
        })
            .eq('id', existing['id']);
      } else {
        // Insert new
        await supabase.from('frequent_destinations').insert({
          'user_id': userId,
          'address': address,
          'latitude': lat,
          'longitude': lng,
          'visit_count': 1,
          'last_visited': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      print('Error incrementing visit count: $e');
    }
  }
}