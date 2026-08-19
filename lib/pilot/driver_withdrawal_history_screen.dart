import 'package:flutter/material.dart';
import '../referral/referral_screen.dart';
import '../services/wallet_service.dart';
import '../widgets/gradient_scaffold.dart';

class DriverWithdrawalHistoryScreen extends StatefulWidget {
  final AppUser user;
  const DriverWithdrawalHistoryScreen({super.key, required this.user});

  @override
  State<DriverWithdrawalHistoryScreen> createState() => _DriverWithdrawalHistoryScreenState();
}

class _DriverWithdrawalHistoryScreenState extends State<DriverWithdrawalHistoryScreen> {
  List<Map<String, dynamic>> _withdrawals = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadWithdrawals();
  }

  Future<void> _loadWithdrawals() async {
    setState(() => _loading = true);
    final withdrawals = await WalletService.getWithdrawalHistory();
    setState(() {
      _withdrawals = withdrawals;
      _loading = false;
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return Colors.orange;
      case 'approved': return Colors.blue;
      case 'completed': return Colors.green;
      case 'rejected': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending': return 'Pending Review';
      case 'approved': return 'Approved - Processing';
      case 'completed': return 'Completed';
      case 'rejected': return 'Rejected';
      default: return status;
    }
  }

  String _formatDate(String dateStr) {
    final date = DateTime.parse(dateStr);
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Withdrawal History', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.deepPurple,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _withdrawals.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No withdrawal requests yet'),
            SizedBox(height: 8),
            Text(
              'Your withdrawal history will appear here',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _withdrawals.length,
        itemBuilder: (context, index) {
          final w = _withdrawals[index];
          final amount = double.parse(w['amount'].toString());
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: _getStatusColor(w['status']).withOpacity(0.2),
                child: Icon(
                  Icons.account_balance_wallet,
                  color: _getStatusColor(w['status']),
                ),
              ),
              title: Text(
                '₦${amount.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('${w['bank_name']} • ****${w['account_number']}'),
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(w['created_at']),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStatusColor(w['status']).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _getStatusText(w['status']),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _getStatusColor(w['status']),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}