// Model class for an AI conversation
// Includes conversation metadata and chat message model.

class AiConversation {
  final String id;
  final String title;
  final int createdAt; // Unix epoch ms
  final int lastActivity; // Unix epoch ms

  const AiConversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.lastActivity,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'created_at': createdAt,
        'last_activity': lastActivity,
      };

  factory AiConversation.fromMap(Map<String, dynamic> map) => AiConversation(
        id: map['id'] as String,
        title: map['title'] as String,
        createdAt: map['created_at'] as int,
        lastActivity: map['last_activity'] as int,
      );
}

/// Chat message model used in AI conversations.
class AiChatMessage {
  final String role; // 'user' or 'assistant'
  final String content;
  final int timestamp; // Unix epoch ms

  const AiChatMessage({required this.role, required this.content, required this.timestamp});

  Map<String, dynamic> toMap() => {
        'role': role,
        'content': content,
        'timestamp': timestamp,
      };

  factory AiChatMessage.fromMap(Map<String, dynamic> map) => AiChatMessage(
        role: map['role'] as String,
        content: map['content'] as String,
        timestamp: map['timestamp'] as int,
      );
}
