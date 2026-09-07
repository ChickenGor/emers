import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart' show rootBundle, ByteData;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:emers2/l10n/app_localizations.dart';
import '../widgets/common_widgets.dart';
import 'report_aed_page.dart';
import '../services/firestore_service.dart';
import '../services/admin_mode_service.dart';
import '../models/aed_report.dart';
import '../utils/map_style.dart';
import '../utils/api_keys.dart';
import 'community_hub_page.dart';

class AEDView extends StatefulWidget {
  const AEDView({super.key});

  @override
  State<AEDView> createState() => _AEDViewState();
}

class _AEDViewState extends State<AEDView> {
  final Completer<GoogleMapController> _mapController = Completer<GoogleMapController>();
  geo.Position? _currentPosition;
  List<AEDReport> _allAedReports = []; 
  List<AEDReport> _nearbyAeds = []; 
  List<AEDReport> _allSortedAeds = [];
  bool _isAutoExpanding = false;
  bool _isAdjustingRadius = false;
  bool _isLoading = true;
  String? _firestoreErrorMessage;
  LatLng? _lastSearchPosition;
  LatLng? _currentMapCenter;
  double _currentZoom = 17.0;
  bool _isCarouselVisible = false;
  bool _isCardMinimized = false;
  bool _is3DMode = false;
  final PageController _pageController = PageController(viewportFraction: 0.88);
  int _currentPage = 0;
  String? _selectedAedId;
  LatLng? _lastFetchedDestination;
  TravelMode _selectedTravelMode = TravelMode.walking;

  BitmapDescriptor? _verifiedMarker;
  BitmapDescriptor? _communityMarker;
  BitmapDescriptor? _selectedVerifiedMarker;
  BitmapDescriptor? _selectedCommunityMarker;
  StreamSubscription<List<AEDReport>>? _aedSubscription;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSubscription;
  bool _isAdmin = false;
  Set<Polyline> _polylines = {};
  bool _showRoute = true;

  // Radius slider & filtering (500m to All Malaysia)
  double _currentRadius = 5000; // default 5km (5000m), -1 means All Malaysia

  // Google Maps auto-fetched AEDs
  List<AEDReport> _googleMapsPreviewAeds = [];

  @override
  void initState() {
    super.initState();
    _loadCustomMarkers();
    _getCurrentLocation();
    _loadAllAEDs();
    _initAdminStatusListener();
  }

  @override
  void dispose() {
    AdminModeService().adminModeNotifier.removeListener(_onAdminModeChanged);
    _authSubscription?.cancel();
    _userSubscription?.cancel();
    _aedSubscription?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _initAdminStatusListener() {
    _isAdmin = AdminModeService().isAdminModeActive;
    AdminModeService().adminModeNotifier.addListener(_onAdminModeChanged);
  }

  void _onAdminModeChanged() {
    if (mounted) {
      setState(() {
        _isAdmin = AdminModeService().isAdminModeActive;
      });
      debugPrint("AED_LOG: Current active admin status: $_isAdmin");
    }
  }

  Future<void> _loadCustomMarkers() async {
    try {
      // Standard compact marker (36dp / 76px)
      _verifiedMarker = await _loadResizedMarker('assets/icon/AED_Marker_Verified.png', 76, 36);
      _communityMarker = await _loadResizedMarker('assets/icon/AED_Marker_Community.png', 76, 36);
      // Selected active marker (48dp / 98px)
      _selectedVerifiedMarker = await _loadResizedMarker('assets/icon/AED_Marker_Verified.png', 98, 48);
      _selectedCommunityMarker = await _loadResizedMarker('assets/icon/AED_Marker_Community.png', 98, 48);
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint("Error loading custom markers: $e");
    }
  }

  Future<BitmapDescriptor> _loadResizedMarker(String assetPath, int targetWidth, double renderSize) async {
    try {
      final ByteData data = await rootBundle.load(assetPath);
      final ui.Codec codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetWidth: targetWidth,
      );
      final ui.FrameInfo fi = await codec.getNextFrame();
      final ByteData? byteData = await fi.image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData != null) {
        return BitmapDescriptor.bytes(
          byteData.buffer.asUint8List(),
          width: renderSize,
          height: renderSize,
        );
      }
    } catch (e) {
      debugPrint("Error resizing marker $assetPath: $e");
    }
    return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
  }

  void _loadAllAEDs() {
    debugPrint("AED_LOG: Starting to load AED reports from Firestore...");
    _aedSubscription?.cancel();
    _aedSubscription = FirestoreService().getAEDReportsStream().listen((reports) {
      debugPrint("AED_LOG: Firestore stream received ${reports.length} reports total.");
      if (mounted) {
        setState(() {
          _firestoreErrorMessage = null;
          _allAedReports = reports;
          _updateNearbyAeds(); 
        });
      }
    }, onError: (e) {
      debugPrint("AED_LOG: Firestore stream error: $e");
      if (mounted) {
        setState(() {
          _firestoreErrorMessage = e.toString();
        });
      }
    });
  }

  Future<void> _getCurrentLocation() async {
    debugPrint("AED_LOG: Attempting to get current location...");
    try {
      bool serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint("AED_LOG: Location services are disabled on device.");
        throw 'Location services are disabled.';
      }

      geo.LocationPermission permission = await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied) {
          debugPrint("AED_LOG: Location permissions are denied.");
          throw 'Location permissions are denied';
        }
      }
      
      if (permission == geo.LocationPermission.deniedForever) {
        debugPrint("AED_LOG: Location permissions are permanently denied.");
        throw 'Location permissions are permanently denied.';
      }

      geo.Position? position;
      try {
        position = await geo.Geolocator.getCurrentPosition(
          locationSettings: const geo.LocationSettings(accuracy: geo.LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
        );
      } catch (timeoutEx) {
        debugPrint("AED_LOG: getCurrentPosition timed out, attempting to get last known position: $timeoutEx");
        position = await geo.Geolocator.getLastKnownPosition();
        if (position == null) rethrow;
      }

      debugPrint("AED_LOG: Location acquired: ${position.latitude}, ${position.longitude}");
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _lastSearchPosition = LatLng(position!.latitude, position.longitude);
          _isLoading = false;
        });
        _updateNearbyAeds();
        try {
          final controller = await _mapController.future;
          controller.animateCamera(CameraUpdate.newLatLngZoom(LatLng(position.latitude, position.longitude), 17));
        } catch (_) {}
      }
    } catch (e) {
      debugPrint("AED_LOG: Location Error or Timeout: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        if (_nearbyAeds.isNotEmpty) {
          debugPrint("AED_LOG: Falling back to fitting existing markers on map.");
          _fitHospitalsOnMap();
        } else {
          debugPrint("AED_LOG: No markers available and location failed. Map might remain at fallback.");
        }
      }
    }
  }

  void _fitHospitalsOnMap() async {
    if (_nearbyAeds.isEmpty) return;
    final controller = await _mapController.future;
    
    double minLat = _nearbyAeds.first.lat;
    double maxLat = _nearbyAeds.first.lat;
    double minLng = _nearbyAeds.first.lng;
    double maxLng = _nearbyAeds.first.lng;

    for (var aed in _nearbyAeds) {
      if (aed.lat < minLat) minLat = aed.lat;
      if (aed.lat > maxLat) maxLat = aed.lat;
      if (aed.lng < minLng) minLng = aed.lng;
      if (aed.lng > maxLng) maxLng = aed.lng;
    }

    controller.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      ),
      100,
    ));
  }

  bool get _canAutoExpandRadius =>
      _currentRadius > 0 && _allSortedAeds.length > _nearbyAeds.length;

  int get _remainingAedsCount =>
      (_allSortedAeds.length - _nearbyAeds.length).clamp(0, 9999);

  double _getNextRadiusTier() {
    const List<double> tiers = [500, 1000, 2000, 3000, 5000, 10000, 15000, 25000, 50000, 100000, -1];
    if (_currentRadius <= 0) return -1;

    double? minDistanceBeyond;
    for (var aed in _allSortedAeds) {
      final d = aed.distance ?? 0;
      if (d > _currentRadius) {
        minDistanceBeyond = d;
        break;
      }
    }

    if (minDistanceBeyond == null) return -1;

    for (var tier in tiers) {
      if (tier > _currentRadius && tier >= minDistanceBeyond) {
        return tier;
      }
    }

    return -1;
  }

  String _getNextAedDistanceText() {
    for (var aed in _allSortedAeds) {
      final d = aed.distance ?? 0;
      if (d > _currentRadius) {
        if (d >= 1000) {
          return "Nearest ~${(d / 1000).toStringAsFixed(1)} km";
        } else {
          return "Nearest ~${d.round()} m";
        }
      }
    }
    return "";
  }

  Future<void> _autoExpandRadius() async {
    if (_isAutoExpanding || !_canAutoExpandRadius) return;
    _isAutoExpanding = true;

    final double nextRadius = _getNextRadiusTier();
    final int prevCount = _nearbyAeds.length;
    final String nextRadiusLabel = _getRadiusLabel(nextRadius);

    if (mounted) setState(() {});

    await Future.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;

    setState(() {
      _currentRadius = nextRadius;
      _isAutoExpanding = false;
    });

    _updateNearbyAeds(targetIndex: prevCount);

    if (_nearbyAeds.length > prevCount) {
      final newAed = _nearbyAeds[prevCount];
      _centerOnAed(LatLng(newAed.lat, newAed.lng));
      if (_showRoute && _currentPosition != null) {
        _fetchRoute(LatLng(newAed.lat, newAed.lng));
      }
      final int addedCount = _nearbyAeds.length - prevCount;
      _showRadiusExpandedToast(nextRadiusLabel, addedCount);
    }
  }

  void _showRadiusExpandedToast(String newRadiusLabel, int newAedsCount) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.radar_rounded,
                color: Color(0xFF007AFF),
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 12.5, color: Colors.white),
                  children: [
                    const TextSpan(text: "Radius expanded to "),
                    TextSpan(
                      text: newRadiusLabel,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF64B5F6)),
                    ),
                    TextSpan(
                      text: " • $newAedsCount more AED${newAedsCount > 1 ? 's' : ''} found",
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: const Color(0xFF007AFF).withValues(alpha: 0.35), width: 1),
        ),
        margin: const EdgeInsets.only(bottom: 140, left: 16, right: 16),
      ),
    );
  }

  void _updateNearbyAeds({int? targetIndex}) {
    LatLng searchLoc;
    if (_lastSearchPosition != null) {
      searchLoc = _lastSearchPosition!;
    } else if (_currentPosition != null) {
      searchLoc = LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
    } else if (_allAedReports.isNotEmpty) {
      searchLoc = LatLng(_allAedReports.first.lat, _allAedReports.first.lng);
    } else {
      searchLoc = const LatLng(3.1390, 101.6869);
    }

    debugPrint("AED_LOG: Updating distances, radius=$_currentRadius, relative to ${searchLoc.latitude}, ${searchLoc.longitude}...");

    // 1. Merge Firestore reports and in-memory Google preview AEDs
    final Map<String, AEDReport> merged = {};
    for (var aed in _allAedReports) {
      if (aed.lat != 0.0 && aed.lng != 0.0) {
        merged[aed.id ?? '${aed.lat}_${aed.lng}'] = aed;
      }
    }
    for (var gAed in _googleMapsPreviewAeds) {
      if (gAed.lat != 0.0 && gAed.lng != 0.0) {
        final key = gAed.id ?? '${gAed.lat}_${gAed.lng}';
        if (!merged.containsKey(key)) {
          merged[key] = gAed;
        }
      }
    }

    // 2. Calculate distances for all AEDs
    for (var aed in merged.values) {
      aed.distance = geo.Geolocator.distanceBetween(
        searchLoc.latitude, 
        searchLoc.longitude, 
        aed.lat, 
        aed.lng,
      );
    }

    // 3. Sort all reports nearest to furthest
    final allSorted = merged.values.toList()
      ..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
    _allSortedAeds = allSorted;

    // 4. Filter by user-selected radius (if <= 0, it means All Malaysia)
    final List<AEDReport> finalResults = (_currentRadius <= 0)
        ? allSorted
        : allSorted.where((a) => (a.distance ?? 0) <= _currentRadius).toList();

    if (mounted) {
      setState(() {
        _nearbyAeds = finalResults;
        _isCarouselVisible = finalResults.isNotEmpty;
        if (finalResults.isNotEmpty) {
          if (targetIndex != null && targetIndex < finalResults.length) {
            _currentPage = targetIndex;
            _selectedAedId = finalResults[targetIndex].id;
          } else if (_selectedAedId != null) {
            int newIdx = finalResults.indexWhere((a) => a.id == _selectedAedId);
            if (newIdx != -1) {
              _currentPage = newIdx;
            } else {
              _selectedAedId = finalResults[0].id;
              _currentPage = 0;
            }
          } else {
            _selectedAedId = finalResults[0].id;
            _currentPage = 0;
          }
        }
      });
      
      if (targetIndex == null && _pageController.hasClients && _pageController.page?.round() != _currentPage) {
        _pageController.jumpToPage(_currentPage);
      }

      if (finalResults.isNotEmpty && !_isCardMinimized) {
        final currentAed = finalResults[_currentPage.clamp(0, finalResults.length - 1)];
        _centerOnAed(LatLng(currentAed.lat, currentAed.lng));
        if (_showRoute && _currentPosition != null) {
          _fetchRoute(LatLng(currentAed.lat, currentAed.lng));
        }
      }
    }
  }

  void _setSearchRadius(double radius) async {
    setState(() {
      _currentRadius = radius;
    });
    _updateNearbyAeds();

    // Smoothly adjust camera zoom according to selected radius
    if (_currentPosition != null) {
      try {
        final controller = await _mapController.future;
        final zoom = _getZoomForRadius(radius);
        controller.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
            zoom,
          ),
        );
      } catch (_) {}
    }
  }

  double _getZoomForRadius(double radius) {
    if (radius <= 0) return 6.0; // All Malaysia
    if (radius <= 300) return 17.5;
    if (radius <= 600) return 16.3;
    if (radius <= 1200) return 15.3;
    if (radius <= 2500) return 14.3;
    if (radius <= 6000) return 12.8;
    if (radius <= 12000) return 11.8;
    if (radius <= 30000) return 10.4;
    if (radius <= 60000) return 9.3;
    return 8.2;
  }

  String _getRadiusLabel(double radius) {
    if (radius <= 0) return "All Malaysia 🇲🇾";
    if (radius < 1000) return "${radius.round()} m";
    final km = radius / 1000.0;
    if (km < 10 && (km * 10) % 10 != 0) {
      return "${km.toStringAsFixed(1)} km";
    }
    return "${km.round()} km";
  }

  double _radiusToSliderValue(double radius) {
    if (radius <= 0) return 100.0;
    if (radius >= 100000) return 96.0;
    final clamped = radius.clamp(500.0, 100000.0);
    final t = math.pow((clamped - 500.0) / (100000.0 - 500.0), 1.0 / 2.3).toDouble();
    return (t * 96.0).clamp(0.0, 96.0);
  }

  double _sliderValueToRadius(double val) {
    if (val >= 97.0) return -1; // All Malaysia
    final t = (val / 96.0).clamp(0.0, 1.0);
    final raw = 500.0 + math.pow(t, 2.3) * (100000.0 - 500.0);
    if (raw < 1000) {
      return ((raw / 50).round() * 50.0).clamp(500.0, 1000.0);
    } else if (raw < 10000) {
      return ((raw / 100).round() * 100.0).clamp(1000.0, 10000.0);
    } else if (raw < 50000) {
      return ((raw / 1000).round() * 1000.0).clamp(1000.0, 50000.0);
    } else {
      return ((raw / 5000).round() * 5000.0).clamp(50000.0, 100000.0);
    }
  }

  Set<Circle> _buildRadiusCircles(bool isDark) {
    if (!_isAdjustingRadius || _currentRadius <= 0 || _currentPosition == null) return {};
    return {
      Circle(
        circleId: const CircleId('aed_search_radius_circle'),
        center: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        radius: _currentRadius,
        fillColor: Colors.transparent,
        strokeColor: const Color(0xFF007AFF).withValues(alpha: 0.65),
        strokeWidth: 2,
      ),
    };
  }

  Future<void> _centerOnAed(LatLng target) async {
    try {
      final controller = await _mapController.future;
      await controller.animateCamera(CameraUpdate.newCameraPosition(CameraPosition(
        target: target,
        zoom: 17.0,
        tilt: _is3DMode ? 55.0 : 0.0,
        bearing: _is3DMode ? 20.0 : 0.0,
      )));
    } catch (e) {
      debugPrint("Error centering on AED: $e");
    }
  }

  Future<void> _fetchRoute(LatLng destination) async {
    if (_currentPosition == null || _isCardMinimized) return;
    final String modeKey = _selectedTravelMode.toString();
    if (_lastFetchedDestination != null && _lastFetchedDestination!.latitude == destination.latitude && 
        _lastFetchedDestination!.longitude == destination.longitude && _polylines.isNotEmpty && 
        _polylines.any((p) => p.polylineId.value.contains(modeKey))) {
      return;
    }

    // Immediately clear previous route when switching destination for instant visual response
    setState(() {
      _polylines.clear();
      _lastFetchedDestination = destination;
    });

    PolylinePoints polylinePoints = PolylinePoints(apiKey: ApiKeys.googleMapsKey);
    try {
      PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
        request: PolylineRequest(
          origin: PointLatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          destination: PointLatLng(destination.latitude, destination.longitude),
          mode: _selectedTravelMode,
        ),
      );
      List<LatLng> polylineCoordinates = [];
      if (result.points.isNotEmpty) {
        for (var point in result.points) {
          polylineCoordinates.add(LatLng(point.latitude, point.longitude));
        }
      }
      if (polylineCoordinates.isEmpty) {
        polylineCoordinates = [LatLng(_currentPosition!.latitude, _currentPosition!.longitude), destination];
      } else {
        polylineCoordinates.add(destination);
      }

      if (mounted && _lastFetchedDestination == destination) {
        setState(() {
          _polylines = {
            Polyline(
              polylineId: PolylineId("route_border_$modeKey"), 
              color: const Color(0xFF0D47A1), // Deep navy blue border
              points: polylineCoordinates, 
              width: 8, 
              jointType: JointType.round,
              startCap: Cap.roundCap, endCap: Cap.roundCap,
            ),
            Polyline(
              polylineId: PolylineId("route_main_$modeKey"), 
              color: const Color(0xFF007AFF), // Vibrant modern Apple/Google navigation blue
              points: polylineCoordinates, 
              width: 5, 
              jointType: JointType.round,
              startCap: Cap.roundCap, endCap: Cap.roundCap,
            ),
          };
        });
      }
    } catch (e) { debugPrint("Route fetching error: $e"); }
  }

  void _updateTravelMode(TravelMode mode) {
    if (_selectedTravelMode == mode) return;
    setState(() { _selectedTravelMode = mode; _polylines.clear(); });
    if (_selectedAedId != null) {
      final aed = _nearbyAeds.firstWhere((a) => a.id == _selectedAedId);
      _fetchRoute(LatLng(aed.lat, aed.lng));
    }
  }

  Future<void> _updateMapTilt(bool is3D) async {
    try {
      final controller = await _mapController.future;
      setState(() => _is3DMode = is3D);

      LatLng target;
      if (_currentMapCenter != null) {
        target = _currentMapCenter!;
      } else if (_currentPosition != null && _nearbyAeds.isNotEmpty) {
        final currentAed = _nearbyAeds[_currentPage.clamp(0, _nearbyAeds.length - 1)];
        target = LatLng(
          (_currentPosition!.latitude + currentAed.lat) / 2,
          (_currentPosition!.longitude + currentAed.lng) / 2,
        );
      } else if (_currentPosition != null) {
        target = LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
      } else if (_nearbyAeds.isNotEmpty) {
        final currentAed = _nearbyAeds[_currentPage.clamp(0, _nearbyAeds.length - 1)];
        target = LatLng(currentAed.lat, currentAed.lng);
      } else {
        target = const LatLng(3.1390, 101.6869);
      }

      double zoom = _currentZoom;
      if (is3D && zoom < 16.5) {
        zoom = 17.5;
      }

      await controller.animateCamera(CameraUpdate.newCameraPosition(CameraPosition(
        target: target,
        zoom: zoom,
        tilt: is3D ? 60.0 : 0.0,
        bearing: is3D ? 25.0 : 0.0,
      )));
    } catch (e) {
      debugPrint("Error updating map tilt: $e");
    }
  }

  Future<void> _openInMaps(double lat, double lng) async {
    final url = 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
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
                const SizedBox(width: 4),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      AppLocalizations.of(context)!.nearestAedLocator,
                      style: const TextStyle(
                        fontSize: 20, 
                        fontWeight: FontWeight.w900, 
                        color: Colors.black,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (_isAdmin)
                  IconButton(
                    icon: const Icon(Icons.cloud_download_rounded, size: 20, color: Color(0xFF007AFF)),
                    onPressed: () => _showGoogleImportSheet(isDark),
                    tooltip: "Fetch Google Maps AEDs",
                    padding: const EdgeInsets.all(8),
                    constraints: const BoxConstraints(),
                  ),
                IconButton(
                  icon: const Icon(Icons.hub_outlined, size: 20, color: Colors.black),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CommunityHubPage()),
                  ),
                  tooltip: "Community Hub",
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 20, color: Colors.black),
                  onPressed: () {
                    setState(() => _isLoading = true);
                    _getCurrentLocation();
                    _loadAllAEDs();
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
                color: isDark ? Colors.black : Colors.white,
              ),
              child: Material(
                color: isDark ? Colors.black : Colors.white,
                child: _isLoading 
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF007AFF))) 
                  : Stack(
                      children: [
                        GoogleMap(
                          style: isDark ? uberEmergencyDarkStyle : emergencyCleanLightStyle,
                          padding: EdgeInsets.only(bottom: _isCardMinimized ? 80 : 150, top: 0),
                          circles: _buildRadiusCircles(isDark),
                          initialCameraPosition: CameraPosition(
                            target: _currentPosition != null 
                                ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
                                : (_nearbyAeds.isNotEmpty 
                                    ? LatLng(_nearbyAeds.first.lat, _nearbyAeds.first.lng)
                                    : const LatLng(3.1390, 101.6869)), 
                            zoom: 17,
                          ),
                          onMapCreated: (controller) => _mapController.complete(controller),
                          polylines: (_isCardMinimized || !_showRoute) ? {} : _polylines,
                          onCameraMove: (position) { _currentMapCenter = position.target; _currentZoom = position.zoom; },
                          onCameraIdle: () {},
                          myLocationEnabled: true,
                          myLocationButtonEnabled: false,
                          zoomControlsEnabled: false,
                          buildingsEnabled: true,
                          tiltGesturesEnabled: true,
                          rotateGesturesEnabled: true,
                          markers: _nearbyAeds.map((aed) {
                            final bool isVerifiedReport = aed.isVerified || aed.status.toLowerCase() == 'approved' || aed.status.toLowerCase() == 'verified';
                            final bool isSelected = aed.id == _selectedAedId && !_isCardMinimized;
                            
                            // Use preferred original AED Marker PNG assets
                            final BitmapDescriptor markerIcon;
                            if (isSelected) {
                              markerIcon = isVerifiedReport
                                  ? (_selectedVerifiedMarker ?? _verifiedMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure))
                                  : (_selectedCommunityMarker ?? _communityMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange));
                            } else {
                              markerIcon = isVerifiedReport
                                  ? (_verifiedMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure))
                                  : (_communityMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange));
                            }

                            return Marker(
                              markerId: MarkerId(aed.id ?? "${aed.lat}_${aed.lng}"), 
                              position: LatLng(aed.lat, aed.lng),
                              icon: markerIcon,
                              zIndexInt: isSelected ? 10 : 1,
                              onTap: () {
                                int index = _nearbyAeds.indexOf(aed);
                                if (index != -1) {
                                  setState(() { 
                                    _currentPage = index; 
                                    _selectedAedId = aed.id; 
                                    _isCardMinimized = false; 
                                  });
                                  _pageController.animateToPage(index, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                                  _centerOnAed(LatLng(aed.lat, aed.lng));
                                  if (_showRoute && _currentPosition != null) {
                                    _fetchRoute(LatLng(aed.lat, aed.lng));
                                  }
                                }
                              },
                            );
                          }).toSet(),
                        ),
                        if (_currentPosition == null && !_isLoading)
                          _buildLocationErrorOverlay(isDark),
                        Positioned(
                          top: 16,
                          left: 16,
                          child: _buildRadiusFilterBar(isDark),
                        ),
                        Positioned(
                          top: 16,
                          right: 16,
                          child: _buildPillReportButton(context, isDark),
                        ),
                        Positioned(
                          right: 16,
                          top: 68,
                          child: _buildMapControlCluster(isDark),
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isCarouselVisible)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  height: _isCardMinimized ? 50 : 128,
                                  child: _isCardMinimized 
                                    ? _buildMinimizedHandle(isDark)
                                    : PageView.builder(
                                        controller: _pageController,
                                        itemCount: _nearbyAeds.length + (_canAutoExpandRadius ? 1 : 0),
                                        onPageChanged: (index) async {
                                          if (index >= _nearbyAeds.length) {
                                            _autoExpandRadius();
                                            return;
                                          }
                                          final aed = _nearbyAeds[index];
                                          setState(() { 
                                            _currentPage = index; 
                                            _selectedAedId = aed.id; 
                                          });
                                          _centerOnAed(LatLng(aed.lat, aed.lng));
                                          if (_showRoute && _currentPosition != null) {
                                            _fetchRoute(LatLng(aed.lat, aed.lng));
                                          }
                                        },
                                        itemBuilder: (context, index) {
                                          if (index >= _nearbyAeds.length) {
                                            return _buildAutoExpandCard(isDark);
                                          }
                                          return _buildAedCard(_nearbyAeds[index], index == _currentPage, isDark);
                                        },
                                      ),
                                )
                              else if (!_isLoading)
                                _buildNoAedsFound(isDark),
                            ],
                          ),
                        ),
                      ],
                    ),
                ),
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildNoAedsFound(bool isDark) {
    final bool hasPermissionError = _firestoreErrorMessage != null && 
        (_firestoreErrorMessage!.toLowerCase().contains('permission') || _firestoreErrorMessage!.toLowerCase().contains('permission-denied'));

    final bool isRadiusEmpty = _allAedReports.isNotEmpty && _nearbyAeds.isEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: hasPermissionError ? Colors.amber.withValues(alpha: 0.6) : (isRadiusEmpty ? Colors.blue.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.2))),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasPermissionError ? Icons.lock_clock_rounded : (isRadiusEmpty ? Icons.radar_rounded : Icons.favorite_rounded), 
            color: hasPermissionError ? Colors.amber : (isRadiusEmpty ? const Color(0xFF007AFF) : Colors.red), 
            size: 36,
          ),
          const SizedBox(height: 10),
          Text(
            hasPermissionError 
                ? "Firestore Permission Denied" 
                : (isRadiusEmpty ? "No AEDs Within ${_getRadiusLabel(_currentRadius)}" : "No Saved AEDs Found"), 
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            hasPermissionError 
              ? "Firebase Security Rules blocked reading 'aed_reports'. Ensure 'allow read: if true;' is published in your Firebase Console Rules."
              : (isRadiusEmpty 
                  ? "There are ${_allAedReports.length} AEDs in database located further away. Expand your radius slider to see them or search Google Maps."
                  : (_firestoreErrorMessage != null 
                      ? "Firestore Error: $_firestoreErrorMessage" 
                      : "No AEDs in database yet. Auto-fetch ready AED locations from Google Maps or register a new device!")),
            textAlign: TextAlign.center,
            style: TextStyle(color: isDark ? Colors.grey[300] : Colors.grey[700], fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isRadiusEmpty) ...[
                ElevatedButton.icon(
                  onPressed: () => _autoExpandRadius(),
                  icon: const Icon(Icons.radar_rounded, size: 16),
                  label: Text("EXPAND TO ${_getRadiusLabel(_getNextRadiusTier())}", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007AFF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (_isAdmin)
                ElevatedButton.icon(
                  onPressed: () => _showGoogleImportSheet(isDark),
                  icon: const Icon(Icons.cloud_download_rounded, size: 16),
                  label: const Text("GOOGLE MAPS SYNC", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isRadiusEmpty ? Colors.grey[800] : const Color(0xFF007AFF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportAEDPage())),
            child: const Text("Or Register Manually", style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationErrorOverlay(bool isDark) {
    return Positioned(
      top: 100, left: 24, right: 24,
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderRadius: BorderRadius.circular(20),
        child: Row(
          children: [
            const Icon(Icons.location_disabled_rounded, color: Colors.red),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                "Location Services Disabled",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() => _isLoading = true);
                _getCurrentLocation();
              },
              child: const Text("RETRY", style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAedThumbnail(String? photoUrl, bool isDark, double size) {
    if (photoUrl != null && photoUrl.isNotEmpty) {
      if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
        return Image.network(
          photoUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => _buildFallbackThumbnail(isDark, size),
        );
      } else if (photoUrl.startsWith('assets/')) {
        return Image.asset(
          photoUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => _buildFallbackThumbnail(isDark, size),
        );
      } else {
        final file = File(photoUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (ctx, err, stack) => _buildFallbackThumbnail(isDark, size),
          );
        }
      }
    }
    return _buildFallbackThumbnail(isDark, size);
  }

  Widget _buildFallbackThumbnail(bool isDark, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF23252B) : const Color(0xFFEBF3FC),
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF2D313B), const Color(0xFF1D2027)]
              : [const Color(0xFFEBF3FC), const Color(0xFFD6E8FD)],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.monitor_heart_rounded,
            color: isDark ? const Color(0xFF64B5F6) : const Color(0xFF007AFF),
            size: 30,
          ),
          const SizedBox(height: 2),
          Text(
            "AED",
            style: TextStyle(
              color: isDark ? const Color(0xFF90CAF9) : const Color(0xFF007AFF),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  String _formatRelativeTime(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.isNegative || difference.inMinutes < 1) {
      return "just now";
    } else if (difference.inMinutes < 60) {
      final mins = difference.inMinutes;
      return mins == 1 ? "1 min ago" : "$mins mins ago";
    } else if (difference.inHours < 24) {
      final hours = difference.inHours;
      return hours == 1 ? "1 hour ago" : "$hours hours ago";
    } else if (difference.inDays < 7) {
      final days = difference.inDays;
      return days == 1 ? "yesterday" : "$days days ago";
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return weeks == 1 ? "1 week ago" : "$weeks weeks ago";
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return months == 1 ? "1 month ago" : "$months months ago";
    } else {
      final years = (difference.inDays / 365).floor();
      return years == 1 ? "1 year ago" : "$years years ago";
    }
  }

  String _formatActionableLocationNote(String note, {String? address}) {
    String clean = note.trim();
    if (clean.isEmpty) {
      if (address != null && address.trim().isNotEmpty) {
        return address.trim();
      }
      return "Ground Floor · Main Entrance";
    }

    // Clean up generic prefixes
    clean = clean.replaceAll(RegExp(r'^(location|note|notes|floor|details)\s*:\s*', caseSensitive: false), '');

    // Normalize separators into clean middots
    clean = clean.replaceAll(RegExp(r'\s*[,;/|]\s*'), ' · ');

    // Standardize ordinal numbers
    clean = clean.replaceAll(RegExp(r'\bFirst Floor\b', caseSensitive: false), '1st Floor');
    clean = clean.replaceAll(RegExp(r'\bSecond Floor\b', caseSensitive: false), '2nd Floor');
    clean = clean.replaceAll(RegExp(r'\bThird Floor\b', caseSensitive: false), '3rd Floor');
    clean = clean.replaceAll(RegExp(r'\bFourth Floor\b', caseSensitive: false), '4th Floor');
    clean = clean.replaceAll(RegExp(r'\bGround Floor\b', caseSensitive: false), 'Ground Floor');

    clean = clean.replaceAll(RegExp(r'(\s*·\s*)+'), ' · ').trim();
    return clean;
  }

  Widget _buildAedCard(AEDReport aed, bool isSelected, bool isDark) {
    final bool isVerifiedReport = aed.isVerified || 
        aed.status.toLowerCase() == 'approved' || 
        aed.status.toLowerCase() == 'verified';

    String distanceText = "";
    if (aed.distance != null) {
      distanceText = (aed.distance! >= 1000) 
          ? "${(aed.distance! / 1000).toStringAsFixed(1)} km" 
          : "${aed.distance!.toInt()} m";
    }

    final String locationNote = _formatActionableLocationNote(
      aed.description,
      address: aed.address,
    );

    return GestureDetector(
      onTap: () => _showAedDetailSheet(context, aed, isDark),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1F24) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected 
                ? const Color(0xFF007AFF).withValues(alpha: 0.6) 
                : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05)),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Left photo thumbnail with rounded corners
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _buildAedThumbnail(aed.photoUrl, isDark, 76),
            ),
            const SizedBox(width: 14),

            // Right content details: Emergency-focused clean hierarchy
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Unified Verification Badge (Left) + Prominent Distance (Right)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: isVerifiedReport
                              ? (isDark ? const Color(0xFF143823) : const Color(0xFFE8F5E9))
                              : (isDark ? const Color(0xFF382714) : const Color(0xFFFFF3E0)),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: isVerifiedReport
                                ? (isDark ? const Color(0xFF2E7D32) : const Color(0xFFA5D6A7))
                                : (isDark ? const Color(0xFFE65100) : const Color(0xFFFFCC80)),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isVerifiedReport ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                              size: 11,
                              color: isVerifiedReport ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                            ),
                            const SizedBox(width: 3.5),
                            Text(
                              isVerifiedReport ? "VERIFIED AED" : "COMMUNITY AED",
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                                color: isVerifiedReport
                                    ? (isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32))
                                    : (isDark ? const Color(0xFFFFB74D) : const Color(0xFFE65100)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (distanceText.isNotEmpty)
                        Text(
                          distanceText,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF007AFF),
                            letterSpacing: -0.2,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Row 2: AED Title
                  Text(
                    aed.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : const Color(0xFF1B1C20),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),

                  // Row 3: Actionable Location Note (e.g. 1st Floor · Outside Toilet)
                  Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 13,
                        color: isDark ? const Color(0xFFA0A5B1) : const Color(0xFF757A85),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          locationNote,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFFA0A5B1) : const Color(0xFF757A85),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Row 4: View details →
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "View details",
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? const Color(0xFF64B5F6) : const Color(0xFF007AFF),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 12,
                        color: isDark ? const Color(0xFF64B5F6) : const Color(0xFF007AFF),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAutoExpandCard(bool isDark) {
    final double nextRadius = _getNextRadiusTier();
    final String nextRadiusLabel = _getRadiusLabel(nextRadius);
    final String nextDistText = _getNextAedDistanceText();
    final int remainingCount = _remainingAedsCount;

    return GestureDetector(
      onTap: () {
        if (_isAutoExpanding) return;
        if (_pageController.hasClients && (_pageController.page?.round() ?? 0) < _nearbyAeds.length) {
          _pageController.animateToPage(
            _nearbyAeds.length,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          );
        } else {
          _autoExpandRadius();
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1F24) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: const Color(0xFF007AFF).withValues(alpha: 0.45),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF007AFF).withValues(alpha: isDark ? 0.2 : 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Left Radar / Loader container (76x76 to match AED thumbnail)
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF007AFF).withValues(alpha: isDark ? 0.25 : 0.12),
                    const Color(0xFF0D47A1).withValues(alpha: isDark ? 0.35 : 0.18),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Center(
                child: _isAutoExpanding
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF007AFF)),
                        ),
                      )
                    : const Icon(
                        Icons.radar_rounded,
                        color: Color(0xFF007AFF),
                        size: 34,
                      ),
              ),
            ),
            const SizedBox(width: 14),

            // Right Content Column
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Badge + Distance
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: const Color(0xFF007AFF).withValues(alpha: 0.35),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.explore_rounded, size: 11, color: Color(0xFF007AFF)),
                            const SizedBox(width: 3.5),
                            Text(
                              "+$remainingCount MORE AED${remainingCount > 1 ? 'S' : ''}",
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                                color: Color(0xFF007AFF),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (nextDistText.isNotEmpty)
                        Text(
                          nextDistText,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF007AFF),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Main Title
                  Text(
                    _isAutoExpanding ? "Expanding Search..." : "Expand to $nextRadiusLabel",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : const Color(0xFF1B1C20),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),

                  // Subtitle
                  Row(
                    children: [
                      Icon(
                        Icons.swipe_rounded,
                        size: 13,
                        color: isDark ? const Color(0xFFA0A5B1) : const Color(0xFF757A85),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          _isAutoExpanding
                              ? "Loading nearest locations..."
                              : "Swipe or tap to auto-expand",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFFA0A5B1) : const Color(0xFF757A85),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Action Prompt
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _isAutoExpanding ? "Searching..." : "Auto-expand radius",
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? const Color(0xFF64B5F6) : const Color(0xFF007AFF),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: Color(0xFF007AFF),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAedDetailSheet(BuildContext context, AEDReport aed, bool isDark) {
    final bool isVerifiedReport = aed.isVerified || aed.status.toLowerCase() == 'approved' || aed.status.toLowerCase() == 'verified';
    final String? imageUrl = aed.photoUrl;
    final bool hasImage = (imageUrl != null && imageUrl.isNotEmpty);
    final currentUser = FirebaseAuth.instance.currentUser;
    final bool canEdit = _isAdmin || (currentUser != null && aed.reporterId == currentUser.uid && aed.reporterId.isNotEmpty);

    final String timeAgo = _formatRelativeTime(aed.timestamp);
    final String verificationBadgeText = isVerifiedReport 
        ? "✓ VERIFIED AED · $timeAgo" 
        : "COMMUNITY REPORT · $timeAgo";

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Compact photo display (~18% reduced height so details appear sooner)
            if (hasImage)
              Container(
                height: 148,
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                  ),
                ),
              ),
            // Header Row: Verification + Last verified recency (Left), Prominent Distance (Right)
            Row(
              children: [
                _buildBadge(
                  verificationBadgeText, 
                  isVerifiedReport ? Colors.green : Colors.orange,
                ),
                if (_isAdmin) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.purple.withValues(alpha: 0.5)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.admin_panel_settings_rounded, size: 12, color: Colors.purple),
                        SizedBox(width: 4),
                        Text(
                          "ADMIN",
                          style: TextStyle(color: Colors.purple, fontSize: 9, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                if (aed.distance != null)
                  Text(
                    "${aed.distance! >= 1000 ? '${(aed.distance! / 1000).toStringAsFixed(1)} km' : '${aed.distance!.toInt()} m'} away",
                    style: const TextStyle(
                      color: Color(0xFF007AFF),
                      fontWeight: FontWeight.w900, 
                      fontSize: 14,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // AED-Specific Status: Publicly accessible indicator
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF4CAF50),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  "Publicly accessible · Emergency Ready",
                  style: TextStyle(
                    color: isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Title
            Text(
              aed.name,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.3),
            ),
            const SizedBox(height: 6),

            // Postal / Physical Address
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    aed.address.isNotEmpty ? aed.address : "No address provided",
                    style: TextStyle(color: isDark ? Colors.grey[300] : Colors.grey[700], fontSize: 13),
                  ),
                ),
              ],
            ),

            // Actionable Location Note Details Box
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.grey.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.near_me_outlined, size: 13, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                      const SizedBox(width: 5),
                      Text(
                        "LOCATION DETAILS",
                        style: TextStyle(
                          fontWeight: FontWeight.w800, 
                          fontSize: 11, 
                          letterSpacing: 0.6,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatActionableLocationNote(aed.description, address: aed.address),
                    style: TextStyle(
                      fontSize: 13.5, 
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Primary Emergency Action: GET DIRECTIONS (Opens in Google Maps)
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openInMaps(aed.lat, aed.lng);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.directions_rounded, size: 20),
                            SizedBox(width: 8),
                            Text(
                              "GET DIRECTIONS", 
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.map_outlined, size: 11, color: Colors.white.withValues(alpha: 0.8)),
                            const SizedBox(width: 4),
                            Text(
                              "Opens in Google Maps",
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Deep Editing and Deletion controls (preserved cleanly at bottom)
            if (canEdit) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showEditAedSheet(context, aed, isDark);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(
                        _isAdmin ? "EDIT AED INFO (ADMIN)" : "EDIT AED INFO",
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white : Colors.black87,
                        side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade400),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  if (_isAdmin) ...[
                    const SizedBox(width: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                      ),
                      child: IconButton(
                        tooltip: "Delete AED",
                        onPressed: () {
                          Navigator.pop(ctx);
                          _confirmDeleteAed(context, aed);
                        },
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showEditAedSheet(BuildContext context, AEDReport aed, bool isDark) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: aed.name);
    final addressController = TextEditingController(text: aed.address);
    final descController = TextEditingController(text: aed.description);
    
    bool isVerified = aed.isVerified;
    String status = aed.status;
    String? currentPhotoUrl = aed.photoUrl;
    File? newImageFile;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            final bottomInset = MediaQuery.of(modalContext).viewInsets.bottom;

            Future<void> pickImage(ImageSource source) async {
              try {
                final picker = ImagePicker();
                final picked = await picker.pickImage(
                  source: source,
                  imageQuality: 85,
                  maxWidth: 1280,
                );
                if (picked != null) {
                  setModalState(() {
                    newImageFile = File(picked.path);
                  });
                }
              } catch (e) {
                debugPrint("Error picking image: $e");
              }
            }

            return Container(
              height: MediaQuery.of(modalContext).size.height * 0.88,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset > 0 ? bottomInset + 16 : 24),
              child: Column(
                children: [
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.edit_location_alt_rounded, color: Colors.blue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isAdmin ? "Admin: Edit AED Details" : "Edit AED Report",
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                            ),
                            Text(
                              "Update location, details, and verification status",
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(modalContext),
                        icon: const Icon(Icons.close_rounded),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  // Scrollable form
                  Expanded(
                    child: Form(
                      key: formKey,
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          // Photo preview and selector
                          const Text(
                            "AED PHOTO",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: 90,
                                  height: 90,
                                  color: isDark ? Colors.black26 : Colors.grey.shade200,
                                  child: newImageFile != null
                                      ? Image.file(newImageFile!, fit: BoxFit.cover)
                                      : (currentPhotoUrl != null && currentPhotoUrl!.isNotEmpty)
                                          ? Image.network(
                                              currentPhotoUrl!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded, color: Colors.grey),
                                            )
                                          : Icon(Icons.medical_services_outlined, size: 36, color: isDark ? Colors.white38 : Colors.grey),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        ElevatedButton.icon(
                                          onPressed: () => pickImage(ImageSource.camera),
                                          icon: const Icon(Icons.camera_alt_rounded, size: 15),
                                          label: const Text("Camera", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade100,
                                            foregroundColor: isDark ? Colors.white : Colors.black87,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () => pickImage(ImageSource.gallery),
                                          icon: const Icon(Icons.photo_library_rounded, size: 15),
                                          label: const Text("Gallery", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade100,
                                            foregroundColor: isDark ? Colors.white : Colors.black87,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (newImageFile != null || (currentPhotoUrl != null && currentPhotoUrl!.isNotEmpty)) ...[
                                      const SizedBox(height: 6),
                                      TextButton.icon(
                                        onPressed: () {
                                          setModalState(() {
                                            newImageFile = null;
                                            currentPhotoUrl = null;
                                          });
                                        },
                                        icon: const Icon(Icons.delete_outline, size: 14, color: Colors.red),
                                        label: const Text("Remove photo", style: TextStyle(color: Colors.red, fontSize: 11)),
                                        style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Name field
                          const Text(
                            "LOCATION / AED NAME",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: nameController,
                            decoration: InputDecoration(
                              hintText: "e.g., Ground Floor Main Lobby",
                              filled: true,
                              fillColor: isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade100,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                              prefixIcon: const Icon(Icons.title_rounded, size: 20),
                            ),
                            validator: (val) => (val == null || val.trim().isEmpty) ? "Please enter an AED name" : null,
                          ),
                          const SizedBox(height: 14),

                          // Address field
                          const Text(
                            "FULL ADDRESS",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: addressController,
                            maxLines: 2,
                            decoration: InputDecoration(
                              hintText: "e.g., 123 Jalan Ampang, Kuala Lumpur",
                              filled: true,
                              fillColor: isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade100,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                              prefixIcon: const Padding(
                                padding: EdgeInsets.only(bottom: 18),
                                child: Icon(Icons.location_on_outlined, size: 20),
                              ),
                            ),
                            validator: (val) => (val == null || val.trim().isEmpty) ? "Please enter address" : null,
                          ),
                          const SizedBox(height: 14),

                          // Location Notes / Floor description
                          const Text(
                            "FLOOR / PLACEMENT INSTRUCTIONS",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: descController,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: "e.g., Level 1, near customer service desk, next to elevator bank B",
                              filled: true,
                              fillColor: isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade100,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                              prefixIcon: const Padding(
                                padding: EdgeInsets.only(bottom: 36),
                                child: Icon(Icons.notes_rounded, size: 20),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Admin Controls Section
                          if (_isAdmin) ...[
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.purple.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: const [
                                      Icon(Icons.admin_panel_settings_rounded, color: Colors.purple, size: 18),
                                      SizedBox(width: 8),
                                      Text(
                                        "ADMIN VERIFICATION & STATUS",
                                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.purple),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  // Switch for isVerified
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      "Official Verified AED",
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    subtitle: Text(
                                      "Shows verified badge and official green pin on map",
                                      style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                                    ),
                                    value: isVerified,
                                    activeThumbColor: Colors.green,
                                    activeTrackColor: Colors.green.withValues(alpha: 0.4),
                                    onChanged: (val) {
                                      setModalState(() {
                                        isVerified = val;
                                        if (val) status = 'approved';
                                      });
                                    },
                                  ),
                                  const Divider(height: 16),
                                  // Status choices
                                  const Text("Approval Status:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      ChoiceChip(
                                        label: const Text("Approved"),
                                        selected: status.toLowerCase() == 'approved',
                                        selectedColor: Colors.green.withValues(alpha: 0.25),
                                        labelStyle: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: status.toLowerCase() == 'approved' ? Colors.green : (isDark ? Colors.white70 : Colors.black87),
                                        ),
                                        onSelected: (sel) {
                                          if (sel) {
                                            setModalState(() {
                                              status = 'approved';
                                            });
                                          }
                                        },
                                      ),
                                      ChoiceChip(
                                        label: const Text("Pending"),
                                        selected: status.toLowerCase() == 'pending',
                                        selectedColor: Colors.orange.withValues(alpha: 0.25),
                                        labelStyle: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: status.toLowerCase() == 'pending' ? Colors.orange : (isDark ? Colors.white70 : Colors.black87),
                                        ),
                                        onSelected: (sel) {
                                          if (sel) {
                                            setModalState(() {
                                              status = 'pending';
                                            });
                                          }
                                        },
                                      ),
                                      ChoiceChip(
                                        label: const Text("Rejected"),
                                        selected: status.toLowerCase() == 'rejected',
                                        selectedColor: Colors.red.withValues(alpha: 0.25),
                                        labelStyle: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: status.toLowerCase() == 'rejected' ? Colors.red : (isDark ? Colors.white70 : Colors.black87),
                                        ),
                                        onSelected: (sel) {
                                          if (sel) {
                                            setModalState(() {
                                              status = 'rejected';
                                              isVerified = false;
                                            });
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // GPS Info (Read-only for reference)
                          Row(
                            children: [
                              Icon(Icons.gps_fixed_rounded, size: 14, color: Colors.grey.withValues(alpha: 0.6)),
                              const SizedBox(width: 6),
                              Text(
                                "GPS: ${aed.lat.toStringAsFixed(5)}, ${aed.lng.toStringAsFixed(5)}",
                                style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),

                  // Bottom action buttons
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () => Navigator.pop(modalContext),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text("Cancel"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setModalState(() => isSaving = true);

                                  try {
                                    final updatedReport = aed.copyWith(
                                      name: nameController.text.trim(),
                                      address: addressController.text.trim(),
                                      description: descController.text.trim(),
                                      isVerified: isVerified,
                                      status: status,
                                      photoUrl: newImageFile != null ? null : currentPhotoUrl,
                                    );

                                    await FirestoreService().updateAEDReport(
                                      updatedReport,
                                      newLocalImagePath: newImageFile?.path,
                                    );

                                    if (modalContext.mounted) {
                                      Navigator.pop(modalContext);
                                    }
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Row(
                                            children: [
                                              Icon(Icons.check_circle, color: Colors.white, size: 20),
                                              SizedBox(width: 10),
                                              Text("AED record updated successfully!"),
                                            ],
                                          ),
                                          backgroundColor: Colors.green,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  } catch (err) {
                                    debugPrint("Error updating AED report: $err");
                                    if (modalContext.mounted) {
                                      setModalState(() => isSaving = false);
                                    }
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text("Failed to update AED: $err"),
                                          backgroundColor: Colors.red,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: isSaving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Text(
                                  "SAVE CHANGES",
                                  style: TextStyle(fontWeight: FontWeight.w900),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDeleteAed(BuildContext context, AEDReport aed) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
            SizedBox(width: 10),
            Text("Delete AED?"),
          ],
        ),
        content: Text(
          "Are you sure you want to permanently delete '${aed.name}'?\n\nThis will remove it from the map and cannot be undone.",
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("CANCEL"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                if (aed.id != null && aed.id!.isNotEmpty) {
                  await FirestoreService().deleteAEDReport(aed.id!);
                }
                if (mounted) {
                  setState(() {
                    _allAedReports.removeWhere((r) => r.id == aed.id);
                    _nearbyAeds.removeWhere((r) => r.id == aed.id);
                    if (_selectedAedId == aed.id) {
                      _selectedAedId = null;
                      _polylines.clear();
                    }
                  });
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("'${aed.name}' deleted successfully."),
                      backgroundColor: Colors.red,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Failed to delete AED: $e"),
                      backgroundColor: Colors.red,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text("DELETE", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _buildMinimizedHandle(bool isDark) {
    return GestureDetector(
      onTap: () => setState(() => _isCardMinimized = !_isCardMinimized),
      child: Center(child: Container(height: 36, width: 130, decoration: BoxDecoration(color: isDark ? const Color(0xFF1E1E1E) : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: isDark ? Colors.white10 : Colors.black12), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 8, offset: const Offset(0, 2))]), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(_isCardMinimized ? Icons.expand_less : Icons.expand_more, size: 16, color: const Color(0xFF007AFF)), const SizedBox(width: 6), Text(_isCardMinimized ? "SHOW LIST" : "MINIMIZE", style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5))]))),
    );
  }

  Widget _buildPillReportButton(BuildContext context, bool isDark) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportAEDPage())),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1F24) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
          border: Border.all(
            color: Colors.red.withValues(alpha: isDark ? 0.35 : 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_location_alt_rounded, color: Colors.red, size: 16),
            const SizedBox(width: 6),
            Text(
              "REPORT AED",
              style: TextStyle(
                color: isDark ? Colors.redAccent : Colors.red.shade900,
                fontWeight: FontWeight.w900,
                fontSize: 11.5,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadiusFilterBar(bool isDark) {
    final String label = _getRadiusLabel(_currentRadius);

    return GestureDetector(
      onTap: () => _showRadiusBottomSheet(isDark),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1F24) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
          border: Border.all(
            color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.radar_rounded,
              size: 16,
              color: Color(0xFF007AFF),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF1C1D21),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                "${_nearbyAeds.length}",
                style: const TextStyle(
                  color: Color(0xFF007AFF),
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: isDark ? Colors.white70 : Colors.grey[700],
            ),
          ],
        ),
      ),
    );
  }

  void _showRadiusBottomSheet(bool isDark) async {
    setState(() => _isAdjustingRadius = true);
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final double sliderVal = _radiusToSliderValue(_currentRadius);
          final String label = _getRadiusLabel(_currentRadius);

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1F24) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.radar_rounded, color: Color(0xFF007AFF), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "AED Search Radius",
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                          ),
                          Text(
                            _currentRadius <= 0
                                ? "Showing all ${_nearbyAeds.length} AEDs across Malaysia"
                                : "Showing ${_nearbyAeds.length} AEDs within $label",
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Color(0xFF007AFF),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFF007AFF),
                    inactiveTrackColor: isDark ? Colors.white12 : Colors.grey[200],
                    thumbColor: const Color(0xFF007AFF),
                    overlayColor: const Color(0xFF007AFF).withValues(alpha: 0.15),
                    trackHeight: 5,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                  ),
                  child: Slider(
                    value: sliderVal.clamp(0.0, 100.0),
                    min: 0.0,
                    max: 100.0,
                    onChanged: (val) {
                      final customRadius = _sliderValueToRadius(val);
                      _setSearchRadius(customRadius);
                      setSheetState(() {});
                    },
                  ),
                ),
                const SizedBox(height: 10),

                // Quick preset chips
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildRadiusChip("500m", 500, isDark, setSheetState),
                    _buildRadiusChip("1km", 1000, isDark, setSheetState),
                    _buildRadiusChip("5km", 5000, isDark, setSheetState),
                    _buildRadiusChip("25km", 25000, isDark, setSheetState),
                    _buildRadiusChip("100km", 100000, isDark, setSheetState),
                    _buildRadiusChip("All MY 🇲🇾", -1, isDark, setSheetState),
                  ],
                ),
                const SizedBox(height: 20),

                // Done button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: const Text("Done", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (mounted) {
      setState(() => _isAdjustingRadius = false);
    }
  }

  Widget _buildRadiusChip(String label, double radius, bool isDark, [void Function(void Function())? setSheetState]) {
    final bool isSelected = (radius <= 0 && _currentRadius <= 0) || (_currentRadius == radius);
    return GestureDetector(
      onTap: () {
        _setSearchRadius(radius);
        if (setSheetState != null) {
          setSheetState(() {});
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF007AFF)
              : (isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF2F4F7)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: isSelected
                ? Colors.white
                : (isDark ? Colors.white70 : const Color(0xFF4A4D54)),
          ),
        ),
      ),
    );
  }

  void _showGoogleImportSheet(bool isDark) {
    if (!_isAdmin) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _GoogleMapsImportModal(
        isDark: isDark,
        initialRadius: _currentRadius,
        existingReports: _allAedReports,
        onImportToFirebase: (aeds) async {
          final count = await FirestoreService().batchImportGoogleAeds(aeds);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.cloud_done_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text("Successfully saved $count AEDs into Firebase database!")),
                  ],
                ),
                backgroundColor: const Color(0xFF1E8E3E),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        },
        onPreviewOnMap: (aeds) {
          setState(() {
            _googleMapsPreviewAeds = aeds;
          });
          _updateNearbyAeds();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("Displaying ${aeds.length} Google Maps AEDs on map!"),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildMapControlCluster(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. 2D Mode Switcher
          _buildViewToggleButton("2D", !_is3DMode, () => _updateMapTilt(false), isDark),
          Container(height: 1, width: 22, color: isDark ? Colors.white10 : Colors.black12),

          // 2. 3D Mode Switcher
          _buildViewToggleButton("3D", _is3DMode, () => _updateMapTilt(true), isDark),
          Container(height: 1, width: 22, color: isDark ? Colors.white10 : Colors.black12),

          // 3. Walk Mode
          _buildMapIconButton(
            icon: Icons.directions_walk_rounded,
            isSelected: _selectedTravelMode == TravelMode.walking,
            tooltip: "Walk Mode",
            onTap: () {
              if (!_showRoute) {
                setState(() => _showRoute = true);
              }
              _updateTravelMode(TravelMode.walking);
            },
            isDark: isDark,
          ),
          Container(height: 1, width: 22, color: isDark ? Colors.white10 : Colors.black12),

          // 4. Drive / Car Mode
          _buildMapIconButton(
            icon: Icons.directions_car_rounded,
            isSelected: _selectedTravelMode == TravelMode.driving,
            tooltip: "Drive Mode",
            onTap: () {
              if (!_showRoute) {
                setState(() => _showRoute = true);
              }
              _updateTravelMode(TravelMode.driving);
            },
            isDark: isDark,
          ),
          Container(height: 1, width: 22, color: isDark ? Colors.white10 : Colors.black12),

          // 5. My Location (GPS) - Below Drive Button
          _buildMapActionButton(
            icon: Icons.my_location_rounded,
            tooltip: "Current Location",
            onTap: () async {
              if (_currentPosition != null) {
                final controller = await _mapController.future;
                controller.animateCamera(CameraUpdate.newLatLngZoom(
                  LatLng(_currentPosition!.latitude, _currentPosition!.longitude), 17));
              }
            },
            isDark: isDark,
          ),
          Container(height: 1, width: 22, color: isDark ? Colors.white10 : Colors.black12),

          // 6. Show / Hide Route Toggle
          _buildMapIconButton(
            icon: _showRoute ? Icons.alt_route_rounded : Icons.visibility_off_rounded,
            isSelected: _showRoute,
            selectedColor: const Color(0xFF007AFF),
            tooltip: _showRoute ? "Hide Route" : "Show Route",
            onTap: () {
              setState(() {
                _showRoute = !_showRoute;
              });
              if (_showRoute && _selectedAedId != null) {
                final aed = _nearbyAeds.firstWhere(
                  (a) => a.id == _selectedAedId,
                  orElse: () => _nearbyAeds.first,
                );
                _fetchRoute(LatLng(aed.lat, aed.lng));
              }
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      Icon(
                        _showRoute ? Icons.alt_route_rounded : Icons.visibility_off_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(_showRoute ? "Route polyline enabled" : "Route polyline hidden"),
                    ],
                  ),
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildMapIconButton({
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    String? tooltip,
    Color? selectedColor,
  }) {
    final activeColor = selectedColor ?? const Color(0xFF007AFF);
    return Tooltip(
      message: tooltip ?? "",
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.transparent,
            borderRadius: isSelected ? BorderRadius.circular(10) : null,
          ),
          child: Icon(
            icon,
            color: isSelected ? Colors.white : Colors.grey,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildMapActionButton({
    required IconData icon, 
    required VoidCallback onTap, 
    required bool isDark,
    String? tooltip,
  }) {
    return Tooltip(
      message: tooltip ?? "",
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          child: Icon(icon, color: const Color(0xFF007AFF), size: 20),
        ),
      ),
    );
  }

  Widget _buildViewToggleButton(String label, bool isSelected, VoidCallback onTap, bool isDark) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF007AFF) : Colors.transparent,
          borderRadius: isSelected ? BorderRadius.circular(10) : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey,
            fontWeight: FontWeight.w900,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// GOOGLE MAPS AED AUTO-FETCHER & IMPORT MODAL
// ============================================================

class _GoogleMapsImportModal extends StatefulWidget {
  final bool isDark;
  final double initialRadius;
  final List<AEDReport> existingReports;
  final Future<void> Function(List<AEDReport>) onImportToFirebase;
  final Function(List<AEDReport>) onPreviewOnMap;

  const _GoogleMapsImportModal({
    required this.isDark,
    required this.initialRadius,
    required this.existingReports,
    required this.onImportToFirebase,
    required this.onPreviewOnMap,
  });

  @override
  State<_GoogleMapsImportModal> createState() => _GoogleMapsImportModalState();
}

class _GoogleMapsImportModalState extends State<_GoogleMapsImportModal> {
  final TextEditingController _searchController = TextEditingController(text: "AED @");
  List<AEDReport> _places = [];
  final Set<String> _selectedPlaceIds = {};
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isSaving = false;
  bool _isNationwideScanning = false;
  String? _nextPageToken;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _searchPlaces("AED @");
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<geo.Position> _getCurrentSafePosition() async {
    return await geo.Geolocator.getCurrentPosition(
      locationSettings: const geo.LocationSettings(timeLimit: Duration(seconds: 5)),
    ).catchError((_) => geo.Position(
      latitude: 3.1390,
      longitude: 101.6869,
      timestamp: DateTime.now(),
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    ));
  }

  bool _isFromSingaporeOrForeign(Map<String, dynamic> item, double lat, double lng) {
    final name = (item['name'] ?? '').toString().toLowerCase();
    final address = (item['formatted_address'] ?? item['vicinity'] ?? '').toString().toLowerCase();

    // 1. Explicit Singapore text in address or name
    if (address.contains('singapore') || name.contains('singapore')) {
      return true;
    }
    if (address.endsWith(', sg') || address.contains(' sg ') || address.contains(', sg,') || address.contains('singapore,')) {
      return true;
    }

    // 2. Foreign countries (Thailand, Indonesia, Brunei, etc.)
    if (address.contains('thailand') || address.contains('indonesia') || address.contains('philippines') || address.contains('brunei')) {
      return true;
    }

    // 3. Strict geographical bounding box for Singapore (Lat: ~1.18 to 1.465, Lng: ~103.60 to 104.05)
    final bool inSingaporeBox = (lat >= 1.18 && lat <= 1.465 && lng >= 103.60 && lng <= 104.05);
    if (inSingaporeBox) {
      final hasMalaysiaIndicator = address.contains('malaysia') ||
          address.contains('johor') ||
          address.contains('jb') ||
          address.contains('iskandar');
      if (!hasMalaysiaIndicator) {
        return true;
      }
    }

    return false;
  }

  Future<void> _searchPlaces(String query) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _nextPageToken = null;
      _isNationwideScanning = false;
    });

    try {
      final pos = await _getCurrentSafePosition();
      final lat = pos.latitude;
      final lng = pos.longitude;
      final List<AEDReport> results = [];

      // 1. Google Places Text Search (best for queries like "AED @" or "AED in Malaysia")
      final textQueryParameters = {
        'query': query.trim().isNotEmpty ? query.trim() : 'AED @',
        'location': '$lat,$lng',
        'region': 'my',
        'key': ApiKeys.googleMapsKey,
      };

      final textUri = Uri.https('maps.googleapis.com', '/maps/api/place/textsearch/json', textQueryParameters);
      final textResponse = await http.get(
        textUri,
        headers: {
          'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
          'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
        },
      );

      if (textResponse.statusCode == 200) {
        final data = jsonDecode(textResponse.body);
        if (data['results'] != null) {
          for (var item in data['results']) {
            final itemLat = (item['geometry']?['location']?['lat'] as num?)?.toDouble() ?? 0.0;
            final itemLng = (item['geometry']?['location']?['lng'] as num?)?.toDouble() ?? 0.0;
            if (_isFromSingaporeOrForeign(item, itemLat, itemLng)) continue;

            final aed = _parseGooglePlace(item, pos);
            if (!_isAlreadyInFirebase(aed) && !results.any((r) => r.id == aed.id)) {
              results.add(aed);
            }
          }
        }
        _nextPageToken = data['next_page_token'];
      }

      // 2. Nearby Search for "AED" keyword to find additional nearby stations
      if (results.length < 6) {
        final nearbyQueryParameters = {
          'location': '$lat,$lng',
          'radius': '50000',
          'keyword': 'AED',
          'region': 'my',
          'key': ApiKeys.googleMapsKey,
        };
        final nearbyUri = Uri.https('maps.googleapis.com', '/maps/api/place/nearbysearch/json', nearbyQueryParameters);
        final nearbyResponse = await http.get(
          nearbyUri,
          headers: {
            'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
            'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
          },
        );

        if (nearbyResponse.statusCode == 200) {
          final data = jsonDecode(nearbyResponse.body);
          if (data['results'] != null) {
            for (var item in data['results']) {
              final itemLat = (item['geometry']?['location']?['lat'] as num?)?.toDouble() ?? 0.0;
              final itemLng = (item['geometry']?['location']?['lng'] as num?)?.toDouble() ?? 0.0;
              if (_isFromSingaporeOrForeign(item, itemLat, itemLng)) continue;

              final aed = _parseGooglePlace(item, pos);
              if (!_isAlreadyInFirebase(aed) && !results.any((r) => r.id == aed.id)) {
                results.add(aed);
              }
            }
          }
        }
      }

      // Sort by distance
      results.sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));

      if (mounted) {
        setState(() {
          _places = results;
          _selectedPlaceIds.clear();
          _selectedPlaceIds.addAll(results.where((r) => r.id != null).map((r) => r.id!));
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMorePlaces() async {
    if (_nextPageToken == null || _isLoadingMore) return;
    setState(() => _isLoadingMore = true);

    try {
      final pos = await _getCurrentSafePosition();
      final uri = Uri.https('maps.googleapis.com', '/maps/api/place/textsearch/json', {
        'pagetoken': _nextPageToken!,
        'key': ApiKeys.googleMapsKey,
      });

      // Google places API next_page_token requires ~2s before it is valid
      await Future.delayed(const Duration(milliseconds: 1800));

      var response = await http.get(
        uri,
        headers: {
          'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
          'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
        },
      );

      var data = jsonDecode(response.body);
      if (data['status'] == 'INVALID_REQUEST') {
        // Retry once after 2 seconds if token was not ready yet
        await Future.delayed(const Duration(seconds: 2));
        response = await http.get(
          uri,
          headers: {
            'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
            'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
          },
        );
        data = jsonDecode(response.body);
      }

      if (data['results'] != null) {
        final List<AEDReport> newBatch = [];
        for (var item in data['results']) {
          final itemLat = (item['geometry']?['location']?['lat'] as num?)?.toDouble() ?? 0.0;
          final itemLng = (item['geometry']?['location']?['lng'] as num?)?.toDouble() ?? 0.0;
          if (_isFromSingaporeOrForeign(item, itemLat, itemLng)) continue;

          final aed = _parseGooglePlace(item, pos);
          if (!_isAlreadyInFirebase(aed) && !_places.any((r) => r.id == aed.id)) {
            newBatch.add(aed);
          }
        }
        if (mounted) {
          setState(() {
            _places.addAll(newBatch);
            _selectedPlaceIds.addAll(newBatch.where((r) => r.id != null).map((r) => r.id!));
            _nextPageToken = data['next_page_token'];
            _places.sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
          });
        }
      }
    } catch (e) {
      debugPrint("Error loading more places: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _scanNationwide(String query) async {
    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _errorMessage = null;
      _nextPageToken = null;
      _isNationwideScanning = true;
    });

    try {
      final pos = await _getCurrentSafePosition();
      final hubs = [
        {'name': 'Perak (Ipoh/Taiping)', 'lat': 4.5975, 'lng': 101.0901},
        {'name': 'Penang (Island & Seberang)', 'lat': 5.4164, 'lng': 100.3327},
        {'name': 'Kuala Lumpur & Putrajaya', 'lat': 3.1390, 'lng': 101.6869},
        {'name': 'Selangor (PJ/Subang/Shah Alam)', 'lat': 3.0738, 'lng': 101.5183},
        {'name': 'Johor (Johor Bahru/Iskandar)', 'lat': 1.4927, 'lng': 103.7414},
        {'name': 'Melaka', 'lat': 2.1896, 'lng': 102.2501},
        {'name': 'Pahang (Kuantan)', 'lat': 3.8126, 'lng': 103.3256},
        {'name': 'Sarawak (Kuching)', 'lat': 1.5533, 'lng': 110.3592},
        {'name': 'Sabah (Kota Kinabalu)', 'lat': 5.9804, 'lng': 116.0735},
      ];

      final searchTerm = query.trim().isNotEmpty ? query.trim() : 'AED @';
      final Map<String, AEDReport> aggregated = {};

      await Future.wait(hubs.map((hub) async {
        try {
          final uri = Uri.https('maps.googleapis.com', '/maps/api/place/textsearch/json', {
            'query': searchTerm,
            'location': '${hub['lat']},${hub['lng']}',
            'radius': '50000',
            'region': 'my',
            'key': ApiKeys.googleMapsKey,
          });
          final res = await http.get(uri, headers: {
            'X-Android-Package': 'com.emers2.jimmywongfyp.emers2',
            'X-Android-Cert': '20D5B4E25D533181476F3FE87AD0FC59AFBDDF09',
          });
          if (res.statusCode == 200) {
            final d = jsonDecode(res.body);
            if (d['results'] != null) {
              for (var item in d['results']) {
                final itemLat = (item['geometry']?['location']?['lat'] as num?)?.toDouble() ?? 0.0;
                final itemLng = (item['geometry']?['location']?['lng'] as num?)?.toDouble() ?? 0.0;
                if (_isFromSingaporeOrForeign(item, itemLat, itemLng)) continue;

                final aed = _parseGooglePlace(item, pos);
                if (!_isAlreadyInFirebase(aed)) {
                  aggregated[aed.id ?? item['place_id']] = aed;
                }
              }
            }
          }
        } catch (_) {}
      }));

      final resultsList = aggregated.values.toList();
      resultsList.sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));

      if (mounted) {
        setState(() {
          _places = resultsList;
          _selectedPlaceIds.clear();
          _selectedPlaceIds.addAll(resultsList.where((r) => r.id != null).map((r) => r.id!));
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  AEDReport _parseGooglePlace(Map<String, dynamic> item, geo.Position pos) {
    final placeId = item['place_id'] ?? 'unknown_${DateTime.now().millisecondsSinceEpoch}';
    final name = (item['name'] ?? 'AED Device').toString();
    final address = (item['formatted_address'] ?? item['vicinity'] ?? 'Google Maps Location').toString();
    final lat = (item['geometry']?['location']?['lat'] as num?)?.toDouble() ?? 0.0;
    final lng = (item['geometry']?['location']?['lng'] as num?)?.toDouble() ?? 0.0;

    String? photoUrl;
    if (item['photos'] != null && (item['photos'] as List).isNotEmpty) {
      final photoRef = item['photos'][0]['photo_reference'];
      if (photoRef != null) {
        photoUrl = 'https://maps.googleapis.com/maps/api/place/photo?maxwidth=800&photoreference=$photoRef&key=${ApiKeys.googleMapsKey}';
      }
    }

    final dist = (lat != 0.0 && lng != 0.0)
        ? geo.Geolocator.distanceBetween(pos.latitude, pos.longitude, lat, lng)
        : null;

    return AEDReport(
      id: 'google_$placeId',
      name: name,
      address: address,
      description: 'Auto-fetched from Google Maps',
      lat: lat,
      lng: lng,
      photoUrl: photoUrl,
      reporterId: 'google_maps',
      reporterName: 'Google Maps Places',
      reporterUsername: '@googlemaps',
      status: 'approved',
      isVerified: true,
      timestamp: DateTime.now(),
      distance: dist,
      source: 'google',
      state: AEDReport.detectMalaysianState(address, lat, lng),
    );
  }

  bool _isAlreadyInFirebase(AEDReport place) {
    return widget.existingReports.any((e) {
      if (e.id != null && place.id != null) {
        if (e.id == place.id) return true;
        if (e.id == place.id!.replaceFirst('google_', '')) return true;
        if ('google_${e.id}' == place.id) return true;
      }
      if (e.name.toLowerCase().trim() == place.name.toLowerCase().trim() &&
          (e.lat - place.lat).abs() < 0.001 &&
          (e.lng - place.lng).abs() < 0.001) {
        return true;
      }
      if ((e.lat - place.lat).abs() < 0.00015 && (e.lng - place.lng).abs() < 0.00015) {
        return true;
      }
      return false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF191A1F) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Drag Handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.cloud_download_rounded, color: Color(0xFF007AFF), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Google Maps AED Auto-Finder",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF1B1C20),
                      ),
                    ),
                    Text(
                      "Discover new AED stations (saved ones automatically hidden)",
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Search Field
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  decoration: InputDecoration(
                    hintText: "e.g. AED @, AED Malaysia, Defibrillator",
                    hintStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF2F4F7),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onSubmitted: (val) {
                    _isNationwideScanning = false;
                    _searchPlaces(val);
                  },
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isLoading
                    ? null
                    : () {
                        _isNationwideScanning = false;
                        _searchPlaces(_searchController.text);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text("Scan", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Quick Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSearchChip("AED @"),
                const SizedBox(width: 6),
                _buildSearchChip("🇲🇾 All Malaysia (Nationwide)", isNationwide: true),
                const SizedBox(width: 6),
                _buildSearchChip("AED Malaysia"),
                const SizedBox(width: 6),
                _buildSearchChip("Defibrillator"),
                const SizedBox(width: 6),
                _buildSearchChip("AED Station"),
              ],
            ),
          ),
          const Divider(height: 20),

          // Results count indicator & selection controls
          if (!_isLoading && _places.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "${_places.length} New AEDs",
                      style: const TextStyle(
                        color: Color(0xFF007AFF),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "(${_selectedPlaceIds.length} selected)",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _selectedPlaceIds.isNotEmpty
                          ? const Color(0xFF007AFF)
                          : (isDark ? Colors.grey[400] : Colors.grey[600]),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() {
                        if (_selectedPlaceIds.length == _places.length) {
                          _selectedPlaceIds.clear();
                        } else {
                          _selectedPlaceIds.clear();
                          _selectedPlaceIds.addAll(_places.where((p) => p.id != null).map((p) => p.id!));
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _selectedPlaceIds.length == _places.length
                                ? Icons.deselect_rounded
                                : Icons.select_all_rounded,
                            size: 15,
                            color: const Color(0xFF007AFF),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _selectedPlaceIds.length == _places.length ? "Deselect All" : "Select All",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF007AFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Content List / Loader / Empty
          Expanded(
            child: _buildResultsView(isDark),
          ),
          const SizedBox(height: 14),

          // Bottom Action Bar
          if (_places.isNotEmpty && !_isLoading) ...[
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: (_isSaving || _selectedPlaceIds.isEmpty)
                        ? null
                        : () async {
                            setState(() => _isSaving = true);
                            final selectedList = _places.where((p) => _selectedPlaceIds.contains(p.id)).toList();
                            try {
                              await widget.onImportToFirebase(selectedList);
                              if (context.mounted) Navigator.pop(context);
                            } finally {
                              if (mounted) setState(() => _isSaving = false);
                            }
                          },
                    icon: _isSaving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.cloud_upload_rounded, size: 20),
                    label: Text(
                      _isSaving
                          ? "Saving to Firebase..."
                          : (_selectedPlaceIds.isEmpty
                              ? "Select AEDs to Save"
                              : "Save Selected (${_selectedPlaceIds.length})"),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      disabledBackgroundColor: isDark ? Colors.white12 : Colors.grey[300],
                      disabledForegroundColor: isDark ? Colors.white38 : Colors.grey[500],
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: OutlinedButton(
                    onPressed: () {
                      final selectedList = _selectedPlaceIds.isNotEmpty
                          ? _places.where((p) => _selectedPlaceIds.contains(p.id)).toList()
                          : _places;
                      widget.onPreviewOnMap(selectedList);
                      Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF007AFF),
                      side: const BorderSide(color: Color(0xFF007AFF), width: 1.5),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(
                      _selectedPlaceIds.isNotEmpty && _selectedPlaceIds.length < _places.length
                          ? "Preview (${_selectedPlaceIds.length})"
                          : "Preview",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchChip(String label, {bool isNationwide = false}) {
    final isSelected = isNationwide
        ? _isNationwideScanning
        : (!_isNationwideScanning && _searchController.text.trim().toLowerCase() == label.toLowerCase());
    return GestureDetector(
      onTap: () {
        if (isNationwide) {
          _searchController.text = "All Malaysia (AED @)";
          _scanNationwide("AED @");
        } else {
          _isNationwideScanning = false;
          _searchController.text = label;
          _searchPlaces(label);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? (isNationwide ? const Color(0xFFE53935) : const Color(0xFF007AFF))
              : (widget.isDark ? Colors.white.withValues(alpha: 0.06) : (isNationwide ? const Color(0xFFFFEBEE) : const Color(0xFFEBF3FC))),
          borderRadius: BorderRadius.circular(14),
          border: isNationwide && !isSelected ? Border.all(color: Colors.red.withValues(alpha: 0.3)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isNationwide) ...[
              Icon(Icons.travel_explore_rounded, size: 13, color: isSelected ? Colors.white : Colors.red),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : (widget.isDark ? (isNationwide ? Colors.redAccent : Colors.white70) : (isNationwide ? const Color(0xFFD32F2F) : const Color(0xFF007AFF))),
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsView(bool isDark) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Color(0xFF007AFF)),
            const SizedBox(height: 16),
            Text(
              "Searching Google Maps Places...",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(height: 4),
            Text(
              "Querying '${_searchController.text}' across Malaysia",
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 40, color: Colors.red),
            const SizedBox(height: 12),
            Text("Search Error", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
            const SizedBox(height: 4),
            Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _searchPlaces(_searchController.text),
              child: const Text("Try Again"),
            ),
          ],
        ),
      );
    }

    if (_places.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline_rounded, size: 42, color: Colors.green),
              ),
              const SizedBox(height: 14),
              Text(
                "No New AEDs to Import",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.white : Colors.black87),
              ),
              const SizedBox(height: 6),
              Text(
                "All matching AEDs from Google Maps are already saved in your Firebase database!",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
              const SizedBox(height: 10),
              const Text(
                "Try searching other keywords like 'AED Malaysia' or scan nationwide.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    final totalItems = _places.length + (_nextPageToken != null ? 1 : 0);

    return ListView.separated(
      itemCount: totalItems,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, idx) {
        if (idx == _places.length) {
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: _isLoadingMore
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF2F4F7),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF007AFF)),
                        ),
                        SizedBox(width: 10),
                        Text(
                          "Fetching next 20 results from Google...",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: _loadMorePlaces,
                    icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                    label: const Text(
                      "Load Next 20 Places (Google Page Token)",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF007AFF),
                      side: const BorderSide(color: Color(0xFF007AFF), width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
          );
        }

        final aed = _places[idx];
        final isSelected = _selectedPlaceIds.contains(aed.id);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              setState(() {
                if (_selectedPlaceIds.contains(aed.id)) {
                  _selectedPlaceIds.remove(aed.id);
                } else if (aed.id != null) {
                  _selectedPlaceIds.add(aed.id!);
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF007AFF).withValues(alpha: isDark ? 0.15 : 0.08)
                    : (isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF7F8FA)),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF007AFF)
                      : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                  width: isSelected ? 1.6 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  // Selection Checkbox
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: isSelected ? const Color(0xFF007AFF) : (isDark ? Colors.white38 : Colors.grey[400]),
                      size: 22,
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: aed.photoUrl != null && aed.photoUrl!.isNotEmpty
                        ? Image.network(
                            aed.photoUrl!,
                            width: 54,
                            height: 54,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _buildThumbPlaceholder(isDark),
                          )
                        : _buildThumbPlaceholder(isDark),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                aed.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (aed.state != null && aed.state!.isNotEmpty && aed.state != "Other (MY)") ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  aed.state!,
                                  style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 8.5),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                "NEW",
                                style: TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.bold, fontSize: 8.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          aed.address,
                          style: TextStyle(fontSize: 11.5, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.my_location_rounded, size: 12, color: Colors.red),
                            const SizedBox(width: 4),
                            Text(
                              aed.distance != null
                                  ? "${(aed.distance! >= 1000) ? '${(aed.distance! / 1000).toStringAsFixed(1)} km' : '${aed.distance!.toInt()} m'} away"
                                  : "Malaysia Coordinates",
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildThumbPlaceholder(bool isDark) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252830) : const Color(0xFFEBF3FC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Center(
        child: Icon(Icons.monitor_heart_rounded, color: Color(0xFF007AFF), size: 24),
      ),
    );
  }
}
