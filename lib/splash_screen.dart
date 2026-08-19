import 'package:flutter/material.dart';
import 'package:ridefi/referral/referral_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/login_screen.dart';
import 'main_wrapper.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  double _opacity = 0;

  @override
  void initState() {
    super.initState();
    _fadeIn();
    _checkLoginStatus();
  }

  void _fadeIn() async {
    await Future.delayed(const Duration(milliseconds: 200));
    if (mounted) {
      setState(() => _opacity = 1);
    }
  }

  Future<void> _checkLoginStatus() async {
    await Future.delayed(const Duration(seconds: 2));

    final session = Supabase.instance.client.auth.currentSession;

    if (!mounted) return;

    if (session != null) {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('uid', session.user.id)
          .single();

      final user = AppUser.fromMap(profile);

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => MainWrapper(user: user)),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedOpacity(
        duration: const Duration(milliseconds: 800),
        opacity: _opacity,
        child: SizedBox.expand(
          child: Image.asset(
            'assets/images/logo_ish.png',
            fit: BoxFit.cover, // fills entire screen
          ),
        ),
      ),
    );
  }
}





