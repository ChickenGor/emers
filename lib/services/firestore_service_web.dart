import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/aed_report.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // --- AED Methods (Web Version: No File support for now) ---

  Future<String?> uploadAEDPhoto(dynamic file, String reportId) async {
    return null;
  }

  Future<String?> uploadProfilePhoto(dynamic file, String uid) async {
    return null;
  }

  Future<String?> uploadFeedbackPhoto(dynamic file, String id) async {
    return null;
  }

  Future<void> submitAEDReport({
    required String name,
    required String address,
    required String description,
    required double lat,
    required double lng,
    String? localImagePath,
  }) async {}

  Future<int> batchImportGoogleAeds(List<AEDReport> aeds) async {
    final user = _auth.currentUser;
    int importedCount = 0;
    final batch = _db.batch();

    for (final aed in aeds) {
      if (aed.lat == 0.0 && aed.lng == 0.0) continue;
      final docId = aed.id != null && aed.id!.isNotEmpty
          ? (aed.id!.startsWith('google_') ? aed.id! : 'google_${aed.id}')
          : 'google_${aed.name.hashCode.abs()}_${aed.lat.toStringAsFixed(4)}';

      final docRef = _db.collection('aed_reports').doc(docId);
      final detectedState = aed.state ?? AEDReport.detectMalaysianState(aed.address, aed.lat, aed.lng);

      batch.set(docRef, {
        'name': aed.name,
        'address': aed.address,
        'description': aed.description.isNotEmpty ? aed.description : 'Imported from Google Maps',
        'lat': aed.lat,
        'lng': aed.lng,
        'photoUrl': aed.photoUrl,
        'reporterId': user?.uid ?? 'google_import',
        'reporterName': user?.displayName ?? 'Google Maps Import',
        'reporterUsername': '@googlemaps',
        'reporterPhotoUrl': null,
        'source': 'google',
        'status': 'approved',
        'isVerified': true,
        'state': detectedState,
        'timestamp': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      importedCount++;
    }

    if (importedCount > 0) {
      await batch.commit();
    }

    return importedCount;
  }

  Stream<List<AEDReport>> getApprovedAEDs() {
    return _db
        .collection('aed_reports')
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => AEDReport.fromFirestore(doc)).toList());
  }

  Future<List<AEDReport>> getAEDReports() async {
    try {
      final snapshot = await _db.collection('aed_reports').get();
      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs.map((doc) => AEDReport.fromFirestore(doc)).toList();
      }
    } catch (_) {}
    try {
      final aedsSnap = await _db.collection('aeds').get();
      return aedsSnap.docs.map((doc) => AEDReport.fromFirestore(doc)).toList();
    } catch (_) {
      return [];
    }
  }

  Stream<List<AEDReport>> getAEDReportsStream() {
    return _db.collection('aed_reports').snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => AEDReport.fromFirestore(doc)).toList());
  }

  Future<void> updateAEDReport(AEDReport report, {String? newLocalImagePath}) async {
    if (report.id == null) return;
    final data = report.toMap();
    try {
      final docRef = _db.collection('aed_reports').doc(report.id);
      final docSnap = await docRef.get();
      if (docSnap.exists) {
        await docRef.update(data);
        return;
      }
    } catch (_) {}

    try {
      final aedsRef = _db.collection('aeds').doc(report.id);
      final aedsSnap = await aedsRef.get();
      if (aedsSnap.exists) {
        await aedsRef.update(data);
        return;
      }
    } catch (_) {}

    await _db.collection('aed_reports').doc(report.id).set(data, SetOptions(merge: true));
  }

  Future<void> deleteAEDReport(String reportId) async {
    try {
      await _db.collection('aed_reports').doc(reportId).delete();
    } catch (_) {}
    try {
      await _db.collection('aeds').doc(reportId).delete();
    } catch (_) {}
  }


  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> submitFeedback(Map<String, dynamic> feedbackData) async {
    await _db.collection('feedback').add({
      ...feedbackData,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> getUserDataStream(String uid) {
    return _db.collection('users').doc(uid).snapshots();
  }

  Stream<List<Map<String, dynamic>>> getAdminUpdatesStream() {
    return _db.collection('admin_updates')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList());
  }

  Future<void> sendAdminNotification({
    required String title,
    required String message,
    required String type,
    String? sender,
  }) async {
    final user = _auth.currentUser;
    await _db.collection('admin_updates').add({
      'title': title,
      'message': message,
      'type': type,
      'sender': sender ?? user?.displayName ?? 'EMERS Admin',
      'senderUid': user?.uid ?? 'admin',
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteAdminNotification(String docId) async {
    await _db.collection('admin_updates').doc(docId).delete();
  }

  Stream<List<Map<String, dynamic>>> getLeaderboardStream() {
    return _db.collection('users')
        .orderBy('points', descending: true)
        .limit(10)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  Future<void> updateProfilePhoto(String uid, String photoUrl) async {
    await _db.collection('users').doc(uid).set({
      'photoUrl': photoUrl,
      'selfie_path': photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // --- Username Methods ---

  Future<String?> getEmailFromUsername(String username) async {
    if (username.toLowerCase() == '@adminmaster') {
      return 'adminmaster@emers.com';
    }
    final doc = await _db.collection('usernames').doc(username.toLowerCase()).get();
    if (doc.exists) {
      return doc.data()?['email'] as String?;
    }
    return null;
  }

  Future<bool> isUsernameAvailable(String username) async {
    if (username.toLowerCase() == '@adminmaster') return false;
    final doc = await _db.collection('usernames').doc(username.toLowerCase()).get();
    return !doc.exists;
  }

  Future<void> registerUsername(String uid, String username, String email) async {
    final batch = _db.batch();
    batch.set(_db.collection('usernames').doc(username.toLowerCase()), {
      'uid': uid,
      'email': email.toLowerCase(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('users').doc(uid), {
      'username': username,
      'email': email.toLowerCase(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  // --- Health Methods ---
  Future<void> saveHealthSnapshot(Map<String, dynamic> metrics) async {
    final user = _auth.currentUser;
    if (user == null) return;

    // 1. Save to historical subcollection
    await _db
        .collection('users')
        .doc(user.uid)
        .collection('health_history')
        .add({
      ...metrics,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // 2. Cache in root user profile document for dispatcher view
    await _db.collection('users').doc(user.uid).update({
      'latestHeartRate': metrics['heartRate'],
      'latestSteps': metrics['steps'],
      'latestBloodOxygen': metrics['bloodOxygen'],
      'latestBodyTemperature': metrics['bodyTemperature'],
      'latestBloodPressureSystolic': metrics['bloodPressureSystolic'],
      'latestBloodPressureDiastolic': metrics['bloodPressureDiastolic'],
      'latestDevice': metrics['deviceName'],
      'latestReadingTime': FieldValue.serverTimestamp(),
    });
  }
  Future<List<Map<String, dynamic>>> getHealthHistory({int days = 7}) async => [];
  Future<void> logMedication(String name, bool taken) async {}
  Future<void> logSymptom(String symptom, String severity) async {}
  Future<Map<String, dynamic>> getDailyLogs() async => {};

  Future<String> submitSOSReport({
    required double lat,
    required double lng,
    required String address,
    String type = "SOS Triggered",
  }) async {
    return "";
  }
}
