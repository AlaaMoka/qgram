package store

import (
	"encoding/json"
	"log"

	"qgram/backend/internal/db"
)

// AttachDB binds a real SQLite or PostgreSQL database and persists all seeded rows idempotently.
func (s *Store) AttachDB(d *db.Database) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.db = d
	if err := s.syncAllToSQL(); err != nil {
		log.Printf("⚠️  initial SQL sync warning: %v", err)
	}
}

func (s *Store) DBStats() map[string]interface{} {
	s.mu.RLock()
	d := s.db
	s.mu.RUnlock()
	if d == nil {
		return map[string]interface{}{"dialect": "json-snapshot"}
	}
	return d.Stats()
}

func (s *Store) ph(i int) string {
	if s.db != nil && s.db.Dialect == db.DialectPostgres {
		return "$" + itoa(i)
	}
	return "?"
}

func itoa(n int) string {
	if n == 0 {
		return "0"
	}
	buf := make([]byte, 0, 4)
	for n > 0 {
		buf = append([]byte{byte('0' + n%10)}, buf...)
		n /= 10
	}
	return string(buf)
}

func (s *Store) boolVal(b bool) interface{} {
	if s.db != nil && s.db.Dialect == db.DialectPostgres {
		return b
	}
	if b {
		return 1
	}
	return 0
}

func (s *Store) syncAllToSQL() error {
	if s.db == nil {
		return nil
	}
	for _, u := range s.Users {
		gridJSON, _ := json.Marshal(u.PublicKeys.SafetyGrid)
		var q string
		if s.db.Dialect == db.DialectPostgres {
			q = `INSERT INTO users (id,name,username,phone,bio,avatar_color,initials,online,last_seen,verified,premium,is_bot,x25519_pub,mlkem768_pub,mlkem1024_pub,fingerprint,safety_grid,created_at)
			     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18)
			     ON CONFLICT (id) DO NOTHING`
		} else {
			q = `INSERT OR IGNORE INTO users (id,name,username,phone,bio,avatar_color,initials,online,last_seen,verified,premium,is_bot,x25519_pub,mlkem768_pub,mlkem1024_pub,fingerprint,safety_grid,created_at)
			     VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`
		}
		if _, err := s.db.SQL.Exec(q,
			u.ID, u.Name, u.Username, u.Phone, u.Bio, u.AvatarColor, u.Initials,
			s.boolVal(u.Online), u.LastSeen, s.boolVal(u.Verified), s.boolVal(u.Premium), s.boolVal(u.IsBot),
			u.PublicKeys.X25519Pub, u.PublicKeys.MLKEM768Pub, u.PublicKeys.MLKEM1024Pub,
			u.PublicKeys.Fingerprint, string(gridJSON), u.PublicKeys.CreatedAt,
		); err != nil {
			return err
		}
	}

	for _, c := range s.Chats {
		foldersJSON, _ := json.Marshal(c.Folders)
		var q string
		if s.db.Dialect == db.DialectPostgres {
			q = `INSERT INTO chats (id,title,subtitle,kind,avatar_color,initials,peer_user_id,member_count,verified,pinned,muted,unread_count,online,draft,crypto_tier,burn_seconds,pinned_msg_id,pinned_preview,folders_json,last_message,last_time,last_outgoing,last_status,bio,username)
			     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25)
			     ON CONFLICT (id) DO NOTHING`
		} else {
			q = `INSERT OR IGNORE INTO chats (id,title,subtitle,kind,avatar_color,initials,peer_user_id,member_count,verified,pinned,muted,unread_count,online,draft,crypto_tier,burn_seconds,pinned_msg_id,pinned_preview,folders_json,last_message,last_time,last_outgoing,last_status,bio,username)
			     VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`
		}
		if _, err := s.db.SQL.Exec(q,
			c.ID, c.Title, c.Subtitle, c.Kind, c.AvatarColor, c.Initials, c.PeerUserID, c.MemberCount,
			s.boolVal(c.Verified), s.boolVal(c.Pinned), s.boolVal(c.Muted), c.UnreadCount, s.boolVal(c.Online),
			c.Draft, string(c.CryptoTier), c.BurnSeconds, c.PinnedMsgID, c.PinnedPreview, string(foldersJSON),
			c.LastMessage, c.LastTime, s.boolVal(c.LastOutgoing), c.LastStatus, c.Bio, c.Username,
		); err != nil {
			return err
		}
	}

	for _, list := range s.Messages {
		for _, m := range list {
			s.upsertMessageSQL(m)
		}
	}

	for _, st := range s.Stories {
		var q string
		if s.db.Dialect == db.DialectPostgres {
			q = `INSERT INTO stories (id,user_id,user_name,initials,color,caption,viewed,created_at,gradient_a,gradient_b)
			     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) ON CONFLICT (id) DO NOTHING`
		} else {
			q = `INSERT OR IGNORE INTO stories (id,user_id,user_name,initials,color,caption,viewed,created_at,gradient_a,gradient_b)
			     VALUES (?,?,?,?,?,?,?,?,?,?)`
		}
		if _, err := s.db.SQL.Exec(q, st.ID, st.UserID, st.UserName, st.Initials, st.Color, st.Caption, s.boolVal(st.Viewed), st.CreatedAt, st.GradientA, st.GradientB); err != nil {
			return err
		}
	}
	return nil
}

func (s *Store) upsertMessageSQL(m *Message) {
	if s.db == nil || m == nil {
		return
	}
	waveJSON, _ := json.Marshal(m.Waveform)
	reactJSON, _ := json.Marshal(m.Reactions)
	var envJSON string
	if m.Envelope != nil {
		b, _ := json.Marshal(m.Envelope)
		envJSON = string(b)
	}
	var q string
	if s.db.Dialect == db.DialectPostgres {
		q = `INSERT INTO messages (id,chat_id,sender_id,sender_name,text,type,timestamp,status,reply_to_id,reply_preview,reply_sender,forward_from,edited,pinned,silent,burn_seconds,burned,duration_sec,waveform_json,reactions_json,crypto_tier,envelope_json)
		     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22)
		     ON CONFLICT (id) DO UPDATE SET text=EXCLUDED.text, edited=EXCLUDED.edited, status=EXCLUDED.status, reactions_json=EXCLUDED.reactions_json, crypto_tier=EXCLUDED.crypto_tier, envelope_json=EXCLUDED.envelope_json`
	} else {
		q = `INSERT OR REPLACE INTO messages (id,chat_id,sender_id,sender_name,text,type,timestamp,status,reply_to_id,reply_preview,reply_sender,forward_from,edited,pinned,silent,burn_seconds,burned,duration_sec,waveform_json,reactions_json,crypto_tier,envelope_json)
		     VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`
	}
	_, _ = s.db.SQL.Exec(q,
		m.ID, m.ChatID, m.SenderID, m.SenderName, m.Text, m.Type, m.Timestamp, m.Status,
		m.ReplyToID, m.ReplyPreview, m.ReplySender, m.ForwardFrom,
		s.boolVal(m.Edited), s.boolVal(m.Pinned), s.boolVal(m.Silent),
		m.BurnSeconds, s.boolVal(m.Burned), m.DurationSec,
		string(waveJSON), string(reactJSON), string(m.CryptoTier), envJSON,
	)
}

func (s *Store) deleteMessageSQL(msgID string) {
	if s.db == nil {
		return
	}
	_, _ = s.db.SQL.Exec("DELETE FROM messages WHERE id = "+s.ph(1), msgID)
}

func (s *Store) updateChatCryptoSQL(c *Chat) {
	if s.db == nil || c == nil {
		return
	}
	foldersJSON, _ := json.Marshal(c.Folders)
	q := "UPDATE chats SET crypto_tier = " + s.ph(1) + ", burn_seconds = " + s.ph(2) + ", folders_json = " + s.ph(3) + " WHERE id = " + s.ph(4)
	_, _ = s.db.SQL.Exec(q, string(c.CryptoTier), c.BurnSeconds, string(foldersJSON), c.ID)
}
