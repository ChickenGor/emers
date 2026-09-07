import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

class AEDReport {
  final String? id;
  final String name;
  final String address;
  final String description;
  final double lat;
  final double lng;
  final String? photoUrl;
  final String reporterId;
  final String reporterName;
  final String reporterUsername;
  final String? reporterPhotoUrl;
  final String status; // 'pending', 'approved', 'rejected'
  final bool isVerified;
  final DateTime timestamp;
  double? distance; // Calculated locally
  final String source; // 'community' or 'google'
  final String? state; // Malaysian State (e.g. 'Penang', 'Perak', 'Selangor', etc.)

  AEDReport({
    this.id,
    required this.name,
    required this.address,
    required this.description,
    required this.lat,
    required this.lng,
    this.photoUrl,
    required this.reporterId,
    required this.reporterName,
    required this.reporterUsername,
    this.reporterPhotoUrl,
    this.status = 'pending',
    this.isVerified = false,
    required this.timestamp,
    this.distance,
    this.source = 'community',
    this.state,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'address': address,
      'description': description,
      'lat': lat,
      'lng': lng,
      'photoUrl': photoUrl,
      'reporterId': reporterId,
      'reporterName': reporterName,
      'reporterUsername': reporterUsername,
      'reporterPhotoUrl': reporterPhotoUrl,
      'status': status,
      'isVerified': isVerified,
      'timestamp': FieldValue.serverTimestamp(),
      'source': source,
      'state': state ?? detectMalaysianState(address, lat, lng),
    };
  }

  AEDReport copyWith({
    String? id,
    String? name,
    String? address,
    String? description,
    double? lat,
    double? lng,
    String? photoUrl,
    String? reporterId,
    String? reporterName,
    String? reporterUsername,
    String? reporterPhotoUrl,
    String? status,
    bool? isVerified,
    DateTime? timestamp,
    double? distance,
    String? source,
    String? state,
  }) {
    return AEDReport(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      description: description ?? this.description,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      photoUrl: photoUrl ?? this.photoUrl,
      reporterId: reporterId ?? this.reporterId,
      reporterName: reporterName ?? this.reporterName,
      reporterUsername: reporterUsername ?? this.reporterUsername,
      reporterPhotoUrl: reporterPhotoUrl ?? this.reporterPhotoUrl,
      status: status ?? this.status,
      isVerified: isVerified ?? this.isVerified,
      timestamp: timestamp ?? this.timestamp,
      distance: distance ?? this.distance,
      source: source ?? this.source,
      state: state ?? this.state,
    );
  }


  static double _parseDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? 0.0;
    return 0.0;
  }

  static Map<String, double> _extractCoordinates(Map<String, dynamic> data) {
    double lat = _parseDouble(data['lat'] ?? data['latitude'] ?? data['lat_y']);
    double lng = _parseDouble(data['lng'] ?? data['longitude'] ?? data['long'] ?? data['lon'] ?? data['lng_x']);

    if (lat != 0.0 && lng != 0.0) {
      return {'lat': lat, 'lng': lng};
    }

    // Check GeoPoint or Map fields: location, coordinates, geopoint, position, geo, geometry, point
    final candidateFields = ['location', 'coordinates', 'geopoint', 'position', 'geo', 'geometry', 'point'];
    for (final field in candidateFields) {
      final val = data[field];
      if (val is GeoPoint) {
        return {'lat': val.latitude, 'lng': val.longitude};
      } else if (val is Map) {
        final mapLat = _parseDouble(val['lat'] ?? val['latitude'] ?? val['_latitude']);
        final mapLng = _parseDouble(val['lng'] ?? val['longitude'] ?? val['long'] ?? val['lon'] ?? val['_longitude']);
        if (mapLat != 0.0 || mapLng != 0.0) {
          return {'lat': mapLat, 'lng': mapLng};
        }
        if (val['location'] is Map) {
          final loc = val['location'] as Map;
          final nestedLat = _parseDouble(loc['lat'] ?? loc['latitude']);
          final nestedLng = _parseDouble(loc['lng'] ?? loc['longitude'] ?? loc['long']);
          if (nestedLat != 0.0 || nestedLng != 0.0) {
            return {'lat': nestedLat, 'lng': nestedLng};
          }
        }
      } else if (val is List && val.length >= 2) {
        final first = _parseDouble(val[0]);
        final second = _parseDouble(val[1]);
        if (first != 0.0 || second != 0.0) {
          if (first >= -90 && first <= 90 && (second > 90 || second < -90)) {
            return {'lat': first, 'lng': second};
          } else if (second >= -90 && second <= 90 && (first > 90 || first < -90)) {
            return {'lat': second, 'lng': first};
          }
          return {'lat': first, 'lng': second};
        }
      }
    }

    return {'lat': lat, 'lng': lng};
  }

  factory AEDReport.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final coords = _extractCoordinates(data);
    double lat = coords['lat'] ?? 0.0;
    double lng = coords['lng'] ?? 0.0;

    DateTime timestamp = DateTime.now();
    if (data['timestamp'] is Timestamp) {
      timestamp = (data['timestamp'] as Timestamp).toDate();
    } else if (data['timestamp'] is String) {
      timestamp = DateTime.tryParse(data['timestamp']) ?? DateTime.now();
    } else if (data['createdAt'] is Timestamp) {
      timestamp = (data['createdAt'] as Timestamp).toDate();
    }

    final String status = (data['status'] ?? 'approved').toString();
    final bool isVerified = data['isVerified'] == true || status.toLowerCase() == 'approved';

    String? rawState;
    if (data['state'] != null && data['state'].toString().trim().isNotEmpty) {
      rawState = data['state'].toString().trim();
    } else if (data['negeri'] != null && data['negeri'].toString().trim().isNotEmpty) {
      rawState = data['negeri'].toString().trim();
    }

    final String finalState = (rawState != null && rawState.isNotEmpty)
        ? rawState
        : detectMalaysianState(
            (data['address'] ?? data['vicinity'] ?? data['location_address'] ?? data['formatted_address'] ?? '').toString(),
            lat,
            lng,
          );

    return AEDReport(
      id: doc.id,
      name: (data['name'] ?? 
             data['title'] ?? 
             data['location_name'] ?? 
             data['aed_name'] ?? 
             data['label'] ?? 
             data['place_name'] ?? 
             'AED Device').toString(),
      address: (data['address'] ?? 
                data['vicinity'] ?? 
                data['location_address'] ?? 
                data['formatted_address'] ?? 
                data['street'] ?? 
                data['addr'] ?? 
                'No address provided').toString(),
      description: (data['description'] ?? 
                   data['desc'] ?? 
                   data['notes'] ?? 
                   data['details'] ?? 
                   data['info'] ?? 
                   '').toString(),
      lat: lat,
      lng: lng,
      photoUrl: data['photoUrl'] ?? 
                data['photo_url'] ?? 
                data['imageUrl'] ?? 
                data['image_url'] ?? 
                data['image'] ?? 
                data['photo'] ?? 
                data['picture'],
      reporterId: (data['reporterId'] ?? data['userId'] ?? '').toString(),
      reporterName: (data['reporterName'] ?? data['userName'] ?? 'Anonymous').toString(),
      reporterUsername: (data['reporterUsername'] ?? 'unknown').toString(),
      reporterPhotoUrl: data['reporterPhotoUrl'] ?? data['userPhotoUrl'],
      status: status,
      isVerified: isVerified,
      timestamp: timestamp,
      source: (data['source'] ?? 'community').toString(),
      state: finalState,
    );
  }

  factory AEDReport.fromGoogleMaps(Map<String, dynamic> json, Position currentPos) {
    final lat = json['geometry']['location']['lat'];
    final lng = json['geometry']['location']['lng'];
    
    double dist = Geolocator.distanceBetween(
      currentPos.latitude,
      currentPos.longitude,
      lat,
      lng,
    );

    String? photoRef;
    if (json['photos'] != null && (json['photos'] as List).isNotEmpty) {
      photoRef = json['photos'][0]['photo_reference'];
    }

    final addr = (json['vicinity'] ?? json['formatted_address'] ?? 'No address available').toString();

    return AEDReport(
      id: json['place_id'],
      name: json['name'] ?? 'AED (Google Maps)',
      address: addr,
      description: 'Found via Google Maps',
      lat: lat,
      lng: lng,
      photoUrl: photoRef,
      reporterId: 'google',
      reporterName: 'Google Maps',
      reporterUsername: '@googlemaps',
      reporterPhotoUrl: null,
      status: 'approved',
      isVerified: true,
      timestamp: DateTime.now(),
      distance: dist,
      source: 'google',
      state: detectMalaysianState(addr, lat, lng),
    );
  }

  /// Classifies Malaysian state/federal territory based on postcode, address text, or coordinates.
  static String detectMalaysianState(String? address, double? lat, double? lng) {
    final addr = (address ?? '').toLowerCase();

    // 1. Postcode check (5-digit Malaysian postcode: e.g. 11900, 30000, 50480, 47500)
    final postcodeMatch = RegExp(r'\b(\d{5})\b').firstMatch(addr);
    if (postcodeMatch != null) {
      final code = int.tryParse(postcodeMatch.group(1)!) ?? 0;
      if (code >= 1000 && code <= 2999) return "Perlis";
      if (code >= 5000 && code <= 9999) return "Kedah";
      if (code >= 10000 && code <= 14999) return "Penang";
      if (code >= 15000 && code <= 18999) return "Kelantan";
      if (code >= 20000 && code <= 24999) return "Terengganu";
      if (code >= 25000 && code <= 28999) return "Pahang";
      if (code >= 30000 && code <= 36999) return "Perak";
      if (code >= 39000 && code <= 39200) return "Pahang"; // Cameron Highlands
      if (code >= 40000 && code <= 48999) return "Selangor";
      if (code >= 49000 && code <= 49999) return "Pahang"; // Fraser's Hill
      if (code >= 50000 && code <= 60000) return "Kuala Lumpur";
      if (code >= 62000 && code <= 62999) return "Putrajaya";
      if (code >= 63000 && code <= 64999) return "Selangor"; // Cyberjaya / Sepang
      if (code >= 68000 && code <= 68100) return "Selangor"; // Ampang / Batu Caves
      if (code >= 69000 && code <= 69999) return "Pahang"; // Genting Highlands
      if (code >= 70000 && code <= 73999) return "Negeri Sembilan";
      if (code >= 75000 && code <= 78999) return "Melaka";
      if (code >= 80000 && code <= 86999) return "Johor";
      if (code >= 87000 && code <= 87999) return "Labuan";
      if (code >= 88000 && code <= 91999) return "Sabah";
      if (code >= 93000 && code <= 98999) return "Sarawak";
    }

    // 2. Keyword check in address
    if (addr.contains("penang") || addr.contains("pulau pinang") || addr.contains("george town") ||
        addr.contains("georgetown") || addr.contains("butterworth") || addr.contains("bayan lepas") ||
        addr.contains("seberang jaya") || addr.contains("bukit mertajam") || addr.contains("gelugor")) {
      return "Penang";
    }
    if (addr.contains("perak") || addr.contains("ipoh") || addr.contains("taiping") ||
        addr.contains("kampar") || addr.contains("teluk intan") || addr.contains("manjung") ||
        addr.contains("sitiawan") || addr.contains("lumut") || addr.contains("batu gajah")) {
      return "Perak";
    }
    if (addr.contains("kuala lumpur") || addr.contains(" kl ") || addr.contains(", kl") ||
        addr.contains("cheras") || addr.contains("bangsar") || addr.contains("bukit bintang") ||
        addr.contains("kepong") || addr.contains("setapak") || addr.contains("wangsa maju") ||
        addr.contains("mont kiara") || addr.contains("brickfields") || addr.contains("klcc")) {
      return "Kuala Lumpur";
    }
    if (addr.contains("putrajaya")) {
      return "Putrajaya";
    }
    if (addr.contains("labuan")) {
      return "Labuan";
    }
    if (addr.contains("selangor") || addr.contains("petaling jaya") || addr.contains("subang jaya") ||
        addr.contains("shah alam") || addr.contains("klang") || addr.contains("cyberjaya") ||
        addr.contains("puchong") || addr.contains("kajang") || addr.contains("seri kembangan") ||
        addr.contains("bangi") || addr.contains("rawang") || addr.contains("sepang") || addr.contains("selayang")) {
      return "Selangor";
    }
    if (addr.contains("johor") || addr.contains("johor bahru") || addr.contains("jb") ||
        addr.contains("skudai") || addr.contains("iskandar") || addr.contains("muar") ||
        addr.contains("batu pahat") || addr.contains("kluang") || addr.contains("kulai") ||
        addr.contains("pasir gudang") || addr.contains("senai")) {
      return "Johor";
    }
    if (addr.contains("kedah") || addr.contains("alor setar") || addr.contains("sungai petani") ||
        addr.contains("kulim") || addr.contains("langkawi") || addr.contains("jitra")) {
      return "Kedah";
    }
    if (addr.contains("melaka") || addr.contains("malacca") || addr.contains("ayer keroh")) {
      return "Melaka";
    }
    if (addr.contains("negeri sembilan") || addr.contains("n.sembilan") || addr.contains("seremban") ||
        addr.contains("port dickson") || addr.contains("nilai") || addr.contains("senawang")) {
      return "Negeri Sembilan";
    }
    if (addr.contains("pahang") || addr.contains("kuantan") || addr.contains("cameron highlands") ||
        addr.contains("genting") || addr.contains("temerloh") || addr.contains("bentong") ||
        addr.contains("raub")) {
      return "Pahang";
    }
    if (addr.contains("kelantan") || addr.contains("kota bharu") || addr.contains("pasir mas") ||
        addr.contains("tumpat") || addr.contains("tanah merah")) {
      return "Kelantan";
    }
    if (addr.contains("terengganu") || addr.contains("kuala terengganu") || addr.contains("kemaman") ||
        addr.contains("dungun") || addr.contains("chukai")) {
      return "Terengganu";
    }
    if (addr.contains("perlis") || addr.contains("kangar") || addr.contains("arau") || addr.contains("kuala perlis")) {
      return "Perlis";
    }
    if (addr.contains("sabah") || addr.contains("kota kinabalu") || addr.contains("sandakan") ||
        addr.contains("tawau") || addr.contains("lahad datu") || addr.contains("penampang")) {
      return "Sabah";
    }
    if (addr.contains("sarawak") || addr.contains("kuching") || addr.contains("miri") ||
        addr.contains("sibu") || addr.contains("bintulu") || addr.contains("samarahan")) {
      return "Sarawak";
    }

    // 3. Fallback: Coordinate bounding boxes
    if (lat != null && lng != null && lat != 0.0 && lng != 0.0) {
      if (lat >= 5.12 && lat <= 5.60 && lng >= 100.15 && lng <= 100.56) return "Penang";
      if (lat >= 6.25 && lat <= 6.75 && lng >= 100.10 && lng <= 100.40) return "Perlis";
      if (lat >= 5.05 && lat <= 6.55 && lng >= 99.60 && lng <= 101.10) return "Kedah";
      if (lat >= 3.65 && lat <= 5.90 && lng >= 100.35 && lng <= 101.80) return "Perak";
      if (lat >= 2.88 && lat <= 2.98 && lng >= 101.65 && lng <= 101.74) return "Putrajaya";
      if (lat >= 3.03 && lat <= 3.25 && lng >= 101.60 && lng <= 101.78) return "Kuala Lumpur";
      if (lat >= 2.60 && lat <= 3.85 && lng >= 101.10 && lng <= 101.95) return "Selangor";
      if (lat >= 2.40 && lat <= 3.25 && lng >= 101.75 && lng <= 102.60) return "Negeri Sembilan";
      if (lat >= 2.05 && lat <= 2.50 && lng >= 102.05 && lng <= 102.60) return "Melaka";
      if (lat >= 1.25 && lat <= 2.85 && lng >= 102.50 && lng <= 104.40) return "Johor";
      if (lat >= 2.50 && lat <= 4.75 && lng >= 101.35 && lng <= 104.25) return "Pahang";
      if (lat >= 4.05 && lat <= 5.90 && lng >= 102.40 && lng <= 103.55) return "Terengganu";
      if (lat >= 4.55 && lat <= 6.25 && lng >= 101.35 && lng <= 102.45) return "Kelantan";
      if (lat >= 5.20 && lat <= 5.40 && lng >= 115.18 && lng <= 115.30) return "Labuan";
      if (lat >= 4.10 && lat <= 7.40 && lng >= 115.20 && lng <= 119.30) return "Sabah";
      if (lat >= 0.85 && lat <= 5.00 && lng >= 109.50 && lng <= 115.70) return "Sarawak";
    }

    return "Other (MY)";
  }
}
