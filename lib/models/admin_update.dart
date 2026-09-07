import 'package:cloud_firestore/cloud_firestore.dart';

class AdminUpdate {
  final String? id;
  final String title;
  final String message;
  final String type; // 'info', 'warning', 'success'
  final DateTime timestamp;

  AdminUpdate({
    this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.timestamp,
  });

  factory AdminUpdate.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AdminUpdate(
      id: doc.id,
      title: data['title'] ?? 'System Update',
      message: data['message'] ?? '',
      type: data['type'] ?? 'info',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'message': message,
      'type': type,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}
