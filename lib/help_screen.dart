import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/gradient_scaffold.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Help & Support', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildCard(
              icon: Icons.phone_in_talk,
              title: 'Call Support',
              subtitle: 'Available 24/7',
              color: Colors.green,
              onTap: () async {
                final Uri phoneUri = Uri(scheme: 'tel', path: '+2348136285727');
                if (await canLaunchUrl(phoneUri)) {
                  await launchUrl(phoneUri);
                }
              },
            ),
            _buildCard(
              icon: Icons.email,
              title: 'Email Us',
              subtitle: 'Response within 24 hours',
              color: Colors.blue,
              onTap: () async {
                final Uri emailUri = Uri(
                  scheme: 'mailto',
                  path: 'support@tegzee.com',
                  query: 'subject=TegZee Support Request',
                );

                if (await canLaunchUrl(emailUri)) {
                  await launchUrl(emailUri);
                } else {
                  // Fallback: Copy email to clipboard
                  await Clipboard.setData(const ClipboardData(text: 'support@tegzee.com'));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Email address copied to clipboard: support@tegzee.com',style: TextStyle(color: Colors.white),),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
            ),
            // _buildCard(
            //   icon: Icons.email,
            //   title: 'Email Us',
            //   subtitle: 'Response within 24 hours',
            //   color: Colors.blue,
            //   onTap: () async {
            //     final Uri emailUri = Uri(scheme: 'mailto', path: 'support@tegzee.com');
            //     if (await canLaunchUrl(emailUri)) {
            //       await launchUrl(emailUri);
            //     }
            //   },
            // ),
            _buildCard(
              icon: Icons.chat_bubble_outline,
              title: 'Live Chat',
              subtitle: 'Chat with an agent',
              color: Colors.purple,
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Live chat coming soon!')),
                );
              },
            ),
            _buildCard(
              icon: Icons.help_outline,
              title: 'FAQs',
              subtitle: 'Frequently asked questions',
              color: Colors.orange,
              onTap: () {
                _showFaqDialog(context);
              },
            ),
            _buildCard(
              icon: Icons.shield_outlined,
              title: 'Safety Tips',
              subtitle: 'Ride safely with TegZee',
              color: Colors.red,
              onTap: () {
                _showSafetyDialog(context);
              },
            ),
            _buildCard(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Payment Issues',
              subtitle: 'Wallet & payment help',
              color: Colors.teal,
              onTap: () {
                _showPaymentHelpDialog(context);
              },
            ),
            const SizedBox(height: 20),
            Text(
              'Version 1.0.0',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  void _showFaqDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Frequently Asked Questions',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: const [
                    _FaqTile(
                      question: 'How do I book a ride?',
                      answer: 'Enter pickup and dropoff locations, then tap "Find Nearby Drivers". Select a driver and confirm.',
                    ),
                    _FaqTile(
                      question: 'How do I add money to wallet?',
                      answer: 'Go to Wallet screen, tap "Add Funds", enter amount and pay via card.',
                    ),
                    _FaqTile(
                      question: 'How do I become a driver?',
                      answer: 'Contact support to verify your documents and complete driver registration.',
                    ),
                    _FaqTile(
                      question: 'What if my ride is cancelled?',
                      answer: 'If driver cancels, no charge. If you cancel after driver accepts, a fee may apply.',
                    ),
                    _FaqTile(
                      question: 'How do I report an issue?',
                      answer: 'Use Help & Support section to call, email, or chat with us.',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showSafetyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Safety Tips'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('✓ Verify driver photo and car details before entering'),
            SizedBox(height: 8),
            Text('✓ Share your trip status with family/friends'),
            SizedBox(height: 8),
            Text('✓ Use SOS button in emergency'),
            SizedBox(height: 8),
            Text('✓ Rate your ride after each trip'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showPaymentHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Payment Help'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('• Wallet not updating? Pull down to refresh'),
            SizedBox(height: 8),
            Text('• Payment failed? Check card details and balance'),
            SizedBox(height: 8),
            Text('• Refunds take 3-5 business days'),
            SizedBox(height: 8),
            Text('• Drivers: Minimum withdrawal ₦1000'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  final String question;
  final String answer;
  const _FaqTile({required this.question, required this.answer});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ExpansionTile(
        title: Text(question, style: const TextStyle(fontWeight: FontWeight.w500)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(answer, style: TextStyle(color: Colors.grey[700])),
          ),
        ],
      ),
    );
  }
}