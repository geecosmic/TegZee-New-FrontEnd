import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../pilot/driver_earnings_screen.dart';
import '../pilot/driver_withdrawal_history_screen.dart';
import '../pilot/withdrawal_screen.dart';
import '../referral/referral_screen.dart';
import '../services/paystack_service.dart';
import '../services/wallet_service.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';


class WalletScreen extends StatefulWidget {
  final AppUser user;
  const WalletScreen({super.key, required this.user});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  double _balance = 0;
  List<Map<String, dynamic>> _transactions = [];
  bool _isBalanceLoading = true;
  bool _isTransactionsLoading = true;
  bool _isProcessing = false;
  RealtimeChannel? _walletChannel;
  int _filterIndex = 0; // 0 = All, 1 = Credits, 2 = Debits

  // @override
  // void initState() {
  //   super.initState();
  //   _loadWalletData();
  //   _listenToWalletChanges();
  // }

  @override
  void initState() {
    super.initState();

    // 1. Kick off network data fetches asynchronously without delaying initState
    _loadWalletData().catchError((e) {
      print("⚠️ Network data loader failed: $e");
    });

    // 2. Schedule Realtime setup to boot independently as soon as UI frame completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      print('🚀 ENGINE POST-FRAME: Initializing Realtime stream immediately...');
      _listenToWalletChanges();
    });
  }



  @override
  void dispose() {
    _walletChannel?.unsubscribe();
    super.dispose();
  }


  void _listenToWalletChanges() {
    final supabase = Supabase.instance.client;

    _walletChannel?.unsubscribe();

    _walletChannel = supabase.channel('wallet:${widget.user.uid}');

    print('🔄 Subscribing to channel: wallet:${widget.user.uid}');

    _walletChannel!
        .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'profiles',
      callback: (payload) {
        print('✅ REALTIME EVENT RECEIVED!');
        print('Event: ${payload.eventType}');
        print('New Record: ${payload.newRecord}');

        if (!mounted) return;

        final newBalance = payload.newRecord?['wallet_balance'];
        if (newBalance != null) {
          setState(() {
            _balance = double.tryParse(newBalance.toString()) ?? _balance;
          });
          print('💰 Balance updated via realtime: $_balance');

          // ⚡ SHOW SUCCESS MSG SAFELY HERE WITHOUT ANY BLOCKED CONTEXT CRASHES!
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("₦${_balance.toStringAsFixed(2)} added successfully!",
              style: const TextStyle(color: Colors.white
              ),
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      },
    )
        .subscribe((status, error) {
      print('📡 Subscription Status: $status');
      if (error != null) print('❌ Error: $error');
    });
  }







  List<Map<String, dynamic>> get _filteredTransactions {
    if (_filterIndex == 0) return _transactions;
    if (_filterIndex == 1) {
      return _transactions.where((tx) => tx['amount'] > 0).toList();
    }
    return _transactions.where((tx) => tx['amount'] < 0).toList();
  }

  Widget _buildFilterChip(String label, int index) {
    final isSelected = _filterIndex == index;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterIndex = index;
        });
      },
      backgroundColor: Colors.grey.shade200,
      selectedColor: Colors.deepPurple,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }




  Future<void> _loadWalletData() async {
    await Future.wait([
      _loadBalance(),
      _loadTransactions(),
    ]);
  }

  Future<void> _loadBalance() async {
    setState(() => _isBalanceLoading = true);
    final balance = await WalletService.getBalance(widget.user.uid);
    setState(() {
      _balance = balance;
      _isBalanceLoading = false;
    });
  }

  Future<void> _loadTransactions() async {
    setState(() => _isTransactionsLoading = true);
    final transactions = await WalletService.getTransactions();
    setState(() {
      _transactions = transactions;
      _isTransactionsLoading = false;
    });
  }
  // ================SHOW ADD FUNDS DIALOG ==================================

  void _showAddFundsDialog() {
    final amountController = TextEditingController();
    bool isProcessing = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogStateContext, setDialogState) {
            return AlertDialog(
              title: const Text("Add Funds"),
              content: TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: "Enter amount (₦)",
                  border: OutlineInputBorder(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text("Cancel"),
                ),


                TextButton(
                  onPressed: isProcessing
                      ? null
                      : () async {
                    final amount = double.tryParse(amountController.text.trim());
                    if (amount == null || amount <= 0) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Enter a valid amount")),
                        );
                      }
                      return;
                    }

                    setDialogState(() => isProcessing = true);

                    // Save current balance before checkout to compare later
                    final double balanceBeforeCheckout = _balance;

                    try {
                      final result = await PaystackService.initializePayment(
                        email: widget.user.email,
                        userId: widget.user.uid,
                        amount: amount,
                      );

                      if (result == null || result['status'] != true) {
                        throw Exception("Failed to initialize payment");
                      }

                      final String paymentUrl = result['data']['authorization_url'].toString();
                      final String reference = result['data']['reference'].toString();

                      // Close dialog cleanly
                      Navigator.pop(dialogContext);

                      // Call payment checkout window
                      final bool paymentSuccess = await PaystackService.openCheckout(
                        context: context,
                        paymentUrl: paymentUrl,
                        reference: reference,
                        userId: widget.user.uid,
                      );

                      if (!mounted) return;

                      if (paymentSuccess) {
                        await _loadWalletData();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("₦${amount.toStringAsFixed(2)} added successfully!"),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } else {
                        // Wait a short moment to let your background Realtime sync complete
                        await Future.delayed(const Duration(milliseconds: 1500));
                        if (!mounted) return;

                        // If your Realtime listener already updated the balance in the background,
                        // ignore the WebView manual close cancel error!
                        if (_balance > balanceBeforeCheckout) {
                          print("User clicked out, but Realtime stream already updated the balance.");
                          return;
                        }

                        // Otherwise, if the balance never updated, it actually failed
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Payment failed or cancelled"),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    } catch (e) {
                      print("Payment error: $e");
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("An error occurred. Please try again."),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    } finally {
                      // ⚡ CRITICAL FIX: Only refresh dialog state if the dialog alert is still open on screen!
                      if (dialogStateContext.mounted) {
                        setDialogState(() => isProcessing = false);
                      }
                    }
                  },
                  child: isProcessing
                      ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text("Pay Now"),
                ),






              ],
            );
          },
        );
      },
    );
  }

  // ==================================================================================

  @override
  Widget build(BuildContext context) {
    // print('🖥️ WALLET WIDGET BUILD TRIGGERED!');
    return GradientScaffold(
      appBar: AppBar(
        title: const Text("Wallet", style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,

        // backgroundColor: Colors.deepPurple,
        // actions: [
        //   IconButton(
        //     icon: const Icon(Icons.refresh, color: Colors.white),
        //     onPressed: _loadWalletData,
        //   ),
        // ],
      ),

      body: RefreshIndicator(
          onRefresh: _loadWalletData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              children: [


                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(80),
                      bottomRight: Radius.circular(80),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Total Balance',
                        style: TextStyle(color: Colors.white60, fontSize: 20),
                      ),
                      const SizedBox(height: 8),
                      _isBalanceLoading
                          ? SizedBox(
                        height: 60,
                        width: 60,
                        child: Lottie.asset(
                          'assets/animations/animation.json',
                        ),
                      )
                          : Text(
                        '₦${_balance.toStringAsFixed(2)}',
                        style: AppTheme.generalWallet,
                      ),
                      const SizedBox(height: 16),

                      // Different layout for passengers vs drivers
                      widget.user.userType == 'passenger'
                          ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: _isProcessing ? null : _showAddFundsDialog,
                              icon: Icon(
                                Icons.add_circle_outline,
                                size: 32,
                                color: Colors.green,
                              ),
                            ),
                            Text(
                              "Add",
                              style: TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                          ],
                        ),
                      )
                          : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Add Funds Icon Button
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: _isProcessing ? null : _showAddFundsDialog,
                                icon: Icon(
                                  Icons.add_circle_outline,
                                  size: 32,
                                  color: Colors.green,
                                ),
                              ),
                              Text(
                                "Add",
                                style: TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(width: 40),
                          // Earnings Icon Button (Drivers only)
                          if (widget.user.userType == 'driver')
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => DriverEarningsScreen(user: widget.user),
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.bar_chart,
                                    size: 32,
                                    color: Colors.blue,
                                  ),
                                ),
                                Text(
                                  "Earnings",
                                  style: TextStyle(color: Colors.white60, fontSize: 12),
                                ),
                              ],
                            ),
                          const SizedBox(width: 40),
                          // Withdraw Icon Button (Drivers only)
                          if (widget.user.userType == 'driver')
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => WithdrawalScreen(user: widget.user),
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.wallet,
                                    size: 32,
                                    color: Colors.orange,
                                  ),
                                ),
                                Text(
                                  "Withdraw",
                                  style: TextStyle(color: Colors.white60, fontSize: 12),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),


                // Filter Chips
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildFilterChip('All', 0),
                      const SizedBox(width: 8),
                      _buildFilterChip('Credits', 1),
                      const SizedBox(width: 8),
                      _buildFilterChip('Debits', 2),
                    ],
                  ),
                ),



                // ===============Withdrawal History Card=====================

                if (widget.user.isDriver)
                Card(
                  margin: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.history, color: Colors.deepPurple),
                    ),
                    title: const Text('Withdrawal History'),
                    subtitle: const Text('View all your withdrawal requests and status'),
                    trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DriverWithdrawalHistoryScreen(user: widget.user),
                        ),
                      );
                    },
                  ),
                ),


                // Transaction List
                // _isTransactionsLoading
                //     ? const Center(child: CircularProgressIndicator())
                //     : _transactions.isEmpty
                //     ? const Center(child: Text('No transactions yet'))
                //     : ListView.builder(
                _isTransactionsLoading
                    ? Center(
                  child: SizedBox(
                    height: 210,
                    width: 260,
                    child: Lottie.asset(
                      'assets/animations/animation.json',
                    ),
                  ),
                )
                    : _transactions.isEmpty
                    ? const Center(child: Text('No transactions yet'))
                    : ListView.builder(
                  // ... your existing code

                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: _filteredTransactions.length,
                  itemBuilder: (context, index) {
                    final tx = _filteredTransactions[index];
                    final isCredit = tx['amount'] > 0;
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                          color: isCredit ? Colors.green : Colors.red,
                        ),
                        title: Text(tx['description']),
                        subtitle: Text(
                          DateTime.parse(tx['created_at']).toString().substring(0, 16),
                        ),
                        trailing: Text(
                          '${isCredit ? '+' : ''}₦${tx['amount'].abs().toStringAsFixed(2)}',
                          style: TextStyle(
                            color: isCredit ? Colors.green : Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),







    );
  }
}


