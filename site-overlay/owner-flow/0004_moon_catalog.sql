CREATE TABLE IF NOT EXISTS catalog_items (
  id TEXT PRIMARY KEY,
  owner_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  item_type TEXT NOT NULL,
  version TEXT NOT NULL DEFAULT '',
  minecraft_version TEXT NOT NULL DEFAULT '',
  source_launcher TEXT NOT NULL DEFAULT '',
  tags_json TEXT NOT NULL DEFAULT '[]',
  file_name TEXT NOT NULL,
  object_key TEXT NOT NULL,
  file_size INTEGER NOT NULL,
  sha256 TEXT NOT NULL,
  download_count INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'pending',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_catalog_items_status_date
  ON catalog_items(status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_catalog_items_owner
  ON catalog_items(owner_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_catalog_items_type
  ON catalog_items(item_type, status, created_at DESC);

CREATE TABLE IF NOT EXISTS catalog_reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  item_id TEXT NOT NULL REFERENCES catalog_items(id) ON DELETE CASCADE,
  reporter_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
  reason TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_catalog_reports_item
  ON catalog_reports(item_id, created_at DESC);
