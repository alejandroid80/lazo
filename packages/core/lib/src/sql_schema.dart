const String createMediaTable = '''
CREATE TABLE IF NOT EXISTS media (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  sha256 TEXT NOT NULL UNIQUE,
  original_name TEXT NOT NULL,
  relative_path TEXT NOT NULL,
  mime TEXT NOT NULL,
  size INTEGER NOT NULL,
  width INTEGER,
  height INTEGER,
  duration_ms INTEGER,
  taken_at INTEGER NOT NULL,
  imported_at INTEGER NOT NULL,
  favorite INTEGER NOT NULL DEFAULT 0
)''';

const String createAlbumsTable = '''
CREATE TABLE IF NOT EXISTS albums (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  cover_media_id INTEGER REFERENCES media(id)
)''';

const String createAlbumMediaTable = '''
CREATE TABLE IF NOT EXISTS album_media (
  album_id INTEGER NOT NULL REFERENCES albums(id) ON DELETE CASCADE,
  media_id INTEGER NOT NULL REFERENCES media(id) ON DELETE CASCADE,
  added_at INTEGER NOT NULL,
  PRIMARY KEY (album_id, media_id)
)''';

const String createUploadsTable = '''
CREATE TABLE IF NOT EXISTS uploads (
  upload_id TEXT PRIMARY KEY,
  sha256 TEXT NOT NULL,
  expected_size INTEGER NOT NULL,
  original_name TEXT NOT NULL,
  mime TEXT NOT NULL,
  taken_at INTEGER NOT NULL,
  total_chunks INTEGER NOT NULL,
  received_chunks INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)''';

const String createPendingUploadsTable = '''
CREATE TABLE IF NOT EXISTS pending_uploads (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  sha256 TEXT NOT NULL,
  local_uri TEXT NOT NULL,
  original_name TEXT NOT NULL,
  mime TEXT NOT NULL,
  size INTEGER NOT NULL,
  taken_at INTEGER NOT NULL,
  status TEXT NOT NULL,
  upload_id TEXT,
  next_chunk INTEGER NOT NULL DEFAULT 0,
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  next_attempt_at INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  asset_id TEXT
)''';

const List<String> desktopSchema = [
  createMediaTable,
  createAlbumsTable,
  createAlbumMediaTable,
  createUploadsTable,
  'CREATE INDEX IF NOT EXISTS idx_media_taken_at ON media(taken_at)',
  'CREATE INDEX IF NOT EXISTS idx_media_favorite ON media(favorite)',
  'CREATE INDEX IF NOT EXISTS idx_album_media_media ON album_media(media_id)',
];

const String createSyncedTable = """
CREATE TABLE IF NOT EXISTS synced_media (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  local_uri TEXT NOT NULL UNIQUE,
  sha256 TEXT NOT NULL,
  original_name TEXT NOT NULL DEFAULT '',
  asset_id TEXT,
  synced_at INTEGER NOT NULL
)""";

const List<String> mobileSchema = [
  createPendingUploadsTable,
  createSyncedTable,
  'CREATE INDEX IF NOT EXISTS idx_synced_media_sha256 ON synced_media(sha256)',
];
