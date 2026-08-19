import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:ridefi/widgets/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const ProviderScope(child: RideFiBootstrap()));
}

class RideFiBootstrap extends StatefulWidget {
  const RideFiBootstrap({super.key});

  @override
  State<RideFiBootstrap> createState() => _RideFiBootstrapState();
}

class _RideFiBootstrapState extends State<RideFiBootstrap> {
  bool _initialized = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    try {
           // OneSignal for notifications
      OneSignal.initialize('914d99a2-60cf-476a-823c-948a94486a02');
      // OneSignal.Notifications.requestPermission(true);

      OneSignal.Notifications.addForegroundWillDisplayListener((event) {
        print('🔔 Foreground notification received: ${event.notification.title}');
      });

      // Remove all Firebase Messaging code below

      await Supabase.initialize(
        url: 'https://lynuktgzmodaybofizsh.supabase.co',
        anonKey: 'sb_publishable_So1J_9qg2jABP4odsRKtYA_O_H7GF6k',
      );

      if (mounted) setState(() => _initialized = true);
    } catch (e) {
      debugPrint('❌ Init error: $e');
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.appTheme,
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Text('Initialization error:\n$_error', textAlign: TextAlign.center),
        ),
      );
    }

    if (!_initialized) {
      return Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.backgroundGradient,
        ),
        child: const SplashScreen(),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.backgroundGradient,
      ),
      child: const SplashScreen(),
    );
  }
}







// import 'package:flutter/services.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:onesignal_flutter/onesignal_flutter.dart';
// import 'package:ridefi/widgets/theme.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'firebase_options.dart';
// import 'splash_screen.dart';
//
// import 'package:http/io_client.dart';
// import 'dart:io';
//
//
// Future<void> main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//
//   await SystemChrome.setPreferredOrientations([
//     DeviceOrientation.portraitUp,
//     DeviceOrientation.portraitDown,
//   ]);
//
//   runApp(const ProviderScope(child: RideFiBootstrap()));
// }
//
// class RideFiBootstrap extends StatefulWidget {
//   const RideFiBootstrap({super.key});
//
//   @override
//   State<RideFiBootstrap> createState() => _RideFiBootstrapState();
// }
//
// class _RideFiBootstrapState extends State<RideFiBootstrap> {
//   bool _initialized = false;
//   String? _error;
//
//   @override
//   void initState() {
//     super.initState();
//     _initializeServices();
//   }
//
//   Future<void> _initializeServices() async {
//     try {
//       await Firebase.initializeApp(
//         options: DefaultFirebaseOptions.currentPlatform,
//       );
//
//       OneSignal.initialize('914d99a2-60cf-476a-823c-948a94486a02');
//       OneSignal.Notifications.requestPermission(true);
//
//       OneSignal.Notifications.addForegroundWillDisplayListener((event) {
//         print('🔔 Foreground notification received: ${event.notification.title}');
//       });
//
//       FirebaseMessaging.onMessage.listen((RemoteMessage message) {
//         print('Got a message whilst in the foreground!');
//       });
//
//       await Supabase.initialize(
//         url: 'https://lynuktgzmodaybofizsh.supabase.co',
//         anonKey: 'sb_publishable_So1J_9qg2jABP4odsRKtYA_O_H7GF6k',
//       );
//
//       // await FirebaseMessaging.instance.requestPermission(
//       //   alert: true,
//       //   badge: true,
//       //   sound: true,
//       //   provisional: true,
//       // );
//
//       final token = await FirebaseMessaging.instance.getToken();
//       debugPrint('🔑 Initial FCM token: $token');
//
//       FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
//         final supabase = Supabase.instance.client;
//         final currentUser = supabase.auth.currentUser;
//         if (currentUser != null) {
//           try {
//             await supabase
//                 .from('profiles')
//                 .update({'fcm_token': newToken})
//                 .eq('uid', currentUser.id);
//           } catch (e) {
//             debugPrint('❌ Error updating token: $e');
//           }
//         }
//       });
//
//       FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
//
//       if (mounted) setState(() => _initialized = true);
//     } catch (e) {
//       debugPrint('❌ Init error: $e');
//       if (mounted) setState(() => _error = e.toString());
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: AppTheme.appTheme,
//       home: _buildHome(),
//     );
//   }
//
//   Widget _buildHome() {
//     if (_error != null) {
//       return Scaffold(
//         body: Center(
//           child: Text('Initialization error:\n$_error', textAlign: TextAlign.center),
//         ),
//       );
//     }
//
//     if (!_initialized) {
//       return Container(
//         decoration: const BoxDecoration(
//           gradient: AppTheme.backgroundGradient,
//         ),
//         child: const SplashScreen(),
//       );
//     }
//
//
//
//
//     // if (!_initialized) {
//     //   return const Scaffold(
//     //     body: Center(
//     //       child: CircularProgressIndicator(color: Colors.deepPurple),
//     //     ),
//     //   );
//     // }
//
//     return Container(
//       decoration: const BoxDecoration(
//         gradient: AppTheme.backgroundGradient,
//       ),
//       child: const SplashScreen(),
//     );
//   }
// }
//
// // @pragma('vm:entry-point')
// // Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
// //   await Firebase.initializeApp();
// //   debugPrint('Handling background message: ${message.messageId}');
// // }
//
//
//
//
//
//
//
//
