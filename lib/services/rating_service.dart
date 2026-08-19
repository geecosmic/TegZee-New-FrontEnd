import 'package:supabase_flutter/supabase_flutter.dart';

class RatingService {
  static final supabase = Supabase.instance.client;

  // Submit a rating
  static Future<bool> submitRating({
    required String rideId,
    required String fromUserId,
    required String toUserId,
    required int rating,
    required String comment,
  }) async {
    try {
      // Ensure rating is a valid integer between 1-5
      if (rating < 1 || rating > 5) {
        print('Invalid rating: $rating');
        return false;
      }

      // print('Submitting rating: $rating');
      // print('Attempting to insert rating...');
      // print('ride_id: $rideId');
      // print('from_user_id: $fromUserId');
      // print('to_user_id: $toUserId');
      // print('rating: $rating');

      // Insert the new rating
      await supabase.from('ratings').insert({
        'ride_id': rideId,
        'from_user_id': fromUserId,
        'to_user_id': toUserId,
        'rating': rating,
        'comment': comment,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

      // Get the active_ride record to know which column to update
      final activeRide = await supabase
          .from('active_rides')
          .select('passenger_id, driver_id')
          .eq('id', rideId)
          .single();

      // Determine if the rater is passenger or driver
      final isPassenger = (activeRide['passenger_id'] == fromUserId);
      final column = isPassenger ? 'passenger_rated' : 'driver_rated';

      // Mark the ride as rated
      await supabase
          .from('active_rides')
          .update({column: true})
          .eq('id', rideId);

      // === FIXED: Incremental average update (no more NaN + more efficient) ===
      final profileRes = await supabase
          .from('profiles')
          .select('avg_rating, total_ratings')
          .eq('uid', toUserId)
          .single();

      final double currentAvg = (profileRes['avg_rating'] ?? 0).toDouble();
      final int currentTotal = (profileRes['total_ratings'] ?? 0) as int;

      final int newTotal = currentTotal + 1;
      final double newAvg = currentTotal == 0
          ? rating.toDouble()
          : (currentAvg * currentTotal + rating) / newTotal;

      await supabase
          .from('profiles')
          .update({
        'avg_rating': newAvg,
        'total_ratings': newTotal,
      })
          .eq('uid', toUserId);

      return true;
    } catch (e) {
      print('Error submitting rating: $e');
      return false;
    }
  }

  // Get user's average rating (unchanged)
  static Future<double> getUserRating(String userId) async {
    try {
      final response = await supabase
          .from('profiles')
          .select('avg_rating')
          .eq('uid', userId)
          .single();
      return (response['avg_rating'] ?? 0).toDouble();
    } catch (e) {
      return 0;
    }
  }
}





