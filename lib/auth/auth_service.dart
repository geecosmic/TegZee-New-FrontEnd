// import 'package:firebase_auth/firebase_auth.dart' as OneSignal;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart'; // for AppUser model

class AuthService {
  static final supabase = Supabase.instance.client;
  static AppUser? currentUser;

  // =============================================================
  // Register user
  // =============================================================
  static Future<AppUser> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    // 1️⃣ Create auth user
    final result = await supabase.auth.signUp(
      email: email,
      password: password,
      data: {'displayName': name},
    );

    final userId = result.user?.id;
    if (userId == null) throw Exception('Registration failed');

    // 2️⃣ Get FCM token
    // String? fcmToken;
    // try {
    //   fcmToken = await FirebaseMessaging.instance.getToken();
    //   print('🔑 Got FCM token: $fcmToken');
    // } catch (e) {
    //   print('❌ Failed to get FCM token: $e');
    // }

    // 3️⃣ Create user with FCM token
    final user = AppUser.create(
      uid: userId,
      displayName: name,
      email: email,
      phone: phone,
      // fcmToken: fcmToken,
    );

    await supabase.from('profiles').insert(user.toMap());

    // ✅ ADD ONESIGNAL ID HERE
    final subscriptionId = OneSignal.User.pushSubscription.id;

    if (subscriptionId != null && subscriptionId.isNotEmpty) {
      await supabase
          .from('profiles')
          .update({'subscription_id': subscriptionId})
          .eq('uid', result.user!.id);
    }
    // print('✅ Profile created for user: $userId');

    currentUser = user;
    return user;
  }

  // =============================================================
  // Login user
  // =============================================================
  static Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    final result = await supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );

    final profile = await supabase
        .from('profiles')
        .select()
        .eq('uid', result.user!.id)
        .single();

    // ✅ ADD ONESIGNAL ID HERE
    final onesignalId = await OneSignal.User.getOnesignalId();
    if (onesignalId != null) {
      await supabase
          .from('profiles')
          .update({'onesignal_id': onesignalId})
          .eq('uid', result.user!.id);
    }

    final user = AppUser.fromMap(profile);
    currentUser = user;
    return user;
  }

  // =============================================================
  // Get current user
  // =============================================================
  static Future<AppUser?> getCurrentUser() async {
    final session = supabase.auth.currentSession;
    if (session == null) return null;

    try {
      final profile = await supabase
          .from('profiles')
          .select()
          .eq('uid', session.user.id)
          .single();
      return AppUser.fromMap(profile);
    } catch (_) {
      return null;
    }
  }

  // =============================================================
  // Logout
  // =============================================================
  static Future<void> logout() async {
    await supabase.auth.signOut();
    currentUser = null;
  }
}


















// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import '../referral/referral_screen.dart'; // for AppUser model
//
// class AuthService {
//   static final supabase = Supabase.instance.client;
//   static AppUser? currentUser;
//
//   // =============================================================
//   // Register user
//   // =============================================================
//   static Future<AppUser> register({
//     required String name,
//     required String email,
//     required String password,
//   }) async {
//     final result = await supabase.auth.signUp(
//       email: email,
//       password: password,
//       data: {'display_name': name},
//     );
//     final userId = result.user?.id;
//     if (userId == null) throw Exception('Registration failed');
//
//     final user = AppUser.create(
//       uid: userId,
//       displayName: name,
//       email: email,
//     );
//
//     await supabase.from('profiles').insert(user.toMap());
//     currentUser = user;
//     return user;
//   }
//
//   // =============================================================
//   // Login user
//   // =============================================================
//   static Future<AppUser> login({
//     required String email,
//     required String password,
//   }) async {
//     final result = await supabase.auth.signInWithPassword(
//       email: email,
//       password: password,
//     );
//
//     final profile = await supabase
//         .from('profiles')
//         .select()
//         .eq('uid', result.user!.id)
//         .single();
//
//     final user = AppUser.fromMap(profile);
//     currentUser = user;
//     return user;
//   }
//
//   // =============================================================
//   // Get current user
//   // =============================================================
//   static Future<AppUser?> getCurrentUser() async {
//     final session = supabase.auth.currentSession;
//     if (session == null) return null;
//
//     try {
//       final profile = await supabase
//           .from('profiles')
//           .select()
//           .eq('uid', session.user.id)
//           .single();
//       return AppUser.fromMap(profile);
//     } catch (_) {
//       return null;
//     }
//   }
//
//   // =============================================================
//   // Logout
//   // =============================================================
//   static Future<void> logout() async {
//     await supabase.auth.signOut();
//     currentUser = null;
//   }
// }
//

















