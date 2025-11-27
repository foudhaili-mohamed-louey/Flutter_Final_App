
class Message {
  final String id;
  final DateTime createdAt;
  final String waitingRoomId;
  final String clientId;
  final String messageText;
  final bool isRead;

  Message({
    required this.id,
    required this.createdAt,
    required this.waitingRoomId,
    required this.clientId,
    required this.messageText,
    required this.isRead,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      waitingRoomId: json['waiting_room_id'] as String,
      clientId: json['client_id'] as String,
      messageText: json['message_text'] as String,
      isRead: json['is_read'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'created_at': createdAt.toIso8601String(),
      'waiting_room_id': waitingRoomId,
      'client_id': clientId,
      'message_text': messageText,
      'is_read': isRead,
    };
  }

  // SQLite map (snake_case keys to match DB)
  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      id: map['id'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      waitingRoomId: map['waiting_room_id'] as String,
      clientId: map['client_id'] as String,
      messageText: map['message_text'] as String,
      isRead: (map['is_read'] as int? ?? 0) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'created_at': createdAt.toIso8601String(),
      'waiting_room_id': waitingRoomId,
      'client_id': clientId,
      'message_text': messageText,
      'is_read': isRead ? 1 : 0,
    };
  }

  Message copyWith({
    String? id,
    DateTime? createdAt,
    String? waitingRoomId,
    String? clientId,
    String? messageText,
    bool? isRead,
  }) {
    return Message(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      waitingRoomId: waitingRoomId ?? this.waitingRoomId,
      clientId: clientId ?? this.clientId,
      messageText: messageText ?? this.messageText,
      isRead: isRead ?? this.isRead,
    );
  }
}
