-- QGram Embedded SQLite Schema (WAL mode, zero external deps, automatic on startup)

CREATE TABLE IF NOT EXISTS users (
    id              TEXT PRIMARY KEY,
    name            TEXT NOT NULL,
    username        TEXT UNIQUE NOT NULL,
    phone           TEXT DEFAULT '',
    bio             TEXT DEFAULT '',
    avatar_color    TEXT DEFAULT '#6366F1',
    initials        TEXT DEFAULT '?',
    online          INTEGER DEFAULT 0,
    last_seen       INTEGER DEFAULT 0,
    verified        INTEGER DEFAULT 0,
    premium         INTEGER DEFAULT 0,
    is_bot          INTEGER DEFAULT 0,
    x25519_pub      TEXT NOT NULL,
    mlkem768_pub    TEXT NOT NULL,
    mlkem1024_pub   TEXT NOT NULL,
    fingerprint     TEXT NOT NULL,
    safety_grid     TEXT NOT NULL,
    created_at      INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS chats (
    id              TEXT PRIMARY KEY,
    title           TEXT NOT NULL,
    subtitle        TEXT DEFAULT '',
    kind            TEXT NOT NULL,
    avatar_color    TEXT DEFAULT '#6366F1',
    initials        TEXT DEFAULT '?',
    peer_user_id    TEXT DEFAULT '',
    member_count    INTEGER DEFAULT 0,
    verified        INTEGER DEFAULT 0,
    pinned          INTEGER DEFAULT 0,
    muted           INTEGER DEFAULT 0,
    unread_count    INTEGER DEFAULT 0,
    online          INTEGER DEFAULT 0,
    draft           TEXT DEFAULT '',
    crypto_tier     TEXT NOT NULL DEFAULT 'cloud',
    burn_seconds    INTEGER DEFAULT 0,
    pinned_msg_id   TEXT DEFAULT '',
    pinned_preview  TEXT DEFAULT '',
    folders_json    TEXT NOT NULL DEFAULT '["all"]',
    last_message    TEXT DEFAULT '',
    last_time       INTEGER DEFAULT 0,
    last_outgoing   INTEGER DEFAULT 0,
    last_status     TEXT DEFAULT 'read',
    bio             TEXT DEFAULT '',
    username        TEXT DEFAULT ''
);

CREATE TABLE IF NOT EXISTS messages (
    id              TEXT PRIMARY KEY,
    chat_id         TEXT NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    sender_id       TEXT NOT NULL,
    sender_name     TEXT NOT NULL,
    text            TEXT NOT NULL,
    type            TEXT NOT NULL DEFAULT 'text',
    timestamp       INTEGER NOT NULL,
    status          TEXT NOT NULL DEFAULT 'sent',
    reply_to_id     TEXT DEFAULT '',
    reply_preview   TEXT DEFAULT '',
    reply_sender    TEXT DEFAULT '',
    forward_from    TEXT DEFAULT '',
    edited          INTEGER DEFAULT 0,
    pinned          INTEGER DEFAULT 0,
    silent          INTEGER DEFAULT 0,
    burn_seconds    INTEGER DEFAULT 0,
    burned          INTEGER DEFAULT 0,
    duration_sec    INTEGER DEFAULT 0,
    waveform_json   TEXT DEFAULT '[]',
    reactions_json  TEXT DEFAULT '[]',
    crypto_tier     TEXT NOT NULL DEFAULT 'cloud',
    envelope_json   TEXT DEFAULT ''
);

CREATE INDEX IF NOT EXISTS idx_messages_chat_ts ON messages(chat_id, timestamp);

CREATE TABLE IF NOT EXISTS updates_log (
    pts             INTEGER PRIMARY KEY AUTOINCREMENT,
    seq             INTEGER NOT NULL,
    type            TEXT NOT NULL,
    chat_id         TEXT DEFAULT '',
    payload_json    TEXT NOT NULL,
    timestamp       INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS stories (
    id              TEXT PRIMARY KEY,
    user_id         TEXT NOT NULL,
    user_name       TEXT NOT NULL,
    initials        TEXT NOT NULL,
    color           TEXT NOT NULL,
    caption         TEXT NOT NULL,
    viewed          INTEGER DEFAULT 0,
    created_at      INTEGER NOT NULL,
    gradient_a      TEXT NOT NULL,
    gradient_b      TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS media_blobs (
    sha256          TEXT PRIMARY KEY,
    storage_key     TEXT NOT NULL,
    file_name       TEXT NOT NULL,
    mime_type       TEXT NOT NULL,
    size_bytes      INTEGER NOT NULL,
    created_at      INTEGER NOT NULL
);
