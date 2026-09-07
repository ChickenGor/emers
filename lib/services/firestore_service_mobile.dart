import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/aed_report.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // --- AED Methods ---

  Future<String?> uploadAEDPhoto(File file, String reportId) async {
    try {
      final ref = _storage.ref().child('aed_photos').child('$reportId.jpg');
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {'uploaded_at': DateTime.now().toIso8601String()},
      );
      await ref.putFile(file, metadata);
      final downloadUrl = await ref.getDownloadURL();
      debugPrint("AED_LOG: Successfully uploaded photo to Firebase Storage: $downloadUrl");
      return downloadUrl;
    } catch (e) {
      debugPrint("AED_LOG: Firebase Storage Upload Error: $e");
      return null;
    }
  }

  Future<String?> uploadProfilePhoto(File file, String uid) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
      customMetadata: {'uploaded_at': DateTime.now().toIso8601String()},
    );

    try {
      final ref = _storage.ref().child('profile_photos').child('${uid}_$timestamp.jpg');
      await ref.putFile(file, metadata);
      final downloadUrl = await ref.getDownloadURL();
      debugPrint("Profile photo uploaded successfully: $downloadUrl");
      return downloadUrl;
    } catch (e) {
      debugPrint("Primary Storage upload error: $e. Trying fallback bucket...");
      try {
        final fallbackStorage = FirebaseStorage.instanceFor(bucket: 'gs://emers-fyp-jimmy.appspot.com');
        final ref = fallbackStorage.ref().child('profile_photos').child('${uid}_$timestamp.jpg');
        await ref.putFile(file, metadata);
        final downloadUrl = await ref.getDownloadURL();
        debugPrint("Fallback Storage upload succeeded: $downloadUrl");
        return downloadUrl;
      } catch (fallbackError) {
        debugPrint("Fallback Storage upload also failed: $fallbackError");
        rethrow;
      }
    }
  }

  Future<String?> uploadFeedbackPhoto(File file, String id) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
      customMetadata: {'uploaded_at': DateTime.now().toIso8601String()},
    );

    try {
      final ref = _storage.ref().child('feedback_photos').child('${id}_$timestamp.jpg');
      await ref.putFile(file, metadata);
      final downloadUrl = await ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      debugPrint("Primary feedback storage upload error: $e. Trying fallback bucket...");
      try {
        final fallbackStorage = FirebaseStorage.instanceFor(bucket: 'gs://emers-fyp-jimmy.appspot.com');
        final ref = fallbackStorage.ref().child('feedback_photos').child('${id}_$timestamp.jpg');
        await ref.putFile(file, metadata);
        final downloadUrl = await ref.getDownloadURL();
        return downloadUrl;
      } catch (fallbackError) {
        debugPrint("Fallback feedback photo upload failed: $fallbackError");
        return null;
      }
    }
  }

  Future<void> submitAEDReport({
    required String name,
    required String address,
    required String description,
    required double lat,
    required double lng,
    String? localImagePath,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      debugPrint("AED_LOG: submitAEDReport failed: User not logged in.");
      throw Exception("User is not signed in. Please sign in to submit an AED report.");
    }

    final docRef = _db.collection('aed_reports').doc();
    String? photoUrl;

    if (localImagePath != null && localImagePath.isNotEmpty) {
      final imageFile = File(localImagePath);
      if (await imageFile.exists()) {
        debugPrint("AED_LOG: Uploading AED photo from $localImagePath to Firebase Storage...");
        photoUrl = await uploadAEDPhoto(imageFile, docRef.id);
      } else {
        debugPrint("AED_LOG: Image file does not exist at path: $localImagePath");
      }
    }

    // Fetch reporter profile info
    String reporterUsername = 'unknown';
    String? reporterPhotoUrl;
    try {
      final userDoc = await _db.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        reporterUsername = userDoc.data()?['username'] ?? 'unknown';
        reporterPhotoUrl = userDoc.data()?['selfie_path'];
      }
    } catch (e) {
      debugPrint("Error fetching reporter profile: $e");
    }

    await docRef.set({
      'name': name,
      'address': address,
      'description': description,
      'lat': lat,
      'lng': lng,
      'photoUrl': photoUrl,
      'reporterId': user.uid,
      'reporterName': user.displayName ?? 'Anonymous',
      'reporterUsername': reporterUsername,
      'reporterPhotoUrl': reporterPhotoUrl,
      'source': 'community',
      'status': 'approved',
      'isVerified': false,
      'state': AEDReport.detectMalaysianState(address, lat, lng),
      'timestamp': FieldValue.serverTimestamp(),
    });

    // Award 10 points for reporting
    try {
      await _db.collection('users').doc(user.uid).update({
        'points': FieldValue.increment(10),
      });
    } catch (_) {}

    debugPrint("AED Report added successfully and 10 points awarded.");
  }

  /// Batch import a list of AEDs fetched from Google Maps into Firestore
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
      debugPrint("AED_LOG: Batch imported $importedCount Google AEDs into Firestore.");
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
    } catch (e) {
      debugPrint("Error fetching aed_reports, trying approved filter: $e");
      try {
        final approvedSnap = await _db.collection('aed_reports').where('status', isEqualTo: 'approved').get();
        if (approvedSnap.docs.isNotEmpty) {
          return approvedSnap.docs.map((doc) => AEDReport.fromFirestore(doc)).toList();
        }
      } catch (_) {}
    }

    try {
      final aedsSnap = await _db.collection('aeds').get();
      return aedsSnap.docs.map((doc) => AEDReport.fromFirestore(doc)).toList();
    } catch (_) {
      return [];
    }
  }

  Stream<List<AEDReport>> getAEDReportsStream() {
    late StreamController<List<AEDReport>> controller;
    StreamSubscription? subReports;
    StreamSubscription? subFallbackApproved;
    StreamSubscription? subAeds;
    
    Map<String, AEDReport> reportsMap = {};
    Map<String, AEDReport> aedsMap = {};

    void emitMerged() {
      if (controller.isClosed) return;
      final merged = <String, AEDReport>{...aedsMap, ...reportsMap};
      debugPrint("FIREBASE_LOG: Emitting ${merged.length} total AED reports to stream");
      controller.add(merged.values.toList());
    }

    controller = StreamController<List<AEDReport>>.broadcast(
      onListen: () {
        // 1. Primary listener for aed_reports
        subReports = _db.collection('aed_reports').snapshots().listen(
          (snapshot) {
            debugPrint("FIREBASE_LOG: aed_reports query returned ${snapshot.docs.length} docs");
            final Map<String, AEDReport> parsed = {};
            for (var doc in snapshot.docs) {
              try {
                parsed[doc.id] = AEDReport.fromFirestore(doc);
              } catch (e) {
                debugPrint("FIREBASE_LOG: Error parsing aed_reports doc ${doc.id}: $e");
              }
            }
            reportsMap = parsed;
            emitMerged();
          },
          onError: (error) {
            debugPrint("FIREBASE_LOG: aed_reports query error: $error");
            // If permission denied due to security rules requiring status == 'approved', fallback to filtered query
            final errStr = error.toString().toLowerCase();
            if (errStr.contains('permission') || errStr.contains('permission-denied')) {
              debugPrint("FIREBASE_LOG: Falling back to .where('status', isEqualTo: 'approved') query...");
              subFallbackApproved = _db.collection('aed_reports')
                  .where('status', isEqualTo: 'approved')
                  .snapshots()
                  .listen(
                (fallbackSnap) {
                  debugPrint("FIREBASE_LOG: fallback approved query returned ${fallbackSnap.docs.length} docs");
                  final Map<String, AEDReport> parsed = {};
                  for (var doc in fallbackSnap.docs) {
                    try {
                      parsed[doc.id] = AEDReport.fromFirestore(doc);
                    } catch (e) {
                      debugPrint("FIREBASE_LOG: Error parsing fallback doc ${doc.id}: $e");
                    }
                  }
                  reportsMap = parsed;
                  emitMerged();
                },
                onError: (fallbackError) {
                  debugPrint("FIREBASE_LOG: fallback approved query also failed: $fallbackError");
                  if (!controller.isClosed) controller.addError(fallbackError);
                },
              );
            } else {
              if (!controller.isClosed) controller.addError(error);
            }
          },
        );

        // 2. Also listen to collection 'aeds' in case the user named the collection 'aeds'
        subAeds = _db.collection('aeds').snapshots().listen(
          (snapshot) {
            if (snapshot.docs.isNotEmpty) {
              debugPrint("FIREBASE_LOG: 'aeds' collection returned ${snapshot.docs.length} docs");
              final Map<String, AEDReport> parsed = {};
              for (var doc in snapshot.docs) {
                try {
                  parsed[doc.id] = AEDReport.fromFirestore(doc);
                } catch (e) {
                  debugPrint("FIREBASE_LOG: Error parsing aeds doc ${doc.id}: $e");
                }
              }
              aedsMap = parsed;
              emitMerged();
            }
          },
          onError: (e) {
            // Ignored if collection doesn't exist or is not permitted
            debugPrint("FIREBASE_LOG: 'aeds' collection query ignored: $e");
          },
        );
      },
      onCancel: () {
        subReports?.cancel();
        subFallbackApproved?.cancel();
        subAeds?.cancel();
      },
    );

    return controller.stream;
  }

  Stream<List<Map<String, dynamic>>> getAdminUpdatesStream() {
    return _db.collection('admin_updates')
        .orderBy('timestamp', descending: true)
        .limit(20)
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

  Future<void> updateAEDReport(AEDReport report, {String? newLocalImagePath}) async {
    if (report.id == null) return;
    
    String? photoUrl = report.photoUrl;
    if (newLocalImagePath != null) {
      photoUrl = await uploadAEDPhoto(File(newLocalImagePath), report.id!);
    }

    final data = report.toMap();
    if (photoUrl != null) {
      data['photoUrl'] = photoUrl;
    }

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
    try {
      await _storage.ref().child('aed_photos').child('$reportId.jpg').delete();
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

  Future<String> submitSOSReport({
    required double lat,
    required double lng,
    required String address,
    String type = "SOS Triggered",
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not authenticated");

    String reporterName = user.displayName ?? "Anonymous";
    try {
      final userDoc = await _db.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        reporterName = userDoc.data()?['name'] ?? reporterName;
      }
    } catch (_) {}

    final docRef = _db.collection('emergency_reports').doc();
    await docRef.set({
      'userId': user.uid,
      'reporterName': reporterName,
      'status': 'active',
      'type': type,
      'lat': lat,
      'lng': lng,
      'address': address,
      'timestamp': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  Future<List<Map<String, dynamic>>> getHealthHistory({int days = 7}) async {
    final user = _auth.currentUser;
    if (user == null) return [];

    final cutoff = DateTime.now().subtract(Duration(days: days));
    
    final snapshot = await _db
        .collection('users')
        .doc(user.uid)
        .collection('health_history')
        .where('timestamp', isGreaterThan: cutoff)
        .orderBy('timestamp', descending: true)
        .get();

    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  Future<void> logMedication(String name, bool taken) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final dateStr = DateTime.now().toIso8601String().split('T')[0];
    await _db
        .collection('users')
        .doc(user.uid)
        .collection('medication_logs')
        .doc(dateStr)
        .set({
      name: {
        'taken': taken,
        'timestamp': FieldValue.serverTimestamp(),
      }
    }, SetOptions(merge: true));
  }

  Future<void> logSymptom(String symptom, String severity) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _db
        .collection('users')
        .doc(user.uid)
        .collection('symptom_logs')
        .add({
      'symptom': symptom,
      'severity': severity,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>> getDailyLogs() async {
    final user = _auth.currentUser;
    if (user == null) return {};

    final dateStr = DateTime.now().toIso8601String().split('T')[0];
    final doc = await _db
        .collection('users')
        .doc(user.uid)
        .collection('medication_logs')
        .doc(dateStr)
        .get();

    return doc.data() ?? {};
  }
}
