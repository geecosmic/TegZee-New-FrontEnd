import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../referral/referral_screen.dart';
import '../services/wallet_service.dart';
import '../profile/wallet_screen.dart';
import '../widgets/gradient_scaffold.dart';
import 'nearby_drivers_screen.dart';

class PaymentMethodScreen extends StatefulWidget {
  final AppUser user;
  final String pickupAddress;
  final String dropoffAddress;
  final LatLng pickupLatLng;
  final LatLng dropoffLatLng;
  final double estimatedPrice;

  const PaymentMethodScreen({
    super.key,
    required this.user,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickupLatLng,
    required this.dropoffLatLng,
    required this.estimatedPrice,
  });

  @override
  State<PaymentMethodScreen> createState() => _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends State<PaymentMethodScreen> {
  String _selectedMethod = 'cash';
  double _walletBalance = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWalletBalance();
  }

  Future<void> _loadWalletBalance() async {
    final balance = await WalletService.getBalance(widget.user.uid);
    setState(() {
      _walletBalance = balance;
      _isLoading = false;
    });
  }

  Future<void> _addFundsAndRefresh() async {
    // Navigate to WalletScreen
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WalletScreen(user: widget.user),
      ),
    );

    // Refresh balance after returning
    if (result == true) {
      await _loadWalletBalance();
    }
  }

  void _proceedToFindDrivers() {
    if (_selectedMethod == 'wallet' && _walletBalance < widget.estimatedPrice) {
      _showInsufficientBalanceDialog();
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NearbyDriversScreen(
          user: widget.user,
          pickupAddress: widget.pickupAddress,
          dropoffAddress: widget.dropoffAddress,
          pickupLatLng: widget.pickupLatLng,
          dropoffLatLng: widget.dropoffLatLng,
          estimatedPrice: widget.estimatedPrice,
          paymentMethod: _selectedMethod,
        ),
      ),
    );
  }

  void _showInsufficientBalanceDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Insufficient Balance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Wallet Balance: ₦${_walletBalance.toStringAsFixed(0)}'),
            Text('Trip Total: ₦${widget.estimatedPrice.toStringAsFixed(0)}'),
            const SizedBox(height: 8),
            Text('Shortfall: ₦${(widget.estimatedPrice - _walletBalance).toStringAsFixed(0)}'),
            const SizedBox(height: 16),
            const Text('Please add funds or switch to Cash payment.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _addFundsAndRefresh();
            },
            child: const Text('Add Funds'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _selectedMethod = 'cash');
            },
            child: const Text('Switch to Cash'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Payment Method', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'Trip Summary',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text('From: ${widget.pickupAddress}'),
                    Text('To: ${widget.dropoffAddress}'),
                    const SizedBox(height: 8),
                    Text(
                      'Total: ₦${widget.estimatedPrice.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Select Payment Method',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),
            Card(
              color: _selectedMethod == 'wallet'
                  ? Colors.deepPurple
                  : null,
              child: RadioListTile(
                value: 'wallet',
                groupValue: _selectedMethod,
                onChanged: (value) => setState(() => _selectedMethod = value.toString()),
                title: const Text('Wallet'),
                subtitle: Text('Balance: ₦${_walletBalance.toStringAsFixed(0)}'),
                secondary: const Icon(Icons.account_balance_wallet, color: Colors.deepPurple),
              ),
            ),
            Card(
              color: _selectedMethod == 'cash'
                  ? Colors.deepPurple
                  : null,
              child: RadioListTile(
                value: 'cash',
                groupValue: _selectedMethod,
                onChanged: (value) => setState(() => _selectedMethod = value.toString()),
                title: const Text('Cash'),
                subtitle: const Text('Pay directly to driver'),
                secondary: const Icon(Icons.money, color: Colors.green),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _proceedToFindDrivers,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Continue', style: TextStyle(fontSize: 18, color:Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}