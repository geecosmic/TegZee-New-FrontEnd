import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? mapController;

  LatLng? pickupLatLng;
  LatLng? dropoffLatLng;

  final TextEditingController _pickupController = TextEditingController();
  final TextEditingController _dropoffController = TextEditingController();

  static const CameraPosition _lagosCenter = CameraPosition(
    target: LatLng(6.5244, 3.3792),
    zoom: 14,
  );

  final Set<Marker> _markers = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      mapController?.animateCamera(CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)));
    } catch (e) {}
  }

  // Get address from coordinates (Reverse Geocoding)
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
          address = '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
        }

        return address;
      }
      return 'Selected location';
    } catch (e) {
      print('Reverse geocoding error: $e');
      return 'Selected location';
    }
  }

  // Search function
  Future<void> _searchAndMove(String query, bool isPickup) async {
    if (query.trim().isEmpty) return;

    setState(() => _isLoading = true);

    try {
      List<Location> locations = await locationFromAddress(query.trim());
      if (locations.isNotEmpty) {
        final LatLng newPos = LatLng(locations.first.latitude, locations.first.longitude);
        final address = query.trim();

        setState(() {
          if (isPickup) {
            pickupLatLng = newPos;
            _pickupController.text = address;
            _markers.removeWhere((m) => m.markerId.value == 'pickup');
            _markers.add(Marker(
              markerId: const MarkerId('pickup'),
              position: newPos,
              infoWindow: InfoWindow(title: 'Pickup: $address'),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
            ));
          } else {
            dropoffLatLng = newPos;
            _dropoffController.text = address;
            _markers.removeWhere((m) => m.markerId.value == 'dropoff');
            _markers.add(Marker(
              markerId: const MarkerId('dropoff'),
              position: newPos,
              infoWindow: InfoWindow(title: 'Drop-off: $address'),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            ));
          }
        });

        mapController?.animateCamera(CameraUpdate.newLatLngZoom(newPos, 15));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not find "$query". Try tapping on the map instead.')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _onMapTapped(LatLng position) async {
    setState(() => _isLoading = true);

    try {
      final address = await _getAddressFromLatLng(position);

      setState(() {
        if (pickupLatLng == null) {
          pickupLatLng = position;
          _pickupController.text = address;
          _markers.removeWhere((m) => m.markerId.value == 'pickup');
          _markers.add(Marker(
            markerId: const MarkerId('pickup'),
            position: position,
            infoWindow: InfoWindow(title: 'Pickup: $address'),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          ));
        } else if (dropoffLatLng == null) {
          dropoffLatLng = position;
          _dropoffController.text = address;
          _markers.removeWhere((m) => m.markerId.value == 'dropoff');
          _markers.add(Marker(
            markerId: const MarkerId('dropoff'),
            position: position,
            infoWindow: InfoWindow(title: 'Drop-off: $address'),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          ));
        }
      });
    } catch (e) {
      print('Error getting address: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _clearPickup() {
    setState(() {
      pickupLatLng = null;
      _pickupController.clear();
      _markers.removeWhere((m) => m.markerId.value == 'pickup');
    });
  }

  void _clearDropoff() {
    setState(() {
      dropoffLatLng = null;
      _dropoffController.clear();
      _markers.removeWhere((m) => m.markerId.value == 'dropoff');
    });
  }

  void _swapLocations() {
    setState(() {
      // Swap latlng
      final tempLatLng = pickupLatLng;
      pickupLatLng = dropoffLatLng;
      dropoffLatLng = tempLatLng;

      // Swap text
      final tempText = _pickupController.text;
      _pickupController.text = _dropoffController.text;
      _dropoffController.text = tempText;

      // Swap markers
      final tempMarkers = _markers.where((m) => m.markerId.value == 'pickup').toList();
      final dropMarker = _markers.where((m) => m.markerId.value == 'dropoff').toList();

      _markers.clear();

      if (pickupLatLng != null) {
        _markers.add(Marker(
          markerId: const MarkerId('pickup'),
          position: pickupLatLng!,
          infoWindow: InfoWindow(title: 'Pickup: ${_pickupController.text}'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ));
      }

      if (dropoffLatLng != null) {
        _markers.add(Marker(
          markerId: const MarkerId('dropoff'),
          position: dropoffLatLng!,
          infoWindow: InfoWindow(title: 'Drop-off: ${_dropoffController.text}'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ));
      }
    });
  }

  void _confirm() {
    if (_pickupController.text.trim().isEmpty || _dropoffController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select both Pickup and Drop-off locations')),
      );
      return;
    }

    Navigator.pop(context, {
      'pickupLatLng': pickupLatLng,
      'dropoffLatLng': dropoffLatLng,
      'pickupAddress': _pickupController.text.trim(),
      'dropoffAddress': _dropoffController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Pickup & Drop-off',style: TextStyle(color: Colors.white),),
        backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            onPressed: _swapLocations,
            tooltip: 'Swap locations',
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _lagosCenter,
            onMapCreated: (controller) => mapController = controller,
            onTap: _onMapTapped,
            markers: _markers,
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            zoomControlsEnabled: true,
          ),

          if (_isLoading)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),

          // Input Panel
          Positioned(
            top: 20,
            left: 20,
            right: 20,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pickupController,
                            decoration: InputDecoration(
                              labelText: 'Pickup Location',
                              hintText: 'e.g. Ikeja',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.location_on, color: Colors.blue),
                              suffixIcon: _pickupController.text.isNotEmpty
                                  ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: _clearPickup,
                              )
                                  : null,
                            ),
                            onSubmitted: (value) => _searchAndMove(value, true),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.search),
                          onPressed: () => _searchAndMove(_pickupController.text, true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _dropoffController,
                            decoration: InputDecoration(
                              labelText: 'Drop-off Location',
                              hintText: 'e.g. Lekki Phase 1',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.flag, color: Colors.red),
                              suffixIcon: _dropoffController.text.isNotEmpty
                                  ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: _clearDropoff,
                              )
                                  : null,
                            ),
                            onSubmitted: (value) => _searchAndMove(value, false),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.search),
                          onPressed: () => _searchAndMove(_dropoffController.text, false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text('Type + search OR tap directly on map', style: TextStyle(fontSize: 13, color: Colors.grey)),
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            bottom: 30,
            left: 20,
            right: 20,
            child: ElevatedButton.icon(
              onPressed: _confirm,
              icon: const Icon(Icons.check_circle),
              label: const Text('Confirm Locations', style: TextStyle(fontSize: 18,color: Colors.white
              ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}










