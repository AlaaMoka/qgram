package media

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"os"
	"path/filepath"
	"sync"
	"time"
)

// UploadSession tracks a chunked, resumable file upload with SHA-256 deduplication.
type UploadSession struct {
	ID             string `json:"id"`
	FileName       string `json:"file_name"`
	MimeType       string `json:"mime_type"`
	TotalSize      int64  `json:"total_size"`
	TotalParts     int    `json:"total_parts"`
	ReceivedParts  map[int]bool `json:"received_parts"`
	ExpectedSHA256 string `json:"expected_sha256,omitempty"`
	Completed      bool   `json:"completed"`
	Deduplicated   bool   `json:"deduplicated"`
	StorageKey     string `json:"storage_key"`
	CreatedAt      int64  `json:"created_at"`
}

// Manager handles chunked uploads and content-addressed SHA-256 deduplication on disk.
type Manager struct {
	mu       sync.Mutex
	rootDir  string
	sessions map[string]*UploadSession
	byHash   map[string]string // sha256 -> storageKey
}

// NewManager initializes a media upload manager backed by rootDir.
func NewManager(rootDir string) (*Manager, error) {
	if err := os.MkdirAll(filepath.Join(rootDir, "blobs"), 0o750); err != nil {
		return nil, err
	}
	if err := os.MkdirAll(filepath.Join(rootDir, "parts"), 0o750); err != nil {
		return nil, err
	}
	return &Manager{
		rootDir:  rootDir,
		sessions: make(map[string]*UploadSession),
		byHash:   make(map[string]string),
	}, nil
}

// InitUpload creates a new upload session or immediately deduplicates if SHA-256 already exists.
func (m *Manager) InitUpload(id, fileName, mimeType string, totalSize int64, totalParts int, expectedHash string) *UploadSession {
	m.mu.Lock()
	defer m.mu.Unlock()
	if expectedHash != "" {
		if existing, ok := m.byHash[expectedHash]; ok {
			sess := &UploadSession{
				ID:             id,
				FileName:       fileName,
				MimeType:       mimeType,
				TotalSize:      totalSize,
				TotalParts:     totalParts,
				ReceivedParts:  map[int]bool{},
				ExpectedSHA256: expectedHash,
				Completed:      true,
				Deduplicated:   true,
				StorageKey:     existing,
				CreatedAt:      time.Now().Unix(),
			}
			m.sessions[id] = sess
			return sess
		}
	}
	if totalParts <= 0 {
		totalParts = 1
	}
	sess := &UploadSession{
		ID:             id,
		FileName:       fileName,
		MimeType:       mimeType,
		TotalSize:      totalSize,
		TotalParts:     totalParts,
		ReceivedParts:  make(map[int]bool),
		ExpectedSHA256: expectedHash,
		CreatedAt:      time.Now().Unix(),
	}
	m.sessions[id] = sess
	return sess
}

// SavePart writes a single chunk and merges the blob automatically when all parts arrive.
func (m *Manager) SavePart(id string, partIndex int, data []byte) (*UploadSession, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	sess, ok := m.sessions[id]
	if !ok {
		return nil, errors.New("upload session not found")
	}
	if sess.Completed {
		return sess, nil
	}
	partPath := filepath.Join(m.rootDir, "parts", id+"_"+string(rune('0'+partIndex%10))+"_"+hex.EncodeToString([]byte{byte(partIndex >> 8), byte(partIndex & 0xFF)}))
	if err := os.WriteFile(partPath, data, 0o600); err != nil {
		return nil, err
	}
	sess.ReceivedParts[partIndex] = true

	if len(sess.ReceivedParts) >= sess.TotalParts {
		h := sha256.New()
		var assembled []byte
		for i := 0; i < sess.TotalParts; i++ {
			p := filepath.Join(m.rootDir, "parts", id+"_"+string(rune('0'+i%10))+"_"+hex.EncodeToString([]byte{byte(i >> 8), byte(i & 0xFF)}))
			b, err := os.ReadFile(p)
			if err != nil {
				return nil, err
			}
			h.Write(b)
			assembled = append(assembled, b...)
			_ = os.Remove(p)
		}
		digest := hex.EncodeToString(h.Sum(nil))
		blobKey := digest + filepath.Ext(filepath.Base(sess.FileName))
		if _, exists := m.byHash[digest]; exists {
			sess.Deduplicated = true
			sess.StorageKey = m.byHash[digest]
		} else {
			if err := os.WriteFile(filepath.Join(m.rootDir, "blobs", blobKey), assembled, 0o600); err != nil {
				return nil, err
			}
			m.byHash[digest] = blobKey
			sess.StorageKey = blobKey
		}
		sess.ExpectedSHA256 = digest
		sess.Completed = true
	}
	return sess, nil
}
