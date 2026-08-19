import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../referral/referral_screen.dart';

class VehicleScreen extends StatefulWidget {
  final AppUser user;
  const VehicleScreen({super.key, required this.user});

  @override
  State<VehicleScreen> createState() => _VehicleScreenState();
}

class _VehicleScreenState extends State<VehicleScreen> {
  String _vehicleType = '';
  String _brand = '';
  String _model = '';
  String _year = '';
  String _color = '';
  String _licensePlate = '';
  String _seatingCapacity = '4';
  String _transmission = '';
  String _fuelType = '';
  String _vehicleImage = '';
  File? _imageFile;

  // Driver photo fields
  File? _driverImageFile;
  String _driverPhotoUrl = '';
  bool _isUploadingDriverPhoto = false;

  bool _hasAC = true;
  bool _hasGPS = false;
  bool _hasMusic = false;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploading = false;

  final List<String> _vehicleTypes = ['SUV', 'Sedan', 'Hatchback', 'Coupe', 'Convertible', 'Van', 'Truck'];
  final List<String> _brands = ['Toyota', 'Honda', 'Ford', 'Mercedes-Benz', 'BMW', 'Audi', 'Lexus', 'Hyundai', 'Kia', 'Nissan', 'Tesla', 'Other'];
  final List<String> _transmissions = ['Automatic', 'Manual'];
  final List<String> _fuelTypes = ['Petrol', 'Diesel', 'Electric', 'Hybrid'];
  final List<String> _years = List.generate(30, (i) => (DateTime.now().year - i).toString());

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadVehicleInfo();
  }

  Future<void> _loadVehicleInfo() async {
    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('profiles')
          .select('vehicle_type, brand, car_model, year, car_color, license_plate, seating_capacity, transmission, fuel_type, has_ac, has_gps, has_music, vehicle_image, driver_photo')
          .eq('uid', widget.user.uid)
          .single();

      setState(() {
        _vehicleType = response['vehicle_type'] ?? '';
        _brand = response['brand'] ?? '';
        _model = response['car_model'] ?? '';
        _year = response['year'] ?? '';
        _color = response['car_color'] ?? '';
        _licensePlate = response['license_plate'] ?? '';
        _seatingCapacity = response['seating_capacity']?.toString() ?? '4';
        _transmission = response['transmission'] ?? '';
        _fuelType = response['fuel_type'] ?? '';
        _hasAC = response['has_ac'] ?? true;
        _hasGPS = response['has_gps'] ?? false;
        _hasMusic = response['has_music'] ?? false;
        _vehicleImage = response['vehicle_image'] ?? '';
        _driverPhotoUrl = response['driver_photo'] ?? '';
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading vehicle info: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _imageFile = File(image.path);
      });
    }
  }

  Future<void> _pickDriverPhoto() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _driverImageFile = File(image.path);
      });
    }
  }

  Future<String?> _uploadImage() async {
    if (_imageFile == null) return _vehicleImage;

    setState(() => _isUploading = true);

    try {
      final supabase = Supabase.instance.client;
      final fileExt = _imageFile!.path.split('.').last;
      final fileName = 'vehicle_${widget.user.uid}_${DateTime.now().millisecondsSinceEpoch}.$fileExt';

      await supabase.storage.from('vehicle-images').upload(fileName, _imageFile!);
      final imageUrl = supabase.storage.from('vehicle-images').getPublicUrl(fileName);

      setState(() => _isUploading = false);
      return imageUrl;
    } catch (e) {
      print('Error uploading image: $e');
      setState(() => _isUploading = false);
      return null;
    }
  }


  Future<String?> _uploadDriverPhoto() async {
    if (_driverImageFile == null) return _driverPhotoUrl;

    setState(() => _isUploadingDriverPhoto = true);

    try {
      final supabase = Supabase.instance.client;
      final fileExt = _driverImageFile!.path.split('.').last;
      final fileName = 'driver_${widget.user.uid}_${DateTime.now().millisecondsSinceEpoch}.$fileExt';

      await supabase.storage.from('driver-photos').upload(fileName, _driverImageFile!);
      final imageUrl = supabase.storage.from('driver-photos').getPublicUrl(fileName);

      setState(() => _isUploadingDriverPhoto = false);
      return imageUrl;
    } catch (e) {
      print('Error uploading driver photo: $e');
      setState(() => _isUploadingDriverPhoto = false);
      return null;
    }
  }

  Future<void> _saveVehicleInfo() async {
    setState(() => _isSaving = true);

    try {
      final supabase = Supabase.instance.client;

      // Upload vehicle image if changed
      String? imageUrl = _vehicleImage;
      if (_imageFile != null) {
        imageUrl = await _uploadImage();
      }

      // Upload driver photo if changed
      String? driverPhotoUrl = _driverPhotoUrl;
      if (_driverImageFile != null) {
        driverPhotoUrl = await _uploadDriverPhoto();
      }

      await supabase.from('profiles').update({
        'vehicle_type': _vehicleType,
        'brand': _brand,
        'car_model': _model,
        'year': _year,
        'car_color': _color,
        'license_plate': _licensePlate,
        'seating_capacity': int.tryParse(_seatingCapacity) ?? 4,
        'transmission': _transmission,
        'fuel_type': _fuelType,
        'has_ac': _hasAC,
        'has_gps': _hasGPS,
        'has_music': _hasMusic,
        'vehicle_image': imageUrl,
        'driver_photo': driverPhotoUrl,
      }).eq('uid', widget.user.uid);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vehicle information saved!'), backgroundColor: Colors.green),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vehicle Information', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.deepPurple,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveVehicleInfo,
            child: Text(
              'Save',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Driver Photo Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'Driver Photo',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _pickDriverPhoto,
                      child: Container(
                        height: 120,
                        width: 120,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(60),
                          image: _driverImageFile != null
                              ? DecorationImage(
                            image: FileImage(_driverImageFile!),
                            fit: BoxFit.cover,
                          )
                              : (_driverPhotoUrl.isNotEmpty
                              ? DecorationImage(
                            image: NetworkImage(_driverPhotoUrl),
                            fit: BoxFit.cover,
                          )
                              : null),
                        ),
                        child: (_driverImageFile == null && _driverPhotoUrl.isEmpty)
                            ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.camera_alt, size: 30, color: Colors.grey),
                              SizedBox(height: 4),
                              Text('Add Photo', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        )
                            : (_isUploadingDriverPhoto
                            ? const Center(child: CircularProgressIndicator())
                            : null),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Vehicle Image Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'Vehicle Photo',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        height: 150,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                          image: _imageFile != null
                              ? DecorationImage(
                            image: FileImage(_imageFile!),
                            fit: BoxFit.cover,
                          )
                              : (_vehicleImage.isNotEmpty
                              ? DecorationImage(
                            image: NetworkImage(_vehicleImage),
                            fit: BoxFit.cover,
                          )
                              : null),
                        ),
                        child: (_imageFile == null && _vehicleImage.isEmpty)
                            ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo, size: 40, color: Colors.grey),
                              SizedBox(height: 8),
                              Text('Tap to add vehicle photo'),
                            ],
                          ),
                        )
                            : (_isUploading
                            ? const Center(child: CircularProgressIndicator())
                            : null),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Vehicle Type
            DropdownButtonFormField<String>(
              value: _vehicleType.isEmpty ? null : _vehicleType,
              hint: const Text('Select Vehicle Type'),
              decoration: const InputDecoration(
                labelText: 'Vehicle Type',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.directions_car),
              ),
              items: _vehicleTypes.map((type) => DropdownMenuItem(
                value: type,
                child: Text(type),
              )).toList(),
              onChanged: (value) => setState(() => _vehicleType = value!),
            ),
            const SizedBox(height: 16),

            // Brand
            DropdownButtonFormField<String>(
              value: _brand.isEmpty ? null : _brand,
              hint: const Text('Select Brand'),
              decoration: const InputDecoration(
                labelText: 'Brand',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.business),
              ),
              items: _brands.map((brand) => DropdownMenuItem(
                value: brand,
                child: Text(brand),
              )).toList(),
              onChanged: (value) => setState(() => _brand = value!),
            ),
            const SizedBox(height: 16),

            // Model
            TextField(
              onChanged: (value) => _model = value,
              controller: TextEditingController(text: _model),
              decoration: const InputDecoration(
                labelText: 'Model',
                hintText: 'e.g., Camry, Accord, C-Class',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.model_training),
              ),
            ),
            const SizedBox(height: 16),

            // Year
            DropdownButtonFormField<String>(
              value: _year.isEmpty ? null : _year,
              hint: const Text('Select Year'),
              decoration: const InputDecoration(
                labelText: 'Year',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.calendar_today),
              ),
              items: _years.map((year) => DropdownMenuItem(
                value: year,
                child: Text(year),
              )).toList(),
              onChanged: (value) => setState(() => _year = value!),
            ),
            const SizedBox(height: 16),

            // Color
            TextField(
              onChanged: (value) => _color = value,
              controller: TextEditingController(text: _color),
              decoration: const InputDecoration(
                labelText: 'Color',
                hintText: 'e.g., Red, Black, White',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.color_lens),
              ),
            ),
            const SizedBox(height: 16),

            // License Plate
            TextField(
              onChanged: (value) => _licensePlate = value,
              controller: TextEditingController(text: _licensePlate),
              decoration: const InputDecoration(
                labelText: 'License Plate',
                hintText: 'e.g., ABC-1234',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.confirmation_number),
              ),
            ),
            const SizedBox(height: 16),

            // Seating Capacity
            DropdownButtonFormField<String>(
              value: _seatingCapacity,
              decoration: const InputDecoration(
                labelText: 'Seating Capacity',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.people),
              ),
              items: ['2', '4', '5', '6', '7', '8'].map((cap) => DropdownMenuItem(
                value: cap,
                child: Text('$cap seats'),
              )).toList(),
              onChanged: (value) => setState(() => _seatingCapacity = value!),
            ),
            const SizedBox(height: 16),

            // Transmission
            DropdownButtonFormField<String>(
              value: _transmission.isEmpty ? null : _transmission,
              hint: const Text('Select Transmission'),
              decoration: const InputDecoration(
                labelText: 'Transmission',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.settings),
              ),
              items: _transmissions.map((trans) => DropdownMenuItem(
                value: trans,
                child: Text(trans),
              )).toList(),
              onChanged: (value) => setState(() => _transmission = value!),
            ),
            const SizedBox(height: 16),

            // Fuel Type
            DropdownButtonFormField<String>(
              value: _fuelType.isEmpty ? null : _fuelType,
              hint: const Text('Select Fuel Type'),
              decoration: const InputDecoration(
                labelText: 'Fuel Type',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.local_gas_station),
              ),
              items: _fuelTypes.map((fuel) => DropdownMenuItem(
                value: fuel,
                child: Text(fuel),
              )).toList(),
              onChanged: (value) => setState(() => _fuelType = value!),
            ),
            const SizedBox(height: 16),

            // Features
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Features',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      title: const Text('Air Conditioning'),
                      value: _hasAC,
                      onChanged: (value) => setState(() => _hasAC = value!),
                      activeColor: Colors.deepPurple,
                      contentPadding: EdgeInsets.zero,
                    ),
                    CheckboxListTile(
                      title: const Text('GPS Navigation'),
                      value: _hasGPS,
                      onChanged: (value) => setState(() => _hasGPS = value!),
                      activeColor: Colors.deepPurple,
                      contentPadding: EdgeInsets.zero,
                    ),
                    CheckboxListTile(
                      title: const Text('Bluetooth/AUX Music'),
                      value: _hasMusic,
                      onChanged: (value) => setState(() => _hasMusic = value!),
                      activeColor: Colors.deepPurple,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveVehicleInfo,
              icon: _isSaving
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.save),
              label: Text(_isSaving ? 'Saving...' : 'Save Vehicle Info'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}