import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import '../referral/referral_screen.dart';
import '../services/saved_places_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

import '../widgets/gradient_scaffold.dart';



// ==============Add Saved Place screen ====================================

class AddSavedPlaceScreen extends StatefulWidget {
  final AppUser user;
  const AddSavedPlaceScreen({super.key, required this.user});

  @override
  State<AddSavedPlaceScreen> createState() => _AddSavedPlaceScreenState();
}

class _AddSavedPlaceScreenState extends State<AddSavedPlaceScreen> {
  String _selectedType = 'favorite';
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  LatLng? _selectedLatLng;
  bool _isLoading = false;

  final List<Map<String, dynamic>> _placeTypes = [
    {'value': 'home', 'label': 'Home', 'icon': Icons.home},
    {'value': 'work', 'label': 'Work', 'icon': Icons.work},
    {'value': 'favorite', 'label': 'Favorite', 'icon': Icons.star},
  ];

  Future<void> _pickLocation() async {
    // Navigate to map picker
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerForSavedPlace(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedLatLng = result['latLng'];
        _addressController.text = result['address'];
      });
    }
  }

  Future<void> _savePlace() async {
    if (_addressController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a location'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (_selectedType == 'favorite' && _nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a name for this place'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);

    await SavedPlacesService.savePlace(
      userId: widget.user.uid,
      placeType: _selectedType,
      name: _selectedType == 'favorite' ? _nameController.text.trim() : null,
      address: _addressController.text,
      latitude: _selectedLatLng!.latitude,
      longitude: _selectedLatLng!.longitude,
    );

    setState(() => _isLoading = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Place saved!'), backgroundColor: Colors.green),
      );
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Add Place', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Place Type Selection
            const Text('Place Type', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _placeTypes.map((type) {
                return ChoiceChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(type['icon'], size: 18, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(type['label']),
                    ],
                  ),
                  selected: _selectedType == type['value'],
                  onSelected: (selected) {
                    setState(() {
                      _selectedType = type['value'];
                    });
                  },
                  selectedColor: Colors.yellow[900],
                  // backgroundColor: Colors.deepPurple.withOpacity(0.5),
                  backgroundColor: Colors.transparent,
                  labelStyle: TextStyle(
                    // edit color for icons and home/work/favorite
                    color: _selectedType == type['value'] ? Colors.white : Colors.yellow,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            // Custom name (only for favorites)
            if (_selectedType == 'favorite')
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Place Name',
                  hintText: 'e.g., Gym, Mall, Friend\'s House',
                  prefixIcon: Icon(Icons.label),
                  border: OutlineInputBorder(),
                ),
              ),

            if (_selectedType == 'favorite') const SizedBox(height: 16),

            // Location selection
            TextField(
              controller: _addressController,
              style: const TextStyle(color: Colors.black),
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'Location',
                hintText: 'Tap to select on map',
                labelStyle: const TextStyle(color: Colors.brown),  // Add this
                hintStyle: const TextStyle(color: Colors.brown),   // Add this
                prefixIcon: const Icon(Icons.location_on),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.map),
                  onPressed: _pickLocation,
                ),
                border: const OutlineInputBorder(),
              ),
              onTap: _pickLocation,
            ),

            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _savePlace,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Save Place', style: TextStyle(fontSize: 16,color: Colors.white),),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Simple location picker
class LocationPickerForSavedPlace extends StatefulWidget {
  const LocationPickerForSavedPlace({super.key});

  @override
  State<LocationPickerForSavedPlace> createState() => _LocationPickerForSavedPlaceState();
}

class _LocationPickerForSavedPlaceState extends State<LocationPickerForSavedPlace> {
  GoogleMapController? _mapController;
  LatLng? _selectedLocation;
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = false;
  bool _isGettingLocation = false;

  @override
  void initState() {
    super.initState();
    _getCurrentLocationAndSet();
  }

  Future<void> _getCurrentLocationAndSet() async {
    setState(() => _isGettingLocation = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('Location permission denied');
          setState(() => _isGettingLocation = false);
          return;
        }
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      String address = 'Current Location';
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        if (place.street != null && place.street!.isNotEmpty) {
          address = place.street!;
        } else if (place.name != null && place.name!.isNotEmpty) {
          address = place.name!;
        } else if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          address = place.subLocality!;
        } else if (place.locality != null && place.locality!.isNotEmpty) {
          address = place.locality!;
        }
      }

      final currentLatLng = LatLng(position.latitude, position.longitude);

      setState(() {
        _selectedLocation = currentLatLng;
        _searchController.text = address;  // ← ADD THIS LINE
        _isGettingLocation = false;
      });

      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(currentLatLng, 15));

    } catch (e) {
      print('Error getting current location: $e');
      setState(() => _isGettingLocation = false);
    }
  }

  Future<String> _getAddressFromLatLng(LatLng position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        String address = '';

        if (place.street != null && place.street!.isNotEmpty) {
          address = place.street!;
        } else if (place.name != null && place.name!.isNotEmpty) {
          address = place.name!;
        } else if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          address = place.subLocality!;
        } else if (place.locality != null && place.locality!.isNotEmpty) {
          address = place.locality!;
        } else {
          address =
          '${position.latitude.toStringAsFixed(4)}, ${position.longitude
              .toStringAsFixed(4)}';
        }
        return address;
      }
      return 'Selected location';
    } catch (e) {
      print('Reverse geocoding error: $e');
      return 'Selected location';
    }
  }

  Future<void> _searchAndConfirm(String query) async {
    if (query
        .trim()
        .isEmpty) return;

    setState(() => _isLoading = true);

    try {
      List<Location> locations = await locationFromAddress(query);
      if (locations.isNotEmpty) {
        final latLng = LatLng(
            locations.first.latitude, locations.first.longitude);
        final address = await _getAddressFromLatLng(latLng);

        if (mounted) {
          Navigator.pop(context, {
            'latLng': latLng,
            'address': address,
          });
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Location not found. Try a different address.')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
    setState(() => _isLoading = false);
  }

  Future<void> _confirmCurrentLocation() async {
    if (_selectedLocation == null) return;

    setState(() => _isLoading = true);
    final address = await _getAddressFromLatLng(_selectedLocation!);
    if (mounted) {
      Navigator.pop(context, {
        'latLng': _selectedLocation,
        'address': address,
      });
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Select Location'),
        // backgroundColor: Colors.deepPurple,
        actions: [
          TextButton(
            onPressed: _selectedLocation != null
                ? _confirmCurrentLocation
                : null,
            child: const Text('Confirm', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _selectedLocation ?? const LatLng(6.5244, 3.3792),
              zoom: 14,
            ),
            onMapCreated: (controller) => _mapController = controller,
            onTap: (latLng) {
              setState(() {
                _selectedLocation = latLng;
              });
            },
            markers: _selectedLocation != null
                ? {
              Marker(
                markerId: const MarkerId('selected'),
                position: _selectedLocation!,
                infoWindow: const InfoWindow(title: 'Selected Location'),
              ),
            }
                : {},
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
          ),
          if (_isLoading || _isGettingLocation)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Card(
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.black),
                decoration: InputDecoration(
                  hintText: 'Search for a place...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                onSubmitted: _searchAndConfirm,
              ),
            ),
          ),
          Positioned(
            bottom: 30,
            left: 20,
            right: 20,
            child: ElevatedButton.icon(
              onPressed: _selectedLocation != null
                  ? _confirmCurrentLocation
                  : null,
              icon: const Icon(Icons.my_location),
              label: const Text('Confirm Current Location'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


  Future<String> _getAddressFromLatLng(LatLng position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        return [
          place.street,
          place.subLocality,
          place.locality,
        ].where((s) => s != null && s.isNotEmpty).join(', ');
      }
    } catch (e) {
      print('Geocoding error: $e');
    }
    return 'Selected location';
  }
