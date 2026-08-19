import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../referral/referral_screen.dart';
import 'package:permission_handler/permission_handler.dart';

import '../widgets/gradient_scaffold.dart';


class EmergencyContactScreen extends StatefulWidget {
  final AppUser user;
  const EmergencyContactScreen({super.key, required this.user});

  @override
  State<EmergencyContactScreen> createState() => _EmergencyContactScreenState();
}

class _EmergencyContactScreenState extends State<EmergencyContactScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  List<Map<String, dynamic>> _contacts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() => _loading = true);
    final supabase = Supabase.instance.client;
    final response = await supabase
        .from('emergency_contacts')
        .select()
        .eq('user_id', widget.user.uid)
        .order('created_at', ascending: true);

    setState(() {
      _contacts = List<Map<String, dynamic>>.from(response);
      _loading = false;
    });
  }

  Future<void> _addContact() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (phone.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid phone number'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _loading = true);
    final supabase = Supabase.instance.client;
    await supabase.from('emergency_contacts').insert({
      'user_id': widget.user.uid,
      'name': name,
      'phone': phone,
    });

    _nameController.clear();
    _phoneController.clear();
    Navigator.pop(context);
    await _loadContacts();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Emergency contact added'), backgroundColor: Colors.green),
    );
  }

  Future<void> _deleteContact(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Contact'),
        content: const Text('Remove this emergency contact?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      final supabase = Supabase.instance.client;
      await supabase.from('emergency_contacts').delete().eq('id', id);
      await _loadContacts();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contact deleted'), backgroundColor: Colors.green),
      );
    }
  }

  Future<void> _callContact(String phone) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    }
  }

  // Future<void> _sendSOS() async {
  //   final supabase = Supabase.instance.client;
  //
  //   // Get driver's current location if ride is active
  //   final activeRide = await supabase
  //       .from('active_rides')
  //       .select('pickup_address, driver_lat, driver_lng')
  //       .eq('passenger_id', widget.user.uid)
  //       .neq('status', 'completed')
  //       .neq('status', 'cancelled')
  //       .maybeSingle();
  //
  //   String location = 'Location unavailable';
  //   if (activeRide != null && activeRide['driver_lat'] != null) {
  //     location = 'https://maps.google.com/?q=${activeRide['driver_lat']},${activeRide['driver_lng']}';
  //   }
  //
  //   // Send SOS to all emergency contacts
  //   for (var contact in _contacts) {
  //     final message = '🚨 EMERGENCY SOS 🚨\n\n'
  //         '${widget.user.displayName} needs help!\n\n'
  //         'Location: $location\n\n'
  //         'Please contact them immediately.';
  //
  //     final Uri smsUri = Uri(scheme: 'sms', path: contact['phone'], query: 'body=${Uri.encodeComponent(message)}');
  //     await launchUrl(smsUri);
  //   }
  //
  //   ScaffoldMessenger.of(context).showSnackBar(
  //     const SnackBar(content: Text('SOS sent to your emergency contacts!'), backgroundColor: Colors.red),
  //   );
  // }


  Future<void> _sendSOS() async {
    if (_contacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No emergency contacts added'), backgroundColor: Colors.orange),
      );
      return;
    }

    final supabase = Supabase.instance.client;

    final activeRide = await supabase
        .from('active_rides')
        .select('pickup_address, driver_lat, driver_lng')
        .eq('passenger_id', widget.user.uid)
        .neq('status', 'completed')
        .neq('status', 'cancelled')
        .maybeSingle();

    String location = 'Location unavailable';
    if (activeRide != null && activeRide['driver_lat'] != null) {
      location = 'https://maps.google.com/?q=${activeRide['driver_lat']},${activeRide['driver_lng']}';
    }

    // Combine all phone numbers with commas for group SMS
    final allPhones = _contacts.map((c) => c['phone']).join(',');

    final message = '🚨 EMERGENCY SOS 🚨\n\n'
        '${widget.user.displayName} needs help!\n\n'
        'Location: $location\n\n'
        'Please contact them immediately at ${widget.user.phone}.';

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: allPhones,
      query: 'body=${Uri.encodeComponent(message)}',
    );

    try {
      await launchUrl(smsUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      print('SMS error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open SMS app'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _sendSMS(String phone, String name) async {
    final String message = '🚨 EMERGENCY SOS from ${widget.user.displayName} 🚨\n\n'
        'This is an emergency alert from TegZee ride app.\n\n'
        'Please contact ${widget.user.displayName} immediately at ${widget.user.phone}.\n\n'
        'Thank you.';

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: phone,
      query: 'body=${Uri.encodeComponent(message)}',
    );

    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open SMS app'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      print('SMS error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send SMS'), backgroundColor: Colors.red),
      );
    }
  }

  void _showAddDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Emergency Contact'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Full Name', hintText: 'e.g., John Doe'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: 'Phone Number', hintText: 'e.g., 08012345678'),
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _addContact, child: const Text('Save')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Emergency Contacts', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: _showAddDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // SOS Button
          Container(
            margin: const EdgeInsets.all(16),
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _contacts.isEmpty ? null : _sendSOS,
              icon: const Icon(Icons.sos, size: 28),
              label: const Text('SOS EMERGENCY', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          // Contacts List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _contacts.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.contact_emergency, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No emergency contacts', style: TextStyle(color: Colors.grey[600])),
                  const SizedBox(height: 8),
                  Text('Add contacts to send SOS alerts', style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _contacts.length,
              itemBuilder: (context, index) {
                final contact = _contacts[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.red.shade100,
                      child: const Icon(Icons.person, color: Colors.red),
                    ),
                    title: Text(contact['name']),
                    subtitle: Text(contact['phone']),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // IconButton(
                        //   icon: const Icon(Icons.message, color: Colors.blue),
                        //   onPressed: () async {
                        //     final Uri smsUri = Uri(
                        //       scheme: 'sms',
                        //       path: contact['phone'],
                        //       query: 'body=Emergency! I need help. Please contact me immediately.',
                        //     );
                        //     if (await canLaunchUrl(smsUri)) {
                        //       await launchUrl(smsUri);
                        //     }
                        //   },
                        // ),
                        IconButton(
                          icon: const Icon(Icons.call, color: Colors.green),
                          onPressed: () => _callContact(contact['phone']),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.message, color: Colors.blue),
                          onPressed: () => _sendSMS(contact['phone'], contact['name']),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _deleteContact(contact['id']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}