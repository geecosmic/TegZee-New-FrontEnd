import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../models/saved_place.dart';
import '../referral/referral_screen.dart';
import '../services/saved_places_service.dart';
import '../widgets/gradient_scaffold.dart';
import 'add_saved_place_screen.dart';

class SavedPlacesScreen extends StatefulWidget {
  final AppUser user;
  const SavedPlacesScreen({super.key, required this.user});

  @override
  State<SavedPlacesScreen> createState() => _SavedPlacesScreenState();
}

class _SavedPlacesScreenState extends State<SavedPlacesScreen> {
  List<SavedPlace> _places = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  Future<void> _loadPlaces() async {
    setState(() => _loading = true);
    final places = await SavedPlacesService.getSavedPlaces(widget.user.uid);
    setState(() {
      _places = places;
      _loading = false;
    });
  }

  Future<void> _addPlace() async {
    // Navigate to location picker and save
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddSavedPlaceScreen(user: widget.user),
      ),
    );
    if (result == true) {
      _loadPlaces();
    }
  }

  Future<void> _deletePlace(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Place'),
        content: const Text('Are you sure you want to delete this saved place?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      await SavedPlacesService.deletePlace(id);
      _loadPlaces();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Place deleted'), backgroundColor: Colors.green),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(
        title: const Text('Saved Places', style: TextStyle(color: Colors.white)),
        // backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: _addPlace,
          ),
        ],
      ),
      body: _loading
          ? Center(
          child: SizedBox(
            height: 210,
            width: 260,
            child: Lottie.asset('assets/animations/animation.json'),
          ),
      )
          : _places.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_off, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('No saved places', style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 8),
            Text('Add home, work, or favorite locations',
                style: TextStyle(color: Colors.grey[500])),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _addPlace,
              icon: const Icon(Icons.add),
              label: const Text('Add Place'),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _places.length,
        itemBuilder: (context, index) {
          final place = _places[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: place.iconColor.withOpacity(0.2),
                child: Icon(place.icon, color: place.iconColor),
              ),
              title: Text(place.displayName),
              subtitle: Text(place.address, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => _deletePlace(place.id),
              ),
              onTap: () {
                Navigator.pop(context, {
                  'address': place.address,
                  'latitude': place.latitude,
                  'longitude': place.longitude,
                  'placeType': place.placeType,
                });
              },
            ),
          );
        },
      ),
    );
  }
}