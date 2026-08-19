import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../referral/referral_screen.dart';
import '../widgets/gradient_scaffold.dart';

class BankAccountScreen extends StatefulWidget {
  final AppUser user;
  const BankAccountScreen({super.key, required this.user});

  @override
  State<BankAccountScreen> createState() => _BankAccountScreenState();
}

class _BankAccountScreenState extends State<BankAccountScreen> {
  List<Map<String, dynamic>> _accounts = [];
  bool _loading = true;

  final TextEditingController _bankNameController = TextEditingController();
  final TextEditingController _accountNumberController = TextEditingController();
  final TextEditingController _accountNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    setState(() => _loading = true);
    final supabase = Supabase.instance.client;
    final response = await supabase
        .from('bank_accounts')
        .select()
        .eq('user_id', widget.user.uid)
        .order('is_default', ascending: false);

    setState(() {
      _accounts = List<Map<String, dynamic>>.from(response);
      _loading = false;
    });
  }

  Future<void> _addAccount() async {
    final bankName = _bankNameController.text.trim();
    final accountNumber = _accountNumberController.text.trim();
    final accountName = _accountNameController.text.trim();

    if (bankName.isEmpty || accountNumber.isEmpty || accountName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (accountNumber.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid account number'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _loading = true);

    final supabase = Supabase.instance.client;
    await supabase.from('bank_accounts').insert({
      'user_id': widget.user.uid,
      'bank_name': bankName,
      'account_number': accountNumber,
      'account_name': accountName,
      'is_default': _accounts.isEmpty, // First account becomes default
    });

    _bankNameController.clear();
    _accountNumberController.clear();
    _accountNameController.clear();
    Navigator.pop(context);
    await _loadAccounts();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bank account added'), backgroundColor: Colors.green),
    );
  }

  Future<void> _setDefault(String accountId) async {
    final supabase = Supabase.instance.client;

    // Remove default from all accounts
    await supabase.from('bank_accounts').update({'is_default': false}).eq('user_id', widget.user.uid);

    // Set new default
    await supabase.from('bank_accounts').update({'is_default': true}).eq('id', accountId);

    await _loadAccounts();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Default account updated'), backgroundColor: Colors.green),
    );
  }

  Future<void> _deleteAccount(String accountId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text('Are you sure you want to remove this bank account?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      final supabase = Supabase.instance.client;
      await supabase.from('bank_accounts').delete().eq('id', accountId);
      await _loadAccounts();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account deleted'), backgroundColor: Colors.green),
      );
    }
  }

  void _showAddAccountDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Bank Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _bankNameController,
              decoration: const InputDecoration(labelText: 'Bank Name', hintText: 'e.g., GTBank'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _accountNumberController,
              decoration: const InputDecoration(labelText: 'Account Number', hintText: '10 digits'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _accountNameController,
              decoration: const InputDecoration(labelText: 'Account Name'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _addAccount, child: const Text('Save')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Bank Accounts', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: _showAddAccountDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _accounts.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.account_balance, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('No bank accounts', style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 8),
            Text('Add your first account to withdraw funds',
                style: TextStyle(color: Colors.grey[500])),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _showAddAccountDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Bank Account'),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _accounts.length,
        itemBuilder: (context, index) {
          final account = _accounts[index];
          final isDefault = account['is_default'] == true;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: Colors.deepPurple.shade700,
            child: Container(
              decoration: BoxDecoration(
                color: isDefault ? Colors.green.shade700 : Colors.deepPurple.shade700,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isDefault ? Colors.green : Colors.deepPurple,
                  child: Icon(
                    isDefault ? Icons.check : Icons.account_balance,
                    color: Colors.white,
                  ),
                ),
                title: Text(
                  account['bank_name'],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account['account_name'],
                      style: const TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    Text(
                      account['account_number'],
                      style: const TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                  ],
                ),
                trailing: PopupMenuButton(
                  onSelected: (value) {
                    if (value == 'default') {
                      _setDefault(account['id']);
                    } else if (value == 'delete') {
                      _deleteAccount(account['id']);
                    }
                  },
                  itemBuilder: (context) => [
                    if (!isDefault)
                      const PopupMenuItem(value: 'default', child: Text('Set as Default')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}