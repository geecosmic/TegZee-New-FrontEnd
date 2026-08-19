import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PaystackWebViewScreen extends StatefulWidget {
  final String paymentUrl;
  final String reference;
  final Function(String reference) onSuccess;

  const PaystackWebViewScreen({
    super.key,
    required this.paymentUrl,
    required this.reference,
    required this.onSuccess,
  });

  @override
  State<PaystackWebViewScreen> createState() => _PaystackWebViewScreenState();
}

class _PaystackWebViewScreenState extends State<PaystackWebViewScreen> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) => print('🚀 Page started: $url'),
          onPageFinished: (url) => print('✅ Page finished: $url'),
          onNavigationRequest: (request) {
            final url = request.url.toLowerCase();
            if (url.contains('success') || url.contains('complete') || url.contains('reference=')) {
              widget.onSuccess(widget.reference);
              Navigator.pop(context);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.paymentUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Pay with Paystack"),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: WebViewWidget(controller: controller),
    );
  }
}









// import 'package:flutter/material.dart';
// import 'package:webview_flutter/webview_flutter.dart';
//
// class PaystackWebViewScreen extends StatefulWidget {
//   final String paymentUrl;
//   final String reference;
//   final Function(String reference) onSuccess;
//
//   const PaystackWebViewScreen({
//     super.key,
//     required this.paymentUrl,
//     required this.reference,
//     required this.onSuccess,
//   });
//
//   @override
//   State<PaystackWebViewScreen> createState() => _PaystackWebViewScreenState();
// }
//
// class _PaystackWebViewScreenState extends State<PaystackWebViewScreen> {
//   late final WebViewController controller;
//
//   @override
//   void initState() {
//     super.initState();
//     controller = WebViewController()
//       ..setJavaScriptMode(JavaScriptMode.unrestricted)
//       ..setNavigationDelegate(
//         NavigationDelegate(
//           onNavigationRequest: (request) {
//             final url = request.url;
//             if (url.contains("reference=")) {
//               final ref = Uri.parse(url).queryParameters["reference"];
//               if (ref != null) {
//                 Navigator.pop(context);
//                 widget.onSuccess(ref);
//               }
//               return NavigationDecision.prevent;
//             }
//             return NavigationDecision.navigate;
//           },
//         ),
//       )
//       ..loadRequest(Uri.parse(widget.paymentUrl));
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text("Pay with Paystack"),
//         leading: IconButton(
//           icon: const Icon(Icons.close),
//           onPressed: () => Navigator.pop(context),
//         ),
//       ),
//       body: WebViewWidget(controller: controller),
//     );
//   }
// }