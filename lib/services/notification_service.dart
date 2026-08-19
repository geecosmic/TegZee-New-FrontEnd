import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

class NotificationService {
  static final supabase = Supabase.instance.client;

  static Future<void> requestPermission() async {
    // Request OneSignal permission
    final result = await OneSignal.Notifications.requestPermission(true);

    print('✅ Notification permission requested: $result');

    // Get OneSignal subscription ID (player ID)
    final subscriptionId = OneSignal.User.pushSubscription.id;
    print('📱 OneSignal ID: $subscriptionId');
  }

  static Future<bool> sendToUser(String userId, String title, String body) async {
    try {
      final response = await supabase
          .from('profiles')
          .select('onesignal_id')
          .eq('uid', userId)
          .maybeSingle();

      final onesignalId = response?['onesignal_id'];

      if (onesignalId == null || onesignalId.toString().isEmpty) {
        print('No OneSignal ID for user: $userId');
        return false;
      }

      final result = await supabase.functions.invoke(
        'send-notification',
        body: {
          'player_id': onesignalId,
          'title': title,
          'body': body,
        },
      );

      print('Notification sent: $result');
      return true;

    } catch (e) {
      print('Error sending notification: $e');
      return false;
    }
  }
}