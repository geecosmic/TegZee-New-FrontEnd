import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../referral/referral_screen.dart';
import '../widgets/gradient_scaffold.dart';

class BecomeDriverScreen extends StatefulWidget {
  final AppUser user;
  const BecomeDriverScreen({super.key, required this.user});

  @override
  State<BecomeDriverScreen> createState() => _BecomeDriverScreenState();
}

class _BecomeDriverScreenState extends State<BecomeDriverScreen> {
  final _formKey = GlobalKey<FormState>();

  // Personal Details
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  // Vehicle Details
  final _carModelController = TextEditingController();
  final _carColorController = TextEditingController();
  final _licensePlateController = TextEditingController();
  final _carYearController = TextEditingController();

  // Document Upload
  File? _licenseImageFile;
  File? _vehicleImageFile;
  bool _isUploadingLicense = false;
  bool _isUploadingVehicle = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _prefillUserData();
  }

  void _prefillUserData() {
    _fullNameController.text = widget.user.displayName;
    _emailController.text = widget.user.email;
    _phoneController.text = widget.user.phone;
  }

  Future<void> _pickImage(bool isLicense) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        if (isLicense) {
          _licenseImageFile = File(pickedFile.path);
        } else {
          _vehicleImageFile = File(pickedFile.path);
        }
      });
    }
  }

  Future<String?> _uploadImage(File imageFile, String folder) async {
    try {
      final supabase = Supabase.instance.client;
      final fileExt = imageFile.path.split('.').last;
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';

      await supabase.storage.from('driver-documents').upload(
        '$folder/$fileName',
        imageFile,
      );

      return supabase.storage.from('driver-documents').getPublicUrl('$folder/$fileName');
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }

  Future<void> _submitApplication() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (_licenseImageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload your license photo'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (_vehicleImageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload your vehicle photo'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload images
      final licenseUrl = await _uploadImage(_licenseImageFile!, 'licenses');
      final vehicleUrl = await _uploadImage(_vehicleImageFile!, 'vehicles');

      final supabase = Supabase.instance.client;

      // Check if already applied
      final existing = await supabase
          .from('driver_applications')
          .select()
          .eq('user_id', widget.user.uid)
          .maybeSingle();

      if (existing != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You have already applied. Wait for verification.'),
            backgroundColor: Colors.orange,
          ),
        );
        setState(() => _isSubmitting = false);
        return;
      }

      // Submit application
      await supabase.from('driver_applications').insert({
        'user_id': widget.user.uid,
        'full_name': _fullNameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'car_model': _carModelController.text.trim(),
        'car_color': _carColorController.text.trim(),
        'license_plate': _licensePlateController.text.trim(),
        'car_year': _carYearController.text.trim(),
        'license_image': licenseUrl,
        'vehicle_image': vehicleUrl,
        'status': 'pending',
        'created_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Application submitted! We will review it shortly.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildImageUploader(String label, File? imageFile, bool isLicense) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _pickImage(isLicense),
          child: Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade400),
              image: imageFile != null
                  ? DecorationImage(image: FileImage(imageFile), fit: BoxFit.cover)
                  : null,
            ),
            child: imageFile == null
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.camera_alt, size: 40, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Tap to upload photo', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
                : null,
          ),
        ),
        if (imageFile != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '✅ Photo uploaded',
              style: TextStyle(color: Colors.green[700], fontSize: 12),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Become a Driver', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Personal Information',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _fullNameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (v) => v!.isEmpty ? 'Name required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email),
                ),
                enabled: false,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
                validator: (v) => v!.isEmpty ? 'Phone required' : null,
              ),
              const SizedBox(height: 24),
              const Text(
                'Vehicle Information',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _carModelController,
                decoration: const InputDecoration(
                  labelText: 'Car Model',
                  hintText: 'e.g., Camry, Accord',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.directions_car),
                ),
                validator: (v) => v!.isEmpty ? 'Car model required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _carColorController,
                decoration: const InputDecoration(
                  labelText: 'Car Color',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.color_lens),
                ),
                validator: (v) => v!.isEmpty ? 'Car color required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _licensePlateController,
                decoration: const InputDecoration(
                  labelText: 'License Plate',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.confirmation_number),
                ),
                validator: (v) => v!.isEmpty ? 'License plate required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _carYearController,
                decoration: const InputDecoration(
                  labelText: 'Car Year',
                  hintText: 'e.g., 2020',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.calendar_today),
                ),
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? 'Car year required' : null,
              ),
              const SizedBox(height: 24),
              const Text(
                'Documents (Photos)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _buildImageUploader('License Photo', _licenseImageFile, true),
              const SizedBox(height: 16),
              _buildImageUploader('Vehicle Photo', _vehicleImageFile, false),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitApplication,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                    'Submit Application',
                    style: TextStyle(fontSize: 18, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Note: Your application will be reviewed by our team.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}