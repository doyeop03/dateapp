class Notice {
  final String id, type, title, body;
  final String? roomId;
  final DateTime createdAt;
  final bool read;
  Notice.fromJson(Map<String, dynamic> json)
    : id = json['notificationId'],
      type = json['type'],
      title = json['title'],
      body = json['body'],
      roomId = json['roomId'],
      createdAt = DateTime.parse(json['createdAt']).toLocal(),
      read = json['isRead'];
}

typedef NoticeBatch = ({List<Notice> items, String? cursor, int unread});
