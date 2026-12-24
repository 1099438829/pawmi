// Package pgstore 是 store.Repository 的 PostgreSQL 实现。
// 建表脚本在 migrations/（go:embed 内嵌，服务启动自动按版本执行）；
// 表为空时用与内存实现相同的种子数据初始化（store.New() 给出的全量数据）。
package pgstore

import (
	"context"
	"database/sql"
	"embed"
	"fmt"
	"log"
	"sort"
	"strconv"
	"strings"
	"time"

	_ "github.com/jackc/pgx/v5/stdlib"

	"pawmi/internal/store"
)

//go:embed migrations/*.sql
var migrationsFS embed.FS

type PgStore struct {
	db *sql.DB
}

var _ store.Repository = (*PgStore)(nil)

// Open 连接 PG、执行迁移、空库时写入种子数据。dsn 例：
// postgres://pawmi:pawmi@localhost:5432/pawmi?sslmode=disable
func Open(dsn string) (*PgStore, error) {
	db, err := sql.Open("pgx", dsn)
	if err != nil {
		return nil, err
	}
	db.SetMaxOpenConns(10)
	db.SetMaxIdleConns(5)
	db.SetConnMaxLifetime(30 * time.Minute)

	// 拨号重试（容器编排中 DB 可能晚于应用就绪）
	var pingErr error
	for i := 0; i < 15; i++ {
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		pingErr = db.PingContext(ctx)
		cancel()
		if pingErr == nil {
			break
		}
		time.Sleep(700 * time.Millisecond)
	}
	if pingErr != nil {
		db.Close()
		return nil, fmt.Errorf("ping postgres: %w", pingErr)
	}

	s := &PgStore{db: db}
	if err := s.migrate(); err != nil {
		db.Close()
		return nil, fmt.Errorf("migrate: %w", err)
	}
	if err := s.ensureSeed(); err != nil {
		db.Close()
		return nil, fmt.Errorf("seed: %w", err)
	}
	log.Printf("[pgstore] connected, schema ready")
	return s, nil
}

func (s *PgStore) Close() error { return s.db.Close() }

func (s *PgStore) migrate() error {
	if _, err := s.db.Exec(`CREATE TABLE IF NOT EXISTS schema_migrations (
		version INT PRIMARY KEY, name TEXT NOT NULL, applied_at TIMESTAMPTZ NOT NULL DEFAULT now())`); err != nil {
		return err
	}
	applied := map[int]bool{}
	rows, err := s.db.Query(`SELECT version FROM schema_migrations`)
	if err != nil {
		return err
	}
	for rows.Next() {
		var v int
		if err := rows.Scan(&v); err != nil {
			rows.Close()
			return err
		}
		applied[v] = true
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}

	entries, err := migrationsFS.ReadDir("migrations")
	if err != nil {
		return err
	}
	names := []string{}
	for _, e := range entries {
		if strings.HasSuffix(e.Name(), ".sql") {
			names = append(names, e.Name())
		}
	}
	sort.Strings(names)

	for _, name := range names {
		verStr, _, _ := strings.Cut(name, "_")
		ver, err := strconv.Atoi(verStr)
		if err != nil || applied[ver] {
			continue
		}
		content, err := migrationsFS.ReadFile("migrations/" + name)
		if err != nil {
			return err
		}
		tx, err := s.db.Begin()
		if err != nil {
			return err
		}
		// 按分号切分语句逐条执行（迁移脚本约定：字符串字面量内不出现分号）
		for _, stmt := range strings.Split(string(content), ";") {
			stmt = strings.TrimSpace(stmt)
			if stmt == "" {
				continue
			}
			if _, err := tx.Exec(stmt); err != nil {
				tx.Rollback()
				return fmt.Errorf("migration %s: %w", name, err)
			}
		}
		if _, err := tx.Exec(`INSERT INTO schema_migrations(version, name) VALUES($1,$2)`, ver, name); err != nil {
			tx.Rollback()
			return err
		}
		if err := tx.Commit(); err != nil {
			return err
		}
		log.Printf("[pgstore] applied migration %s", name)
	}
	return nil
}

func parseNullTime(s string) sql.NullTime {
	if s == "" {
		return sql.NullTime{}
	}
	t, err := time.Parse(time.RFC3339, s)
	if err != nil {
		return sql.NullTime{}
	}
	return sql.NullTime{Time: t, Valid: true}
}

func fmtNullTime(nt sql.NullTime) string {
	if !nt.Valid {
		return ""
	}
	return nt.Time.Format(time.RFC3339)
}

func locOf(tz string) *time.Location {
	if tz == "" {
		tz = "Asia/Shanghai"
	}
	loc, err := time.LoadLocation(tz)
	if err != nil {
		return time.UTC
	}
	return loc
}

// ensureSeed 幂等补种：人设/商品/积分规则/节假日日历按唯一键每次启动补齐（新增物种与商品
// 自动落库，老库平滑升级不重复插入）；节日模板与 AI 模型/配置/安全词仅表为空时写入；
// 系统设置为单行幂等插入。数据源头为内存种子 store.New()，与内存实现完全一致。
func (s *PgStore) ensureSeed() error {
	mem := store.New()
	tx, err := s.db.Begin()
	if err != nil {
		return err
	}
	defer tx.Rollback()

	for _, p := range mem.Personas("") {
		_, err := tx.Exec(`INSERT INTO pet_personas
			(persona_code,name,tagline,example,species,prompt_text,temperature,max_output_tokens,is_default,enabled,fallback_greeting)
			VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) ON CONFLICT(persona_code) DO NOTHING`,
			p.Code, p.Name, p.Tagline, p.Example, p.Species, p.PromptText, p.Temperature, p.MaxTokens, p.IsDefault, p.Enabled, p.Fallback)
		if err != nil {
			return err
		}
	}
	for _, it := range mem.Items(false, time.Now()) {
		_, err := tx.Exec(`INSERT INTO shop_items
			(item_code,name,category,slot,price_points,is_limited,on_sale_at,off_sale_at,enabled,emoji)
			VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) ON CONFLICT(item_code) DO NOTHING`,
			it.Code, it.Name, it.Category, it.Slot, it.Price, it.Limited, parseNullTime(it.OnSaleAt), parseNullTime(it.OffSaleAt), it.Enabled, it.Emoji)
		if err != nil {
			return err
		}
	}
	for _, r := range mem.AllRules() {
		_, err := tx.Exec(`INSERT INTO point_rules(rule_code,name,points_value,daily_limit,enabled)
			VALUES($1,$2,$3,$4,$5) ON CONFLICT(rule_code) DO NOTHING`, r.Code, r.Name, r.Points, r.DailyLimit, r.Enabled)
		if err != nil {
			return err
		}
	}
	for _, h := range mem.Holidays("") {
		_, err := tx.Exec(`INSERT INTO holiday_calendar(region,date,name,enabled)
			VALUES($1,$2,$3,$4) ON CONFLICT(region,date) DO NOTHING`, h.Region, h.Date, h.Name, h.Enabled)
		if err != nil {
			return err
		}
	}

	var nTemplates, nModels int
	if err := tx.QueryRow(`SELECT count(*) FROM festival_templates`).Scan(&nTemplates); err != nil {
		return err
	}
	if err := tx.QueryRow(`SELECT count(*) FROM ai_models`).Scan(&nModels); err != nil {
		return err
	}
	if nTemplates == 0 {
		for _, t := range mem.Templates() {
			_, err := tx.Exec(`INSERT INTO festival_templates(event_type,holiday_name,gift_asset_code,price_points,prompt_append,fallback_text)
				VALUES($1,$2,$3,$4,$5,$6)`, t.EventType, t.HolidayName, t.GiftAssetCode, t.Price, t.PromptAppend, t.Fallback)
			if err != nil {
				return err
			}
		}
	}
	if nModels == 0 {
		modelIDMap := map[int64]int64{}
		for _, m := range mem.Models() {
			var newID int64
			err := tx.QueryRow(`INSERT INTO ai_models(provider,model_name,base_url,api_key_masked,enabled,is_default)
				VALUES($1,$2,$3,$4,$5,$6) RETURNING id`, m.Provider, m.ModelName, m.BaseURL, m.APIKeyMask, m.Enabled, m.IsDefault).Scan(&newID)
			if err != nil {
				return err
			}
			modelIDMap[m.ID] = newID
		}
		for _, c := range mem.Configs() {
			_, err := tx.Exec(`INSERT INTO ai_configs(name,model_id,temperature,top_p,max_output_tokens,context_turns,stream_enabled,daily_chat_limit,enabled,is_default)
				VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`, c.Name, modelIDMap[c.ModelID], c.Temperature, c.TopP, c.MaxTokens, c.ContextTurns, c.Stream, c.DailyChatLimit, c.Enabled, c.IsDefault)
			if err != nil {
				return err
			}
		}
		for _, w := range mem.SafetyWords() {
			_, err := tx.Exec(`INSERT INTO safety_words(word,level,replacement,enabled) VALUES($1,$2,$3,$4)`,
				w.Word, w.Level, w.Replacement, w.Enabled)
			if err != nil {
				return err
			}
		}
	}
	st := mem.Settings()
	_, err = tx.Exec(`INSERT INTO system_settings(id,disclaimer,crisis_hotline_hk,crisis_hotline_cn,crisis_hotline_other,push_birthday_template)
		VALUES(1,$1,$2,$3,$4,$5) ON CONFLICT(id) DO NOTHING`,
		st.Disclaimer, st.CrisisHotlineHK, st.CrisisHotlineCN, st.CrisisHotlineOther, st.PushBirthday)
	if err != nil {
		return err
	}
	return tx.Commit()
}
