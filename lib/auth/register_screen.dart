import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../main_wrapper.dart';
import '../widgets/gradient_scaffold.dart';
import 'auth_service.dart';
import 'login_screen.dart';
import '../config.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _register() async {
    // Validation
    if (_nameController.text.trim().isEmpty) {
      _showError('Please enter your full name');
      return;
    }
    if (_emailController.text.trim().isEmpty) {
      _showError('Please enter your email');
      return;
    }
    if (!_emailController.text.contains('@')) {
      _showError('Enter a valid email address');
      return;
    }
    if (_phoneController.text.trim().isEmpty) {
      _showError('Please enter your phone number');
      return;
    }
    if (_passwordController.text.length < 6) {
      _showError('Password must be at least 6 characters');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Register in Supabase FIRST
      final user = await AuthService.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
      );

      // ✅ Get the Supabase UID from the registered user
      final supabaseUid = user.uid; // or user.id - both should work

      // 2. Register same user in Django with supabase_uid
      try {
        final djangoRegResponse = await http.post(
          Uri.parse('${AppConfig.djangoBaseUrl}/register/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': _emailController.text.trim().split('@')[0],
            'email': _emailController.text.trim(),
            'password': _passwordController.text,
            'supabase_uid': supabaseUid, // ✅ ADD THIS
          }),
        ).timeout(const Duration(seconds: 8));

        print('Django register response: ${djangoRegResponse.body}');

        if (djangoRegResponse.statusCode != 201) {
          print('Django register warning: ${djangoRegResponse.body}');
        }
      } catch (djangoError) {
        print('Django registration error: $djangoError');
        // Don't show error to user - continue
      }

      // 3. Login to Django to get access token
      try {
        final djangoLoginResponse = await http.post(
          Uri.parse('${AppConfig.djangoBaseUrl}/login/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': _emailController.text.trim().split('@')[0],
            'email': _emailController.text.trim(),
            'password': _passwordController.text,
            'supabase_uid': supabaseUid, // ✅ ADD THIS
          }),
        ).timeout(const Duration(seconds: 8));

        if (djangoLoginResponse.statusCode == 200) {
          final tokenData = jsonDecode(djangoLoginResponse.body);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', tokenData['data']['access']);

          // Optional: Save refresh token and user info
          // await prefs.setString('refresh_token', tokenData['data']['refresh']);
          // await prefs.setInt('user_id', tokenData['data']['user_id']);
        }
      } catch (djangoError) {
        print('Django login error: $djangoError');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registration successful!'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => MainWrapper(user: user)),
        );
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = _getUserFriendlyError(e.toString());
        _showError(errorMessage);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getUserFriendlyError(String error) {
    if (error.contains('user_already_exists')) {
      return 'This email is already registered. Please login instead.';
    } else if (error.contains('Password should be at least 6 characters')) {
      return 'Password must be at least 6 characters';
    } else if (error.contains('Email rate limit exceeded')) {
      return 'Too many attempts. Please try again later.';
    } else if (error.contains('network') || error.contains('Failed host lookup')) {
      return 'No internet connection. Please check your network.';
    } else if (error.contains('timeout')) {
      return 'Connection timeout. Please try again.';
    }
    return 'Registration failed. Please try again.';
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      body: Padding(
        padding: EdgeInsets.only(
          top: 62.0,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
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

              const SizedBox(height: 20),
              const Text(
                'Create Account',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),

              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _register,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                    'Register',
                    style: TextStyle(fontSize: 18, color: Colors.white),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Already have an account?",
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(50, 30),
                    ),
                    child: const Text(
                      'Login',
                      style: TextStyle(
                        color: Colors.yellowAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}










// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'package:shared_preferences/shared_preferences.dart';
// import '../main_wrapper.dart';
// import '../widgets/gradient_scaffold.dart';
// import 'auth_service.dart';
// import 'login_screen.dart';
// import '../config.dart';
//
// class RegisterScreen extends StatefulWidget {
//   const RegisterScreen({super.key});
//
//   @override
//   State<RegisterScreen> createState() => _RegisterScreenState();
// }
//
// class _RegisterScreenState extends State<RegisterScreen> {
//   final _nameController = TextEditingController();
//   final _emailController = TextEditingController();
//   final _phoneController = TextEditingController();
//   final _passwordController = TextEditingController();
//   bool _isLoading = false;
//   bool _obscurePassword = true;
//
//   Future<void> _register() async {
//     // Validation
//     if (_nameController.text.trim().isEmpty) {
//       _showError('Please enter your full name');
//       return;
//     }
//     if (_emailController.text.trim().isEmpty) {
//       _showError('Please enter your email');
//       return;
//     }
//     if (!_emailController.text.contains('@')) {
//       _showError('Enter a valid email address');
//       return;
//     }
//     if (_phoneController.text.trim().isEmpty) {
//       _showError('Please enter your phone number');
//       return;
//     }
//     if (_passwordController.text.length < 6) {
//       _showError('Password must be at least 6 characters');
//       return;
//     }
//
//     setState(() => _isLoading = true);
//
//     try {
//       // 1. Register in Supabase
//       final user = await AuthService.register(
//         name: _nameController.text.trim(),
//         email: _emailController.text.trim(),
//         phone: _phoneController.text.trim(),
//         password: _passwordController.text,
//       );
//
//       // 2. Register same user in Django
//       try {
//         final djangoRegResponse = await http.post(
//           Uri.parse('${AppConfig.djangoBaseUrl}/register/'),
//           headers: {'Content-Type': 'application/json'},
//           body: jsonEncode({
//             'username': _emailController.text.trim().split('@')[0],
//             'email': _emailController.text.trim(),
//             'password': _passwordController.text,
//           }),
//         ).timeout(const Duration(seconds: 8));
//
//         if (djangoRegResponse.statusCode != 201) {
//           print('Django register warning: ${djangoRegResponse.body}');
//         }
//       } catch (djangoError) {
//         print('Django registration error: $djangoError');
//         // Don't show error to user - continue
//       }
//
//       // 3. Login to Django to get access token
//       try {
//         final djangoLoginResponse = await http.post(
//           Uri.parse('${AppConfig.djangoBaseUrl}/login/'),
//           headers: {'Content-Type': 'application/json'},
//           body: jsonEncode({
//             'username': _emailController.text.trim().split('@')[0],
//             'email': _emailController.text.trim(),
//             'password': _passwordController.text,
//             'supabase_uid': user.uid,
//           }),
//         ).timeout(const Duration(seconds: 8));
//
//         if (djangoLoginResponse.statusCode == 200) {
//           final tokenData = jsonDecode(djangoLoginResponse.body);
//           final prefs = await SharedPreferences.getInstance();
//           await prefs.setString('access_token', tokenData['data']['access']);
//         }
//       } catch (djangoError) {
//         print('Django login error: $djangoError');
//       }
//
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text('Registration successful!'),
//             backgroundColor: Colors.green,
//           ),
//         );
//
//         Navigator.pushReplacement(
//           context,
//           MaterialPageRoute(builder: (_) => MainWrapper(user: user)),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         String errorMessage = _getUserFriendlyError(e.toString());
//         _showError(errorMessage);
//       }
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   String _getUserFriendlyError(String error) {
//     if (error.contains('user_already_exists')) {
//       return 'This email is already registered. Please login instead.';
//     } else if (error.contains('Password should be at least 6 characters')) {
//       return 'Password must be at least 6 characters';
//     } else if (error.contains('Email rate limit exceeded')) {
//       return 'Too many attempts. Please try again later.';
//     } else if (error.contains('network') || error.contains('Failed host lookup')) {
//       return 'No internet connection. Please check your network.';
//     } else if (error.contains('timeout')) {
//       return 'Connection timeout. Please try again.';
//     }
//     return 'Registration failed. Please try again.';
//   }
//
//   void _showError(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: Colors.red,
//         duration: const Duration(seconds: 3),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return GradientScaffold(
//       // appBar: AppBar(
//       //   // title: const Text('Create Account'),
//       //   // backgroundColor: Colors.deepPurple,
//       //   automaticallyImplyLeading: false,
//       //   elevation: 0,
//       // ),
//       body: Padding(
//         padding: EdgeInsets.only(
//           top: 62.0, // Your top spacing
//         ),
//         // padding: const EdgeInsets.all(8.0),
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(24),
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               // const Icon(Icons.directions_car, size: 80, color: Colors.deepPurple),
//
//               Container(
//                 height: 80,
//                 width: 190,
//                 decoration: BoxDecoration(
//                   shape: BoxShape.circle,
//                   color: Colors.deepPurple.withOpacity(0.2),
//                 ),
//                 child: ClipOval(
//                   child: Image.asset(
//                     'assets/images/logo_ish.png',
//                     fit: BoxFit.cover,
//                     errorBuilder: (_, __, ___) => const Icon(
//                       Icons.directions_car,
//                       size: 40,
//                       color: Colors.deepPurple,
//                     ),
//                   ),
//                 ),
//               ),
//
//               const SizedBox(height: 20),
//               const Text(
//                   // 'Join TegZee',
//                   'Create Account',
//                   style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)
//               ),
//               const SizedBox(height: 20),
//
//               TextField(
//                 controller: _nameController,
//                 decoration: const InputDecoration(
//                   labelText: 'Full Name',
//                   prefixIcon: Icon(Icons.person),
//                   border: OutlineInputBorder(),
//                 ),
//               ),
//               const SizedBox(height: 16),
//
//               TextField(
//                 controller: _emailController,
//                 decoration: const InputDecoration(
//                   labelText: 'Email',
//                   prefixIcon: Icon(Icons.email),
//                   border: OutlineInputBorder(),
//                 ),
//                 keyboardType: TextInputType.emailAddress,
//               ),
//               const SizedBox(height: 16),
//
//               TextField(
//                 controller: _phoneController,
//                 decoration: const InputDecoration(
//                   labelText: 'Phone Number',
//                   prefixIcon: Icon(Icons.phone),
//                   border: OutlineInputBorder(),
//                 ),
//                 keyboardType: TextInputType.phone,
//               ),
//               const SizedBox(height: 16),
//
//               TextField(
//                 controller: _passwordController,
//                 obscureText: _obscurePassword,
//                 decoration: InputDecoration(
//                   labelText: 'Password',
//                   prefixIcon: const Icon(Icons.lock),
//                   suffixIcon: IconButton(
//                     icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
//                     onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
//                   ),
//                   border: const OutlineInputBorder(),
//                 ),
//               ),
//
//               const SizedBox(height: 30),
//
//               SizedBox(
//                 width: double.infinity,
//                 height: 50,
//                 child: ElevatedButton(
//                   onPressed: _isLoading ? null : _register,
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: Colors.deepPurple,
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                   ),
//
//                   child: _isLoading
//                       ? const CircularProgressIndicator(color: Colors.white)
//                       : Text('Register', style: TextStyle(fontSize: 18,color: Colors.white)),
//                 ),
//               ),
//
//               const SizedBox(height: 20),
//
//
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Text(
//                     "Already have an account?",
//                     style: TextStyle(color: Colors.grey[600]),
//                   ),
//                   TextButton(
//                     onPressed: () {
//                       Navigator.push(
//                         context,
//                         MaterialPageRoute(builder: (_) => const LoginScreen()),
//                       );
//                     },
//                     style: TextButton.styleFrom(
//                       padding: EdgeInsets.zero,
//                       minimumSize: const Size(50, 30),
//                     ),
//                     child: const Text(
//                       'Login',
//                       style: TextStyle(
//                         color: Colors.yellowAccent,
//                         fontWeight: FontWeight.w600,
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
//
//























// import 'package:flutter/material.dart';
// import '../config.dart';
// import '../main_wrapper.dart';
// import 'auth_service.dart';
//
// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import 'package:shared_preferences/shared_preferences.dart';
//
// class RegisterScreen extends StatefulWidget {
//   const RegisterScreen({super.key});
//
//   @override
//   State<RegisterScreen> createState() => _RegisterScreenState();
// }
//
// class _RegisterScreenState extends State<RegisterScreen> {
//   final _nameController = TextEditingController();
//   final _emailController = TextEditingController();
//   final _phoneController = TextEditingController();
//   final _passwordController = TextEditingController();
//   bool _isLoading = false;
//
//   Future<void> _register() async {
//     if (_passwordController.text.length < 6) {
//       ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Password must be at least 6 characters'))
//       );
//       return;
//     }
//
//     setState(() => _isLoading = true);
//
//     try {
//       // 1. Register in Supabase
//       final user = await AuthService.register(
//         name: _nameController.text.trim(),
//         email: _emailController.text.trim(),
//         phone: _phoneController.text.trim(),
//         password: _passwordController.text,
//       );
//
//       // 2. Register same user in Django
//       try {
//         final djangoRegResponse = await http.post(
//           Uri.parse('${AppConfig.djangoBaseUrl}/register/'),
//           headers: {'Content-Type': 'application/json'},
//           body: jsonEncode({
//             'username': _emailController.text.trim().split('@')[0],
//             'email': _emailController.text.trim(),
//             'password': _passwordController.text,
//           }),
//         );
//
//         if (djangoRegResponse.statusCode != 201) {
//           print('Django register warning: ${djangoRegResponse.body}');
//         }
//       } catch (djangoError) {
//         // Django registration failed but Supabase succeeded
//         print('Django registration error: $djangoError');
//       }
//
//       // 3. Login to Django to get access token
//       try {
//         final djangoLoginResponse = await http.post(
//           Uri.parse('${AppConfig.djangoBaseUrl}/login/'),
//           headers: {'Content-Type': 'application/json'},
//           body: jsonEncode({
//             'username': _emailController.text.trim().split('@')[0],
//             'password': _passwordController.text,
//           }),
//         );
//
//         if (djangoLoginResponse.statusCode == 200) {
//           final tokenData = jsonDecode(djangoLoginResponse.body);
//           final prefs = await SharedPreferences.getInstance();
//           await prefs.setString('access_token', tokenData['data']['access']);
//         }
//       } catch (djangoError) {
//         print('Django login error: $djangoError');
//       }
//
//       if (mounted) {
//         // Show success message
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text('Registration successful!'),
//             backgroundColor: Colors.green,
//           ),
//         );
//
//         Navigator.pushReplacement(
//           context,
//           MaterialPageRoute(builder: (_) => MainWrapper(user: user)),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         String errorMessage = e.toString();
//
//         // Clean up user-friendly error messages
//         if (errorMessage.contains('user_already_exists')) {
//           errorMessage = 'This email is already registered. Please login instead.';
//         } else if (errorMessage.contains('Password should be at least 6 characters')) {
//           errorMessage = 'Password must be at least 6 characters';
//         } else if (errorMessage.contains('Email rate limit exceeded')) {
//           errorMessage = 'Too many attempts. Please try again later.';
//         }
//
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _isLoading = false);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('Create Account'),
//         backgroundColor: Colors.deepPurple,
//       ),
//       body: Padding(
//         padding: const EdgeInsets.all(24),
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: [
//             const Icon(Icons.directions_car, size: 80, color: Colors.deepPurple),
//             const Text(
//                 'Join RideFi',
//                 style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)
//             ),
//             const SizedBox(height: 40),
//
//             TextField(
//               controller: _nameController,
//               decoration: const InputDecoration(
//                   labelText: 'Full Name',
//                   prefixIcon: Icon(Icons.person)
//               ),
//             ),
//             const SizedBox(height: 16),
//
//             TextField(
//               controller: _emailController,
//               decoration: const InputDecoration(
//                   labelText: 'Email',
//                   prefixIcon: Icon(Icons.email)
//               ),
//               keyboardType: TextInputType.emailAddress,
//             ),
//             const SizedBox(height: 16),
//
//             TextField(
//               controller: _phoneController,
//               decoration: const InputDecoration(
//                 labelText: 'Phone Number',
//                 prefixIcon: Icon(Icons.phone),
//               ),
//               keyboardType: TextInputType.phone,
//             ),
//             const SizedBox(height: 16),
//
//             TextField(
//               controller: _passwordController,
//               decoration: const InputDecoration(
//                   labelText: 'Password',
//                   prefixIcon: Icon(Icons.lock)
//               ),
//               obscureText: true,
//             ),
//
//             const SizedBox(height: 30),
//
//             SizedBox(
//               width: double.infinity,
//               height: 50,
//               child: ElevatedButton(
//                 onPressed: _isLoading ? null : _register,
//                 style: ElevatedButton.styleFrom(
//                   backgroundColor: Colors.deepPurple,
//                 ),
//                 child: _isLoading
//                     ? const CircularProgressIndicator(color: Colors.white)
//                     : const Text('Register & Start Earning', style: TextStyle(fontSize: 18)),
//               ),
//             ),
//
//             const SizedBox(height: 20),
//
//             TextButton(
//               onPressed: () => Navigator.pop(context),
//               child: const Text("Already have an account? Login"),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
