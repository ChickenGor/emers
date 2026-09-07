import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import '../services/firestore_service.dart';
import '../utils/map_style.dart';

class ReportAEDPage extends StatefulWidget {
  const ReportAEDPage({super.key});

  @override
  State<ReportAEDPage> createState() => _ReportAEDPageState();
}

class _ReportAEDPageState extends State<ReportAEDPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _addressController = TextEditingController();
  final FirestoreService _firestoreService = FirestoreService();
  
  geo.Position? _currentPosition;
  LatLng? _pinnedLocation;
  String? _imagePath;
  bool _isSubmitting = false;
  int _locationMode = 0; // 0: GPS, 1: Map Pin, 2: Address

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      final pos = await geo.Geolocator.getCurrentPosition();
      setState(() {
        _currentPosition = pos;
        // Initialize pinned location to current position so map starts there
        _pinnedLocation ??= LatLng(pos.latitude, pos.longitude);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Could not determine location.")),
        );
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 75,
    );
    if (image != null) {
      setState(() => _imagePath = image.path);
    }
  }

  void _showImageSourceOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    double? lat, lng;

    if (_locationMode == 0) {
      if (_currentPosition == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Waiting for GPS location...")),
        );
        return;
      }
      lat = _currentPosition!.latitude;
      lng = _currentPosition!.longitude;
    } else if (_locationMode == 1) {
      if (_pinnedLocation == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please pin a location on the map.")),
        );
        return;
      }
      lat = _pinnedLocation!.latitude;
      lng = _pinnedLocation!.longitude;
    } else {
      if (_addressController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please enter an address.")),
        );
        return;
      }
      setState(() => _isSubmitting = true);
      try {
        List<Location> locations = await Geocoding().locationFromAddress(_addressController.text);
        if (locations.isNotEmpty) {
          lat = locations.first.latitude;
          lng = locations.first.longitude;
        } else {
          throw Exception("Could not find coordinates for this address.");
        }
      } catch (e) {
        setState(() => _isSubmitting = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Address Error: $e"), backgroundColor: Colors.red),
          );
        }
        return;
      }
    }

    if (!_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = false);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await _firestoreService.submitAEDReport(
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
        description: _descController.text.trim(),
        lat: lat,
        lng: lng,
        localImagePath: _imagePath,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("AED Report submitted! It will appear on the map after review."),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        title: const Text("Report New AED"),
        backgroundColor: isDark ? Colors.black : Colors.white,
        foregroundColor: isDark ? Colors.white : Colors.black,
        elevation: 0,
      ),
      body: _isSubmitting 
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Help the community by identifying a new AED location.",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 24),
                    
                    const Text(
                      "How do you want to provide the location?",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text("GPS"), icon: Icon(Icons.gps_fixed)),
                          ButtonSegment(value: 1, label: Text("Map"), icon: Icon(Icons.map)),
                          ButtonSegment(value: 2, label: Text("Address"), icon: Icon(Icons.edit_location_alt)),
                        ],
                        selected: {_locationMode},
                        onSelectionChanged: (Set<int> newSelection) {
                          setState(() {
                            _locationMode = newSelection.first;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Conditional Location Selection UI
                    if (_locationMode == 0)
                      _buildGPSView(isDark)
                    else if (_locationMode == 1)
                      _buildMapView(isDark)
                    else
                      _buildAddressView(isDark),

                    const SizedBox(height: 24),

                    // Name Field
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: "Location Name",
                        hintText: "e.g., Level 2, Star Mall Gym",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) => value == null || value.isEmpty ? "Required" : null,
                    ),
                    const SizedBox(height: 20),

                    // Description Field
                    TextFormField(
                      controller: _descController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: "Additional Info",
                        hintText: "e.g., Behind the reception desk, available 24/7",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Photo Picker (UI only for now)
                    const Text("Photo (Recommended)", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _showImageSourceOptions,
                      child: Container(
                        height: 150,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? Colors.white24 : Colors.grey.shade300),
                        ),
                        child: _imagePath != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(File(_imagePath!), fit: BoxFit.cover),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_a_photo_outlined, size: 40, color: isDark ? Colors.white38 : Colors.grey),
                                const SizedBox(height: 8),
                                const Text("Tap to add a photo", style: TextStyle(color: Colors.grey)),
                                const Text("(Camera or Gallery)", style: TextStyle(color: Colors.grey, fontSize: 10)),
                              ],
                            ),
                      ),
                    ),

                    const SizedBox(height: 40),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text("Submit for Review", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildGPSView(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white10 : Colors.blue.shade50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.my_location, color: Colors.blue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Using Current GPS", style: TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  _currentPosition != null
                      ? "${_currentPosition!.latitude.toStringAsFixed(5)}, ${_currentPosition!.longitude.toStringAsFixed(5)}"
                      : "Acquiring GPS...",
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          if (_currentPosition == null)
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
    );
  }

  Widget _buildMapView(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Move the map to center the pin on the AED location", style: TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        Container(
          height: 300, // Slightly taller
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white24 : Colors.grey.shade300),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              GoogleMap(
                style: isDark ? uberEmergencyDarkStyle : null,
                initialCameraPosition: CameraPosition(
                  target: _pinnedLocation ?? (_currentPosition != null 
                      ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude) 
                      : const LatLng(0, 0)),
                  zoom: 17, // Tighter zoom for better accuracy
                ),
                onCameraMove: (position) {
                  _pinnedLocation = position.target;
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: true,
                zoomControlsEnabled: false, // Cleaner UI
                // Fix for scroll view conflict:
                gestureRecognizers: {
                  Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
                },
              ),
              // Fixed center pin overlay
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 35), // Offset icon to sit on the spot
                  child: Icon(
                    Icons.location_on,
                    color: Colors.red,
                    size: 40,
                  ),
                ),
              ),
              // Center indicator dot
              Center(
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAddressView(bool isDark) {
    return TextFormField(
      controller: _addressController,
      decoration: InputDecoration(
        labelText: "Full Address",
        hintText: "Enter the street address...",
        prefixIcon: const Icon(Icons.location_on_outlined),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        helperText: "App will convert this to coordinates automatically.",
      ),
    );
  }
}
