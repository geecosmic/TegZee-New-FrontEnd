import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/saved_place.dart';

class SavedPlacesService {
  static final supabase = Supabase.instance.client;

  static Future<List<SavedPlace>> getSavedPlaces(String userId) async {
    final response = await supabase
        .from('saved_places')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: true);

    return response.map<SavedPlace>((data) => SavedPlace.fromMap(data)).toList();
  }

  static Future<void> savePlace({
    required String userId,
    required String placeType,
    String? name,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    await supabase.from('saved_places').insert({
      'user_id': userId,
      'place_type': placeType,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
    });
  }

  static Future<void> updatePlace({
    required String id,
    String? name,
    String? address,
    double? latitude,
    double? longitude,
  }) async {
    final Map<String, dynamic> updates = {};
    if (name != null) updates['name'] = name;
    if (address != null) updates['address'] = address;
    if (latitude != null) updates['latitude'] = latitude;
    if (longitude != null) updates['longitude'] = longitude;

    await supabase
        .from('saved_places')
        .update(updates)
        .eq('id', id);
  }

  static Future<void> deletePlace(String id) async {
    await supabase.from('saved_places').delete().eq('id', id);
  }

  static Future<bool> hasHome(String userId) async {
    final response = await supabase
        .from('saved_places')
        .select()
        .eq('user_id', userId)
        .eq('place_type', 'home')
        .maybeSingle();
    return response != null;
  }

  static Future<bool> hasWork(String userId) async {
    final response = await supabase
        .from('saved_places')
        .select()
        .eq('user_id', userId)
        .eq('place_type', 'work')
        .maybeSingle();
    return response != null;
  }
}