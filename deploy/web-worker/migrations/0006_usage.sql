-- Compteurs d'usage anonymes (envoi facultatif) : aucun compte, aucune adresse.
CREATE TABLE IF NOT EXISTS usage_counts (day TEXT NOT NULL, key TEXT NOT NULL, n INTEGER NOT NULL, PRIMARY KEY (day, key));
