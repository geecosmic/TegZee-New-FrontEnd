import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:ridefi/ride/payment_method_screen.dart';
import 'package:ridefi/ride/saved_places_screen.dart';
import '../referral/referral_screen.dart';
import '../services/pricing_service.dart';
import '../widgets/gradient_scaffold.dart';
import '../widgets/theme.dart';

class RideRequestScreen extends StatefulWidget {
  final AppUser user;
  final String? prefillPickup;
  final String? prefillDropoff;
  final bool isLaterMode;

  const RideRequestScreen({
    super.key,
    required this.user,
    this.prefillPickup,
    this.prefillDropoff,
    this.isLaterMode = false,
  });

  @override
  State<RideRequestScreen> createState() => _RideRequestScreenState();
}

class _RideRequestScreenState extends State<RideRequestScreen> {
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
  bool _isGettingCurrentLocation = false;

  // Price calculation
  double _calculatedPrice = 0;
  bool _isCalculatingPrice = false;

  @override
  void initState() {
    super.initState();
    _initializeLocation();
  }

  Future<void> _initializeLocation() async {
    setState(() => _isGettingCurrentLocation = true);

    await _setCurrentLocationAsPickup();

    if (widget.prefillDropoff != null && widget.prefillDropoff!.isNotEmpty) {
      _dropoffController.text = widget.prefillDropoff!;
      await _searchAndSelect(widget.prefillDropoff!, false);
    }

    if (widget.prefillPickup != null && widget.prefillPickup!.isNotEmpty) {
      _pickupController.text = widget.prefillPickup!;
      await _searchAndSelect(widget.prefillPickup!, true);
    }

    setState(() => _isGettingCurrentLocation = false);
  }

  Future<void> _updatePrice() async {
    if (pickupLatLng != null && dropoffLatLng != null) {
      setState(() => _isCalculatingPrice = true);

      final distance = PricingService.calculateDistance(pickupLatLng!, dropoffLatLng!);
      final minutes = PricingService.estimateMinutes(distance);

      print('Distance: $distance km, Minutes: $minutes');  // ✅ Add this

      final price = await PricingService.calculatePrice(
        distanceKm: distance,
        estimatedMinutes: minutes,
      );

      print('Calculated price: $price');  // ✅ Add this


      setState(() {
        _calculatedPrice = price;
        _isCalculatingPrice = false;
      });
    }
  }

  Future<void> _setCurrentLocationAsPickup() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('Location permission denied');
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
        pickupLatLng = currentLatLng;
        _pickupController.text = address;
        _markers.removeWhere((m) => m.markerId.value == 'pickup');
        _markers.add(Marker(
          markerId: const MarkerId('pickup'),
          position: currentLatLng,
          infoWindow: InfoWindow(title: 'Pickup: $address'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ));
      });

      mapController?.animateCamera(CameraUpdate.newLatLngZoom(currentLatLng, 15));
      print('📍 Current location set as pickup: $address');

    } catch (e) {
      print('Error getting current location: $e');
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

  Future<LatLng?> _getLatLngFromAddress(String address) async {
    try {
      List<Location> locations = await locationFromAddress(address);
      if (locations.isNotEmpty) {
        return LatLng(locations.first.latitude, locations.first.longitude);
      }
      return null;
    } catch (e) {
      print('Geocoding error: $e');
      return null;
    }
  }

  Future<void> _searchAndSelect(String query, bool isPickup) async {
    if (query.trim().isEmpty) return;

    setState(() => _isLoading = true);

    try {
      print('🔍 Searching for: $query');

      final latLng = await _getLatLngFromAddress(query.trim());

      if (latLng != null) {
        print('📍 Found coordinates: ${latLng.latitude}, ${latLng.longitude}');

        final address = query.trim();

        setState(() {
          if (isPickup) {
            pickupLatLng = latLng;
            _pickupController.text = address;
            _markers.removeWhere((m) => m.markerId.value == 'pickup');
            _markers.add(Marker(
              markerId: const MarkerId('pickup'),
              position: latLng,
              infoWindow: InfoWindow(title: 'Pickup: $address'),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
            ));
            print('✅ Pickup set to: ${pickupLatLng?.latitude}, ${pickupLatLng?.longitude}');
          } else {
            dropoffLatLng = latLng;
            _dropoffController.text = address;
            _markers.removeWhere((m) => m.markerId.value == 'dropoff');
            _markers.add(Marker(
              markerId: const MarkerId('dropoff'),
              position: latLng,
              infoWindow: InfoWindow(title: 'Drop-off: $address'),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            ));
            print('✅ Dropoff set to: ${dropoffLatLng?.latitude}, ${dropoffLatLng?.longitude}');
          }
        });

        mapController?.animateCamera(CameraUpdate.newLatLngZoom(latLng, 15));

        // Update price after both locations are set
        await _updatePrice();
      } else {
        print('❌ No coordinates found for: $query');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not find "$query". Try a different address.')),
        );
      }
    } catch (e) {
      print('❌ Search error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error finding location: $e')),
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

      // ✅ Call update price after both locations exist
      if (pickupLatLng != null && dropoffLatLng != null) {
        await _updatePrice();
      }

    } catch (e) {
      print('Error getting address: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }



  Future<void> _openSavedPlaces() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SavedPlacesScreen(user: widget.user),
      ),
    );

    if (result != null && mounted) {
      final address = result['address'];
      final lat = result['latitude'];
      final lng = result['longitude'];
      final placeType = result['placeType'];

      final useAs = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(placeType == 'home' ? 'Home' : placeType == 'work' ? 'Work' : 'Saved Place'),
          content: Text(address),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'pickup'),
              child: const Text('Use as Pickup'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'dropoff'),
              child: const Text('Use as Dropoff'),
            ),
          ],
        ),
      );

      if (useAs == 'pickup') {
        setState(() {
          _pickupController.text = address;
          pickupLatLng = LatLng(lat, lng);
        });
        // Update marker
        _markers.removeWhere((m) => m.markerId.value == 'pickup');
        _markers.add(Marker(
          markerId: const MarkerId('pickup'),
          position: pickupLatLng!,
          infoWindow: InfoWindow(title: 'Pickup: $address'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ));
        mapController?.animateCamera(CameraUpdate.newLatLng(pickupLatLng!));
        await _updatePrice();

      } else if (useAs == 'dropoff') {
        setState(() {
          _dropoffController.text = address;
          dropoffLatLng = LatLng(lat, lng);
        });
        // Update marker
        _markers.removeWhere((m) => m.markerId.value == 'dropoff');
        _markers.add(Marker(
          markerId: const MarkerId('dropoff'),
          position: dropoffLatLng!,
          infoWindow: InfoWindow(title: 'Drop-off: $address'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ));
        mapController?.animateCamera(CameraUpdate.newLatLng(dropoffLatLng!));
        await _updatePrice();
      }
    }
  }

  void _clearPickup() {
    setState(() {
      pickupLatLng = null;
      _pickupController.clear();
      _markers.removeWhere((m) => m.markerId.value == 'pickup');
      _calculatedPrice = 0;
    });
  }

  void _clearDropoff() {
    setState(() {
      dropoffLatLng = null;
      _dropoffController.clear();
      _markers.removeWhere((m) => m.markerId.value == 'dropoff');
      _calculatedPrice = 0;
    });
  }

  void _swapLocations() {
    setState(() {
      final tempLatLng = pickupLatLng;
      pickupLatLng = dropoffLatLng;
      dropoffLatLng = tempLatLng;

      final tempText = _pickupController.text;
      _pickupController.text = _dropoffController.text;
      _dropoffController.text = tempText;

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

      _updatePrice();
    });
  }

  void _confirmAndFindDrivers() {
    if (_pickupController.text.trim().isEmpty || _dropoffController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both Pickup and Drop-off locations')),
      );
      return;
    }

    if (pickupLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please search for Pickup location first')),
      );
      return;
    }

    if (dropoffLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please search for Drop-off location first')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentMethodScreen(
          pickupAddress: _pickupController.text.trim(),
          dropoffAddress: _dropoffController.text.trim(),
          pickupLatLng: pickupLatLng!,
          dropoffLatLng: dropoffLatLng!,
          user: widget.user,
          estimatedPrice: _calculatedPrice,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(

      appBar: AppBar(
        title: const Text('Request a Ride', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_border, color: Colors.white),


            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SavedPlacesScreen(user: widget.user),
                ),
              );

              if (result != null && mounted) {
                final useAs = await showDialog<String>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Use as'),
                    content: Text(result['address']),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, 'pickup'),
                        child: const Text('Pickup'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, 'dropoff'),
                        child: const Text('Dropoff'),
                      ),
                    ],
                  ),
                );

                if (useAs == 'pickup') {
                  setState(() {
                    _pickupController.text = result['address'];
                    pickupLatLng = LatLng(result['latitude'], result['longitude']);
                  });
                  _markers.removeWhere((m) => m.markerId.value == 'pickup');
                  _markers.add(Marker(
                    markerId: const MarkerId('pickup'),
                    position: pickupLatLng!,
                    infoWindow: InfoWindow(title: 'Pickup: ${result['address']}'),
                    icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                  ));
                  mapController?.animateCamera(CameraUpdate.newLatLng(pickupLatLng!));
                  await _updatePrice();
                } else if (useAs == 'dropoff') {
                  setState(() {
                    _dropoffController.text = result['address'];
                    dropoffLatLng = LatLng(result['latitude'], result['longitude']);
                  });
                  _markers.removeWhere((m) => m.markerId.value == 'dropoff');
                  _markers.add(Marker(
                    markerId: const MarkerId('dropoff'),
                    position: dropoffLatLng!,
                    infoWindow: InfoWindow(title: 'Drop-off: ${result['address']}'),
                    icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                  ));
                  mapController?.animateCamera(CameraUpdate.newLatLng(dropoffLatLng!));
                  await _updatePrice();
                }
              }
            },

          ),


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

          if (_isLoading || _isGettingCurrentLocation || _isCalculatingPrice)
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
              color: AppTheme.cardBg,
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Column(
                  children: [
                    // Pickup Row
                    Row(
                      children: [
                        const Icon(Icons.circle, size: 10, color: Colors.green),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _pickupController,
                            decoration: InputDecoration(
                              hintText: 'Pickup location',
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 4),
                              hintStyle: const TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                            style: const TextStyle(fontSize: 14, color: Colors.white),
                            onSubmitted: (value) => _searchAndSelect(value, true),
                          ),
                        ),
                        if (_pickupController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18, color: Colors.grey),
                            onPressed: _clearPickup,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        IconButton(
                          icon: const Icon(Icons.search, size: 18, color: Colors.blue),
                          onPressed: () => _searchAndSelect(_pickupController.text, true),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const Divider(height: 1, thickness: 0.5, color: Colors.white24),
                    // Dropoff Row
                    Row(
                      children: [
                        const Icon(Icons.flag, size: 10, color: Colors.red),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _dropoffController,
                            decoration: InputDecoration(
                              hintText: 'Drop-off location',
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 4),
                              hintStyle: const TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                            style: const TextStyle(fontSize: 14, color: Colors.white),
                            onSubmitted: (value) => _searchAndSelect(value, false),
                          ),
                        ),
                        if (_dropoffController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18, color: Colors.grey),
                            onPressed: _clearDropoff,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        IconButton(
                          icon: const Icon(Icons.search, size: 18, color: Colors.red),
                          onPressed: () => _searchAndSelect(_dropoffController.text, false),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    // Price Display
                    if (_calculatedPrice > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Est. ₦${_calculatedPrice.toStringAsFixed(0)}',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.green),
                            ),
                            // Saved Places Button
                            Row(
                              children: [
                                Icon(Icons.bookmark_border, size: 14, color: Colors.blue),
                                const SizedBox(width: 2),
                                TextButton(
                                  onPressed: () async {
                                    final result = await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SavedPlacesScreen(user: widget.user),
                                      ),
                                    );
                                    if (result != null && mounted) {
                                      final useAs = await showDialog<String>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text('Use as'),
                                          content: Text(result['address']),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(context, 'pickup'),
                                              child: const Text('Pickup'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(context, 'dropoff'),
                                              child: const Text('Dropoff'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (useAs == 'pickup') {
                                        setState(() {
                                          _pickupController.text = result['address'];
                                          pickupLatLng = LatLng(result['latitude'], result['longitude']);
                                        });
                                        _markers.removeWhere((m) => m.markerId.value == 'pickup');
                                        _markers.add(Marker(
                                          markerId: const MarkerId('pickup'),
                                          position: pickupLatLng!,
                                          infoWindow: InfoWindow(title: 'Pickup: ${result['address']}'),
                                          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                                        ));
                                        mapController?.animateCamera(CameraUpdate.newLatLng(pickupLatLng!));
                                        await _updatePrice();
                                      } else if (useAs == 'dropoff') {
                                        setState(() {
                                          _dropoffController.text = result['address'];
                                          dropoffLatLng = LatLng(result['latitude'], result['longitude']);
                                        });
                                        _markers.removeWhere((m) => m.markerId.value == 'dropoff');
                                        _markers.add(Marker(
                                          markerId: const MarkerId('dropoff'),
                                          position: dropoffLatLng!,
                                          infoWindow: InfoWindow(title: 'Drop-off: ${result['address']}'),
                                          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                                        ));
                                        mapController?.animateCamera(CameraUpdate.newLatLng(dropoffLatLng!));
                                        await _updatePrice();
                                      }
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 0),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Saved',
                                    style: TextStyle(fontSize: 12, color: Colors.yellow),
                                  ),
                                ),
                                const Icon(Icons.arrow_forward_sharp, size: 14, color: Colors.white),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),




          Positioned(
            bottom: 30,
            // left: 20,
            // right: 20,
            left: 40,
            right: 40,


            child: ElevatedButton.icon(
              onPressed: _confirmAndFindDrivers,
              icon: const Icon(Icons.search),
              label: Text(
                _calculatedPrice > 0
                // ? 'Find Nearby Drivers • ₦${_calculatedPrice.toStringAsFixed(0)}'

                    ? 'Find Nearby Drivers'
                    : 'Find Nearby Drivers',
                style: const TextStyle(fontSize: 18),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                minimumSize: const Size(0, 40), // Reduces height
              ),
            ),

          ),
        ],
      ),
    );
  }
}



