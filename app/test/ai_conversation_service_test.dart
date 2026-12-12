// Tests for AiConversationService
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'helpers/memory_key_store.dart';
import 'package:path/path.dart' as p;
import 'package:kalix/models/ai_conversation.dart';
import 'package:kalix/services/ai_conversation_service.dart';
import 'package:kalix/services/database_service.dart';

void main() {
  group('AiConversationService SQLite integration', () {
    final dbPath = p.join(Directory.systemTemp.path, 'test_kalix.db');

    setUpAll(() async {
    useMemoryKeyStore();
      // Ensure a clean test db
      final oldDatabase = File(dbPath);
      if (await oldDatabase.exists()) await oldDatabase.delete();
      DatabaseService.testDatabasePath = dbPath;
      DatabaseService.resetForTesting();
      // Initialize database (this will run migrations to version 15)
      await DatabaseService.instance.database;
    });

    tearDownAll(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
    });

    test('Create, retrieve, rename and delete conversation', () async {
      // Create conversation
      final convId = await AiConversationService.createConversation('Test Conv');
      expect(convId, isNotNull);

      // Retrieve all conversations
      var convs = await AiConversationService.getAllConversations();
      expect(convs.length, 1);
      expect(convs.first['title'], 'Test Conv');

      // Rename
      await AiConversationService.renameConversation(convId, 'Renamed');
      convs = await AiConversationService.getAllConversations();
      expect(convs.first['title'], 'Renamed');

      // Delete
      await AiConversationService.deleteConversation(convId);
      convs = await AiConversationService.getAllConversations();
      expect(convs, isEmpty);
    });

    test('Add and load messages preserving order', () async {
      final convId = await AiConversationService.createConversation('Msg Conv');
      final now = DateTime.now().millisecondsSinceEpoch;
      final msg1 = AiChatMessage(role: 'user', content: 'Hello', timestamp: now);
      final msg2 = AiChatMessage(role: 'assistant', content: 'Hi', timestamp: now + 10);
      await AiConversationService.addMessage(convId, msg1);
      await AiConversationService.addMessage(convId, msg2);

      final msgs = await AiConversationService.loadMessages(convId);
      expect(msgs.length, 2);
      expect(msgs[0].content, 'Hello');
      expect(msgs[1].content, 'Hi');
      expect(msgs[0].timestamp, lessThan(msgs[1].timestamp));
    });
  });
}
