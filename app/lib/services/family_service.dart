/// Partage famille, chiffré de bout en bout.
///
/// Le groupe a une clé ; chaque membre en reçoit une copie enveloppée pour sa
/// propre paire de clés (X25519). Retirer quelqu'un change la clé du groupe :
/// ce qui est écrit ensuite lui est illisible. Les comptes personnels de chacun
/// ne sont jamais envoyés.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

import 'kalix_cloud_service.dart';

const familyRoles = {
  'admin': 'Administrateur',
  'membre': 'Peut modifier',
  'enfant': 'Enfant (plafonné)',
  'lecteur': 'Voir seulement',
};

class FamilyExpense {
  final String id, label, by;
  final int cents;
  final DateTime date;
  const FamilyExpense(this.id, this.label, this.cents, this.by, this.date);

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'cents': cents,
        'by': by,
        'date': date.toIso8601String(),
      };

  factory FamilyExpense.fromJson(Map<String, dynamic> j) => FamilyExpense(
      j['id'] as String,
      j['label'] as String,
      (j['cents'] as num).toInt(),
      j['by'] as String,
      DateTime.parse(j['date'] as String));
}

class FamilyData {
  String name;
  int budgetCents;
  List<FamilyExpense> expenses;
  Map<String, int> caps;
  /// Secrets des invitations en cours, lisibles seulement dans le groupe.
  List<String> secrets;
  FamilyData(this.name,
      {this.budgetCents = 0,
      List<FamilyExpense>? expenses,
      Map<String, int>? caps,
      List<String>? secrets})
      : expenses = expenses ?? [],
        caps = caps ?? {},
        secrets = secrets ?? [];

  Map<String, dynamic> toJson() => {
        'name': name,
        'budgetCents': budgetCents,
        'expenses': [for (final e in expenses) e.toJson()],
        'caps': caps,
        'secrets': secrets,
      };

  factory FamilyData.fromJson(Map<String, dynamic> j) => FamilyData(
        j['name'] as String,
        budgetCents: (j['budgetCents'] as num?)?.toInt() ?? 0,
        expenses: [
          for (final e in j['expenses'] as List? ?? const [])
            FamilyExpense.fromJson((e as Map).cast<String, dynamic>())
        ],
        caps: {
          for (final e in (j['caps'] as Map? ?? const {}).entries)
            e.key as String: (e.value as num).toInt()
        },
        secrets: (j['secrets'] as List? ?? const []).cast<String>().toList(),
      );

  int spentIn(DateTime month, {String? by}) => expenses
      .where((e) =>
          e.date.year == month.year &&
          e.date.month == month.month &&
          (by == null || e.by == by))
      .fold(0, (sum, e) => sum + e.cents);

  /// Partage égal entre les adultes, pour le mois : positif = on lui doit.
  Map<String, int> balances(DateTime month, List<String> adults) {
    if (adults.isEmpty) return const {};
    final paid = {for (final a in adults) a: spentIn(month, by: a)};
    final total = paid.values.fold(0, (a, b) => a + b);
    var rest = total % adults.length;
    return {
      for (final a in adults)
        a: paid[a]! - total ~/ adults.length - (rest-- > 0 ? 1 : 0)
    };
  }
}

class FamilyMember {
  final String userId, role, pub, email;
  final bool ready;
  final String? proof;
  const FamilyMember(this.userId, this.role, this.pub, this.email, this.ready,
      [this.proof]);
}

class FamilyGroup {
  final String id, role, me;
  final int version;

  /// `null` tant que l'administrateur n'a pas donné la clé.
  final FamilyData? data;
  final SecretKey? key;
  final List<FamilyMember> members;
  const FamilyGroup(this.id, this.role, this.me, this.version, this.data,
      this.key, this.members);

  bool get isAdmin => role == 'admin';
  bool get canWrite => data != null && role != 'lecteur';
}

class FamilyService {
  FamilyService(this.cloud, {http.Client? client})
      : _http = client ?? http.Client();

  final KalixCloudService cloud;
  final http.Client _http;
  static final _x = X25519();

  CloudSession get _session =>
      cloud.session ??
      (throw const CloudException('NOT_LOGGED_IN', 'Non connecté.'));

  static const _messages = {
    'invitation_invalide': 'Code inconnu, déjà utilisé ou expiré.',
    'deja_membre': 'Tu fais déjà partie de ce groupe.',
    'groupe_complet': 'Ce groupe est complet.',
    'trop_de_groupes': 'Nombre de groupes atteint.',
    'interdit': 'Ton rôle ne le permet pas.',
    'introuvable': 'Tu ne fais plus partie de ce groupe.',
  };

  Future<Map<String, dynamic>> _call(String method, String path,
      [Map<String, dynamic>? body]) async {
    final request =
        http.Request(method, Uri.parse('${cloud.baseUrl}/api/family$path'))
          ..headers['authorization'] = 'Bearer ${_session.token}'
          ..headers['content-type'] = 'application/json';
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Response.fromStream(
        await _http.send(request).timeout(const Duration(seconds: 20)));
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const CloudException(
          'UNAVAILABLE', 'Le partage famille n’est pas disponible.');
    }
    if (response.statusCode < 300) return json;
    final code = json['error'] as String? ?? 'erreur';
    if (code == 'conflit') throw CloudConflict(0);
    throw CloudException(code, _messages[code] ?? 'Action impossible ($code).');
  }

  static Future<SecretKey> _wrapKey(SimpleKeyPair pair, List<int> pub) async {
    final shared = await _x.sharedSecretKey(
        keyPair: pair,
        remotePublicKey: SimplePublicKey(pub, type: KeyPairType.x25519));
    return Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: shared,
        nonce: const <int>[],
        info: utf8.encode('kalix-famille'));
  }

  /// Clé du groupe, lisible seulement par le détenteur de la clé privée.
  static Future<String> wrap(SecretKey group, String recipientPub) async {
    final once = await _x.newKeyPair();
    final sealed = await KalixCloudService.seal(
        await _wrapKey(once, base64.decode(recipientPub)),
        await group.extractBytes());
    return base64.encode([
      ...(await once.extractPublicKey()).bytes,
      ...base64.decode(sealed),
    ]);
  }

  static Future<SecretKey> unwrap(String wrapped, SimpleKeyPair mine) async {
    final bytes = base64.decode(wrapped);
    final key = await _wrapKey(mine, bytes.sublist(0, 32));
    return SecretKey(await KalixCloudService.open(
        key, base64.encode(bytes.sublist(32))));
  }

  /// Empreinte à comparer de vive voix avant de donner la clé.
  static String fingerprint(String pub) {
    final hex = hash.sha256
        .convert(base64.decode(pub))
        .toString()
        .substring(0, 8)
        .toUpperCase();
    return '${hex.substring(0, 4)} ${hex.substring(4)}';
  }

  Future<(String, String)> _newIdentity() async {
    final pair = await _x.newKeyPair();
    return (
      base64.encode((await pair.extractPublicKey()).bytes),
      await KalixCloudService.seal(
          _session.dataKey, await pair.extractPrivateKeyBytes()),
    );
  }

  Future<String> _seal(SecretKey key, FamilyData data) =>
      KalixCloudService.seal(key, utf8.encode(jsonEncode(data.toJson())));

  Future<List<FamilyGroup>> load() async {
    final json = await _call('GET', '');
    final me = json['me'] as String;
    final groups = <FamilyGroup>[];
    for (final raw in json['groups'] as List) {
      final g = raw as Map<String, dynamic>;
      SecretKey? key;
      FamilyData? data;
      if (g['wrapped'] != null) {
        final seed = await KalixCloudService.open(
            _session.dataKey, g['priv'] as String);
        key = await unwrap(
            g['wrapped'] as String, await _x.newKeyPairFromSeed(seed));
        data = FamilyData.fromJson(jsonDecode(utf8.decode(
                await KalixCloudService.open(key, g['blob'] as String)))
            as Map<String, dynamic>);
      }
      groups.add(FamilyGroup(
          g['id'] as String,
          g['role'] as String,
          me,
          g['version'] as int,
          data,
          key,
          [
            for (final m in g['members'] as List)
              FamilyMember(m['userId'] as String, m['role'] as String,
                  m['pub'] as String, m['email'] as String, m['ready'] as bool,
                  m['proof'] as String?)
          ]));
    }
    return groups;
  }

  Future<FamilyGroup> _group(String id) async =>
      (await load()).firstWhere((g) => g.id == id,
          orElse: () => throw const CloudException(
              'introuvable', 'Tu ne fais plus partie de ce groupe.'));

  Future<String> create(String name) async {
    final (pub, priv) = await _newIdentity();
    final key = SecretKey(KalixCloudService.randomBytes(32));
    final json = await _call('POST', '', {
      'pub': pub,
      'priv': priv,
      'wrapped': await wrap(key, pub),
      'blob': await _seal(key, FamilyData(name)),
    });
    return json['id'] as String;
  }

  static String _proof(String secret, String pub) => base64.encode(hash
      .Hmac(hash.sha256, utf8.encode(secret))
      .convert(base64.decode(pub))
      .bytes);

  /// Code « jeton.secret » : seul le jeton est connu du serveur.
  Future<String> invite(String groupId, String role) async {
    final secret = base64Url
        .encode(KalixCloudService.randomBytes(12))
        .replaceAll('=', '');
    await update(groupId, (d) {
      d.secrets.add(secret);
      if (d.secrets.length > 20) d.secrets.removeAt(0);
    });
    final json = await _call('POST', '/$groupId/invites', {'role': role});
    return '${json['token']}.$secret';
  }

  Future<void> join(String code) async {
    final parts = code.trim().split('.');
    final (pub, priv) = await _newIdentity();
    await _call('POST', '/join', {
      'token': parts.first,
      'pub': pub,
      'priv': priv,
      if (parts.length > 1) 'proof': _proof(parts[1], pub),
    });
  }

  /// L'app de l'administrateur donne la clé d'elle-même à qui présente une
  /// preuve valable. Renvoie vrai si quelqu'un a été accepté.
  Future<bool> autoAccept(List<FamilyGroup> groups) async {
    var accepted = false;
    for (final group in groups.where((g) => g.isAdmin && g.data != null)) {
      for (final m in group.members.where((m) => !m.ready && m.proof != null)) {
        if (group.data!.secrets.any((s) => _proof(s, m.pub) == m.proof)) {
          await accept(group, m);
          accepted = true;
        }
      }
    }
    return accepted;
  }

  /// Liste à jour, les nouveaux arrivants déjà acceptés.
  Future<List<FamilyGroup>> sync() async {
    final groups = await load();
    return await autoAccept(groups) ? load() : groups;
  }

  Future<void> accept(FamilyGroup group, FamilyMember member) async =>
      _call('PUT', '/${group.id}/members/${member.userId}',
          {'wrapped': await wrap(group.key!, member.pub)});

  /// Applique [change] sur la dernière version ; rejoue une fois en cas de
  /// modification simultanée.
  Future<void> update(String groupId, void Function(FamilyData) change) async {
    for (var attempt = 0;; attempt++) {
      final group = await _group(groupId);
      if (!group.canWrite) {
        throw const CloudException('interdit', 'Ton rôle ne le permet pas.');
      }
      change(group.data!);
      try {
        await _call('PUT', '/$groupId/data', {
          'version': group.version,
          'blob': await _seal(group.key!, group.data!),
        });
        return;
      } on CloudConflict {
        if (attempt > 0) rethrow;
      }
    }
  }

  Future<void> addExpense(
      String groupId, String label, int cents, DateTime date) async {
    final group = await _group(groupId);
    final cap = group.data?.caps[group.me];
    if (group.role == 'enfant' &&
        cap != null &&
        group.data!.spentIn(date, by: group.me) + cents > cap) {
      throw const CloudException('CAP', 'Ce montant dépasse ton plafond du mois.');
    }
    final id = 'f_${DateTime.now().microsecondsSinceEpoch}_${group.me}';
    await update(
        groupId,
        (d) => d.expenses
            .add(FamilyExpense(id, label, cents, group.me, date)));
  }

  Future<void> remove(String groupId, String userId) async {
    final group = await _group(groupId);
    final key = SecretKey(KalixCloudService.randomBytes(32));
    await _call('POST', '/$groupId/rotate', {
      'remove': userId,
      'version': group.version,
      'blob': await _seal(key, group.data!),
      'keys': {
        for (final m in group.members)
          if (m.userId != userId && m.ready) m.userId: await wrap(key, m.pub)
      },
    });
  }

  Future<void> leave(String groupId) async =>
      _call('POST', '/$groupId/leave', const {});

  Future<void> dissolve(String groupId) async => _call('DELETE', '/$groupId');
}
