-- QGram PostgreSQL 16 Production Schema (also mirrored by embedded SQLite driver)
-- Supports users, classical + post-quantum key bundles, dialogs, encrypted messages,
-- MTProto-style PTS/SEQ update log, stories, reactions, folders, and chunked media deduplication.

CREATE TABLE IF NOT EXISTS users (
    id              TEXT PRIMARY KEY,
    name            TEXT NOT NULL,
    username        TEXT UNIQUE NOT NULL,
    phone           TEXT DEFAULT '',
    bio             TEXT DEFAULT '',
    avatar_color    TEXT DEFAULT '#6366F1',
    initials        TEXT DEFAULT '?',
    online          BOOLEAN DEFAULT FALSE,
    last_seen       BIGINT DEFAULT 0,
    verified        BOOLEAN DEFAULT FALSE,
    premium         BOOLEAN DEFAULT FALSE,
    is_bot          BOOLEAN DEFAULT FALSE,
    x25519_pub      TEXT NOT NULL,
    mlkem768_pub    TEXT NOT NULL,
    mlkem1024_pub   TEXT NOT NULL,
    fingerprint     TEXT NOT NULL,
    safety_grid     TEXT NOT NULL, -- JSON array of 16 ints
    created_at      BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS chats (
    id              TEXT PRIMARY KEY,
    title           TEXT NOT NULL,
    subtitle        TEXT DEFAULT '',
    kind            TEXT NOT NULL, -- direct, group, channel, bot, saved
    avatar_color    TEXT DEFAULT '#6366F1',
    initials        TEXT DEFAULT '?',
    peer_user_id    TEXT DEFAULT '',
    member_count    INTEGER DEFAULT 0,
    verified        BOOLEAN DEFAULT FALSE,
    pinned          BOOLEAN DEFAULT FALSE,
    muted           BOOLEAN DEFAULT FALSE,
    unread_count    INTEGER DEFAULT 0,
    online          BOOLEAN DEFAULT FALSE,
    draft           TEXT DEFAULT '',
    crypto_tier     TEXT NOT NULL DEFAULT 'cloud', -- cloud, secret_e2ee, pq_hybrid, phantom_vault
    burn_seconds    INTEGER DEFAULT 0,
    pinned_msg_id   TEXT DEFAULT '',
    pinned_preview  TEXT DEFAULT '',
    folders_json    TEXT NOT NULL DEFAULT '["all"]',
    last_message    TEXT DEFAULT '',
    last_time       BIGINT DEFAULT 0,
    last_outgoing   BOOLEAN DEFAULT FALSE,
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
    timestamp       BIGINT NOT NULL,
    status          TEXT NOT NULL DEFAULT 'sent',
    reply_to_id     TEXT DEFAULT '',
    reply_preview   TEXT DEFAULT '',
    reply_sender    TEXT DEFAULT '',
    forward_from    TEXT DEFAULT '',
    edited          BOOLEAN DEFAULT FALSE,
    pinned          BOOLEAN DEFAULT FALSE,
    silent          BOOLEAN DEFAULT FALSE,
    burn_seconds    INTEGER DEFAULT 0,
    burned          BOOLEAN DEFAULT FALSE,
    duration_sec    INTEGER DEFAULT 0,
    waveform_json   TEXT DEFAULT '[]',
    reactions_json  TEXT DEFAULT '[]',
    crypto_tier     TEXT NOT NULL DEFAULT 'cloud',
    envelope_json   TEXT DEFAULT ''
);

CREATE INDEX IF NOT EXISTS idx_messages_chat_ts ON messages(chat_id, timestamp);

CREATE TABLE IF NOT EXISTS updates_log (
    pts             BIGSERIAL PRIMARY KEY,
    seq             BIGINT NOT NULL,
    type            TEXT NOT NULL,
    chat_id         TEXT DEFAULT '',
    payload_json    TEXT NOT NULL,
    timestamp       BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS stories (
    id              TEXT PRIMARY KEY,
    user_id         TEXT NOT NULL,
    user_name       TEXT NOT NULL,
    initials        TEXT NOT NULL,
    color           TEXT NOT NULL,
    caption         TEXT NOT NULL,
    viewed          BOOLEAN DEFAULT FALSE,
    created_at      BIGINT NOT NULL,
    gradient_a      TEXT NOT NULL,
    gradient_b      TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS media_blobs (
    sha256          TEXT PRIMARY KEY,
    storage_key     TEXT NOT NULL,
    file_name       TEXT NOT NULL,
    mime_type       TEXT NOT NULL,
    size_bytes      BIGINT NOT NULL,
    created_at      BIGINT NOT NULL
);
