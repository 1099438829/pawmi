package pgstore

import (
	"database/sql"
	"encoding/json"
	"errors"
	"time"

	"pawmi/internal/store"
)

const petCols = `id, user_id, species, name, persona_code, owner_nickname, COALESCE(adopted_date,''), outfit, background, interactions, chat_count, created_at`

func scanPet(s interface{ Scan(dest ...any) error }) (*store.Pet, error) {
	var p store.Pet
	var outfitRaw []byte
	if err := s.Scan(&p.ID, &p.UserID, &p.Species, &p.Name, &p.PersonaCode, &p.OwnerNickname,
		&p.AdoptedDate, &outfitRaw, &p.Background, &p.Interactions, &p.ChatCount, &p.CreatedAt); err != nil {
		return nil, err
	}
	p.Outfit = map[string]int64{}
	if len(outfitRaw) > 0 {
		_ = json.Unmarshal(outfitRaw, &p.Outfit)
	}
	return &p, nil
}

func marshalOutfit(m map[string]int64) []byte {
	if m == nil {
		m = map[string]int64{}
	}
	b, _ := json.Marshal(m)
	return b
}

func (s *PgStore) CreatePet(p *store.Pet) *store.Pet {
	err := s.db.QueryRow(`INSERT INTO pets(user_id,species,name,persona_code,owner_nickname,adopted_date,outfit,background)
		VALUES($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id, created_at`,
		p.UserID, p.Species, p.Name, p.PersonaCode, p.OwnerNickname, nullStr(p.AdoptedDate), marshalOutfit(p.Outfit), p.Background).
		Scan(&p.ID, &p.CreatedAt)
	if err != nil {
		return p
	}
	if p.Outfit == nil {
		p.Outfit = map[string]int64{}
	}
	return p
}

func (s *PgStore) queryPet(query string, args ...any) (*store.Pet, error) {
	p, err := scanPet(s.db.QueryRow(query, args...))
	if errors.Is(err, sql.ErrNoRows) {
		return nil, store.ErrNotFound
	}
	return p, err
}

func (s *PgStore) PetOfUser(userID int64) (*store.Pet, error) {
	return s.queryPet(`SELECT `+petCols+` FROM pets WHERE user_id=$1 ORDER BY id LIMIT 1`, userID)
}

func (s *PgStore) UpdatePet(petID int64, fn func(*store.Pet)) (*store.Pet, error) {
	p, err := s.queryPet(`SELECT `+petCols+` FROM pets WHERE id=$1`, petID)
	if err != nil {
		return nil, err
	}
	fn(p)
	_, err = s.db.Exec(`UPDATE pets SET species=$2, name=$3, persona_code=$4, owner_nickname=$5,
		adopted_date=$6, outfit=$7, background=$8, interactions=$9, chat_count=$10 WHERE id=$1`,
		petID, p.Species, p.Name, p.PersonaCode, p.OwnerNickname, nullStr(p.AdoptedDate),
		marshalOutfit(p.Outfit), p.Background, p.Interactions, p.ChatCount)
	if err != nil {
		return nil, err
	}
	return s.queryPet(`SELECT `+petCols+` FROM pets WHERE id=$1`, petID)
}

func (s *PgStore) AllPets() []*store.Pet {
	rows, err := s.db.Query(`SELECT ` + petCols + ` FROM pets ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Pet{}
	for rows.Next() {
		if p, err := scanPet(rows); err == nil {
			out = append(out, p)
		}
	}
	return out
}

// ---- 人设 ----

const personaCols = `id, persona_code, name, tagline, example, species, prompt_text, temperature, max_output_tokens, is_default, enabled, fallback_greeting`

func scanPersona(s interface{ Scan(dest ...any) error }) (*store.Persona, error) {
	var p store.Persona
	if err := s.Scan(&p.ID, &p.Code, &p.Name, &p.Tagline, &p.Example, &p.Species, &p.PromptText,
		&p.Temperature, &p.MaxTokens, &p.IsDefault, &p.Enabled, &p.Fallback); err != nil {
		return nil, err
	}
	return &p, nil
}

func (s *PgStore) Personas(species string) []*store.Persona {
	rows, err := s.db.Query(`SELECT `+personaCols+` FROM pet_personas
		WHERE enabled AND ($1 = '' OR species = $1) ORDER BY is_default DESC, id`, species)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Persona{}
	for rows.Next() {
		if p, err := scanPersona(rows); err == nil {
			out = append(out, p)
		}
	}
	return out
}

func (s *PgStore) PersonaByCode(code string) (*store.Persona, error) {
	p, err := scanPersona(s.db.QueryRow(`SELECT `+personaCols+` FROM pet_personas WHERE persona_code=$1`, code))
	if errors.Is(err, sql.ErrNoRows) {
		return nil, store.ErrNotFound
	}
	return p, err
}

func (s *PgStore) SavePersona(p *store.Persona) *store.Persona {
	err := s.db.QueryRow(`INSERT INTO pet_personas
		(persona_code,name,tagline,example,species,prompt_text,temperature,max_output_tokens,is_default,enabled,fallback_greeting)
		VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
		ON CONFLICT(persona_code) DO UPDATE SET name=EXCLUDED.name, tagline=EXCLUDED.tagline, example=EXCLUDED.example,
		species=EXCLUDED.species, prompt_text=EXCLUDED.prompt_text, temperature=EXCLUDED.temperature,
		max_output_tokens=EXCLUDED.max_output_tokens, is_default=EXCLUDED.is_default, enabled=EXCLUDED.enabled,
		fallback_greeting=EXCLUDED.fallback_greeting
		RETURNING id`,
		p.Code, p.Name, p.Tagline, p.Example, p.Species, p.PromptText, p.Temperature, p.MaxTokens, p.IsDefault, p.Enabled, p.Fallback).
		Scan(&p.ID)
	if err != nil {
		return p
	}
	cp := *p
	return &cp
}

func (s *PgStore) DefaultPersona(species string) *store.Persona {
	list := s.Personas(species)
	for _, p := range list {
		if p.IsDefault {
			return p
		}
	}
	if len(list) > 0 {
		return list[0]
	}
	return nil
}

// ---- 商店 / 背包 ----

const itemCols = `id, item_code, name, category, slot, price_points, is_limited, on_sale_at, off_sale_at, enabled, emoji, asset_url`

func scanItem(s interface{ Scan(dest ...any) error }) (*store.ShopItem, error) {
	var it store.ShopItem
	var onSale, offSale sql.NullTime
	if err := s.Scan(&it.ID, &it.Code, &it.Name, &it.Category, &it.Slot, &it.Price, &it.Limited,
		&onSale, &offSale, &it.Enabled, &it.Emoji, &it.AssetURL); err != nil {
		return nil, err
	}
	it.OnSaleAt = fmtNullTime(onSale)
	it.OffSaleAt = fmtNullTime(offSale)
	return &it, nil
}

func (s *PgStore) Items(onSaleOnly bool, now time.Time) []*store.ShopItem {
	rows, err := s.db.Query(`SELECT ` + itemCols + ` FROM shop_items WHERE enabled ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.ShopItem{}
	for rows.Next() {
		it, err := scanItem(rows)
		if err != nil {
			continue
		}
		if onSaleOnly {
			if it.OnSaleAt != "" {
				if t, err := time.Parse(time.RFC3339, it.OnSaleAt); err == nil && now.Before(t) {
					continue
				}
			}
			if it.OffSaleAt != "" {
				if t, err := time.Parse(time.RFC3339, it.OffSaleAt); err == nil && now.After(t) {
					continue
				}
			}
		}
		out = append(out, it)
	}
	return out
}

func (s *PgStore) ItemByID(id int64) (*store.ShopItem, error) {
	it, err := scanItem(s.db.QueryRow(`SELECT `+itemCols+` FROM shop_items WHERE id=$1`, id))
	if errors.Is(err, sql.ErrNoRows) {
		return nil, store.ErrNotFound
	}
	return it, err
}

func (s *PgStore) SaveItem(it *store.ShopItem) *store.ShopItem {
	err := s.db.QueryRow(`INSERT INTO shop_items
		(item_code,name,category,slot,price_points,is_limited,on_sale_at,off_sale_at,enabled,emoji,asset_url)
		VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
		ON CONFLICT(item_code) DO UPDATE SET name=EXCLUDED.name, category=EXCLUDED.category, slot=EXCLUDED.slot,
		price_points=EXCLUDED.price_points, is_limited=EXCLUDED.is_limited, on_sale_at=EXCLUDED.on_sale_at,
		off_sale_at=EXCLUDED.off_sale_at, enabled=EXCLUDED.enabled, emoji=EXCLUDED.emoji, asset_url=EXCLUDED.asset_url
		RETURNING id`,
		it.Code, it.Name, it.Category, it.Slot, it.Price, it.Limited,
		parseNullTime(it.OnSaleAt), parseNullTime(it.OffSaleAt), it.Enabled, it.Emoji, it.AssetURL).
		Scan(&it.ID)
	if err != nil {
		return it
	}
	cp := *it
	return &cp
}

func (s *PgStore) Owns(userID, itemID int64) bool {
	var exists bool
	_ = s.db.QueryRow(`SELECT EXISTS(SELECT 1 FROM user_inventory WHERE user_id=$1 AND item_id=$2)`, userID, itemID).Scan(&exists)
	return exists
}

func (s *PgStore) GrantItem(userID, itemID int64) {
	_, _ = s.db.Exec(`INSERT INTO user_inventory(user_id,item_id) VALUES($1,$2) ON CONFLICT DO NOTHING`, userID, itemID)
}

func (s *PgStore) Inventory(userID int64) []*store.ShopItem {
	rows, err := s.db.Query(`SELECT i.id, i.item_code, i.name, i.category, i.slot, i.price_points, i.is_limited,
		i.on_sale_at, i.off_sale_at, i.enabled, i.emoji, i.asset_url
		FROM user_inventory u JOIN shop_items i ON i.id=u.item_id WHERE u.user_id=$1 ORDER BY i.id`, userID)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.ShopItem{}
	for rows.Next() {
		if it, err := scanItem(rows); err == nil {
			out = append(out, it)
		}
	}
	return out
}

// ---- AI 模型 / 配置 ----

func scanModel(s interface{ Scan(dest ...any) error }) (*store.AIModel, error) {
	var m store.AIModel
	if err := s.Scan(&m.ID, &m.Provider, &m.ModelName, &m.BaseURL, &m.APIKeyMask, &m.Enabled, &m.IsDefault); err != nil {
		return nil, err
	}
	return &m, nil
}

func (s *PgStore) Models() []*store.AIModel {
	rows, err := s.db.Query(`SELECT id,provider,model_name,base_url,api_key_masked,enabled,is_default FROM ai_models ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.AIModel{}
	for rows.Next() {
		if m, err := scanModel(rows); err == nil {
			out = append(out, m)
		}
	}
	return out
}

func (s *PgStore) SaveModel(m *store.AIModel) *store.AIModel {
	if m.ID > 0 {
		res, err := s.db.Exec(`UPDATE ai_models SET provider=$2,model_name=$3,base_url=$4,api_key_masked=$5,enabled=$6,is_default=$7 WHERE id=$1`,
			m.ID, m.Provider, m.ModelName, m.BaseURL, m.APIKeyMask, m.Enabled, m.IsDefault)
		if err == nil {
			if n, _ := res.RowsAffected(); n > 0 {
				cp := *m
				return &cp
			}
		}
	}
	_ = s.db.QueryRow(`INSERT INTO ai_models(provider,model_name,base_url,api_key_masked,enabled,is_default)
		VALUES($1,$2,$3,$4,$5,$6) RETURNING id`,
		m.Provider, m.ModelName, m.BaseURL, m.APIKeyMask, m.Enabled, m.IsDefault).Scan(&m.ID)
	cp := *m
	return &cp
}

func scanConfig(s interface{ Scan(dest ...any) error }) (*store.AIConfig, error) {
	var c store.AIConfig
	var modelID sql.NullInt64
	if err := s.Scan(&c.ID, &c.Name, &modelID, &c.Temperature, &c.TopP, &c.MaxTokens, &c.ContextTurns,
		&c.Stream, &c.DailyChatLimit, &c.Enabled, &c.IsDefault); err != nil {
		return nil, err
	}
	c.ModelID = modelID.Int64
	return &c, nil
}

const configCols = `id,name,model_id,temperature,top_p,max_output_tokens,context_turns,stream_enabled,daily_chat_limit,enabled,is_default`

func (s *PgStore) Configs() []*store.AIConfig {
	rows, err := s.db.Query(`SELECT ` + configCols + ` FROM ai_configs ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.AIConfig{}
	for rows.Next() {
		if c, err := scanConfig(rows); err == nil {
			out = append(out, c)
		}
	}
	return out
}

func nullInt64(v int64) sql.NullInt64 { return sql.NullInt64{Int64: v, Valid: v != 0} }

func (s *PgStore) SaveConfig(c *store.AIConfig) *store.AIConfig {
	if c.ID > 0 {
		res, err := s.db.Exec(`UPDATE ai_configs SET name=$2,model_id=$3,temperature=$4,top_p=$5,max_output_tokens=$6,
			context_turns=$7,stream_enabled=$8,daily_chat_limit=$9,enabled=$10,is_default=$11 WHERE id=$1`,
			c.ID, c.Name, nullInt64(c.ModelID), c.Temperature, c.TopP, c.MaxTokens, c.ContextTurns, c.Stream, c.DailyChatLimit, c.Enabled, c.IsDefault)
		if err == nil {
			if n, _ := res.RowsAffected(); n > 0 {
				cp := *c
				return &cp
			}
		}
	}
	_ = s.db.QueryRow(`INSERT INTO ai_configs(name,model_id,temperature,top_p,max_output_tokens,context_turns,stream_enabled,daily_chat_limit,enabled,is_default)
		VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
		c.Name, nullInt64(c.ModelID), c.Temperature, c.TopP, c.MaxTokens, c.ContextTurns, c.Stream, c.DailyChatLimit, c.Enabled, c.IsDefault).
		Scan(&c.ID)
	cp := *c
	return &cp
}

func (s *PgStore) DefaultConfig() *store.AIConfig {
	c, err := scanConfig(s.db.QueryRow(`SELECT `+configCols+` FROM ai_configs WHERE enabled ORDER BY is_default DESC, id LIMIT 1`))
	if err != nil {
		return &store.AIConfig{Temperature: 0.8, MaxTokens: 220, ContextTurns: 20, Stream: true}
	}
	return c
}
