
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/ride.dart';
import '../services/cache_service.dart';
import '../services/wallet_service.dart';

class RideService {
  static final supabase = Supabase.instance.client;

  // =============================================================
  // ADD NEW RIDE
  // =============================================================
  static Future<void> addRide(Ride ride) async {
    await supabase.from('rides').insert(ride.toMap());
  }

  // =============================================================
  // GET AVAILABLE RIDES (for Find Ride screen)
  // =============================================================
  static Future<List<Ride>> getAvailableRides({bool forceRefresh = false}) async {
    // Check cache first (if not forcing refresh)
    if (!forceRefresh) {
      final cachedRides = await CacheService().getCachedRides();
      if (cachedRides != null) {
        print('📦 Using ${cachedRides.length} cached rides');
        return cachedRides.map((data) => Ride.fromMap(data)).toList();
      }
    }

    print('🌐 Fetching fresh rides from Supabase');
    final response = await supabase
        .from('rides')
        .select()
        .gt('seatsAvailable', 0)
        .order('created_at', ascending: false);

    // Save to cache
    await CacheService().cacheRides(response);

    return response.map<Ride>((data) => Ride.fromMap(data)).toList();
  }

  // =============================================================
 // REFRESH RIDES (force fetch from server)
// =============================================================
  static Future<void> refreshRides() async {
    await getAvailableRides(forceRefresh: true);
  }

  // =============================================================
  // ATOMIC BOOK RIDE VIA SUPABASE FUNCTION
  // =============================================================
  static Future<bool> bookRide(String rideId, String paymentMethod) async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        print('❌ User not logged in');
        return false;
      }

      final result = await supabase.rpc('book_ride_new', params: {
        'p_ride_id': rideId,
        'p_passenger_id': user.id,
        'p_payment_method': paymentMethod,  // Add this
      });

      if (result == true) {
        print('✅ Booking success with payment: $paymentMethod');
        return true;
      } else {
        print('❌ No seats left or ride not found');
        return false;
      }
    } catch (e, stack) {
      print('❌ Atomic booking failed: $e');
      return false;
    }
  }

  // =============================================================
  // GET RIDES I OFFERED (as driver)
  // =============================================================
  static Future<List<Ride>> getMyOfferedRides(String uid) async {
    final response = await supabase
        .from('rides')
        .select()
        .eq('driverUid', uid)
        .order('created_at', ascending: false);

    return response.map<Ride>((data) => Ride.fromMap(data)).toList();
  }

  // =============================================================
  // GET BOOKED RIDES (as passenger)
  // =============================================================
  static Future<List<Ride>> getMyBookedRides(String uid) async {
    try {
      final response = await supabase
          .from('bookings')
          .select('rides(*)')
          .eq('passenger_id', uid)
          .order('created_at', ascending: false);

      // The query returns a list of maps like { rides: { ... } }
      final rides = response
          .where((item) => item['rides'] != null)
          .map<Ride>((item) => Ride.fromMap(item['rides']))
          .toList();

      return rides;
    } catch (e) {
      print('Error loading booked rides: $e');
      return [];
    }
  }

  // =============================================================
  // GET CANCELLED RIDES
  // (requires a "status" column in rides or bookings table)
  // =============================================================
  static Future<List<Ride>> getMyCancelledRides(String uid) async {
    try {
      final response = await supabase
          .from('bookings')
          .select('rides(*)')
          .eq('passenger_id', uid)
          .eq('status', 'cancelled')
          .order('created_at', ascending: false);

      final rides = response
          .where((item) => item['rides'] != null)
          .map<Ride>((item) => Ride.fromMap(item['rides']))
          .toList();

      return rides;
    } catch (e) {
      print('Error loading cancelled rides: $e');
      return [];
    }
  }

  // =============================================================
  // FETCH MY RAW BOOKING RECORDS (optional helper)
  // =============================================================
  static Future<List<Map<String, dynamic>>> getMyBookingsRaw() async {
    final user = supabase.auth.currentUser;
    if (user == null) return [];
    return await supabase
        .from('bookings')
        .select('*, rides(*)')
        .eq('passenger_id', user.id);
  }

  // =============================================================
  //   // Passenger cancels their booking
  // =============================================================

  static Future<bool> cancelBooking(String bookingId, String rideId) async {
    try {
      // Delete the booking
      await supabase
          .from('bookings')
          .delete()
          .eq('id', bookingId);

      // Increase seatsAvailable back by 1
      final ride = await supabase
          .from('rides')
          .select('seatsAvailable')
          .eq('id', rideId)
          .single();

      final int currentSeats = ride['seatsAvailable'];

      await supabase
          .from('rides')
          .update({'seatsAvailable': currentSeats + 1})
          .eq('id', rideId);

      print('✅ Booking deleted. Seat added back.');
      return true;
    } catch (e) {
      print('❌ Failed to cancel booking: $e');
      return false;
    }
  }


  // =============================================================
  //   // Driver cancels their offer
  // =============================================================

  static Future<bool> cancelOffer(String rideId) async {
    try {
      // First, cancel all confirmed bookings for this ride
      await supabase
          .from('bookings')
          .update({'status': 'cancelled'})
          .eq('ride_id', rideId)
          .eq('status', 'confirmed');

      // Then cancel the ride
      await supabase
          .from('rides')
          .update({'status': 'cancelled'})
          .eq('id', rideId);

      print('✅ Ride and all its bookings cancelled');
      return true;
    } catch (e) {
      print('❌ Failed to cancel offer: $e');
      return false;
    }
  }


  // =============================================================
  //   // Complete Ride
  // =============================================================

  static Future<bool> completeRide(String rideId, {String paymentMethod = 'cash'}) async {
    try {
      final ride = await supabase
          .from('rides')
          .select('price, driverUid')
          .eq('id', rideId)
          .single();

      final double ridePrice = (ride['price'] as num).toDouble();
      final String driverId = ride['driverUid'];

      final bookings = await supabase
          .from('bookings')
          .select('passenger_id')
          .eq('ride_id', rideId)
          .eq('status', 'confirmed');

      final int passengerCount = bookings.length;
      final double totalPayment = ridePrice * passengerCount;

      if (paymentMethod == 'wallet') {
        // Process each passenger
        for (var booking in bookings) {
          final passengerId = booking['passenger_id'];

          // Get passenger's balance
          final passengerBalance = await WalletService.getBalance(passengerId);

          if (passengerBalance >= ridePrice) {
            // Deduct from passenger
            final deductSuccess = await WalletService.deductFunds(
                passengerId,
                ridePrice,
                'Ride payment: $rideId'
            );
            print('💰 Passenger $passengerId deducted: $deductSuccess');
          } else {
            print('⚠️ Passenger $passengerId has insufficient funds');
          }
        }

        // Credit driver
        final addSuccess = await WalletService.addFunds(
            driverId,
            totalPayment,
            'Ride earnings: $rideId'
        );
        print('✅ Driver $driverId credited: $addSuccess');
        print('✅ Ride completed. Driver earned ₦$totalPayment (Wallet)');
      } else {
        // Cash payment
        print('✅ Ride completed. Driver received ₦$totalPayment (Cash)');
      }

      await supabase
          .from('rides')
          .update({'status': 'completed'})
          .eq('id', rideId);

      return true;

    } catch (e) {
      print('❌ Failed to complete ride: $e');
      return false;
    }
  }
}
