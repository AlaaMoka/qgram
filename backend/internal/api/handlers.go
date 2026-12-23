package api

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	qcrypto "qgram/backend/internal/crypto"
	"qgram/backend/internal/hub"
	"qgram/backend/internal/media"
	"qgram/backend/internal/store"
	qsync "qgram/backend/internal/sync"
)

// Server wires all REST endpoints, WebSocket hub, crypto engine, sync log, and media uploads.
type Server struct {
	Store   *store.Store
	Updates *qsync.UpdateLog
	Hub     *hub.Hub
	Media   *media.Manager
}

// NewServer constructs a fully wired QGram API server.
func NewServer(st *store.Store, mm *media.Manager) *Server {
	s := &Server{
		Store:   st,
		Updates: qsync.NewUpdateLog(3000),
		Media:   mm,
	}
	s.Hub = hub.NewHub(s.handleWSInbound)
	return s
}

func (s *Server) handleWSInbound(userID string, ev hub.IncomingEvent) {
	switch ev.Type {
	case "typing", "recording", "call_signal":
		upd := s.Updates.Append(ev.Type, ev.ChatID, map[string]interface{}{
			"user_id": userID,
			"target":  ev.Target,
			"data":    ev.Payload,
		})
		s.Hub.Broadcast(upd)
	}
}

// Handler returns the HTTP handler with CORS enabled for Flutter Web/Desktop/Mobile clients.
func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/api/health", s.handleHealth)
	mux.HandleFunc("/api/db/stats", s.handleDBStats)
	mux.HandleFunc("/api/bootstrap", s.handleBootstrap)
	mux.HandleFunc("/api/chats", s.handleChats)
	mux.HandleFunc("/api/chats/", s.handleChatSubroutes)
	mux.HandleFunc("/api/search", s.handleSearch)
	mux.HandleFunc("/api/updates/difference", s.handleGetDifference)
	mux.HandleFunc("/api/crypto/catalog", s.handleCryptoCatalog)
	mux.HandleFunc("/api/crypto/benchmark", s.handleCryptoBenchmark)
	mux.HandleFunc("/api/crypto/seal", s.handleCryptoSeal)
	mux.HandleFunc("/api/media/init", s.handleMediaInit)
	mux.HandleFunc("/api/media/part", s.handleMediaPart)
	mux.HandleFunc("/ws", s.Hub.ServeWS)
	return corsMiddleware(mux)
}

func corsMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
		w.Header().Set("Access-Control-Allow-Headers", "Content-Type, Authorization")
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func writeJSON(w http.ResponseWriter, status int, data interface{}) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(data)
}

func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	pts, seq := s.Updates.State()
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"ok":                true,
		"service":           "qgram-backend",
		"go_crypto_mlkem":   "FIPS 203 (ML-KEM-768 / ML-KEM-1024)",
		"connected_clients": s.Hub.ConnectedCount(),
		"db":                s.Store.DBStats(),
		"pts":               pts,
		"seq":               seq,
		"timestamp":         time.Now().UnixMilli(),
	})
}

func (s *Server) handleDBStats(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, http.StatusOK, s.Store.DBStats())
}

func (s *Server) handleBootstrap(w http.ResponseWriter, r *http.Request) {
	pts, seq := s.Updates.State()
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"me":           s.Store.Users["me"],
		"users":        s.Store.Users,
		"folders":      s.Store.Folders,
		"chats":        s.Store.ListChats("all"),
		"stories":      s.Store.Stories,
		"crypto_tiers": qcrypto.Catalog(),
		"pts":          pts,
		"seq":          seq,
	})
}

func (s *Server) handleChats(w http.ResponseWriter, r *http.Request) {
	folder := r.URL.Query().Get("folder")
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"chats": s.Store.ListChats(folder),
	})
}

func (s *Server) handleChatSubroutes(w http.ResponseWriter, r *http.Request) {
	path := strings.TrimPrefix(r.URL.Path, "/api/chats/")
	parts := strings.Split(strings.Trim(path, "/"), "/")
	if len(parts) == 0 || parts[0] == "" {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "missing chat id"})
		return
	}
	chatID := parts[0]

	if len(parts) == 2 && parts[1] == "messages" {
		switch r.Method {
		case http.MethodGet:
			writeJSON(w, http.StatusOK, map[string]interface{}{
				"chat_id":  chatID,
				"messages": s.Store.GetMessages(chatID),
			})
		case http.MethodPost:
			var req struct {
				Text         string       `json:"text"`
				Type         string       `json:"type"`
				ReplyToID    string       `json:"reply_to_id"`
				ReplyPreview string       `json:"reply_preview"`
				ReplySender  string       `json:"reply_sender"`
				Silent       bool         `json:"silent"`
				BurnSeconds  int          `json:"burn_seconds"`
				DurationSec  int          `json:"duration_sec"`
				Waveform     []int        `json:"waveform"`
				CryptoTier   qcrypto.Tier `json:"crypto_tier"`
			}
			if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
				writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
				return
			}
			msg, err := s.Store.AddMessage(&store.Message{
				ChatID:       chatID,
				SenderID:     "me",
				SenderName:   "أنت",
				Text:         req.Text,
				Type:         req.Type,
				ReplyToID:    req.ReplyToID,
				ReplyPreview: req.ReplyPreview,
				ReplySender:  req.ReplySender,
				Silent:       req.Silent,
				BurnSeconds:  req.BurnSeconds,
				DurationSec:  req.DurationSec,
				Waveform:     req.Waveform,
				CryptoTier:   req.CryptoTier,
				Status:       "sent",
			})
			if err != nil {
				writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error()})
				return
			}
			upd := s.Updates.Append("new_message", chatID, msg)
			s.Hub.Broadcast(upd)
			writeJSON(w, http.StatusCreated, map[string]interface{}{"message": msg, "pts": upd.PTS})

			// Smart interactive bot reply for QGram Crypto Bot.
			if chatID == "c_bot" {
				go s.replyFromBot(req.Text)
			}
		default:
			w.WriteHeader(http.StatusMethodNotAllowed)
		}
		return
	}

	if len(parts) == 2 && parts[1] == "read" && r.Method == http.MethodPost {
		s.Store.MarkRead(chatID)
		upd := s.Updates.Append("read_history", chatID, map[string]string{"chat_id": chatID})
		s.Hub.Broadcast(upd)
		writeJSON(w, http.StatusOK, map[string]interface{}{"ok": true, "pts": upd.PTS})
		return
	}

	if len(parts) == 2 && parts[1] == "crypto" && r.Method == http.MethodPost {
		var req struct {
			Tier        qcrypto.Tier `json:"tier"`
			BurnSeconds int          `json:"burn_seconds"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil || !req.Tier.Valid() {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid crypto tier"})
			return
		}
		chat, err := s.Store.SetChatCryptoTier(chatID, req.Tier, req.BurnSeconds)
		if err != nil {
			writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error()})
			return
		}
		upd := s.Updates.Append("crypto_rotate", chatID, chat)
		s.Hub.Broadcast(upd)
		writeJSON(w, http.StatusOK, map[string]interface{}{"chat": chat, "pts": upd.PTS})
		return
	}

	if len(parts) == 4 && parts[1] == "messages" && parts[3] == "react" && r.Method == http.MethodPost {
		var req struct {
			Emoji string `json:"emoji"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
			return
		}
		msg, err := s.Store.ToggleReaction(chatID, parts[2], req.Emoji)
		if err != nil {
			writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error()})
			return
		}
		upd := s.Updates.Append("reaction", chatID, msg)
		s.Hub.Broadcast(upd)
		writeJSON(w, http.StatusOK, map[string]interface{}{"message": msg, "pts": upd.PTS})
		return
	}

	if len(parts) == 3 && parts[1] == "messages" {
		msgID := parts[2]
		switch r.Method {
		case http.MethodPatch:
			var req struct {
				Text string `json:"text"`
			}
			if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
				writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
				return
			}
			msg, err := s.Store.EditMessage(chatID, msgID, req.Text)
			if err != nil {
				writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error()})
				return
			}
			upd := s.Updates.Append("edit_message", chatID, msg)
			s.Hub.Broadcast(upd)
			writeJSON(w, http.StatusOK, map[string]interface{}{"message": msg, "pts": upd.PTS})
		case http.MethodDelete:
			if err := s.Store.DeleteMessage(chatID, msgID); err != nil {
				writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error()})
				return
			}
			upd := s.Updates.Append("delete_message", chatID, map[string]string{"chat_id": chatID, "message_id": msgID})
			s.Hub.Broadcast(upd)
			writeJSON(w, http.StatusOK, map[string]interface{}{"ok": true, "pts": upd.PTS})
		default:
			w.WriteHeader(http.StatusMethodNotAllowed)
		}
		return
	}

	w.WriteHeader(http.StatusNotFound)
}

func (s *Server) replyFromBot(text string) {
	time.Sleep(350 * time.Millisecond)
	cmd := strings.ToLower(strings.TrimSpace(text))
	var reply string
	switch {
	case strings.HasPrefix(cmd, "/bench"):
		pk := s.Store.PrivKeys["me"]
		res, err := qcrypto.BenchmarkAll("QGram Live Post-Quantum Benchmark 🚀", pk)
		if err != nil {
			reply = "خطأ في تشغيل البنشمارك: " + err.Error()
		} else {
			var sb strings.Builder
			sb.WriteString("⚡ **نتيجة قياس سرعة التشفير الحقيقية (Go 1.24):**\n")
			for _, r := range res {
				badge := "🔓"
				if r.QuantumResistant {
					badge = "🛡️ PQ"
				}
				sb.WriteString(fmt.Sprintf("\n• %s **%s**\n  enc: %dµs | dec: %dµs | wire overhead: +%dB", badge, r.Tier, r.EncryptMicros, r.DecryptMicros, r.WireOverheadBytes))
			}
			reply = sb.String()
		}
	case strings.HasPrefix(cmd, "/pq"):
		reply = "🛡️ **Post-Quantum Hybrid (PQXDH):**\n• KEM: NIST FIPS 203 **ML-KEM-768** (Kyber-768)\n• Classical: **X25519 ECDH**\n• KDF: **HKDF-SHA256** مع transcript binding\n• AEAD: **ChaCha20-Poly1305** + Double Ratchet بإعادة تغليف كمي دورية."
	case strings.HasPrefix(cmd, "/cascade"):
		reply = "👻 **Phantom Vault Cascade:**\n• KEM: NIST Level-5 **ML-KEM-1024 + X25519**\n• Padding: Power-of-two bucket padding لإخفاء طول الرسائل\n• Dual Cipher: **AES-256-GCM ∘ ChaCha20-Poly1305** بمفاتيح HKDF مستقلة\n• Ephemeral: تدمير تلقائي بعد القراءة."
	case strings.HasPrefix(cmd, "/keys"):
		me := s.Store.Users["me"]
		reply = fmt.Sprintf("🔑 **بصمة المفتاح الكمي الخاص بك:**\n`%s`\n• X25519 Pub: 32 bytes\n• ML-KEM-768 Pub: 1,184 bytes\n• ML-KEM-1024 Pub: 1,568 bytes", me.PublicKeys.Fingerprint)
	case strings.HasPrefix(cmd, "/status"):
		pts, seq := s.Updates.State()
		reply = fmt.Sprintf("🟢 **حالة سيرفر QGram:**\n• PTS: %d | SEQ: %d\n• Connected WS Clients: %d\n• Crypto Engine: Go stdlib crypto/mlkem active", pts, seq, s.Hub.ConnectedCount())
	default:
		reply = "🤖 أمر مفهوم! جرب `/bench` أو `/pq` أو `/cascade` أو `/keys` أو `/status`."
	}

	msg, err := s.Store.AddMessage(&store.Message{
		ChatID:     "c_bot",
		SenderID:   "u_bot",
		SenderName: "QGram Crypto Bot",
		Text:       reply,
		Type:       "text",
		Status:     "delivered",
		CryptoTier: qcrypto.TierPostQuantum,
	})
	if err == nil {
		upd := s.Updates.Append("new_message", "c_bot", msg)
		s.Hub.Broadcast(upd)
	}
}

func (s *Server) handleSearch(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query().Get("q")
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"query": q,
		"hits":  s.Store.Search(q),
	})
}

func (s *Server) handleGetDifference(w http.ResponseWriter, r *http.Request) {
	since, _ := strconv.ParseInt(r.URL.Query().Get("pts"), 10, 64)
	events, current, fullSync := s.Updates.GetDifference(since)
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"events":          events,
		"current_pts":     current,
		"needs_full_sync": fullSync,
	})
}

func (s *Server) handleCryptoCatalog(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"tiers": qcrypto.Catalog(),
	})
}

func (s *Server) handleCryptoBenchmark(w http.ResponseWriter, r *http.Request) {
	sample := r.URL.Query().Get("sample")
	pk := s.Store.PrivKeys["me"]
	res, err := qcrypto.BenchmarkAll(sample, pk)
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, map[string]string{"error": err.Error()})
		return
	}
	writeJSON(w, http.StatusOK, map[string]interface{}{"results": res})
}

func (s *Server) handleCryptoSeal(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		return
	}
	var req struct {
		Tier qcrypto.Tier `json:"tier"`
		Text string       `json:"text"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || !req.Tier.Valid() {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid request"})
		return
	}
	pk := s.Store.PrivKeys["me"]
	t0 := time.Now()
	env, err := qcrypto.Encrypt(req.Tier, []byte(req.Text), pk.Public, pk.CloudKey, []byte("crypto-lab"))
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, map[string]string{"error": err.Error()})
		return
	}
	encUs := time.Since(t0).Microseconds()
	t1 := time.Now()
	pt, err := qcrypto.Decrypt(env, pk, pk.CloudKey)
	decUs := time.Since(t1).Microseconds()
	writeJSON(w, http.StatusOK, map[string]interface{}{
		"envelope":       env,
		"decrypted":      string(pt),
		"verified":       err == nil && string(pt) == req.Text,
		"encrypt_micros": encUs,
		"decrypt_micros": decUs,
	})
}

func (s *Server) handleMediaInit(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		return
	}
	var req struct {
		ID             string `json:"id"`
		FileName       string `json:"file_name"`
		MimeType       string `json:"mime_type"`
		TotalSize      int64  `json:"total_size"`
		TotalParts     int    `json:"total_parts"`
		ExpectedSHA256 string `json:"expected_sha256"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	if req.ID == "" {
		req.ID = fmt.Sprintf("up_%d", time.Now().UnixNano())
	}
	sess := s.Media.InitUpload(req.ID, req.FileName, req.MimeType, req.TotalSize, req.TotalParts, req.ExpectedSHA256)
	writeJSON(w, http.StatusOK, sess)
}

func (s *Server) handleMediaPart(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		return
	}
	id := r.URL.Query().Get("id")
	idx, _ := strconv.Atoi(r.URL.Query().Get("part"))
	data, err := io.ReadAll(io.LimitReader(r.Body, 8<<20))
	if err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	sess, err := s.Media.SavePart(id, idx, data)
	if err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	writeJSON(w, http.StatusOK, sess)
}
