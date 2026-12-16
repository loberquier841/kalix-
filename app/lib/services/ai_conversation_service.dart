// Service to store and retrieve the AI conversation history using SQLite.
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';



import 'package:sqflite/sqflite.dart';
import '../services/database_service.dart';
import 'crypto_service.dart';

import '../models/ai_conversation.dart';
// NOTE: `AiChatMessage` is defined in `../models/ai_conversation.dart`.
// This service stores and retrieves those messages in SQLite.
/// Service for AI conversations persistence.
class AiConversationService {
  static const String _conversationsTable = 'ai_conversations';
  static const String _messagesTable = 'ai_messages';

  /// Déchiffre [column] dans [row]. Une valeur en clair laissée par une
  /// version antérieure est lue telle quelle, puis chiffrée en base.
  static Future<Map<String, dynamic>> _readRow(Database db, String table,
      String column, Map<String, dynamic> row) async {
    final raw = row[column] as String;
    if (raw.startsWith('tena1:')) {
      return {...row, column: await CryptoService.decrypt(raw)};
    }
    if (raw.isNotEmpty) {
      await db.update(table, {column: await CryptoService.encrypt(raw)},
          where: 'id = ? AND $column = ?', whereArgs: [row['id'], raw]);
    }
    return row;
  }

  /// Retrieve all conversations.
  static Future<List<Map<String, dynamic>>> getAllConversations() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(_conversationsTable);
    return [
      for (final row in rows)
        await _readRow(db, _conversationsTable, 'title', row),
    ];
  }

  /// Create a new conversation and return its id.
  static Future<String> createConversation(String title) async {
    final db = await DatabaseService.instance.database;
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert(_conversationsTable, {
      'id': id,
      'title': await CryptoService.encrypt(title),
      'created_at': now,
      'last_activity': now,
    });
    return id;
  }

  /// Rename an existing conversation.
  static Future<void> renameConversation(String id, String newTitle) async {
    final db = await DatabaseService.instance.database;
    await db.update(_conversationsTable, {'title': await CryptoService.encrypt(newTitle)}, where: 'id = ?', whereArgs: [id]);
  }

  /// Delete a conversation and its messages.
  static Future<void> deleteConversation(String id) async {
    final db = await DatabaseService.instance.database;
    await db.delete(_messagesTable, where: 'conversation_id = ?', whereArgs: [id]);
    await db.delete(_conversationsTable, where: 'id = ?', whereArgs: [id]);
  }

  /// Load messages for a conversation.
  static Future<List<AiChatMessage>> loadMessages(String conversationId) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(_messagesTable,
        where: 'conversation_id = ?', whereArgs: [conversationId], orderBy: 'timestamp ASC');
    return [
      for (final row in rows)
        AiChatMessage.fromMap(
            await _readRow(db, _messagesTable, 'content', row)),
    ];
  }

  /// Add a message to a conversation.
  static Future<void> addMessage(String conversationId, AiChatMessage message) async {
    final db = await DatabaseService.instance.database;
    await db.insert(_messagesTable, {
      'conversation_id': conversationId,
      'role': message.role,
      'content': await CryptoService.encrypt(message.content),
      'timestamp': message.timestamp,
    });
    // Update last_activity on conversation.
    await db.update(_conversationsTable, {'last_activity': message.timestamp},
        where: 'id = ?', whereArgs: [conversationId]);
  }

  /// Clear all messages of a conversation.
  static Future<void> clearMessages(String conversationId) async {
    final db = await DatabaseService.instance.database;
    await db.delete(_messagesTable, where: 'conversation_id = ?', whereArgs: [conversationId]);
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(_conversationsTable, {'last_activity': now}, where: 'id = ?', whereArgs: [conversationId]);
  }

  /// One‑time migration: move legacy SharedPreferences data to the new tables.
  static Future<void> migrateLegacyIfNeeded() async {
    final db = await DatabaseService.instance.database;
    // Check if conversations table is empty.
    final count = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $_conversationsTable')) ?? 0;
    if (count > 0) return; // Already migrated.
    // Load legacy data from SharedPreferences.
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('ai_conversation_history');
      if (jsonStr == null) return;
      final List<dynamic> decoded = jsonDecode(jsonStr) as List<dynamic>;
      if (decoded.isEmpty) return;
      final convId = DateTime.now().millisecondsSinceEpoch.toString();
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.insert(_conversationsTable, {
        'id': convId,
        'title': 'Legacy',
        'created_at': now,
        'last_activity': now,
      });
      for (var e in decoded) {
        final role = e['role'] as String;
        final content = e['content'] as String;
        final ts = DateTime.now().millisecondsSinceEpoch;
        await db.insert(_messagesTable, {
          'conversation_id': convId,
          'role': role,
          'content': await CryptoService.encrypt(content),
          'timestamp': ts,
        });
      }
      // Remove legacy key.
      await prefs.remove('ai_conversation_history');
    } catch (_) {
      // Silently ignore migration errors.
    }
  }
}
