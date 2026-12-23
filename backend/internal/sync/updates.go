package sync

import (
	"sync"
	"time"
)

// UpdateEvent mirrors Telegram's MTProto ordered update model (pts / qts / seq).
// Clients persist their latest pts and call GetDifference(sincePTS) on reconnect
// to guarantee zero dropped messages and strict causal ordering.
type UpdateEvent struct {
	PTS       int64       `json:"pts"`
	SEQ       int64       `json:"seq"`
	Type      string      `json:"type"` // new_message, edit_message, delete_message, read_history, reaction, typing, presence, story, call_signal, crypto_rotate
	ChatID    string      `json:"chat_id,omitempty"`
	Payload   interface{} `json:"payload"`
	Timestamp int64       `json:"timestamp"`
}

// UpdateLog maintains a bounded per-server ring log of ordered updates.
type UpdateLog struct {
	mu      sync.RWMutex
	pts     int64
	seq     int64
	events  []UpdateEvent
	maxKeep int
}

// NewUpdateLog constructs an UpdateLog keeping the most recent maxKeep events.
func NewUpdateLog(maxKeep int) *UpdateLog {
	if maxKeep <= 0 {
		maxKeep = 2000
	}
	return &UpdateLog{
		events:  make([]UpdateEvent, 0, 128),
		maxKeep: maxKeep,
	}
}

// Append records a new ordered update and assigns strictly monotonic PTS & SEQ values.
func (l *UpdateLog) Append(eventType, chatID string, payload interface{}) UpdateEvent {
	l.mu.Lock()
	defer l.mu.Unlock()
	l.pts++
	l.seq++
	ev := UpdateEvent{
		PTS:       l.pts,
		SEQ:       l.seq,
		Type:      eventType,
		ChatID:    chatID,
		Payload:   payload,
		Timestamp: time.Now().UnixMilli(),
	}
	l.events = append(l.events, ev)
	if len(l.events) > l.maxKeep {
		l.events = l.events[len(l.events)-l.maxKeep:]
	}
	return ev
}

// State returns the current global PTS and SEQ cursors.
func (l *UpdateLog) State() (pts int64, seq int64) {
	l.mu.RLock()
	defer l.mu.RUnlock()
	return l.pts, l.seq
}

// GetDifference returns all updates strictly newer than sincePTS, plus whether the client is too far behind (needsFullSync).
func (l *UpdateLog) GetDifference(sincePTS int64) (events []UpdateEvent, currentPTS int64, needsFullSync bool) {
	l.mu.RLock()
	defer l.mu.RUnlock()
	currentPTS = l.pts
	if len(l.events) == 0 || sincePTS >= currentPTS {
		return []UpdateEvent{}, currentPTS, false
	}
	if sincePTS > 0 && sincePTS < l.events[0].PTS-1 {
		return []UpdateEvent{}, currentPTS, true
	}
	out := make([]UpdateEvent, 0)
	for _, ev := range l.events {
		if ev.PTS > sincePTS {
			out = append(out, ev)
		}
	}
	return out, currentPTS, false
}
