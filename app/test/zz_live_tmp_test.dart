import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kalix/services/kalix_cloud_service.dart';

void main() {
  test('appel Bridge depuis le serveur en ligne', () async {
    const url = 'https://kalix-app.loberquier.workers.dev';
    final r = Random.secure();
    final mail = 'essai-${r.nextInt(1 << 30)}@kalix.test';
    final pass = 'Essai-${r.nextInt(1 << 30)}-${r.nextInt(1 << 30)}';
    final a = KalixCloudService(baseUrl: url);
    await a.register(mail, pass);
    try {
      final h = {'authorization': 'Bearer ${a.session!.token}', 'content-type': 'application/json'};
      final s = await http.post(Uri.parse('$url/api/bank/sessions'), headers: h, body: '{}');
      final j = jsonDecode(s.body) as Map<String, dynamic>;
      final link = Uri.tryParse('${j['link']}');
      print('SESSION ${s.statusCode} ${j['error'] ?? 'lien chez ${link?.host}'}');
      if (s.statusCode == 201) {
        final g = await http.get(Uri.parse('$url/api/bank/sessions/${j['sessionId']}'), headers: h);
        final k = jsonDecode(g.body) as Map<String, dynamic>;
        print('COMPTES ${g.statusCode} ${k['status']} ${k['error'] ?? ''}');
      }
    } finally {
      await a.deleteAccount(pass);
      print('compte d essai supprimé');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
