import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/auth_service.dart';
import '../referral/referral_screen.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Watch for Supabase session changes
final sessionProvider = StreamProvider<Session?>((ref) {
  final supabase = Supabase.instance.client;
  return supabase.auth.onAuthStateChange.map((event) => event.session);
});

/// Logged-in AppUser profile from Supabase
final userProfileProvider = FutureProvider<AppUser?>((ref) async {
  return AuthService.getCurrentUser();
});
