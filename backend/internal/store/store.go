package store

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"

	qcrypto "qgram/backend/internal/crypto"
	"qgram/backend/internal/db"
)

// User represents a QGram account with classical + post-quantum public keys.
type User struct {
	ID          string            `json:"id"`
	Name        string            `json:"name"`
	Username    string            `json:"username"`
	Phone       string            `json:"phone,omitempty"`
	Bio         string            `json:"bio"`
	AvatarColor string            `json:"avatar_color"`
	Initials    string            `json:"initials"`
	Online      bool              `json:"online"`
	LastSeen    int64             `json:"last_seen"`
	Verified    bool              `json:"verified"`
	Premium     bool              `json:"premium"`
	IsBot       bool              `json:"is_bot"`
	PublicKeys  qcrypto.KeyBundle `json:"public_keys"`
}

// Reaction aggregates emoji reaction counts and whether "me" reacted.
type Reaction struct {
	Emoji string `json:"emoji"`
	Count int    `json:"count"`
	Me    bool   `json:"me"`
}

// Message captures Telegram-grade message metadata plus optional cryptographic envelope.
type Message struct {
	ID            string            `json:"id"`
	ChatID        string            `json:"chat_id"`
	SenderID      string            `json:"sender_id"`
	SenderName    string            `json:"sender_name"`
	Text          string            `json:"text"`
	Type          string            `json:"type"` // text, voice, video_note, image, album, file, sticker, system
	Timestamp     int64             `json:"timestamp"`
	Status        string            `json:"status"` // pending, sent, delivered, read
	ReplyToID     string            `json:"reply_to_id,omitempty"`
	ReplyPreview  string            `json:"reply_preview,omitempty"`
	ReplySender   string            `json:"reply_sender,omitempty"`
	ForwardFrom   string            `json:"forward_from,omitempty"`
	Edited        bool              `json:"edited,omitempty"`
	Pinned        bool              `json:"pinned,omitempty"`
	Silent        bool              `json:"silent,omitempty"`
	BurnSeconds   int               `json:"burn_seconds,omitempty"`
	Burned        bool              `json:"burned,omitempty"`
	DurationSec   int               `json:"duration_sec,omitempty"`
	Waveform      []int             `json:"waveform,omitempty"`
	MediaMeta     map[string]string `json:"media_meta,omitempty"`
	Reactions     []Reaction        `json:"reactions,omitempty"`
	CryptoTier    qcrypto.Tier      `json:"crypto_tier"`
	Envelope      *qcrypto.Envelope `json:"envelope,omitempty"`
}

// Chat represents a dialog (1-on-1, secret, PQ, vault, group, channel, bot, or saved messages).
type Chat struct {
	ID            string       `json:"id"`
	Title         string       `json:"title"`
	Subtitle      string       `json:"subtitle"`
	Kind          string       `json:"kind"` // direct, group, channel, bot, saved
	AvatarColor   string       `json:"avatar_color"`
	Initials      string       `json:"initials"`
	PeerUserID    string       `json:"peer_user_id,omitempty"`
	MemberCount   int          `json:"member_count,omitempty"`
	Verified      bool         `json:"verified"`
	Pinned        bool         `json:"pinned"`
	Muted         bool         `json:"muted"`
	UnreadCount   int          `json:"unread_count"`
	Online        bool         `json:"online"`
	Draft         string       `json:"draft,omitempty"`
	CryptoTier    qcrypto.Tier `json:"crypto_tier"`
	BurnSeconds   int          `json:"burn_seconds,omitempty"`
	PinnedMsgID   string       `json:"pinned_msg_id,omitempty"`
	PinnedPreview string       `json:"pinned_preview,omitempty"`
	Folders       []string     `json:"folders"`
	LastMessage   string       `json:"last_message"`
	LastTime      int64        `json:"last_time"`
	LastOutgoing  bool         `json:"last_outgoing"`
	LastStatus    string       `json:"last_status"`
	Bio           string       `json:"bio,omitempty"`
	Username      string       `json:"username,omitempty"`
}

// Folder defines a Telegram-style chat tab filter.
type Folder struct {
	ID    string `json:"id"`
	Name  string `json:"name"`
	NameAr string `json:"name_ar"`
	Icon  string `json:"icon"`
}

// Story represents an ephemeral 24h status update.
type Story struct {
	ID         string `json:"id"`
	UserID     string `json:"user_id"`
	UserName   string `json:"user_name"`
	Initials   string `json:"initials"`
	Color      string `json:"color"`
	Caption    string `json:"caption"`
	Viewed     bool   `json:"viewed"`
	CreatedAt  int64  `json:"created_at"`
	GradientA  string `json:"gradient_a"`
	GradientB  string `json:"gradient_b"`
}

// SearchHit represents a unified global search result.
type SearchHit struct {
	Kind      string `json:"kind"` // chat, message
	ChatID    string `json:"chat_id"`
	ChatTitle string `json:"chat_title"`
	MessageID string `json:"message_id,omitempty"`
	Snippet   string `json:"snippet"`
	Timestamp int64  `json:"timestamp"`
}

// Snapshot is persisted to disk for restart durability.
type Snapshot struct {
	Users    map[string]*User       `json:"users"`
	Chats    map[string]*Chat       `json:"chats"`
	Messages map[string][]*Message  `json:"messages"`
	Stories  []*Story               `json:"stories"`
	SavedAt  int64                  `json:"saved_at"`
}

// Store holds all application state with thread-safe access and atomic snapshot persistence.
type Store struct {
	mu          sync.RWMutex
	snapshotDir string
	db          *db.Database
	Users       map[string]*User
	PrivKeys    map[string]*qcrypto.PrivateKeyBundle
	Chats       map[string]*Chat
	Messages    map[string][]*Message
	Folders     []Folder
	Stories     []*Story
	nextMsgNum  int64
}

// NewStore creates and seeds the QGram store, loading any existing snapshot if present.
func NewStore(dataDir string) (*Store, error) {
	if err := os.MkdirAll(dataDir, 0o750); err != nil {
		return nil, err
	}
	s := &Store{
		snapshotDir: dataDir,
		Users:       make(map[string]*User),
		PrivKeys:    make(map[string]*qcrypto.PrivateKeyBundle),
		Chats:       make(map[string]*Chat),
		Messages:    make(map[string][]*Message),
		Folders: []Folder{
			{ID: "all", Name: "All", NameAr: "الكل", Icon: "chat"},
			{ID: "quantum", Name: "Quantum", NameAr: "كوانتم", Icon: "shield"},
			{ID: "personal", Name: "Personal", NameAr: "شخصي", Icon: "person"},
			{ID: "groups", Name: "Groups", NameAr: "جروبات", Icon: "group"},
			{ID: "channels", Name: "Channels", NameAr: "قنوات", Icon: "campaign"},
			{ID: "bots", Name: "Bots", NameAr: "بوتات", Icon: "smart_toy"},
		},
		nextMsgNum: 1000,
	}
	if err := s.seed(); err != nil {
		return nil, err
	}
	return s, nil
}

func (s *Store) makeKeyBundle(userID string) (qcrypto.KeyBundle, error) {
	pk, err := qcrypto.GenerateKeyBundle(userID)
	if err != nil {
		return qcrypto.KeyBundle{}, err
	}
	s.PrivKeys[userID] = pk
	return pk.Public, nil
}

func (s *Store) seed() error {
	now := time.Now().UnixMilli()
	min := func(m int64) int64 { return now - m*60*1000 }

	userDefs := []struct {
		id, name, username, bio, color, init string
		online, verified, premium, bot       bool
	}{
		{"me", "أنت (Alaa)", "@alaamoka", "Building the next-gen Quantum Messenger 🚀", "#6C5CE7", "A", true, true, true, false},
		{"u_omar", "عمر الشريف • Omar", "@omar_dev", "Security Researcher & Rust/Go Engineer", "#00B894", "OS", true, true, true, false},
		{"u_layla", "ليلى حسن • Layla", "@layla_ux", "Product Designer • Motion & Glass UI", "#E84393", "LH", true, false, true, false},
		{"u_youssef", "يوسف طارق • Youssef", "@youssef_pq", "Post-Quantum Cryptography Lead (ML-KEM)", "#0984E3", "YT", false, true, false, false},
		{"u_bot", "QGram Crypto Bot", "@qgram_bot", "Live ML-KEM-768/1024 verifier, benchmark & bot API.", "#FDCB6E", "QB", true, true, false, true},
	}
	for _, u := range userDefs {
		pub, err := s.makeKeyBundle(u.id)
		if err != nil {
			return err
		}
		s.Users[u.id] = &User{
			ID:          u.id,
			Name:        u.name,
			Username:    u.username,
			Bio:         u.bio,
			AvatarColor: u.color,
			Initials:    u.init,
			Online:      u.online,
			LastSeen:    min(4),
			Verified:    u.verified,
			Premium:     u.premium,
			IsBot:       u.bot,
			PublicKeys:  pub,
		}
	}

	s.Chats["c_youssef"] = &Chat{
		ID: "c_youssef", Title: "يوسف طارق • Youssef", Subtitle: "last seen 4 minutes ago",
		Kind: "direct", AvatarColor: "#0984E3", Initials: "YT", PeerUserID: "u_youssef",
		Verified: true, Pinned: true, Online: false, UnreadCount: 2,
		CryptoTier: qcrypto.TierPhantomVault, BurnSeconds: 30,
		Folders: []string{"all", "quantum", "personal"},
		Bio: "Post-Quantum Cryptography Lead (ML-KEM-1024 Cascade).", Username: "@youssef_pq",
		PinnedPreview: "ملف مفاتيح ML-KEM-1024 الجديد تم تفعيله بنجاح 🔐",
	}
	s.Chats["c_omar"] = &Chat{
		ID: "c_omar", Title: "عمر الشريف • Omar", Subtitle: "online",
		Kind: "direct", AvatarColor: "#00B894", Initials: "OS", PeerUserID: "u_omar",
		Verified: true, Pinned: true, Online: true, UnreadCount: 1,
		CryptoTier: qcrypto.TierPostQuantum,
		Folders: []string{"all", "quantum", "personal"},
		Bio: "Security Researcher & Rust/Go Engineer.", Username: "@omar_dev",
		PinnedPreview: "رابط تجربة الـ PQXDH Benchmark على السيرفر",
	}
	s.Chats["c_layla"] = &Chat{
		ID: "c_layla", Title: "ليلى حسن • Layla", Subtitle: "online",
		Kind: "direct", AvatarColor: "#E84393", Initials: "LH", PeerUserID: "u_layla",
		Online: true, UnreadCount: 0,
		CryptoTier: qcrypto.TierSecretE2EE,
		Folders: []string{"all", "personal"},
		Bio: "Product Designer • Motion & Glass UI.", Username: "@layla_ux",
	}
	s.Chats["c_group"] = &Chat{
		ID: "c_group", Title: "فريق هندسة QGram 🚀", Subtitle: "148 members, 32 online",
		Kind: "group", AvatarColor: "#6C5CE7", Initials: "QG", MemberCount: 148,
		Verified: true, UnreadCount: 5, CryptoTier: qcrypto.TierCloud,
		Folders: []string{"all", "groups"},
		Bio: "Official engineering group for QGram Flutter + Go backend.", Username: "@qgram_eng",
		PinnedPreview: "Release v1.0 Checklist: ML-KEM-768 ✓ | Cascade ✓ | Flutter Web ✓",
	}
	s.Chats["c_channel"] = &Chat{
		ID: "c_channel", Title: "QGram Security Announcements", Subtitle: "42.8K subscribers",
		Kind: "channel", AvatarColor: "#00CEC9", Initials: "QS", MemberCount: 42800,
		Verified: true, Muted: false, UnreadCount: 3, CryptoTier: qcrypto.TierCloud,
		Folders: []string{"all", "channels", "quantum"},
		Bio: "Cryptographic advisories, FIPS 203 ML-KEM updates & release notes.", Username: "@qgram_security",
	}
	s.Chats["c_bot"] = &Chat{
		ID: "c_bot", Title: "QGram Crypto Bot", Subtitle: "bot",
		Kind: "bot", AvatarColor: "#FDCB6E", Initials: "QB", PeerUserID: "u_bot",
		Verified: true, Online: true, CryptoTier: qcrypto.TierPostQuantum,
		Folders: []string{"all", "bots", "quantum"},
		Bio: "Send /bench, /pq, /cascade, /keys or /status to test real Go cryptography!", Username: "@qgram_bot",
	}
	s.Chats["c_saved"] = &Chat{
		ID: "c_saved", Title: "الرسائل المحفوظة • Saved Messages", Subtitle: "encrypted cloud vault",
		Kind: "saved", AvatarColor: "#3B82F6", Initials: "★",
		Online: true, CryptoTier: qcrypto.TierPhantomVault,
		Folders: []string{"all", "quantum", "personal"},
		Bio: "Personal encrypted notes, snippets & files synced across devices.",
	}

	addMsg := func(chatID, senderID, senderName, text, mType string, ts int64, tier qcrypto.Tier, opts ...func(*Message)) {
		s.nextMsgNum++
		id := fmt.Sprintf("m_%d", s.nextMsgNum)
		m := &Message{
			ID: id, ChatID: chatID, SenderID: senderID, SenderName: senderName,
			Text: text, Type: mType, Timestamp: ts, Status: "read", CryptoTier: tier,
		}
		for _, fn := range opts {
			fn(m)
		}
		// Seal real cryptographic envelope for non-system messages.
		if mType != "system" {
			targetID := "me"
			if c := s.Chats[chatID]; c != nil && c.PeerUserID != "" && senderID == "me" {
				targetID = c.PeerUserID
			}
			if pk, ok := s.PrivKeys[targetID]; ok {
				if env, err := qcrypto.Encrypt(tier, []byte(text), pk.Public, pk.CloudKey, []byte(chatID+"|"+id)); err == nil {
					m.Envelope = env
				}
			}
		}
		s.Messages[chatID] = append(s.Messages[chatID], m)
		if c := s.Chats[chatID]; c != nil {
			c.LastMessage = text
			c.LastTime = ts
			c.LastOutgoing = senderID == "me"
			c.LastStatus = m.Status
			if m.Pinned {
				c.PinnedMsgID = id
				c.PinnedPreview = text
			}
		}
	}

	// Youssef (Phantom Vault ML-KEM-1024 Cascade)
	addMsg("c_youssef", "u_youssef", "يوسف طارق", "تم تفعيل وضع Phantom Vault: ML-KEM-1024 + X25519 + Dual Cascade (AES-256-GCM ∘ ChaCha20-Poly1305) مع إخفاء حجم الرسائل.", "system", min(95), qcrypto.TierPhantomVault)
	addMsg("c_youssef", "u_youssef", "يوسف طارق", "ملف مفاتيح ML-KEM-1024 الجديد تم تفعيله بنجاح 🔐 تقدر تتأكد من الـ Safety Grid في معلومات الشات.", "text", min(42), qcrypto.TierPhantomVault, func(m *Message) {
		m.Pinned = true
		m.BurnSeconds = 30
		m.Reactions = []Reaction{{Emoji: "🔥", Count: 1, Me: true}}
	})
	addMsg("c_youssef", "me", "أنت", "ممتاز يا يوسف! كده الرسالة بتتحشو لـ power-of-two bucket قبل التشفير المزدوج عشان محدش يعرف طولها.", "text", min(38), qcrypto.TierPhantomVault, func(m *Message) {
		m.BurnSeconds = 30
		m.ReplySender = "يوسف طارق"
		m.ReplyPreview = "ملف مفاتيح ML-KEM-1024 الجديد..."
	})
	addMsg("c_youssef", "u_youssef", "يوسف طارق", "بالظبط، والحلو إنها مقاومة لهجمات Harvest-Now-Decrypt-Later اللي شركات الذكاء الاصطناعي وNIST حذروا منها.", "text", min(12), qcrypto.TierPhantomVault, func(m *Message) {
		m.BurnSeconds = 30
	})
	addMsg("c_youssef", "u_youssef", "يوسف طارق", "جرب تفتح Crypto Lab من علامة الدرع فوق وتشغل الـ Live Benchmark 👇", "text", min(5), qcrypto.TierPhantomVault, func(m *Message) {
		m.BurnSeconds = 30
		m.Status = "delivered"
	})

	// Omar (Post-Quantum Hybrid ML-KEM-768)
	addMsg("c_omar", "u_omar", "عمر الشريف", "يا هلا! جربت الـ Double Ratchet مع ML-KEM-768 على Go 1.24؟ السرعة خيالية — أقل من millisecond!", "text", min(120), qcrypto.TierPostQuantum, func(m *Message) {
		m.Pinned = true
		m.Reactions = []Reaction{{Emoji: "⚡", Count: 2, Me: true}, {Emoji: "👏", Count: 1}}
	})
	addMsg("c_omar", "me", "أنت", "أيوة، واستخدمنا stdlib crypto/mlkem مباشرة مع X25519 و ChaCha20-Poly1305 بدون تعقيد.", "text", min(65), qcrypto.TierPostQuantum)
	addMsg("c_omar", "u_omar", "عمر الشريف", "رسالة صوتية — شرح تحديث pts/seq و gap recovery", "voice", min(20), qcrypto.TierPostQuantum, func(m *Message) {
		m.DurationSec = 47
		m.Waveform = []int{12, 28, 45, 32, 68, 82, 54, 40, 72, 95, 60, 38, 52, 78, 88, 66, 44, 30, 58, 74, 48, 36, 22, 62, 80, 50, 26, 18}
		m.Status = "delivered"
	})

	// Layla (Secret E2EE X25519 + Double Ratchet)
	addMsg("c_layla", "u_layla", "ليلى حسن", "خلصتلك ثيم Obsidian Aurora و Midnight Glass ✨ التباين والأنيميشن في الـ Bubbles طلعوا تحفة!", "text", min(240), qcrypto.TierSecretE2EE, func(m *Message) {
		m.Reactions = []Reaction{{Emoji: "😍", Count: 1, Me: true}}
	})
	addMsg("c_layla", "me", "أنت", "تسلم إيدك يا ليلى، وهنضيف كمان دعم RTL عربي كامل وسحب للرد (Swipe to Reply).", "text", min(190), qcrypto.TierSecretE2EE)

	// Group
	addMsg("c_group", "u_omar", "عمر الشريف", "Release v1.0 Checklist: ML-KEM-768 ✓ | Cascade ✓ | Flutter Web ✓ | Adaptive Desktop Split-View ✓", "text", min(180), qcrypto.TierCloud, func(m *Message) {
		m.Pinned = true
		m.Reactions = []Reaction{{Emoji: "🚀", Count: 18, Me: true}, {Emoji: "❤️", Count: 12}}
	})
	addMsg("c_group", "u_layla", "ليلى حسن", "تم رفع معاينة الخلفية التفاعلية والـ Stories rail!", "text", min(90), qcrypto.TierCloud, func(m *Message) {
		m.Reactions = []Reaction{{Emoji: "✨", Count: 9}}
	})
	addMsg("c_group", "u_youssef", "يوسف طارق", "ملخص مواصفات التشفير الأربعة جاهز في نافذة الـ Crypto Lab عشان أي حد يشوفها ويجربها لايف.", "text", min(28), qcrypto.TierCloud)

	// Channel
	addMsg("c_channel", "u_youssef", "QGram Security", "🔐 **تحذير أمني وتحديث رئيسي:**\nانتقل الآن إلى وضع **Post-Quantum Hybrid (FIPS 203 ML-KEM-768 + X25519)** أو **Phantom Vault Cascade (ML-KEM-1024 + AES-256-GCM ∘ ChaCha20-Poly1305)** لحماية محادثاتك من هجمات الحوسبة الكمية المستقبلية (Harvest Now, Decrypt Later).", "text", min(300), qcrypto.TierCloud, func(m *Message) {
		m.Reactions = []Reaction{{Emoji: "🛡️", Count: 842, Me: true}, {Emoji: "🔥", Count: 519}}
	})

	// Bot
	addMsg("c_bot", "u_bot", "QGram Crypto Bot", "أهلاً بك في **QGram Crypto Bot** 🤖\nاكتب أي أمر من الأوامر دي:\n• `/bench` — تشغيل قياس سرعة التشفير الأربعة لايف\n• `/pq` — عرض تفاصيل ML-KEM-768 + X25519\n• `/cascade` — عرض تفاصيل Phantom Vault\n• `/keys` — عرض بصمة المفتاح الكمي\n• `/status` — حالة السيرفر والـ PTS", "text", min(75), qcrypto.TierPostQuantum)

	// Saved
	addMsg("c_saved", "me", "أنت", "ملاحظة: خوارزمية padding بتقرّب طول الرسالة لأقرب 2^n بحد أدنى 64 بايت عشان تخفي نمط الرسائل عن مراقبة الشبكة.", "text", min(400), qcrypto.TierPhantomVault)

	s.Stories = []*Story{
		{ID: "st_1", UserID: "u_omar", UserName: "Omar", Initials: "OS", Color: "#00B894", Caption: "Testing real ML-KEM-768 in Go 1.24 ⚡", CreatedAt: min(35), GradientA: "#00B894", GradientB: "#0984E3"},
		{ID: "st_2", UserID: "u_layla", UserName: "Layla", Initials: "LH", Color: "#E84393", Caption: "Obsidian Aurora UI dropped ✨", CreatedAt: min(70), GradientA: "#E84393", GradientB: "#6C5CE7"},
		{ID: "st_3", UserID: "u_youssef", UserName: "Youssef", Initials: "YT", Color: "#0984E3", Caption: "Zero-knowledge cascade vault live 🔐", CreatedAt: min(115), GradientA: "#00CEC9", GradientB: "#6C5CE7"},
		{ID: "st_4", UserID: "u_bot", UserName: "QGram", Initials: "QB", Color: "#FDCB6E", Caption: "4 Crypto Tiers. One App. 4 Platforms.", CreatedAt: min(180), GradientA: "#FDCB6E", GradientB: "#E17055", Viewed: true},
	}

	return s.saveLocked()
}

func (s *Store) saveLocked() error {
	snap := Snapshot{
		Users:    s.Users,
		Chats:    s.Chats,
		Messages: s.Messages,
		Stories:  s.Stories,
		SavedAt:  time.Now().Unix(),
	}
	b, err := json.MarshalIndent(snap, "", "  ")
	if err != nil {
		return err
	}
	tmp := filepath.Join(s.snapshotDir, "snapshot.json.tmp")
	final := filepath.Join(s.snapshotDir, "snapshot.json")
	if err := os.WriteFile(tmp, b, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, final)
}

// ListChats returns chats sorted by Pinned desc then LastTime desc.
func (s *Store) ListChats(folder string) []*Chat {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := make([]*Chat, 0, len(s.Chats))
	for _, c := range s.Chats {
		if folder != "" && folder != "all" {
			found := false
			for _, f := range c.Folders {
				if f == folder {
					found = true
					break
				}
			}
			if !found {
				continue
			}
		}
		cp := *c
		out = append(out, &cp)
	}
	sort.Slice(out, func(i, j int) bool {
		if out[i].Pinned != out[j].Pinned {
			return out[i].Pinned
		}
		return out[i].LastTime > out[j].LastTime
	})
	return out
}

// GetMessages returns messages for a chat.
func (s *Store) GetMessages(chatID string) []*Message {
	s.mu.RLock()
	defer s.mu.RUnlock()
	msgs := s.Messages[chatID]
	out := make([]*Message, len(msgs))
	for i, m := range msgs {
		cp := *m
		out[i] = &cp
	}
	return out
}

// AddMessage persists a new message with a real cryptographic envelope according to chat tier.
func (s *Store) AddMessage(m *Message) (*Message, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	chat, ok := s.Chats[m.ChatID]
	if !ok {
		return nil, fmt.Errorf("chat %s not found", m.ChatID)
	}
	s.nextMsgNum++
	if m.ID == "" {
		m.ID = fmt.Sprintf("m_%d", s.nextMsgNum)
	}
	if m.Timestamp == 0 {
		m.Timestamp = time.Now().UnixMilli()
	}
	if m.Type == "" {
		m.Type = "text"
	}
	if m.Status == "" {
		m.Status = "sent"
	}
	if !m.CryptoTier.Valid() {
		m.CryptoTier = chat.CryptoTier
	}
	if m.BurnSeconds == 0 && chat.BurnSeconds > 0 {
		m.BurnSeconds = chat.BurnSeconds
	}

	targetID := "me"
	if chat.PeerUserID != "" && m.SenderID == "me" {
		targetID = chat.PeerUserID
	}
	if pk, ok := s.PrivKeys[targetID]; ok && m.Type != "system" {
		if env, err := qcrypto.Encrypt(m.CryptoTier, []byte(m.Text), pk.Public, pk.CloudKey, []byte(m.ChatID+"|"+m.ID)); err == nil {
			m.Envelope = env
		}
	}

	s.Messages[m.ChatID] = append(s.Messages[m.ChatID], m)
	chat.LastMessage = m.Text
	chat.LastTime = m.Timestamp
	chat.LastOutgoing = m.SenderID == "me"
	chat.LastStatus = m.Status
	if m.SenderID != "me" {
		chat.UnreadCount++
	}
	s.upsertMessageSQL(m)
	_ = s.saveLocked()
	cp := *m
	return &cp, nil
}

// ToggleReaction adds or removes a reaction emoji on a message.
func (s *Store) ToggleReaction(chatID, msgID, emoji string) (*Message, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, m := range s.Messages[chatID] {
		if m.ID == msgID {
			found := false
			for i := range m.Reactions {
				if m.Reactions[i].Emoji == emoji {
					found = true
					if m.Reactions[i].Me {
						m.Reactions[i].Me = false
						m.Reactions[i].Count--
					} else {
						m.Reactions[i].Me = true
						m.Reactions[i].Count++
					}
					if m.Reactions[i].Count <= 0 {
						m.Reactions = append(m.Reactions[:i], m.Reactions[i+1:]...)
					}
					break
				}
			}
			if !found {
				m.Reactions = append(m.Reactions, Reaction{Emoji: emoji, Count: 1, Me: true})
			}
			s.upsertMessageSQL(m)
			_ = s.saveLocked()
			cp := *m
			return &cp, nil
		}
	}
	return nil, fmt.Errorf("message %s not found", msgID)
}

// EditMessage updates message text and marks it edited.
func (s *Store) EditMessage(chatID, msgID, newText string) (*Message, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, m := range s.Messages[chatID] {
		if m.ID == msgID {
			m.Text = newText
			m.Edited = true
			if c := s.Chats[chatID]; c != nil {
				msgs := s.Messages[chatID]
				if len(msgs) > 0 && msgs[len(msgs)-1].ID == msgID {
					c.LastMessage = newText
				}
			}
			s.upsertMessageSQL(m)
			_ = s.saveLocked()
			cp := *m
			return &cp, nil
		}
	}
	return nil, fmt.Errorf("message %s not found", msgID)
}

// DeleteMessage deletes a message (and handles Phantom Vault ephemeral burn).
func (s *Store) DeleteMessage(chatID, msgID string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	msgs := s.Messages[chatID]
	for i, m := range msgs {
		if m.ID == msgID {
			s.Messages[chatID] = append(msgs[:i], msgs[i+1:]...)
			if c := s.Chats[chatID]; c != nil {
				updated := s.Messages[chatID]
				if len(updated) > 0 {
					last := updated[len(updated)-1]
					c.LastMessage = last.Text
					c.LastTime = last.Timestamp
				} else {
					c.LastMessage = ""
				}
			}
			s.deleteMessageSQL(msgID)
			_ = s.saveLocked()
			return nil
		}
	}
	return fmt.Errorf("message %s not found", msgID)
}

// SetChatCryptoTier upgrades or changes a chat's active encryption suite.
func (s *Store) SetChatCryptoTier(chatID string, tier qcrypto.Tier, burnSeconds int) (*Chat, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	c, ok := s.Chats[chatID]
	if !ok {
		return nil, fmt.Errorf("chat %s not found", chatID)
	}
	c.CryptoTier = tier
	c.BurnSeconds = burnSeconds
	hasQuantum := false
	for _, f := range c.Folders {
		if f == "quantum" {
			hasQuantum = true
		}
	}
	if (tier == qcrypto.TierPostQuantum || tier == qcrypto.TierPhantomVault) && !hasQuantum {
		c.Folders = append(c.Folders, "quantum")
	}
	s.updateChatCryptoSQL(c)
	_ = s.saveLocked()
	cp := *c
	return &cp, nil
}

// MarkRead clears unread count and marks incoming messages read.
func (s *Store) MarkRead(chatID string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if c, ok := s.Chats[chatID]; ok {
		c.UnreadCount = 0
		for _, m := range s.Messages[chatID] {
			if m.Status != "read" {
				m.Status = "read"
			}
		}
		_ = s.saveLocked()
	}
}

// Search performs case-insensitive global search across chats and messages.
func (s *Store) Search(query string) []SearchHit {
	q := strings.ToLower(strings.TrimSpace(query))
	if q == "" {
		return []SearchHit{}
	}
	s.mu.RLock()
	defer s.mu.RUnlock()
	hits := make([]SearchHit, 0)
	for _, c := range s.Chats {
		if strings.Contains(strings.ToLower(c.Title), q) || strings.Contains(strings.ToLower(c.Username), q) {
			hits = append(hits, SearchHit{
				Kind:      "chat",
				ChatID:    c.ID,
				ChatTitle: c.Title,
				Snippet:   c.Bio,
				Timestamp: c.LastTime,
			})
		}
		for _, m := range s.Messages[c.ID] {
			if strings.Contains(strings.ToLower(m.Text), q) {
				hits = append(hits, SearchHit{
					Kind:      "message",
					ChatID:    c.ID,
					ChatTitle: c.Title,
					MessageID: m.ID,
					Snippet:   m.Text,
					Timestamp: m.Timestamp,
				})
			}
		}
	}
	sort.Slice(hits, func(i, j int) bool { return hits[i].Timestamp > hits[j].Timestamp })
	return hits
}
