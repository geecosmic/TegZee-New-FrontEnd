import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

class RideTrackingService {
  RideTrackingService._();

  static final SupabaseClient supabase = Supabase.instance.client;

  /// Generates (or reuses) a tracking link for a ride.
  static Future<String> generateTrackingLink(String rideRequestId) async {
    try {
      // Check if a valid tracking link already exists
      final existing = await supabase
          .from('ride_tracking')
          .select('share_token, expires_at')
          .eq('ride_request_id', rideRequestId)
          .maybeSingle();

      if (existing != null) {
        final expiresAt = existing['expires_at'];

        if (expiresAt != null) {
          final expiry = DateTime.parse(expiresAt);

          if (expiry.isAfter(DateTime.now())) {
            return _trackingUrl(existing['share_token']);
          }
        }

        // Existing link expired → delete it
        await supabase
            .from('ride_tracking')
            .delete()
            .eq('ride_request_id', rideRequestId);
      }

      // Create a new token
      final token = _generateToken();

      await supabase.from('ride_tracking').insert({
        'ride_request_id': rideRequestId,
        'share_token': token,
        'created_at': DateTime.now().toIso8601String(),
        'expires_at': DateTime.now()
            .add(const Duration(hours: 24))
            .toIso8601String(),
      });

      return _trackingUrl(token);
    } catch (e) {
      print('RideTrackingService Error: $e');
      rethrow;
    }
  }

  static String _trackingUrl(String token) {
    return 'https://tegzee-tegzee-backend.hf.space/api/payments/track/$token';
  }

  static String _generateToken() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

    final random = Random.secure();

    return List.generate(
      32,
          (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static Future<void> deleteTrackingLink(String rideRequestId) async {
    try {
      await supabase
          .from('ride_tracking')
          .delete()
          .eq('ride_request_id', rideRequestId);
    } catch (e) {
      print(e);
    }
  }

  static Future<bool> hasTrackingLink(String rideRequestId) async {
    try {
      final data = await supabase
          .from('ride_tracking')
          .select('id')
          .eq('ride_request_id', rideRequestId)
          .maybeSingle();

      return data != null;
    } catch (_) {
      return false;
    }
  }
}