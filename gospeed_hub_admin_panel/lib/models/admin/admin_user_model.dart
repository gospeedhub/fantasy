class AdminUser {
  final String userId;
  final String email;
  final String? displayName;
  final String? photoURL;
  final String role; // 'super_admin', 'admin', 'moderator', 'support'
  final List<String> permissions;
  final DateTime createdAt;
  final String? createdBy;
  final DateTime? lastLoginAt;
  final bool isActive;
  final bool mustChangePassword;
  final DateTime? updatedAt;
  final Map<String, dynamic>? metadata;

  AdminUser({
    required this.userId,
    required this.email,
    this.displayName,
    this.photoURL,
    required this.role,
    required this.permissions,
    required this.createdAt,
    this.createdBy,
    this.lastLoginAt,
    required this.isActive,
    this.mustChangePassword = false,
    this.updatedAt,
    this.metadata,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    // Handle createdAt - can be Timestamp, DateTime, or String
    DateTime createdAt;
    if (json['createdAt'] == null) {
      createdAt = DateTime.now();
    } else if (json['createdAt'] is DateTime) {
      createdAt = json['createdAt'] as DateTime;
    } else if (json['createdAt'] is String) {
      createdAt = DateTime.parse(json['createdAt'] as String);
    } else {
      // Assume it's a Firestore Timestamp
      try {
        createdAt = (json['createdAt'] as dynamic).toDate();
      } catch (e) {
        createdAt = DateTime.now();
      }
    }

    // Handle lastLoginAt - can be Timestamp, DateTime, String, or null
    DateTime? lastLoginAt;
    if (json['lastLoginAt'] != null) {
      if (json['lastLoginAt'] is DateTime) {
        lastLoginAt = json['lastLoginAt'] as DateTime;
      } else if (json['lastLoginAt'] is String) {
        lastLoginAt = DateTime.parse(json['lastLoginAt'] as String);
      } else {
        try {
          lastLoginAt = (json['lastLoginAt'] as dynamic).toDate();
        } catch (e) {
          lastLoginAt = null;
        }
      }
    }

    // Handle updatedAt
    DateTime? updatedAt;
    if (json['updatedAt'] != null) {
      if (json['updatedAt'] is DateTime) {
        updatedAt = json['updatedAt'] as DateTime;
      } else if (json['updatedAt'] is String) {
        updatedAt = DateTime.parse(json['updatedAt'] as String);
      } else {
        try {
          updatedAt = (json['updatedAt'] as dynamic).toDate();
        } catch (e) {
          updatedAt = null;
        }
      }
    }

    return AdminUser(
      userId: json['userId'] as String,
      email: json['email'] as String,
      displayName: json['displayName'] as String?,
      photoURL: json['photoURL'] as String?,
      role: json['role'] as String,
      permissions: List<String>.from(json['permissions'] ?? []),
      createdAt: createdAt,
      createdBy: json['createdBy'] as String?,
      lastLoginAt: lastLoginAt,
      isActive: json['isActive'] as bool? ?? true,
      mustChangePassword: json['mustChangePassword'] as bool? ?? false,
      updatedAt: updatedAt,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'email': email,
      'displayName': displayName,
      'photoURL': photoURL,
      'role': role,
      'permissions': permissions,
      'createdAt': createdAt,
      'createdBy': createdBy,
      'lastLoginAt': lastLoginAt,
      'isActive': isActive,
      'mustChangePassword': mustChangePassword,
      'updatedAt': updatedAt,
      'metadata': metadata,
    };
  }

  AdminUser copyWith({
    String? userId,
    String? email,
    String? displayName,
    String? photoURL,
    String? role,
    List<String>? permissions,
    DateTime? createdAt,
    String? createdBy,
    DateTime? lastLoginAt,
    bool? isActive,
    bool? mustChangePassword,
    DateTime? updatedAt,
    Map<String, dynamic>? metadata,
  }) {
    return AdminUser(
      userId: userId ?? this.userId,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoURL: photoURL ?? this.photoURL,
      role: role ?? this.role,
      permissions: permissions ?? this.permissions,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      isActive: isActive ?? this.isActive,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      updatedAt: updatedAt ?? this.updatedAt,
      metadata: metadata ?? this.metadata,
    );
  }
}
