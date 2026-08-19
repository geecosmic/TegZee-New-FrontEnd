import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';
import '../services/wallet_service.dart';
import 'package:ridefi/referral/referral_screen.dart';

import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';

class DriverEarningsScreen extends StatefulWidget {
  final AppUser user;
  const DriverEarningsScreen({super.key, required this.user});

  @override
  State<DriverEarningsScreen> createState() => _DriverEarningsScreenState();
}

class _DriverEarningsScreenState extends State<DriverEarningsScreen> {
  String _selectedPeriod = 'week'; // 'day', 'week', 'month'
  Map<String, dynamic> _earnings = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadEarnings();
  }

  Future<void> _loadEarnings() async {
    setState(() => _loading = true);

    // Get current wallet balance
    final balance = await WalletService.getBalance(widget.user.uid);

    // Get transactions
    final transactions = await WalletService.getTransactions();

    // Calculate earnings based on period
    final now = DateTime.now();
    final filtered = transactions.where((tx) {
      final date = DateTime.parse(tx['created_at']);
      // if (tx['description'].contains('Ride earnings') || tx['amount'] > 0) {
      if (tx['description'].contains('Ride earnings')) {
        if (_selectedPeriod == 'day') {
          return date.day == now.day && date.month == now.month;
        } else if (_selectedPeriod == 'week') {
          // final startOfWeek = now.subtract(Duration(days: now.weekday - 1));

          final startOfWeek = now.subtract(Duration(days: now.weekday % 7)); //first day of the week Sunday
          return date.isAfter(startOfWeek);
        } else {
          return date.month == now.month && date.year == now.year;
        }
      }
      return false;
    }).toList();

    final totalEarnings = filtered.fold<double>(0, (sum, tx) => sum + (tx['amount'] as num).toDouble());
    final rideCount = filtered.length;

    setState(() {
      _earnings = {
        'total': totalEarnings,
        'count': rideCount,
        'average': rideCount > 0 ? totalEarnings / rideCount : 0,
      };
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('My Earnings', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.backgroundGradient,
        ),
        child: _loading
            ? Center(
          child: SizedBox(
            width: 280,
            height: 300,
            child: Lottie.asset(
              'assets/animations/animation.json',
            ),
          ),
        )
            : SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Period selector
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildPeriodChip('Day', 'day'),
                  const SizedBox(width: 8),
                  _buildPeriodChip('Week', 'week'),
                  const SizedBox(width: 8),
                  _buildPeriodChip('Month', 'month'),
                ],
              ),
              const SizedBox(height: 24),

              // Total earnings card
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text(
                        'Total Earnings',
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '₦${(_earnings['total'] ?? 0).toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Stats row
              Row(
                children: [
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const Icon(Icons.emoji_events, color: Colors.orange),
                            const SizedBox(height: 8),
                            Text(
                              '${_earnings['count'] ?? 0}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text('Rides', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const Icon(Icons.trending_up, color: Colors.blue),
                            const SizedBox(height: 8),
                            Text(
                              '₦${(_earnings['average'] ?? 0).toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text('Avg per ride', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),

              // Recent earnings list
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Recent Earnings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),

              FutureBuilder(
                future: WalletService.getTransactions(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox();
                  final earnings = (snapshot.data ?? [])
                      .where((tx) => tx['description'].contains('Ride earnings'))
                      .toList();

                  if (earnings.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text('No earnings yet'),
                      ),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: earnings.length > 10 ? 10 : earnings.length,
                    itemBuilder: (context, index) {
                      final tx = earnings[index];
                      final date = DateTime.parse(tx['created_at']);
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green.withOpacity(0.2),
                          child: const Icon(Icons.attach_money, color: Colors.green),
                        ),
                        title: Text('₦${(tx['amount'] as num).toStringAsFixed(0)}'),
                        subtitle: Text(DateFormat('dd MMM yyyy, hh:mm a').format(date)),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      );
                    },
                  );
                },
              ),
              // const SizedBox(height: 100),
            ],
          ),
        ),

      ),
    );
  }

  Widget _buildPeriodChip(String label, String value) {
    final isSelected = _selectedPeriod == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedPeriod = value;
            _loadEarnings();
          });
        }
      },
      backgroundColor: Colors.grey.shade200,
      selectedColor: Colors.deepPurple,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
      ),
    );
  }
}