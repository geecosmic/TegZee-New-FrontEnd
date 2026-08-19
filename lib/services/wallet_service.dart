import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

class WalletService {
  static const String baseUrl = AppConfig.djangoBaseUrl;

  static Future<String?> _getValidToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    print('🔑 Token from storage: $token');
    return token;
  }

  static Future<double> getBalance(String supabaseUid) async {
    try {
      final token = await _getValidToken();
      if (token == null) return 0.0;

      print('Full URL: $baseUrl/wallet/balance/');
      print('Sending request...');

      final response = await http.post(
        Uri.parse('$baseUrl/wallet/balance/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'supabase_uid': supabaseUid}),
      ).timeout(const Duration(seconds: 5));

      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return double.parse(data['balance'].toString());
      } else {
        print('Error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Balance fetch error: $e');
    }
    return 0.0;
  }


  static Future<bool> deductFunds(String supabaseUid, double amount, String description) async {
    try {
      final token = await _getValidToken();
      if (token == null) return false;

      final response = await http.post(
        Uri.parse('$baseUrl/wallet/deduct/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'supabase_uid': supabaseUid,
          'amount': amount,
          'description': description,
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['status'] == true;
      }
      return false;
    } catch (e) {
      print('❌ Deduct error: $e');
      return false;
    }
  }

  static Future<bool> addFunds(String supabaseUid, double amount, String description) async {
    try {
      final token = await _getValidToken();
      if (token == null) return false;

      final response = await http.post(
        Uri.parse('$baseUrl/wallet/add/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'supabase_uid': supabaseUid,
          'amount': amount,
          'description': description,
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      print('❌ Add funds error: $e');
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getTransactions() async {
    try {
      final token = await _getValidToken();
      if (token == null) return [];

      final response = await http.get(
        Uri.parse('$baseUrl/wallet/transactions/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['transactions']);
      }
    } catch (e) {
      print('Transactions fetch error: $e');
    }
    return [];
  }

  static Future<bool> addPlatformFunds(double amount, String description) async {
    try {
      final token = await _getValidToken();
      if (token == null) return false;

      final response = await http.post(
        Uri.parse('$baseUrl/platform-wallet/add/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'amount': amount,
          'description': description,
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      print('❌ Add platform funds error: $e');
      return false;
    }
  }

  // ================ADMIN COMMISSION DEDUCTION===============================

  static Future<double> getPlatformBalance() async {
    try {
      final token = await _getValidToken();
      if (token == null) return 0.0;

      final response = await http.get(
        Uri.parse('$baseUrl/platform-wallet/balance/'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return double.parse(data['balance'].toString());
      }
    } catch (e) {
      print('Platform balance error: $e');
    }
    return 0.0;
  }

  // =======WITHDRAWAL METHOD(MANUAL)==============================

  static Future<Map<String, dynamic>?> requestWithdrawal({
    required double amount,
    required String bankName,
    required String accountNumber,
    required String accountName,
  }) async {
    try {
      final token = await _getValidToken();
      if (token == null) return null;

      final response = await http.post(
        Uri.parse('$baseUrl/withdrawal/request/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'amount': amount,
          'bank_name': bankName,
          'account_number': accountNumber,
          'account_name': accountName,
        }),
      ).timeout(const Duration(seconds: 10));

      return jsonDecode(response.body);
    } catch (e) {
      print('Withdrawal request error: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getWithdrawalHistory() async {
    try {
      final token = await _getValidToken();
      if (token == null) return [];

      final response = await http.get(
        Uri.parse('$baseUrl/withdrawal/history/'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['withdrawals']);
      }
    } catch (e) {
      print('Withdrawal history error: $e');
    }
    return [];
  }

}