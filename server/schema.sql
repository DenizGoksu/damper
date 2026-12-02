-- Bildirimler. Metin, telefonda ve sunucuda kişisel bilgilerden temizlenmiş halidir.
CREATE TABLE IF NOT EXISTS reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  created_at INTEGER NOT NULL,
  kind TEXT NOT NULL,            -- missed_spam | wrongly_blocked
  text TEXT NOT NULL,
  install_hash TEXT NOT NULL,    -- cihazın rastgele kimliğinin özeti (kim olduğunu bilmeyiz)
  ip_hash TEXT NOT NULL,         -- sadece hız sınırı için, günlük değişen tuzla
  platform TEXT,
  is_spam INTEGER,               -- yapay zekâ kararı
  confidence TEXT,
  ai_json TEXT,
  candidates_found INTEGER NOT NULL DEFAULT 0,  -- bu bildirimden kaç geçerli aday kelime çıktı
  digested INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS reports_install ON reports(install_hash, created_at);
CREATE INDEX IF NOT EXISTS reports_ip ON reports(ip_hash, created_at);

-- Yapay zekânın önerdiği yeni kelimeler.
CREATE TABLE IF NOT EXISTS candidates (
  norm TEXT PRIMARY KEY,         -- normalleştirilmiş hali (tekrarları birleştirmek için)
  text TEXT NOT NULL,
  type TEXT NOT NULL,            -- brand | phrase | domain
  category TEXT NOT NULL DEFAULT 'bahis',  -- bahis | dolandiricilik | kredi | yatirim | is
  first_seen INTEGER NOT NULL,
  example_report_id INTEGER,
  status TEXT NOT NULL DEFAULT 'pending'   -- pending | proposed
);

-- Bir kelimeyi kaç farklı kişi bildirdi (tek kişi listeyi değiştiremez).
CREATE TABLE IF NOT EXISTS candidate_reporters (
  norm TEXT NOT NULL,
  install_hash TEXT NOT NULL,
  ip_hash TEXT NOT NULL,         -- aynı ağdan sahte cihazlarla şişirmeyi zorlaştırmak için
  PRIMARY KEY (norm, install_hash)
);
