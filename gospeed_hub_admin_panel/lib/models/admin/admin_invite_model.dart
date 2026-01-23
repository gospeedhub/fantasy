import 'package:cloud_firestore/cloud_firestore.dart';

class AdminInvite {
  final String token;
  final String email;
  final String role;
  final bool used;
  final DateTime? expiresAt;
  final DateTime createdAt;
  final String? createdBy;

  AdminInvite({
    required this.token,
    required this.email,
    required this.role,
    required this.used,
    required this.createdAt,
    this.expiresAt,
    this.createdBy,
  });

  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  factory AdminInvite.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return AdminInvite(
      token: doc.id,
      email: data['email'] as String? ?? '',
      role: data['role'] as String? ?? 'admin',
      used: data['used'] as bool? ?? false,
      createdAt: _parseDateTime(data['createdAt']) ?? DateTime.now(),
      expiresAt: _parseDateTime(data['expiresAt']),
      createdBy: data['createdBy'] as String?,
    );
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return DateTime.tryParse(value.toString());
  }
}

