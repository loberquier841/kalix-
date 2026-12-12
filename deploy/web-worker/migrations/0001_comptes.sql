-- KALIX Web — comptes. Le serveur ne stocke JAMAIS le mot de passe ni les données en clair :
-- seulement un vérificateur dérivé, des clés enveloppées (chiffrées côté client) et un blob chiffré opaque.
CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  kdf_salt TEXT NOT NULL,          -- sel public pour la dérivation côté client
  kdf_iter INTEGER NOT NULL,
  auth_salt TEXT NOT NULL,         -- sel serveur du vérificateur
  auth_hash TEXT NOT NULL,         -- PBKDF2(authKey, auth_salt)
  wrapped_key TEXT NOT NULL,       -- clé de données chiffrée par la clé du mot de passe
  recovery_salt TEXT NOT NULL,
  recovery_hash TEXT NOT NULL,     -- vérificateur de la clé de secours
  wrapped_key_recovery TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  label TEXT,
  created_at INTEGER NOT NULL,
  last_seen INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS vault (
  user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  version INTEGER NOT NULL,
  blob TEXT NOT NULL,              -- chiffré côté client, opaque pour le serveur
  updated_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS attempts (
  k TEXT NOT NULL, at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS attempts_k ON attempts(k, at);
