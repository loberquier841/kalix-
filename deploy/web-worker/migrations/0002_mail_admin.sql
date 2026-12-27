-- Vérification d'e-mail, rôle créateur, drapeau premium et avis anonymes.
ALTER TABLE users ADD COLUMN verified INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'user';
ALTER TABLE users ADD COLUMN premium INTEGER NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS codes (
  user_id TEXT PRIMARY KEY, code_hash TEXT NOT NULL, expires_at INTEGER NOT NULL, tries INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS mail_log (k TEXT NOT NULL, at INTEGER NOT NULL);
-- Avis : aucun identifiant de compte, seulement le texte et son étiquette.
CREATE TABLE IF NOT EXISTS feedback (tag TEXT NOT NULL, text TEXT NOT NULL, created_at INTEGER NOT NULL);
