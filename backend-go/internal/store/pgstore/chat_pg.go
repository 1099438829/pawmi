package pgstore

import (
	"database/sql"

	"pawmi/internal/store"
)

func scanMessage(s interface{ Scan(dest ...any) error }) (*store.Message, error) {
	var m store.Message
	if err := s.Scan(&m.ID, &m.ConversationID, &m.Role, &m.Content, &m.Flagged, &m.Crisis, &m.CreatedAt); err != nil {
		return nil, err
	}
	return &m, nil
}

const messageCols = `id, conversation_id, role, content, flagged, crisis, created_at`

func (s *PgStore) loadMessages(convID int64) []store.Message {
	rows, err := s.db.Query(`SELECT `+messageCols+` FROM messages WHERE conversation_id=$1 ORDER BY id`, convID)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []store.Message{}
	for rows.Next() {
		if m, err := scanMessage(rows); err == nil {
			out = append(out, *m)
		}
	}
	return out
}

func (s *PgStore) ConversationFor(userID, petID int64) *store.Conversation {
	var c store.Conversation
	err := s.db.QueryRow(`SELECT id,user_id,pet_id,created_at FROM conversations
		WHERE user_id=$1 AND pet_id=$2 ORDER BY id LIMIT 1`, userID, petID).
		Scan(&c.ID, &c.UserID, &c.PetID, &c.CreatedAt)
	if err != nil {
		// 不存在则新建（MVP 单会话）
		err2 := s.db.QueryRow(`INSERT INTO conversations(user_id,pet_id) VALUES($1,$2) RETURNING id,created_at`,
			userID, petID).Scan(&c.ID, &c.CreatedAt)
		if err2 != nil {
			return &store.Conversation{UserID: userID, PetID: petID}
		}
		c.UserID = userID
		c.PetID = petID
	}
	c.Messages = s.loadMessages(c.ID)
	if c.Messages == nil {
		c.Messages = []store.Message{}
	}
	return &c
}

func (s *PgStore) AppendMessage(convID int64, role, content string, flagged, crisis bool) *store.Message {
	m := &store.Message{ConversationID: convID, Role: role, Content: content, Flagged: flagged, Crisis: crisis}
	err := s.db.QueryRow(`INSERT INTO messages(conversation_id,role,content,flagged,crisis)
		VALUES($1,$2,$3,$4,$5) RETURNING id, created_at`, convID, role, content, flagged, crisis).
		Scan(&m.ID, &m.CreatedAt)
	if err != nil {
		return m
	}
	return m
}

func (s *PgStore) AllConversations() []*store.Conversation {
	rows, err := s.db.Query(`SELECT id,user_id,pet_id,created_at FROM conversations ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Conversation{}
	ids := []int64{}
	for rows.Next() {
		var c store.Conversation
		if err := rows.Scan(&c.ID, &c.UserID, &c.PetID, &c.CreatedAt); err == nil {
			cp := c
			out = append(out, &cp)
			ids = append(ids, c.ID)
		}
	}
	rows.Close()
	for _, c := range out {
		c.Messages = s.loadMessages(c.ID)
		if c.Messages == nil {
			c.Messages = []store.Message{}
		}
	}
	return out
}

func (s *PgStore) FlaggedMessages() []store.Message {
	rows, err := s.db.Query(`SELECT ` + messageCols + ` FROM messages WHERE flagged ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []store.Message{}
	for rows.Next() {
		if m, err := scanMessage(rows); err == nil {
			out = append(out, *m)
		}
	}
	return out
}

// ---- 记忆 ----

func scanMemory(s interface{ Scan(dest ...any) error }) (*store.Memory, error) {
	var m store.Memory
	var petID sql.NullInt64
	if err := s.Scan(&m.ID, &m.UserID, &petID, &m.Type, &m.Content, &m.Importance); err != nil {
		return nil, err
	}
	m.PetID = petID.Int64
	return &m, nil
}

const memoryCols = `id, user_id, pet_id, type, content, importance`

func (s *PgStore) AddMemory(m *store.Memory) *store.Memory {
	var petArg any
	if m.PetID != 0 {
		petArg = m.PetID
	}
	_ = s.db.QueryRow(`INSERT INTO memories(user_id,pet_id,type,content,importance)
		VALUES($1,$2,$3,$4,$5) RETURNING id`, m.UserID, petArg, m.Type, m.Content, m.Importance).Scan(&m.ID)
	cp := *m
	return &cp
}

func (s *PgStore) Memories(userID int64) []*store.Memory {
	rows, err := s.db.Query(`SELECT `+memoryCols+` FROM memories WHERE user_id=$1 ORDER BY id`, userID)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Memory{}
	for rows.Next() {
		if m, err := scanMemory(rows); err == nil {
			out = append(out, m)
		}
	}
	return out
}

func (s *PgStore) DeleteMemory(userID, id int64) error {
	res, err := s.db.Exec(`DELETE FROM memories WHERE id=$1 AND user_id=$2`, id, userID)
	if err != nil {
		return err
	}
	n, _ := res.RowsAffected()
	if n == 0 {
		return store.ErrNotFound
	}
	return nil
}
