import 'package:flutter/material.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy', style: TextStyle(color: Colors.white)),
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
                '1. Information We Collect',
                'We collect information you provide directly to us, including:\n\n• Name, email address, and phone number\n• Payment information\n• Location data when you use our services\n• Ride history and preferences\n• Device information and app usage data',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '2. How We Use Your Information',
                'We use your information to:\n\n• Connect you with drivers\n• Process payments\n• Improve our services\n• Send important updates\n• Ensure safety and security\n• Comply with legal obligations',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '3. Location Data',
                'We collect real-time location data to enable ride matching and tracking. You can disable location services in your device settings, but this will affect app functionality.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '4. Payment Information',
                'Payment transactions are processed by secure third-party payment processors. We do not store your full payment card details.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '5. Data Sharing',
                'We share your information with:\n\n• Drivers to facilitate rides\n• Payment processors for transactions\n• Law enforcement when required by law\n\nWe do not sell your personal information to third parties.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '6. Data Security',
                'We implement industry-standard security measures to protect your information. However, no method of transmission over the internet is 100% secure.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '7. Your Rights',
                'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Request deletion of your data\n• Opt out of marketing communications',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '8. Children\'s Privacy',
                'Our services are not intended for users under 18. We do not knowingly collect information from children.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '9. Data Retention',
                'We retain your information as long as your account is active or as needed to provide services. You may request account deletion at any time.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '10. Changes to This Policy',
                'We may update this privacy policy from time to time. We will notify you of any material changes.',
              ),
              const SizedBox(height: 16),
              _buildSection(
                '11. Contact Us',
                'If you have questions about this Privacy Policy, contact us at:\n\nEmail: eyogeorge23@gmail.com\nAddress: Idado Estate,Lagos, Nigeria',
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