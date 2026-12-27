-- Partage famille. Le serveur ne voit que du chiffré : le contenu (blob), la clé du groupe
-- enveloppée pour chaque membre, et la clé privée de chacun chiffrée par la clé de son compte.
CREATE TABLE IF NOT EXISTS family_groups (
  id TEXT PRIMARY KEY, version INTEGER NOT NULL, blob TEXT NOT NULL, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS family_members (
  group_id TEXT NOT NULL REFERENCES family_groups(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role TEXT NOT NULL,              -- admin, membre, enfant, lecteur
  pub TEXT NOT NULL, priv TEXT NOT NULL,
  wrapped TEXT,                    -- NULL tant que l'admin n'a pas donné la clé
  proof TEXT,                      -- preuve que la clé publique vient bien du porteur du code
  joined_at INTEGER NOT NULL,
  PRIMARY KEY (group_id, user_id)
);
CREATE TABLE IF NOT EXISTS family_invites (
  token_hash TEXT PRIMARY KEY,
  group_id TEXT NOT NULL REFERENCES family_groups(id) ON DELETE CASCADE,
  role TEXT NOT NULL, expires_at INTEGER NOT NULL
);
