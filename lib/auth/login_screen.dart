





import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../main_wrapper.dart';
import '../widgets/gradient_scaffold.dart';
import 'register_screen.dart';
import 'auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final user = await AuthService.login(
        email: _email.text.trim(),
        password: _password.text,
      );

      if (user == null) {
        _showError('Invalid email or password');
        return;
      }

      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;

      if (userId == null) {
        _showError('Authentication failed. Please try again.');
        return;
      }

      final existingProfile = await supabase
          .from('profiles')
          .select()
          .eq('uid', userId)
          .maybeSingle();

      if (existingProfile == null) {
        _showError('Account not found. Please register first.');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RegisterScreen()),
        );
        return;
      }

      final subscriptionId = OneSignal.User.pushSubscription.id;
      await supabase
          .from('profiles')
          .update({'subscription_id': subscriptionId})
          .eq('uid', userId);

      try {
        final response = await http
            .post(
          Uri.parse('${AppConfig.djangoBaseUrl}/login/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': _email.text.trim().split('@')[0],
            'email': _email.text.trim(),
            'password': _password.text,
            'supabase_uid': supabase.auth.currentUser?.id,
          }),
        )
            .timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', data['data']['access']);
          await prefs.setString('refresh_token', data['data']['refresh']);
          await prefs.setInt('django_user_id', data['data']['user_id']);
        }
      } catch (e) {
        print('Django login error: $e');
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => MainWrapper(user: user)),
        );
      }
    } catch (e) {
      _handleLoginError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _handleLoginError(dynamic error) {
    final errorString = error.toString().toLowerCase();

    if (errorString.contains('invalid login credentials')) {
      _showError('The email or password you entered is incorrect.');
    } else if (errorString.contains('network') ||
        errorString.contains('failed host lookup') ||
        errorString.contains('socket')) {
      _showError('No internet connection. Please check your network and try again.');
    } else if (errorString.contains('timeout')) {
      _showError('Connection timeout. Please try again.');
    } else if (errorString.contains('user not found')) {
      _showError('No account found with this email. Please register first.');
    } else {
      _showError('Unable to sign in. Please check your email and password and try again.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      resizeToAvoidBottomInset: true,

      body: Padding(
        padding: EdgeInsets.only(
          top: 23.0, // Your top spacing
          // bottom: MediaQuery.of(context).padding.bottom + 10.0, // 👈 Pushes content up above the bar
        ),
        // padding: const EdgeInsets.all(8.0),
        child: Center(
          child: SingleChildScrollView(
            // padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                // crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo instead of car icon
                  Container(
                    height: 80,
                    width: 190,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.deepPurple.withOpacity(0.2),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/logo_ish.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.directions_car,
                          size: 40,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Welcome Back',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sign in to continue',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 48),

                  // Email field
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Email is required';
                      }
                      if (!value.contains('@') || !value.contains('.')) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      hintText: 'you@example.com',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Colors.deepPurple,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Password field
                  TextFormField(
                    controller: _password,
                    obscureText: _hidePassword,
                    textInputAction: TextInputAction.done,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Password is required';
                      }
                      if (value.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _hidePassword ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () =>
                            setState(() => _hidePassword = !_hidePassword),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Colors.deepPurple,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Login button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _login,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      child: _loading
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Text(
                        'Sign In',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Register link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Don't have an account? ",
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(50, 30),
                        ),
                        child: const Text(
                          'Create Account',
                          style: TextStyle(
                            color: Colors.yellowAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


















// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import '../config.dart';
// import '../main_wrapper.dart';
// import '../widgets/gradient_scaffold.dart';
// import 'register_screen.dart';
// import 'auth_service.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:onesignal_flutter/onesignal_flutter.dart';
//
// class LoginScreen extends ConsumerStatefulWidget {
//   const LoginScreen({super.key});
//
//   @override
//   ConsumerState<LoginScreen> createState() => _LoginScreenState();
// }
//
// class _LoginScreenState extends ConsumerState<LoginScreen> {
//   final _email = TextEditingController();
//   final _password = TextEditingController();
//   final _formKey = GlobalKey<FormState>();
//
//   bool _loading = false;
//   bool _hidePassword = true;
//
//   @override
//   void dispose() {
//     _email.dispose();
//     _password.dispose();
//     super.dispose();
//   }
//
//   Future<void> _login() async {
//     // Validate form
//     if (!_formKey.currentState!.validate()) return;
//
//     setState(() => _loading = true);
//
//     try {
//       // 1. Authenticate with Supabase
//       final user = await AuthService.login(
//         email: _email.text.trim(),
//         password: _password.text,
//       );
//
//       if (user == null) {
//         _showError('Invalid email or password');
//         return;
//       }
//
//       final supabase = Supabase.instance.client;
//       final userId = supabase.auth.currentUser?.id;
//
//       if (userId == null) {
//         _showError('Authentication failed. Please try again.');
//         return;
//       }
//
//       // 2. Check if profile exists
//       final existingProfile = await supabase
//           .from('profiles')
//           .select()
//           .eq('uid', userId)
//           .maybeSingle();
//
//       if (existingProfile == null) {
//         _showError('Account not found. Please register first.');
//         Navigator.pushReplacement(
//           context,
//           MaterialPageRoute(builder: (_) => const RegisterScreen()),
//         );
//         return;
//       }
//
//       // 3. Update OneSignal subscription ID
//       final subscriptionId = OneSignal.User.pushSubscription.id;
//       await supabase
//           .from('profiles')
//           .update({'subscription_id': subscriptionId})
//           .eq('uid', userId);
//
//       // 4. Get Django JWT token (silent fail - wallet will show 0)
//       try {
//         final response = await http
//             .post(
//               Uri.parse('${AppConfig.djangoBaseUrl}/login/'),
//               headers: {'Content-Type': 'application/json'},
//               body: jsonEncode({
//                 'username': _email.text.trim().split('@')[0],
//                 'email': _email.text.trim(),
//                 'password': _password.text,
//                 'supabase_uid': supabase.auth.currentUser?.id,
//               }),
//             )
//             .timeout(const Duration(seconds: 8));
//
//         if (response.statusCode == 200) {
//           final data = jsonDecode(response.body);
//           final prefs = await SharedPreferences.getInstance();
//           await prefs.setString('access_token', data['data']['access']);
//           await prefs.setString('refresh_token', data['data']['refresh']);
//           await prefs.setInt('django_user_id', data['data']['user_id']);
//         }
//       } catch (e) {
//         // Silent fail - wallet just shows 0
//         print('Django login error: $e');
//       }
//
//       // 5. Navigate to main app
//       if (mounted) {
//         Navigator.pushReplacement(
//           context,
//           MaterialPageRoute(builder: (_) => MainWrapper(user: user)),
//         );
//       }
//     } catch (e) {
//       _handleLoginError(e);
//     } finally {
//       if (mounted) setState(() => _loading = false);
//     }
//   }
//
//   void _handleLoginError(dynamic error) {
//     final errorString = error.toString().toLowerCase();
//
//     if (errorString.contains('invalid login credentials')) {
//       _showError('The email or password you entered is incorrect.');
//     } else if (errorString.contains('network') ||
//         errorString.contains('failed host lookup') ||
//         errorString.contains('socket')) {
//       _showError(
//         'No internet connection. Please check your network and try again.',
//       );
//     } else if (errorString.contains('timeout')) {
//       _showError('Connection timeout. Please try again.');
//     } else if (errorString.contains('user not found')) {
//       _showError('No account found with this email. Please register first.');
//     } else {
//       _showError(
//         'Unable to sign in. Please check your email and password and try again.',
//       );
//     }
//   }
//
//   void _showError(String message) {
//     if (!mounted) return;
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: Colors.red,
//         duration: const Duration(seconds: 4),
//         behavior: SnackBarBehavior.floating,
//       ),
//     );
//   }
//
//   String _generateReferralCode() {
//     const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
//     return List.generate(
//       8,
//       (index) => chars[DateTime.now().millisecondsSinceEpoch % chars.length],
//     ).join();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return GradientScaffold(
//       resizeToAvoidBottomInset: true,
//       appBar: AppBar(
//         title: const Text('Login', style: TextStyle(color: Colors.white)),
//         // backgroundColor: Colors.deepPurple,
//         elevation: 0,
//       ),
//       body: SafeArea(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
//           child: Form(
//             key: _formKey,
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.stretch,
//               children: [
//                 const SizedBox(height: 40),
//
//                 // Header
//                 const Icon(
//                   Icons.directions_car,
//                   size: 80,
//                   color: Colors.deepPurple,
//                 ),
//                 const SizedBox(height: 16),
//                 const Text(
//                   'Welcome Back',
//                   textAlign: TextAlign.center,
//                   style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
//                 ),
//                 const SizedBox(height: 8),
//                 Text(
//                   'Sign in to continue',
//                   textAlign: TextAlign.center,
//                   style: TextStyle(fontSize: 16, color: Colors.grey[600]),
//                 ),
//
//                 const SizedBox(height: 48),
//
//                 // Email field
//                 TextFormField(
//                   controller: _email,
//                   keyboardType: TextInputType.emailAddress,
//                   textInputAction: TextInputAction.next,
//                   validator: (value) {
//                     if (value == null || value.trim().isEmpty) {
//                       return 'Email is required';
//                     }
//                     if (!value.contains('@') || !value.contains('.')) {
//                       return 'Enter a valid email address';
//                     }
//                     return null;
//                   },
//                   decoration: InputDecoration(
//                     labelText: 'Email Address',
//                     hintText: 'you@example.com',
//                     prefixIcon: const Icon(Icons.email_outlined),
//                     border: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                     enabledBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: BorderSide(color: Colors.grey[300]!),
//                     ),
//                     focusedBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: const BorderSide(
//                         color: Colors.deepPurple,
//                         width: 2,
//                       ),
//                     ),
//                   ),
//                 ),
//
//                 const SizedBox(height: 16),
//
//                 // Password field
//                 TextFormField(
//                   controller: _password,
//                   obscureText: _hidePassword,
//                   textInputAction: TextInputAction.done,
//                   validator: (value) {
//                     if (value == null || value.isEmpty) {
//                       return 'Password is required';
//                     }
//                     if (value.length < 6) {
//                       return 'Password must be at least 6 characters';
//                     }
//                     return null;
//                   },
//                   decoration: InputDecoration(
//                     labelText: 'Password',
//                     prefixIcon: const Icon(Icons.lock_outline),
//                     suffixIcon: IconButton(
//                       icon: Icon(
//                         _hidePassword ? Icons.visibility_off : Icons.visibility,
//                       ),
//                       onPressed: () =>
//                           setState(() => _hidePassword = !_hidePassword),
//                     ),
//                     border: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                     enabledBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: BorderSide(color: Colors.grey[300]!),
//                     ),
//                     focusedBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: const BorderSide(
//                         color: Colors.deepPurple,
//                         width: 2,
//                       ),
//                     ),
//                   ),
//                 ),
//
//                 const SizedBox(height: 32),
//
//                 // Login button
//                 SizedBox(
//                   height: 50,
//                   child: ElevatedButton(
//                     onPressed: _loading ? null : _login,
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.deepPurple,
//                       foregroundColor: Colors.white,
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       elevation: 2,
//                     ),
//                     child: _loading
//                         ? const SizedBox(
//                             height: 20,
//                             width: 20,
//                             child: CircularProgressIndicator(
//                               strokeWidth: 2,
//                               color: Colors.white,
//                             ),
//                           )
//                         : const Text(
//                             'Sign In',
//                             style: TextStyle(
//                               fontSize: 16,
//                               fontWeight: FontWeight.w600,
//                             ),
//                           ),
//                   ),
//                 ),
//
//                 const SizedBox(height: 16),
//
//                 // Register link
//                 Row(
//                   mainAxisAlignment: MainAxisAlignment.center,
//                   children: [
//                     Text(
//                       "Don't have an account? ",
//                       style: TextStyle(color: Colors.grey[600]),
//                     ),
//                     TextButton(
//                       onPressed: () {
//                         Navigator.push(
//                           context,
//                           MaterialPageRoute(
//                             builder: (_) => const RegisterScreen(),
//                           ),
//                         );
//                       },
//                       style: TextButton.styleFrom(
//                         padding: EdgeInsets.zero,
//                         minimumSize: const Size(50, 30),
//                       ),
//                       child: const Text(
//                         'Create Account',
//                         style: TextStyle(
//                           color: Colors.yellowAccent,
//                           fontWeight: FontWeight.w600,
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//
//                 const SizedBox(height: 40),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }
