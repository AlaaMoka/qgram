package db

import (
	"path/filepath"
	"testing"
)

func TestSQLiteOpenAndMigrate(t *testing.T) {
	dir := t.TempDir()
	d, err := Open(dir, "")
	if err != nil {
		t.Fatalf("Open sqlite failed: %v", err)
	}
	defer func() { _ = d.Close() }()

	if d.Dialect != DialectSQLite {
		t.Fatalf("expected sqlite dialect, got %s", d.Dialect)
	}
	if _, err := d.SQL.Exec(
		`INSERT INTO users (id, name, username, x25519_pub, mlkem768_pub, mlkem1024_pub, fingerprint, safety_grid, created_at)
		 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		"u1", "Test User", "@test", "x", "k768", "k1024", "fp", "[]", 1,
	); err != nil {
		t.Fatalf("insert user failed: %v", err)
	}

	stats := d.Stats()
	if stats["users"] != int64(1) {
		t.Fatalf("expected 1 user, got %v", stats["users"])
	}
	if filepath.Base(d.Target) != "qgram.db" {
		t.Fatalf("unexpected sqlite path: %s", d.Target)
	}
}
