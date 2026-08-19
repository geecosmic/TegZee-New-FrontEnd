import 'package:flutter/material.dart';

class SavedPlace {
  final String id;
  final String userId;
  final String placeType; // 'home', 'work', 'favorite'
  final String? name;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime createdAt;

  SavedPlace({
    required this.id,
    required this.userId,
    required this.placeType,
    this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
  });

  factory SavedPlace.fromMap(Map<String, dynamic> map) {
    return SavedPlace(
      id: map['id'],
      userId: map['user_id'],
      placeType: map['place_type'],
      name: map['name'],
      address: map['address'],
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      createdAt: DateTime.parse(map['created_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'place_type': placeType,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'created_at': createdAt.toIso8601String(),
    };
  }

  String get displayName {
    switch (placeType) {
      case 'home':
        return 'Home';
      case 'work':
        return 'Work';
      default:
        return name ?? 'Saved Place';
    }
  }

  IconData get icon {
    switch (placeType) {
      case 'home':
        return Icons.home;
      case 'work':
        return Icons.work;
      default:
        return Icons.star;
    }
  }

  Color get iconColor {
    switch (placeType) {
      case 'home':
        return Colors.blue;
      case 'work':
        return Colors.orange;
      default:
        return Colors.deepPurple;
    }
  }
}