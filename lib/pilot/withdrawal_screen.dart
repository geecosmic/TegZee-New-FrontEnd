import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';
import '../services/wallet_service.dart';

class WithdrawalScreen extends StatefulWidget {
  final AppUser user;
  const WithdrawalScreen({super.key, required this.user});

  @override
  State<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends State<WithdrawalScreen> {
  final _amountController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _accountNameController = TextEditingController();
  bool _isLoading = false;
  double _balance = 0;

  @override
  void initState() {
    super.initState();
    _loadBalance();
    _loadDefaultAccount();
  }

  Future<void> _loadBalance() async {
    final balance = await WalletService.getBalance(widget.user.uid);
    setState(() => _balance = balance);
  }

  Future<void> _loadDefaultAccount() async {
    final supabase = Supabase.instance.client;
    final defaultAccount = await supabase
        .from('bank_accounts')
        .select()
        .eq('user_id', widget.user.uid)
        .eq('is_default', true)
        .maybeSingle();

    if (defaultAccount != null && mounted) {
      setState(() {
        _bankNameController.text = defaultAccount['bank_name'];
        _accountNumberController.text = defaultAccount['account_number'];
        _accountNameController.text = defaultAccount['account_name'];
      });
    }
  }

  Future<void> _submitWithdrawal() async {
    final amount = double.tryParse(_amountController.text);

    if (amount == null || amount <= 0) {
      _showError('Enter valid amount');
      return;
    }

    if (amount > _balance) {
      _showError('Insufficient funds');
      return;
    }

    if (amount < 1000) {
      _showError('Minimum withdrawal is ₦1000');
      return;
    }

    if (_bankNameController.text.isEmpty) {
      _showError('Enter bank name');
      return;
    }

    if (_accountNumberController.text.length < 10) {
      _showError('Enter valid account number');
      return;
    }

    if (_accountNameController.text.isEmpty) {
      _showError('Enter account name');
      return;
    }

    setState(() => _isLoading = true);

    final result = await WalletService.requestWithdrawal(
      amount: amount,
      bankName: _bankNameController.text,
      accountNumber: _accountNumberController.text,
      accountName: _accountNameController.text,
    );

    setState(() => _isLoading = false);

    if (result != null && result['status'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Withdrawal request submitted!'), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } else {
      _showError(result?['message'] ?? 'Withdrawal failed');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Withdraw Funds', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.deepPurple,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('Available Balance', style: TextStyle(color: Colors.grey)),
                    Text('₦${_balance.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount (₦)',
                hintText: 'Minimum ₦1000',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.money),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _bankNameController,
              decoration: const InputDecoration(
                labelText: 'Bank Name',
                hintText: 'e.g., GTBank',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.account_balance),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _accountNumberController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Account Number',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.numbers),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _accountNameController,
              decoration: const InputDecoration(
                labelText: 'Account Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submitWithdrawal,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Request Withdrawal', style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}