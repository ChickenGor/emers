import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart' as geo;
import 'package:url_launcher/url_launcher.dart';
import 'package:emers2/l10n/app_localizations.dart';
import '../utils/api_keys.dart';
import '../widgets/common_widgets.dart';
import '../utils/map_style.dart';

class NearbyHospitalsPage extends StatefulWidget {
  const NearbyHospitalsPage({super.key});

  @override
  State<NearbyHospitalsPage> createState() => _NearbyHospitalsPageState();
}

class _NearbyHospitalsPageState extends State<NearbyHospitalsPage> {
  final Completer<GoogleMapController> _mapController = Completer<GoogleMapController>();
  geo.Position? _currentPosition;
  List<Map<String, dynamic>> _hospitals = [];
  bool _isLoading = true;
  String? _apiErrorMessage;
  static const String apiKey = ApiKeys.googleMapsKey;

  String _selectedFilter = 'hospital'; // 'hospital' or 'clinic'
  String _selectedSort = 'distance'; // 'distance' or 'availability'
  String? _selectedPlaceId;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _isLoading = false);
        return;
      }

      geo.LocationPermission permission =
          await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied) {
          setState(() => _isLoading = false);
          return;
        }
      }

      final pos = await geo.Geolocator.getCurrentPosition();
      setState(() {
        _currentPosition = pos;
      });
      _fetchNearbyHospitals();
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchNearbyHospitals({int radius = 10000}) async {
    if (_currentPosition == null) return;

    setState(() {
      _apiErrorMessage = null;
    });

    final queryParameters = {
      'location': '${_currentPosition!.latitude},${_currentPosition!.longitude}',
      'radius': radius.toString(),
      'type': _selectedFilter,
      'keyword': _selectedFilter,
      'key': apiKey,
    };

    final uri = Uri.https('maps.googleapis.com', '/maps/api/place/nearbysearch/json', queryParameters);

    try {
      final response = await http.get(
        uri,
        headers: {
          'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
          'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
        },
      );

      if (response.statusCode == 200) {
        if (!mounted) return;
        final data = jsonDecode(response.body);

        if (data['status'] == 'ZERO_RESULTS' && radius < 100000) {
          debugPrint('Zero hospitals at ${radius}m, trying 100km...');
          _fetchNearbyHospitals(radius: 100000);
          return;
        }

        if (data['status'] != 'OK') {
          String errorMsg = data['status'] == 'ZERO_RESULTS' 
              ? AppLocalizations.of(context)!.noHospitalsFound
              : 'Places API Error: ${data['status']}';
          
          if (data['error_message'] != null) {
            errorMsg = '$errorMsg\nDetails: ${data['error_message']}';
          }
          setState(() {
            _apiErrorMessage = errorMsg;
            _isLoading = false;
          });
          return;
        }

        _processResults(data['results']);
      } else {
        setState(() {
          _apiErrorMessage = 'HTTP Error: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Fetch Hospitals Error: $e');
      setState(() {
        _apiErrorMessage = 'Fetch Error: $e';
        _isLoading = false;
      });
    }
  }

  void _processResults(List<dynamic> results) {
    List<Map<String, dynamic>> hospitals = [];

    for (var result in results.take(15)) {
      final lat = result['geometry']['location']['lat'];
      final lng = result['geometry']['location']['lng'];
      final distance = geo.Geolocator.distanceBetween(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
            lat,
            lng,
          ) / 1000;

      String? photoRef;
      if (result['photos'] != null && (result['photos'] as List).isNotEmpty) {
        photoRef = result['photos'][0]['photo_reference'];
      }

      final hospitalData = {
        'id': result['place_id'],
        'name': result['name'] ?? 'Unknown Hospital',
        'address': result['vicinity'] ?? 'Unknown Address',
        'phone': 'Fetching...',
        'lat': lat,
        'lng': lng,
        'distance': double.parse(distance.toStringAsFixed(1)),
        'photo_ref': photoRef,
        'status_text': 'Checking...',
        'is_open': false,
        'status_weight': 3,
      };

      hospitals.add(hospitalData);
      _fetchHospitalDetails(result['place_id'], hospitals.length - 1);
    }

    _sortHospitals(hospitals);

    setState(() {
      _hospitals = hospitals;
      _isLoading = false;
    });
    
    _fitHospitalsOnMap();
  }

  Future<void> _fitHospitalsOnMap() async {
    if (_hospitals.isEmpty || _currentPosition == null) return;
    final controller = await _mapController.future;
    
    double minLat = _currentPosition!.latitude;
    double maxLat = _currentPosition!.latitude;
    double minLng = _currentPosition!.longitude;
    double maxLng = _currentPosition!.longitude;
    
    for (var h in _hospitals) {
      double lat = h['lat'];
      double lng = h['lng'];
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
      if (lng < minLng) minLng = lng;
      if (lng > maxLng) maxLng = lng;
    }
    
    controller.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      ),
      80,
    ));
  }

  void _sortHospitals(List<Map<String, dynamic>> list) {
    if (_selectedSort == 'distance') {
      list.sort((a, b) {
        bool aIsOpen = a['status_weight'] <= 1;
        bool bIsOpen = b['status_weight'] <= 1;
        if (aIsOpen != bIsOpen) return aIsOpen ? -1 : 1;
        return a['distance'].compareTo(b['distance']);
      });
    } else {
      list.sort((a, b) {
        if (a['status_weight'] != b['status_weight']) {
          return a['status_weight'].compareTo(b['status_weight']);
        }
        return a['distance'].compareTo(b['distance']);
      });
    }
  }

  Future<void> _fetchHospitalDetails(String placeId, int index) async {
    try {
      final queryParameters = {
        'place_id': placeId,
        'fields': 'formatted_phone_number,opening_hours,current_opening_hours',
        'key': apiKey,
      };
      
      final uri = Uri.https('maps.googleapis.com', '/maps/api/place/details/json', queryParameters);

      final response = await http.get(
        uri,
        headers: {
          'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
          'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
        },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'OK' && data['result'] != null) {
          final res = data['result'];
          final phone = res['formatted_phone_number'] ?? 'Not available';
          
          String statusText = "Closed";
          bool isOpen = false;
          int weight = 3;

          if (res['opening_hours'] != null) {
            isOpen = res['opening_hours']['open_now'] ?? false;
            final periods = res['opening_hours']['periods'] as List?;
            bool is24h = false;
            if (periods != null && periods.length == 1) {
              if (periods[0]['open'] != null && periods[0]['open']['day'] == 0 && periods[0]['open']['time'] == '0000' && periods[0]['close'] == null) {
                is24h = true;
              }
            }

            if (is24h) {
              statusText = "Open 24 hours";
              weight = 0;
            } else if (isOpen) {
              statusText = "Open now";
              weight = 0;
            } else {
              statusText = "Closed";
              weight = 3;
            }
          }

          if (mounted && index < _hospitals.length) {
            setState(() {
              _hospitals[index]['phone'] = phone;
              _hospitals[index]['status_text'] = statusText;
              _hospitals[index]['is_open'] = isOpen;
              _hospitals[index]['status_weight'] = weight;
            });
            _sortHospitals(_hospitals);
          }
        }
      }
    } catch (e) {
      debugPrint("Details Error: $e");
    }
  }

  String? _getPhotoUrl(String photoRef) {
    // Disabled Places Photo API to prevent Google Cloud "Places Photo" SKU charges (RM0 cost).
    return null;
  }

  Future<void> _openInMaps(String placeId, String name) async {
    final url = 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(name)}&query_place_id=$placeId';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _callHospital(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Column(
        children: [
          StandardTopBar(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: Colors.black),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      AppLocalizations.of(context)!.nearbyHospitals,
                      style: const TextStyle(
                        fontSize: 20, 
                        fontWeight: FontWeight.w900, 
                        color: Colors.black,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
                  onPressed: () {
                    setState(() => _isLoading = true);
                    _getCurrentLocation();
                  },
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF121212) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                child: Stack(
                  children: [
                    // 1. Map View
                    if (_currentPosition != null)
                      GoogleMap(
                        style: isDark ? uberEmergencyDarkStyle : null,
                        initialCameraPosition: CameraPosition(
                          target: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
                          zoom: 13,
                        ),
                        onMapCreated: (controller) => _mapController.complete(controller),
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        markers: _hospitals.map((h) {
                          final bool isSelected = h['id'] == _selectedPlaceId;
                          return Marker(
                            markerId: MarkerId(h['id']),
                            position: LatLng(h['lat'], h['lng']),
                            icon: BitmapDescriptor.defaultMarkerWithHue(
                              isSelected ? BitmapDescriptor.hueAzure : BitmapDescriptor.hueRed
                            ),
                            onTap: () {
                              setState(() => _selectedPlaceId = h['id']);
                            },
                          );
                        }).toSet(),
                      ),
                    
                    // 2. Overlay Controls (Filter/Sort)
                    Positioned(
                      top: 16,
                      left: 16,
                      right: 16,
                      child: Row(
                        children: [
                          _buildFilterChip("HOSPITAL", "hospital", isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip("CLINIC", "clinic", isDark),
                          const Spacer(),
                          _buildSortButton(isDark),
                        ],
                      ),
                    ),

                    // 3. Draggable/Scrollable Hospital List
                    _buildDraggableList(isDark),
                    
                    if (_isLoading)
                      const Center(child: CircularProgressIndicator(color: Colors.red)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDraggableList(bool isDark) {
    return DraggableScrollableSheet(
      initialChildSize: 0.35,
      minChildSize: 0.15,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF121212) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, -5)),
            ],
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              Expanded(
                child: _hospitals.isEmpty && !_isLoading
                    ? _buildEmptyState(isDark)
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                        itemCount: _hospitals.length,
                        itemBuilder: (context, index) {
                          final h = _hospitals[index];
                          return _buildPremiumHospitalCard(h, isDark);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPremiumHospitalCard(Map<String, dynamic> h, bool isDark) {
    final bool isSelected = h['id'] == _selectedPlaceId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: () async {
          setState(() => _selectedPlaceId = h['id']);
          final controller = await _mapController.future;
          controller.animateCamera(CameraUpdate.newLatLngZoom(LatLng(h['lat'], h['lng']), 15));
        },
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          borderRadius: BorderRadius.circular(20),
          borderColor: isSelected ? Colors.red.withValues(alpha: 0.3) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (h['photo_ref'] != null && _getPhotoUrl(h['photo_ref']) != null)
                    Container(
                      width: 70,
                      height: 70,
                      margin: const EdgeInsets.only(right: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(_getPhotoUrl(h['photo_ref'])!, fit: BoxFit.cover),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                h['name'],
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildStatusIndicator(h['status_text'], h['is_open']),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(h['address'], style: const TextStyle(color: Colors.grey, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.directions_walk, size: 14, color: Colors.red),
                            const SizedBox(width: 4),
                            Text("${h['distance']} km away", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                            const Spacer(),
                            Text(h['phone'], style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openInMaps(h['id'], h['name']),
                      icon: const Icon(Icons.directions, size: 16),
                      label: const Text("DIRECTIONS", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _callHospital(h['phone']),
                      icon: const Icon(Icons.call, size: 16),
                      label: const Text("CALL ER", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusIndicator(String text, bool isOpen) {
    final color = isOpen ? Colors.green : Colors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            _apiErrorMessage ?? "No medical facilities found nearby.",
            style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, bool isDark) {
    bool isSelected = _selectedFilter == value;
    return GestureDetector(
      onTap: () {
        if (!isSelected) {
          setState(() {
            _selectedFilter = value;
            _isLoading = true;
          });
          _fetchNearbyHospitals();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.red : (isDark ? Colors.black87 : Colors.white),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, 2))],
          border: Border.all(color: isSelected ? Colors.red : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
            fontWeight: FontWeight.w900,
            fontSize: 10,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }

  Widget _buildSortButton(bool isDark) {
    return PopupMenuButton<String>(
      onSelected: (value) {
        setState(() => _selectedSort = value);
        _sortHospitals(_hospitals);
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'distance', child: Text("Sort by Distance")),
        const PopupMenuItem(value: 'availability', child: Text("Sort by Availability")),
      ],
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? Colors.black87 : Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: const Icon(Icons.sort, size: 20, color: Colors.red),
      ),
    );
  }
}
