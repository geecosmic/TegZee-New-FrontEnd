import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:ridefi/services/paystack_webview_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

class PaystackService {

  static const String baseUrl = AppConfig.djangoBaseUrl;

  static Future<Map<String, dynamic>?> initializePayment({
    required String email,
    required String userId,
    required double amount,
  }) async {
    try {
      final token = await _getAccessToken(userId);

      final response = await http.post(
        Uri.parse('$baseUrl/initialize/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'ride_id': 'WALLET_FUNDING',
          'amount': amount,
          'email': email,
        }),
      ).timeout(Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (e) {
      print('Error: $e');
      return null;
    }
  }

  static Future<bool> openCheckout({
    required BuildContext context,
    required String paymentUrl,
    required String reference,
    required String userId,
  }) async {
    print('🌐 Opening WebView with URL: $paymentUrl');

    final Completer<bool> completer = Completer<bool>();

    // Create controller
    final WebViewController controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            print('🚀 Page started: $url');
          },
          onPageFinished: (String url) {
            print('✅ Page finished: $url');
          },
          onNavigationRequest: (NavigationRequest request) {
            final url = request.url.toLowerCase();
            if (url.contains('success') || url.contains('complete') || url.contains('reference=')) {
              _verifyPayment(reference, userId).then((verified) {
                if (!completer.isCompleted) {
                  completer.complete(verified);
                }
              });
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(paymentUrl));

    // Show WebView in full screen (Better UX + More Stable)
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaystackWebViewScreen(
          paymentUrl: paymentUrl,
          reference: reference,
          onSuccess: (ref) async {
            final verified = await _verifyPayment(reference, userId);
            if (!completer.isCompleted) {
              completer.complete(verified);
            }
          },
        ),
      ),
    );

    // If user just closes the screen without success
    if (!completer.isCompleted) {
      completer.complete(false);
    }

    return await completer.future;
  }

  // static Future<bool> openCheckout({
  //   required BuildContext context,
  //   required String paymentUrl,
  //   required String reference,
  //   required String userId,
  // }) async {
  //   print('🌐 Opening WebView with URL: $paymentUrl');
  //
  //   final Completer<bool> completer = Completer<bool>();
  //
  //   final controller = WebViewController()
  //     ..setJavaScriptMode(JavaScriptMode.unrestricted)
  //     ..setNavigationDelegate(
  //       NavigationDelegate(
  //         onPageStarted: (String url) {
  //           print('🚀 Page started: $url');
  //           if (url.contains('success') || url.contains('complete')) {
  //             print('💰 Payment likely completed');
  //             _verifyPayment(reference, userId).then((verified) {
  //               if (!completer.isCompleted) {
  //                 completer.complete(verified);
  //                 if (context.mounted) Navigator.pop(context);
  //               }
  //             });
  //           }
  //         },
  //         onPageFinished: (String url) {
  //           print('✅ Page finished: $url');
  //         },
  //
  //         onNavigationRequest: (NavigationRequest request) {
  //           print('🧭 Navigation to: ${request.url}');
  //           return NavigationDecision.navigate;
  //         },
  //       ),
  //     )
  //     ..loadRequest(Uri.parse(paymentUrl));
  //
  //
  //
  //   showDialog(
  //     context: context,
  //     barrierDismissible: false,
  //     builder: (dialogContext) => Dialog(
  //       child: SizedBox(
  //         height: MediaQuery.of(dialogContext).size.height * 0.85,
  //         width: double.infinity,
  //         child: Column(
  //           children: [
  //             AppBar(
  //               title: const Text('Pay with Card'),
  //               backgroundColor: Colors.deepPurple,
  //               // automaticallyImplyLeading: false,
  //               actions: [
  //                 TextButton(
  //                   onPressed: () async {
  //                     print('🔘 Manual verify clicked');
  //                     final verified = await _verifyPayment(reference, userId);
  //                     print('Manual verify result: $verified');
  //                     if (!completer.isCompleted) {
  //                       completer.complete(verified);
  //                       if (context.mounted) Navigator.pop(context);
  //                     }
  //                   },
  //                   child: const Text('Verify', style: TextStyle(color: Colors.white)),
  //                 ),
  //                 IconButton(
  //                   icon: const Icon(Icons.close),
  //                   onPressed: () {
  //                     Navigator.pop(dialogContext);
  //                     if (!completer.isCompleted) completer.complete(false);
  //                   },
  //                 ),
  //               ],
  //             ),
  //             Expanded(child: WebViewWidget(controller: controller)),
  //           ],
  //         ),
  //       ),
  //     ),
  //   );
  //
  //   return await completer.future;
  // }





  static Future<bool> _verifyPayment(String reference, String userId) async {
    try {
      final token = await _getAccessToken(userId);

      final response = await http.post(
        Uri.parse('$baseUrl/verify/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'reference': reference}),
      );

      final data = jsonDecode(response.body);
      return response.statusCode == 200 && data['status'] == true;
    } catch (e) {
      return false;
    }
  }

  static Future<String> _getAccessToken(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token') ?? '';
  }
}