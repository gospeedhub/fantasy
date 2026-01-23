enum NotificationType {
  pointsGained,
  achievementUnlocked,
  teamUpdate,
  leagueUpdate,
  predictionResult,
  referralBonus,
  general,
}

enum NotificationPriority { low, normal, high, urgent }

class NotificationData {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final NotificationPriority priority;
  final Map<String, dynamic>? payload;
  final DateTime scheduledTime;
  final bool isRead;
  final String? imageUrl;

  const NotificationData({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.priority = NotificationPriority.normal,
    this.payload,
    required this.scheduledTime,
    this.isRead = false,
    this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'type': type.name,
      'priority': priority.name,
      'payload': payload,
      'scheduledTime': scheduledTime.millisecondsSinceEpoch,
      'isRead': isRead,
      'imageUrl': imageUrl,
    };
  }

  factory NotificationData.fromMap(Map<String, dynamic> map) {
    return NotificationData(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      body: map['body'] ?? '',
      type: NotificationType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => NotificationType.general,
      ),
      priority: NotificationPriority.values.firstWhere(
        (e) => e.name == map['priority'],
        orElse: () => NotificationPriority.normal,
      ),
      payload: map['payload'],
      scheduledTime: DateTime.fromMillisecondsSinceEpoch(
        map['scheduledTime'] ?? 0,
      ),
      isRead: map['isRead'] ?? false,
      imageUrl: map['imageUrl'],
    );
  }

  NotificationData copyWith({
    String? id,
    String? title,
    String? body,
    NotificationType? type,
    NotificationPriority? priority,
    Map<String, dynamic>? payload,
    DateTime? scheduledTime,
    bool? isRead,
    String? imageUrl,
  }) {
    return NotificationData(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      priority: priority ?? this.priority,
      payload: payload ?? this.payload,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      isRead: isRead ?? this.isRead,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

class PointsNotificationData extends NotificationData {
  final int pointsGained;
  final String playerName;
  final String reason;

  const PointsNotificationData({
    required String id,
    required String title,
    required String body,
    required this.pointsGained,
    required this.playerName,
    required this.reason,
    NotificationPriority priority = NotificationPriority.normal,
    Map<String, dynamic>? payload,
    required DateTime scheduledTime,
    bool isRead = false,
    String? imageUrl,
  }) : super(
         id: id,
         title: title,
         body: body,
         type: NotificationType.pointsGained,
         priority: priority,
         payload: payload,
         scheduledTime: scheduledTime,
         isRead: isRead,
         imageUrl: imageUrl,
       );

  factory PointsNotificationData.create({
    required int pointsGained,
    required String playerName,
    required String reason,
    String? imageUrl,
  }) {
    final id = 'points_${DateTime.now().millisecondsSinceEpoch}';
    final title = 'Points Gained! [SUCCESS]';
    final body = '$playerName earned $pointsGained points for $reason';

    return PointsNotificationData(
      id: id,
      title: title,
      body: body,
      pointsGained: pointsGained,
      playerName: playerName,
      reason: reason,
      scheduledTime: DateTime.now(),
      imageUrl: imageUrl,
    );
  }
}

class AchievementNotificationData extends NotificationData {
  final String achievementName;
  final String achievementDescription;
  final String? reward;

  const AchievementNotificationData({
    required String id,
    required String title,
    required String body,
    required this.achievementName,
    required this.achievementDescription,
    this.reward,
    NotificationPriority priority = NotificationPriority.high,
    Map<String, dynamic>? payload,
    required DateTime scheduledTime,
    bool isRead = false,
    String? imageUrl,
  }) : super(
         id: id,
         title: title,
         body: body,
         type: NotificationType.achievementUnlocked,
         priority: priority,
         payload: payload,
         scheduledTime: scheduledTime,
         isRead: isRead,
         imageUrl: imageUrl,
       );

  factory AchievementNotificationData.create({
    required String achievementName,
    required String achievementDescription,
    String? reward,
    String? imageUrl,
  }) {
    final id = 'achievement_${DateTime.now().millisecondsSinceEpoch}';
    final title = 'Achievement Unlocked! [TROPHY]';
    final body = '$achievementName: $achievementDescription';

    return AchievementNotificationData(
      id: id,
      title: title,
      body: body,
      achievementName: achievementName,
      achievementDescription: achievementDescription,
      reward: reward,
      scheduledTime: DateTime.now(),
      imageUrl: imageUrl,
    );
  }
}
