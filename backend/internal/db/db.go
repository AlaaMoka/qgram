package db

import (
	"database/sql"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"strings"

	_ "github.com/lib/pq"
	_ "modernc.org/sqlite"
)

// Dialect describes which SQL database engine is currently active.
type Dialect string

const (
	DialectSQLite   Dialect = "sqlite"
	DialectPostgres Dialect = "postgres"
)

// Database wraps a real *sql.DB connected to either PostgreSQL (via DATABASE_URL)
// or zero-setup embedded SQLite (data/qgram.db in WAL mode).
type Database struct {
	SQL     *sql.DB
	Dialect Dialect
	Target  string
}

// Open connects to PostgreSQL when databaseURL starts with postgres:// or postgresql://,
// otherwise opens an embedded pure-Go SQLite database file with WAL journaling enabled.
func Open(dataDir, databaseURL string) (*Database, error) {
	if err := os.MkdirAll(dataDir, 0o750); err != nil {
		return nil, err
	}

	var d *Database
	var err error
	if strings.HasPrefix(databaseURL, "postgres://") || strings.HasPrefix(databaseURL, "postgresql://") {
		d, err = openPostgres(databaseURL)
	} else {
		dbPath := filepath.Join(dataDir, "qgram.db")
		d, err = openSQLite(dbPath)
	}
	if err != nil {
		return nil, err
	}

	if err := d.Migrate(); err != nil {
		_ = d.SQL.Close()
		return nil, fmt.Errorf("database migrate (%s): %w", d.Dialect, err)
	}
	log.Printf("🗄️  Database connected: %s (%s)", d.Dialect, d.Target)
	return d, nil
}

func openPostgres(dsn string) (*Database, error) {
	sqlDB, err := sql.Open("postgres", dsn)
	if err != nil {
		return nil, err
	}
	sqlDB.SetMaxOpenConns(20)
	sqlDB.SetMaxIdleConns(5)
	if err := sqlDB.Ping(); err != nil {
		_ = sqlDB.Close()
		return nil, fmt.Errorf("postgres ping failed: %w", err)
	}
	return &Database{SQL: sqlDB, Dialect: DialectPostgres, Target: "postgresql"}, nil
}

func openSQLite(path string) (*Database, error) {
	dsn := fmt.Sprintf("file:%s?_pragma=journal_mode(WAL)&_pragma=foreign_keys(1)&_pragma=busy_timeout(5000)", path)
	sqlDB, err := sql.Open("sqlite", dsn)
	if err != nil {
		return nil, err
	}
	sqlDB.SetMaxOpenConns(1) // SQLite single-writer safety
	if err := sqlDB.Ping(); err != nil {
		_ = sqlDB.Close()
		return nil, fmt.Errorf("sqlite ping failed: %w", err)
	}
	return &Database{SQL: sqlDB, Dialect: DialectSQLite, Target: path}, nil
}

// Migrate applies the embedded idempotent DDL schema for the active dialect.
func (d *Database) Migrate() error {
	var schema string
	if d.Dialect == DialectPostgres {
		schema = postgresDDL
	} else {
		schema = sqliteDDL
	}
	_, err := d.SQL.Exec(schema)
	return err
}

// Stats returns row counts across the primary tables for health/diagnostics endpoints.
func (d *Database) Stats() map[string]interface{} {
	counts := map[string]interface{}{
		"dialect": d.Dialect,
		"target":  d.Target,
	}
	for _, tbl := range []string{"users", "chats", "messages", "updates_log", "stories", "media_blobs"} {
		var n int64
		if err := d.SQL.QueryRow("SELECT COUNT(*) FROM " + tbl).Scan(&n); err == nil {
			counts[tbl] = n
		}
	}
	return counts
}

// Close shuts down the underlying SQL connection pool.
func (d *Database) Close() error {
	if d == nil || d.SQL == nil {
		return nil
	}
	return d.SQL.Close()
}

const sqliteDDL = `
CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, username TEXT UNIQUE NOT NULL,
    phone TEXT DEFAULT '', bio TEXT DEFAULT '', avatar_color TEXT DEFAULT '#6366F1',
    initials TEXT DEFAULT '?', online INTEGER DEFAULT 0, last_seen INTEGER DEFAULT 0,
    verified INTEGER DEFAULT 0, premium INTEGER DEFAULT 0, is_bot INTEGER DEFAULT 0,
    x25519_pub TEXT NOT NULL, mlkem768_pub TEXT NOT NULL, mlkem1024_pub TEXT NOT NULL,
    fingerprint TEXT NOT NULL, safety_grid TEXT NOT NULL, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS chats (
    id TEXT PRIMARY KEY, title TEXT NOT NULL, subtitle TEXT DEFAULT '', kind TEXT NOT NULL,
    avatar_color TEXT DEFAULT '#6366F1', initials TEXT DEFAULT '?', peer_user_id TEXT DEFAULT '',
    member_count INTEGER DEFAULT 0, verified INTEGER DEFAULT 0, pinned INTEGER DEFAULT 0,
    muted INTEGER DEFAULT 0, unread_count INTEGER DEFAULT 0, online INTEGER DEFAULT 0,
    draft TEXT DEFAULT '', crypto_tier TEXT NOT NULL DEFAULT 'cloud', burn_seconds INTEGER DEFAULT 0,
    pinned_msg_id TEXT DEFAULT '', pinned_preview TEXT DEFAULT '', folders_json TEXT NOT NULL DEFAULT '["all"]',
    last_message TEXT DEFAULT '', last_time INTEGER DEFAULT 0, last_outgoing INTEGER DEFAULT 0,
    last_status TEXT DEFAULT 'read', bio TEXT DEFAULT '', username TEXT DEFAULT ''
);
CREATE TABLE IF NOT EXISTS messages (
    id TEXT PRIMARY KEY, chat_id TEXT NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    sender_id TEXT NOT NULL, sender_name TEXT NOT NULL, text TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'text', timestamp INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'sent',
    reply_to_id TEXT DEFAULT '', reply_preview TEXT DEFAULT '', reply_sender TEXT DEFAULT '',
    forward_from TEXT DEFAULT '', edited INTEGER DEFAULT 0, pinned INTEGER DEFAULT 0,
    silent INTEGER DEFAULT 0, burn_seconds INTEGER DEFAULT 0, burned INTEGER DEFAULT 0,
    duration_sec INTEGER DEFAULT 0, waveform_json TEXT DEFAULT '[]', reactions_json TEXT DEFAULT '[]',
    crypto_tier TEXT NOT NULL DEFAULT 'cloud', envelope_json TEXT DEFAULT ''
);
CREATE INDEX IF NOT EXISTS idx_messages_chat_ts ON messages(chat_id, timestamp);
CREATE TABLE IF NOT EXISTS updates_log (
    pts INTEGER PRIMARY KEY AUTOINCREMENT, seq INTEGER NOT NULL, type TEXT NOT NULL,
    chat_id TEXT DEFAULT '', payload_json TEXT NOT NULL, timestamp INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS stories (
    id TEXT PRIMARY KEY, user_id TEXT NOT NULL, user_name TEXT NOT NULL,
    initials TEXT NOT NULL, color TEXT NOT NULL, caption TEXT NOT NULL,
    viewed INTEGER DEFAULT 0, created_at INTEGER NOT NULL, gradient_a TEXT NOT NULL, gradient_b TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS media_blobs (
    sha256 TEXT PRIMARY KEY, storage_key TEXT NOT NULL, file_name TEXT NOT NULL,
    mime_type TEXT NOT NULL, size_bytes INTEGER NOT NULL, created_at INTEGER NOT NULL
);
`

const postgresDDL = `
CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, username TEXT UNIQUE NOT NULL,
    phone TEXT DEFAULT '', bio TEXT DEFAULT '', avatar_color TEXT DEFAULT '#6366F1',
    initials TEXT DEFAULT '?', online BOOLEAN DEFAULT FALSE, last_seen BIGINT DEFAULT 0,
    verified BOOLEAN DEFAULT FALSE, premium BOOLEAN DEFAULT FALSE, is_bot BOOLEAN DEFAULT FALSE,
    x25519_pub TEXT NOT NULL, mlkem768_pub TEXT NOT NULL, mlkem1024_pub TEXT NOT NULL,
    fingerprint TEXT NOT NULL, safety_grid TEXT NOT NULL, created_at BIGINT NOT NULL
);
CREATE TABLE IF NOT EXISTS chats (
    id TEXT PRIMARY KEY, title TEXT NOT NULL, subtitle TEXT DEFAULT '', kind TEXT NOT NULL,
    avatar_color TEXT DEFAULT '#6366F1', initials TEXT DEFAULT '?', peer_user_id TEXT DEFAULT '',
    member_count INTEGER DEFAULT 0, verified BOOLEAN DEFAULT FALSE, pinned BOOLEAN DEFAULT FALSE,
    muted BOOLEAN DEFAULT FALSE, unread_count INTEGER DEFAULT 0, online BOOLEAN DEFAULT FALSE,
    draft TEXT DEFAULT '', crypto_tier TEXT NOT NULL DEFAULT 'cloud', burn_seconds INTEGER DEFAULT 0,
    pinned_msg_id TEXT DEFAULT '', pinned_preview TEXT DEFAULT '', folders_json TEXT NOT NULL DEFAULT '["all"]',
    last_message TEXT DEFAULT '', last_time BIGINT DEFAULT 0, last_outgoing BOOLEAN DEFAULT FALSE,
    last_status TEXT DEFAULT 'read', bio TEXT DEFAULT '', username TEXT DEFAULT ''
);
CREATE TABLE IF NOT EXISTS messages (
    id TEXT PRIMARY KEY, chat_id TEXT NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    sender_id TEXT NOT NULL, sender_name TEXT NOT NULL, text TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'text', timestamp BIGINT NOT NULL, status TEXT NOT NULL DEFAULT 'sent',
    reply_to_id TEXT DEFAULT '', reply_preview TEXT DEFAULT '', reply_sender TEXT DEFAULT '',
    forward_from TEXT DEFAULT '', edited BOOLEAN DEFAULT FALSE, pinned BOOLEAN DEFAULT FALSE,
    silent BOOLEAN DEFAULT FALSE, burn_seconds INTEGER DEFAULT 0, burned BOOLEAN DEFAULT FALSE,
    duration_sec INTEGER DEFAULT 0, waveform_json TEXT DEFAULT '[]', reactions_json TEXT DEFAULT '[]',
    crypto_tier TEXT NOT NULL DEFAULT 'cloud', envelope_json TEXT DEFAULT ''
);
CREATE INDEX IF NOT EXISTS idx_messages_chat_ts ON messages(chat_id, timestamp);
CREATE TABLE IF NOT EXISTS updates_log (
    pts BIGSERIAL PRIMARY KEY, seq BIGINT NOT NULL, type TEXT NOT NULL,
    chat_id TEXT DEFAULT '', payload_json TEXT NOT NULL, timestamp BIGINT NOT NULL
);
CREATE TABLE IF NOT EXISTS stories (
    id TEXT PRIMARY KEY, user_id TEXT NOT NULL, user_name TEXT NOT NULL,
    initials TEXT NOT NULL, color TEXT NOT NULL, caption TEXT NOT NULL,
    viewed BOOLEAN DEFAULT FALSE, created_at BIGINT NOT NULL, gradient_a TEXT NOT NULL, gradient_b TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS media_blobs (
    sha256 TEXT PRIMARY KEY, storage_key TEXT NOT NULL, file_name TEXT NOT NULL,
    mime_type TEXT NOT NULL, size_bytes BIGINT NOT NULL, created_at BIGINT NOT NULL
);
`
