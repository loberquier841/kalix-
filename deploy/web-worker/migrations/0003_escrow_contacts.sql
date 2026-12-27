-- Réinitialisation par e-mail (clé séquestrée, sur demande) et adresses séparées des données.
CREATE TABLE IF NOT EXISTS escrow (user_id TEXT PRIMARY KEY, blob TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS contacts (user_id TEXT PRIMARY KEY, email_enc TEXT NOT NULL);
