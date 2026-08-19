import 'package:flutter/material.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Terms of Service', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.backgroundGradient,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSection(
                '1. Acceptance of Terms',
                'By downloading, accessing, or using the TegZee application, you agree to be bound by these Terms of Service.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '2. Eligibility',
                'You must be at least 18 years old to use this app. By using TegZee, you represent that you meet this requirement.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '3. User Accounts',
                'You are responsible for maintaining the confidentiality of your account credentials. You agree to accept responsibility for all activities that occur under your account.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '4. Ride Services',
                'TegZee connects passengers with drivers. We do not provide transportation services ourselves. Drivers are independent contractors, not employees of TegZee.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '5. Payments',
                'All payments are processed securely. Fares are calculated based on distance, time, and applicable surge pricing. You agree to pay all charges incurred.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '6. Cancellations',
                'Passengers may cancel a ride within 5 minutes of booking without penalty. Late cancellations may incur a fee.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '7. Driver Conduct',
                'Drivers must maintain professional conduct at all times. Any form of harassment or unsafe driving will result in account suspension.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '8. Passenger Conduct',
                'Passengers must treat drivers with respect. Damaging a driver\'s vehicle may result in additional charges.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '9. Limitation of Liability',
                'TegZee is not liable for any indirect, incidental, or consequential damages arising from your use of the service.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '10. Changes to Terms',
                'We reserve the right to modify these terms at any time. Continued use of the app constitutes acceptance of the updated terms.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '11. Termination',
                'We may terminate or suspend your account immediately for violation of these terms.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '12. Contact Us',
                'For questions about these Terms, contact us at: support@tegzee.com',
              ),
              const SizedBox(height: 40),
              Center(
                child: Text(
                  'Last updated: ${DateTime.now().year}',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          content,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white70,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}