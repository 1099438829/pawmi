// Package store 是 Pawmi 后端的内存存储层（脚手架实现）。
//
// 生产替换方式：保持本包对外方法签名不变，内部换成 PostgreSQL 实现
// （字段定义见 docs/03-后台字段表与接口清单.md 的 20 张表），
// points_ledger 的幂等键与 gift_instances.event_key 唯一约束在 DB 层同样成立。
package store

import (
	"errors"
	"sort"
	"sync"
	"time"
)

var (
	ErrNotFound        = errors.New("not found")
	ErrInsufficient    = errors.New("insufficient points")
	ErrDuplicate       = errors.New("duplicate idempotency key")
	ErrPersonaDisabled = errors.New("persona disabled")
)

type User struct {
	ID          int64     `json:"id"`
	Phone       string    `json:"phone,omitempty"`
	Nickname    string    `json:"nickname"`
	Birthday    string    `json:"birthday,omitempty"` // MM-DD
	Timezone    string    `json:"timezone"`
	Region      string    `json:"region"` // CN / HK / OTHER
	Points      int       `json:"points"`
	MemoryOptIn bool      `json:"memory_optin"`
	Status      string    `json:"status"` // active / banned
	CreatedAt   time.Time `json:"created_at"`
}

type Pet struct {
	ID            int64            `json:"id"`
	UserID        int64            `json:"user_id"`
	Species       string           `json:"species"` // cat/dog/rabbit/hamster
	Name          string           `json:"name"`
	PersonaCode   string           `json:"persona_code"`
	OwnerNickname string           `json:"owner_nickname"`
	AdoptedDate   string           `json:"adopted_date"` // MM-DD
	Outfit        map[string]int64 `json:"outfit"`       // slot -> item_id
	Background    string           `json:"background"`
	Interactions  int              `json:"interactions"`
	ChatCount     int              `json:"chat_count"`
	CreatedAt     time.Time        `json:"created_at"`
}

type Persona struct {
	ID          int64   `json:"id"`
	Code        string  `json:"persona_code"`
	Name        string  `json:"name"` // 粘人小猫咪
	Tagline     string  `json:"tagline"`
	Example     string  `json:"example"`
	Species     string  `json:"species"`
	PromptText  string  `json:"prompt_text"`
	Temperature float64 `json:"temperature"`
	MaxTokens   int     `json:"max_output_tokens"`
	IsDefault   bool    `json:"is_default"`
	Enabled     bool    `json:"enabled"`
	Fallback    string  `json:"fallback_greeting"`
}

type ShopItem struct {
	ID        int64  `json:"id"`
	Code      string `json:"item_code"`
	Name      string `json:"name"`
	Category  string `json:"category"` // outfit/headwear/collar/background/prop/limited
	Slot      string `json:"slot"`
	Price     int    `json:"price_points"`
	Limited   bool   `json:"is_limited"`
	OnSaleAt  string `json:"on_sale_at,omitempty"`  // RFC3339,空=立即
	OffSaleAt string `json:"off_sale_at,omitempty"` // RFC3339,空=长期
	Enabled   bool   `json:"enabled"`
	Emoji     string `json:"emoji"`
	AssetURL  string `json:"asset_url,omitempty"`
}

type AIModel struct {
	ID         int64  `json:"id"`
	Provider   string `json:"provider"`
	ModelName  string `json:"model_name"`
	BaseURL    string `json:"base_url"`
	APIKeyMask string `json:"api_key_masked"` // 永不回明文,仅掩码
	Enabled    bool   `json:"enabled"`
	IsDefault  bool   `json:"is_default"`
}

type AIConfig struct {
	ID             int64   `json:"id"`
	Name           string  `json:"name"`
	ModelID        int64   `json:"model_id"`
	Temperature    float64 `json:"temperature"`
	TopP           float64 `json:"top_p"`
	MaxTokens      int     `json:"max_output_tokens"`
	ContextTurns   int     `json:"context_turns"`
	Stream         bool    `json:"stream_enabled"`
	DailyChatLimit int     `json:"daily_chat_limit"`
	Enabled        bool    `json:"enabled"`
	IsDefault      bool    `json:"is_default"`
}

type Message struct {
	ID             int64     `json:"id"`
	ConversationID int64     `json:"conversation_id"`
	Role           string    `json:"role"` // user/assistant
	Content        string    `json:"content"`
	Flagged        bool      `json:"flagged"`
	Crisis         bool      `json:"crisis,omitempty"`
	CreatedAt      time.Time `json:"created_at"`
}

type Conversation struct {
	ID        int64     `json:"id"`
	UserID    int64     `json:"user_id"`
	PetID     int64     `json:"pet_id"`
	Messages  []Message `json:"messages"`
	CreatedAt time.Time `json:"created_at"`
}

type Memory struct {
	ID         int64  `json:"id"`
	UserID     int64  `json:"user_id"`
	PetID      int64  `json:"pet_id"`
	Type       string `json:"type"` // preference/event/person/emotion/date
	Content    string `json:"content"`
	Importance int    `json:"importance"`
}

type Anniversary struct {
	ID              int64  `json:"id"`
	UserID          int64  `json:"user_id"`
	Type            string `json:"type"` // birthday/adoption/custom
	Name            string `json:"name"`
	MonthDay        string `json:"month_day"` // MM-DD
	RepeatRule      string `json:"repeat_rule"`
	FestivalEnabled bool   `json:"festival_enabled"`
	UnitPrice       int    `json:"unit_price"`
}

type Subscription struct {
	UserID             int64 `json:"user_id"`
	BirthdayEnabled    bool  `json:"birthday_enabled"`
	AnniversaryEnabled bool  `json:"anniversary_enabled"`
	HolidayEnabled     bool  `json:"holiday_enabled"`
	BirthdayPrice      int   `json:"birthday_price"`
	AnniversaryPrice   int   `json:"anniversary_price"`
	HolidayPrice       int   `json:"holiday_price"`
}

type Holiday struct {
	ID      int64  `json:"id"`
	Region  string `json:"region"`
	Date    string `json:"date"` // YYYY-MM-DD
	Name    string `json:"name"`
	Enabled bool   `json:"enabled"`
}

type FestivalTemplate struct {
	ID            int64  `json:"id"`
	EventType     string `json:"event_type"` // birthday/anniversary/holiday
	HolidayName   string `json:"holiday_name,omitempty"`
	GiftAssetCode string `json:"gift_asset_code"`
	Price         int    `json:"price_points"`
	PromptAppend  string `json:"prompt_append"`
	Fallback      string `json:"fallback_text"`
}

type Gift struct {
	ID            int64     `json:"id"`
	EventKey      string    `json:"event_key"`
	UserID        int64     `json:"user_id"`
	PetID         int64     `json:"pet_id"`
	EventType     string    `json:"event_type"`
	EventDate     string    `json:"event_date"`
	GiftAssetCode string    `json:"gift_asset_code"` // none=降级普通祝福
	BlessingText  string    `json:"blessing_text"`
	Charged       bool      `json:"charged"`
	PushStatus    string    `json:"push_status"`
	Read          bool      `json:"read"`
	CreatedAt     time.Time `json:"created_at"`
}

type Ledger struct {
	ID             int64     `json:"id"`
	UserID         int64     `json:"user_id"`
	Delta          int       `json:"delta"`
	BalanceAfter   int       `json:"balance_after"`
	BizType        string    `json:"biz_type"`
	BizID          string    `json:"biz_id,omitempty"`
	IdempotencyKey string    `json:"idempotency_key"`
	Remark         string    `json:"remark,omitempty"`
	CreatedAt      time.Time `json:"created_at"`
}

type PointRule struct {
	Code       string `json:"rule_code"`
	Name       string `json:"name"`
	Points     int    `json:"points"`
	DailyLimit int    `json:"daily_limit"` // 0=不限次(按规则语义由 handler 解释)
	Enabled    bool   `json:"enabled"`
}

type SafetyWord struct {
	ID          int64  `json:"id"`
	Word        string `json:"word"`
	Level       string `json:"level"` // block/warn/replace
	Replacement string `json:"replacement,omitempty"`
	Enabled     bool   `json:"enabled"`
}

type SystemSettings struct {
	Disclaimer         string `json:"disclaimer"`
	CrisisHotlineHK    string `json:"crisis_hotline_hk"`
	CrisisHotlineCN    string `json:"crisis_hotline_cn"`
	CrisisHotlineOther string `json:"crisis_hotline_other"`
	PushBirthday       string `json:"push_birthday_template"`
}

type Store struct {
	mu sync.RWMutex

	users       map[int64]*User
	userByPhone map[string]int64
	pets        map[int64]*Pet
	petByUser   map[int64]int64

	personas   map[string]*Persona // by code
	personaSeq int64

	items     map[int64]*ShopItem
	itemSeq   int64
	inventory map[int64]map[int64]bool // userID -> itemID set

	models    map[int64]*AIModel
	modelSeq  int64
	configs   map[int64]*AIConfig
	configSeq int64

	convs   map[int64]*Conversation
	convSeq int64
	msgSeq  int64

	memories map[int64]*Memory
	memSeq   int64

	annivs   map[int64]*Anniversary
	annivSeq int64

	subs map[int64]*Subscription

	holidays    map[int64]*Holiday
	holidaySeq  int64
	templates   map[int64]*FestivalTemplate
	templateSeq int64

	gifts     map[int64]*Gift
	giftByKey map[string]int64
	giftSeq   int64

	ledgers    []*Ledger
	ledgerKeys map[string]bool
	ledgerSeq  int64

	rules       map[string]*PointRule
	safetyWords map[int64]*SafetyWord
	safetySeq   int64
	settings    SystemSettings

	userSeq int64
	petSeq  int64
}

func New() *Store {
	s := &Store{
		users: map[int64]*User{}, userByPhone: map[string]int64{},
		pets: map[int64]*Pet{}, petByUser: map[int64]int64{},
		personas: map[string]*Persona{},
		items:    map[int64]*ShopItem{}, inventory: map[int64]map[int64]bool{},
		models: map[int64]*AIModel{}, configs: map[int64]*AIConfig{},
		convs: map[int64]*Conversation{}, memories: map[int64]*Memory{},
		annivs: map[int64]*Anniversary{}, subs: map[int64]*Subscription{},
		holidays: map[int64]*Holiday{}, templates: map[int64]*FestivalTemplate{},
		gifts: map[int64]*Gift{}, giftByKey: map[string]int64{},
		ledgerKeys: map[string]bool{}, rules: map[string]*PointRule{},
		safetyWords: map[int64]*SafetyWord{},
	}
	s.seed()
	return s
}

// ---- 用户 ----

func (s *Store) LoginOrCreate(phone, nickname, tz, region string) *User {
	s.mu.Lock()
	defer s.mu.Unlock()
	if id, ok := s.userByPhone[phone]; ok {
		return s.users[id]
	}
	s.userSeq++
	if tz == "" {
		tz = "Asia/Shanghai"
	}
	if region == "" {
		region = "CN"
	}
	u := &User{ID: s.userSeq, Phone: phone, Nickname: nickname, Timezone: tz, Region: region,
		MemoryOptIn: true, Status: "active", CreatedAt: time.Now()}
	s.users[u.ID] = u
	s.userByPhone[phone] = u.ID
	s.subs[u.ID] = &Subscription{UserID: u.ID, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150}
	return u
}

func (s *Store) UserByID(id int64) (*User, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	u, ok := s.users[id]
	if !ok {
		return nil, ErrNotFound
	}
	cp := *u
	return &cp, nil
}

func (s *Store) UpdateUser(id int64, fn func(*User)) (*User, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	u, ok := s.users[id]
	if !ok {
		return nil, ErrNotFound
	}
	fn(u)
	cp := *u
	return &cp, nil
}

func (s *Store) AllUsers() []*User {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*User{}
	for _, u := range s.users {
		cp := *u
		out = append(out, &cp)
	}
	return out
}

// ---- 积分（账本只增不改，幂等键唯一；扣减防负）----

func (s *Store) addLedgerLocked(u *User, delta int, bizType, bizID, idemKey, remark string) error {
	if idemKey != "" {
		if s.ledgerKeys[idemKey] {
			return ErrDuplicate
		}
	}
	if u.Points+delta < 0 {
		return ErrInsufficient
	}
	u.Points += delta
	s.ledgerSeq++
	s.ledgers = append(s.ledgers, &Ledger{
		ID: s.ledgerSeq, UserID: u.ID, Delta: delta, BalanceAfter: u.Points,
		BizType: bizType, BizID: bizID, IdempotencyKey: idemKey, Remark: remark, CreatedAt: time.Now(),
	})
	if idemKey != "" {
		s.ledgerKeys[idemKey] = true
	}
	return nil
}

// Award 发放积分（幂等键重复时返回 ErrDuplicate，由上层视为已发放跳过）。
func (s *Store) Award(userID int64, delta int, bizType, bizID, idemKey string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	u, ok := s.users[userID]
	if !ok {
		return ErrNotFound
	}
	return s.addLedgerLocked(u, delta, bizType, bizID, idemKey, "")
}

// TryDeduct 余额充足才扣费（条件更新语义的内存实现），返回是否扣费成功。
func (s *Store) TryDeduct(userID int64, amount int, bizType, bizID, idemKey string) (bool, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	u, ok := s.users[userID]
	if !ok {
		return false, ErrNotFound
	}
	if u.Points < amount {
		return false, nil
	}
	if err := s.addLedgerLocked(u, -amount, bizType, bizID, idemKey, ""); err != nil {
		if errors.Is(err, ErrDuplicate) {
			return false, nil
		}
		return false, err
	}
	return true, nil
}

func (s *Store) Ledgers(userID int64) []*Ledger {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Ledger{}
	for _, l := range s.ledgers {
		if userID == 0 || l.UserID == userID {
			cp := *l
			out = append(out, &cp)
		}
	}
	return out
}

// TodayPointsByBiz 统计用户今日(用户时区)某业务已获积分,用于日上限频控与进度條。
func (s *Store) TodayPointsByBiz(userID int64, bizType string, loc *time.Location) int {
	s.mu.RLock()
	defer s.mu.RUnlock()
	today := time.Now().In(loc).Format("2006-01-02")
	sum := 0
	for _, l := range s.ledgers {
		if l.UserID == userID && l.BizType == bizType && l.Delta > 0 &&
			l.CreatedAt.In(loc).Format("2006-01-02") == today {
			sum += l.Delta
		}
	}
	return sum
}

func (s *Store) Rule(code string) *PointRule {
	s.mu.RLock()
	defer s.mu.RUnlock()
	if r, ok := s.rules[code]; ok && r.Enabled {
		cp := *r
		return &cp
	}
	return nil
}

func (s *Store) AllRules() []*PointRule {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*PointRule{}
	for _, r := range s.rules {
		cp := *r
		out = append(out, &cp)
	}
	return out
}

func (s *Store) SaveRule(code string, points, dailyLimit int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if r, ok := s.rules[code]; ok {
		r.Points = points
		r.DailyLimit = dailyLimit
	}
}

// ---- 宠物 ----

func (s *Store) CreatePet(p *Pet) *Pet {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.petSeq++
	p.ID = s.petSeq
	p.CreatedAt = time.Now()
	if p.Outfit == nil {
		p.Outfit = map[string]int64{}
	}
	s.pets[p.ID] = p
	s.petByUser[p.UserID] = p.ID
	return p
}

func (s *Store) PetOfUser(userID int64) (*Pet, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	id, ok := s.petByUser[userID]
	if !ok {
		return nil, ErrNotFound
	}
	cp := *s.pets[id]
	cp.Outfit = map[string]int64{}
	for k, v := range s.pets[id].Outfit {
		cp.Outfit[k] = v
	}
	return &cp, nil
}

func (s *Store) UpdatePet(petID int64, fn func(*Pet)) (*Pet, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	p, ok := s.pets[petID]
	if !ok {
		return nil, ErrNotFound
	}
	fn(p)
	cp := *p
	cp.Outfit = map[string]int64{}
	for k, v := range p.Outfit {
		cp.Outfit[k] = v
	}
	return &cp, nil
}

func (s *Store) AllPets() []*Pet {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Pet{}
	for _, p := range s.pets {
		cp := *p
		out = append(out, &cp)
	}
	return out
}

// ---- 人设 ----

func (s *Store) Personas(species string) []*Persona {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Persona{}
	for _, p := range s.personas {
		if !p.Enabled {
			continue
		}
		if species != "" && p.Species != species {
			continue
		}
		cp := *p
		out = append(out, &cp)
	}
	// 确定性顺序：默认人设优先、再按 id（与 pgstore 查询 ORDER BY is_default DESC, id 一致）
	sort.Slice(out, func(i, j int) bool {
		if out[i].IsDefault != out[j].IsDefault {
			return out[i].IsDefault
		}
		return out[i].ID < out[j].ID
	})
	return out
}

func (s *Store) PersonaByCode(code string) (*Persona, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	p, ok := s.personas[code]
	if !ok {
		return nil, ErrNotFound
	}
	cp := *p
	return &cp, nil
}

func (s *Store) SavePersona(p *Persona) *Persona {
	s.mu.Lock()
	defer s.mu.Unlock()
	if existing, ok := s.personas[p.Code]; ok {
		p.ID = existing.ID
	} else {
		s.personaSeq++
		p.ID = s.personaSeq
	}
	cp := *p
	s.personas[p.Code] = &cp
	return &cp
}

func (s *Store) DefaultPersona(species string) *Persona {
	for _, p := range s.Personas(species) {
		if p.IsDefault {
			return p
		}
	}
	list := s.Personas(species)
	if len(list) > 0 {
		return list[0]
	}
	return nil
}

// ---- 商店 ----

func (s *Store) Items(onSaleOnly bool, now time.Time) []*ShopItem {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*ShopItem{}
	for _, it := range s.items {
		if !it.Enabled {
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
		cp := *it
		out = append(out, &cp)
	}
	// 确定性顺序：按种子 id（与 pgstore ORDER BY id、前端 shopCatalog id 对齐）
	sort.Slice(out, func(i, j int) bool { return out[i].ID < out[j].ID })
	return out
}

func (s *Store) ItemByID(id int64) (*ShopItem, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	it, ok := s.items[id]
	if !ok {
		return nil, ErrNotFound
	}
	cp := *it
	return &cp, nil
}

func (s *Store) SaveItem(it *ShopItem) *ShopItem {
	s.mu.Lock()
	defer s.mu.Unlock()
	if it.ID == 0 {
		s.itemSeq++
		it.ID = s.itemSeq
	}
	cp := *it
	s.items[it.ID] = &cp
	return &cp
}

func (s *Store) Owns(userID, itemID int64) bool {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.inventory[userID][itemID]
}

func (s *Store) GrantItem(userID, itemID int64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.inventory[userID] == nil {
		s.inventory[userID] = map[int64]bool{}
	}
	s.inventory[userID][itemID] = true
}

func (s *Store) Inventory(userID int64) []*ShopItem {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*ShopItem{}
	for id := range s.inventory[userID] {
		if it, ok := s.items[id]; ok {
			cp := *it
			out = append(out, &cp)
		}
	}
	return out
}

// ---- AI 配置 ----

func (s *Store) Models() []*AIModel {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*AIModel{}
	for _, m := range s.models {
		cp := *m
		out = append(out, &cp)
	}
	return out
}
func (s *Store) SaveModel(m *AIModel) *AIModel {
	s.mu.Lock()
	defer s.mu.Unlock()
	if m.ID == 0 {
		s.modelSeq++
		m.ID = s.modelSeq
	}
	cp := *m
	s.models[m.ID] = &cp
	return &cp
}
func (s *Store) Configs() []*AIConfig {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*AIConfig{}
	for _, c := range s.configs {
		cp := *c
		out = append(out, &cp)
	}
	return out
}
func (s *Store) SaveConfig(c *AIConfig) *AIConfig {
	s.mu.Lock()
	defer s.mu.Unlock()
	if c.ID == 0 {
		s.configSeq++
		c.ID = s.configSeq
	}
	cp := *c
	s.configs[c.ID] = &cp
	return &cp
}
func (s *Store) DefaultConfig() *AIConfig {
	list := s.Configs()
	for _, c := range list {
		if c.IsDefault && c.Enabled {
			return c
		}
	}
	if len(list) > 0 {
		return list[0]
	}
	return &AIConfig{Temperature: 0.8, MaxTokens: 220, ContextTurns: 20, Stream: true}
}

// ---- 对话 / 记忆 ----

func (s *Store) ConversationFor(userID, petID int64) *Conversation {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, c := range s.convs {
		if c.UserID == userID && c.PetID == petID {
			return c
		}
	}
	s.convSeq++
	c := &Conversation{ID: s.convSeq, UserID: userID, PetID: petID, CreatedAt: time.Now()}
	s.convs[c.ID] = c
	return c
}

func (s *Store) AppendMessage(convID int64, role, content string, flagged, crisis bool) *Message {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.msgSeq++
	m := &Message{ID: s.msgSeq, ConversationID: convID, Role: role, Content: content,
		Flagged: flagged, Crisis: crisis, CreatedAt: time.Now()}
	if c, ok := s.convs[convID]; ok {
		c.Messages = append(c.Messages, *m)
	}
	return m
}

func (s *Store) AllConversations() []*Conversation {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Conversation{}
	for _, c := range s.convs {
		cp := *c
		cp.Messages = append([]Message{}, c.Messages...)
		out = append(out, &cp)
	}
	return out
}

func (s *Store) FlaggedMessages() []Message {
	out := []Message{}
	for _, c := range s.AllConversations() {
		for _, m := range c.Messages {
			if m.Flagged {
				out = append(out, m)
			}
		}
	}
	return out
}

func (s *Store) AddMemory(m *Memory) *Memory {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.memSeq++
	m.ID = s.memSeq
	cp := *m
	s.memories[m.ID] = &cp
	return &cp
}

func (s *Store) Memories(userID int64) []*Memory {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Memory{}
	for _, m := range s.memories {
		if m.UserID == userID {
			cp := *m
			out = append(out, &cp)
		}
	}
	return out
}

func (s *Store) DeleteMemory(userID, id int64) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	m, ok := s.memories[id]
	if !ok || m.UserID != userID {
		return ErrNotFound
	}
	delete(s.memories, id)
	return nil
}

// ---- 纪念日 / 订阅 / 节日 ----

func (s *Store) AddAnniversary(a *Anniversary) *Anniversary {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.annivSeq++
	a.ID = s.annivSeq
	cp := *a
	s.annivs[a.ID] = &cp
	return &cp
}
func (s *Store) Anniversaries(userID int64) []*Anniversary {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Anniversary{}
	for _, a := range s.annivs {
		if a.UserID == userID {
			cp := *a
			out = append(out, &cp)
		}
	}
	return out
}
func (s *Store) UpdateAnniversary(userID, id int64, fn func(*Anniversary)) (*Anniversary, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	a, ok := s.annivs[id]
	if !ok || a.UserID != userID {
		return nil, ErrNotFound
	}
	fn(a)
	cp := *a
	return &cp, nil
}
func (s *Store) DeleteAnniversary(userID, id int64) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	a, ok := s.annivs[id]
	if !ok || a.UserID != userID {
		return ErrNotFound
	}
	delete(s.annivs, id)
	return nil
}

func (s *Store) Subscription(userID int64) *Subscription {
	s.mu.RLock()
	defer s.mu.RUnlock()
	if sub, ok := s.subs[userID]; ok {
		cp := *sub
		return &cp
	}
	return &Subscription{UserID: userID, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150}
}
func (s *Store) SaveSubscription(sub *Subscription) {
	s.mu.Lock()
	defer s.mu.Unlock()
	cp := *sub
	s.subs[sub.UserID] = &cp
}

func (s *Store) Holidays(region string) []*Holiday {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Holiday{}
	for _, h := range s.holidays {
		if h.Enabled && (region == "" || h.Region == region) {
			cp := *h
			out = append(out, &cp)
		}
	}
	return out
}
func (s *Store) SaveHoliday(h *Holiday) *Holiday {
	s.mu.Lock()
	defer s.mu.Unlock()
	if h.ID == 0 {
		s.holidaySeq++
		h.ID = s.holidaySeq
	}
	cp := *h
	s.holidays[h.ID] = &cp
	return &cp
}
func (s *Store) Templates() []*FestivalTemplate {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*FestivalTemplate{}
	for _, t := range s.templates {
		cp := *t
		out = append(out, &cp)
	}
	return out
}
func (s *Store) SaveTemplate(t *FestivalTemplate) *FestivalTemplate {
	s.mu.Lock()
	defer s.mu.Unlock()
	if t.ID == 0 {
		s.templateSeq++
		t.ID = s.templateSeq
	}
	cp := *t
	s.templates[t.ID] = &cp
	return &cp
}
func (s *Store) TemplateFor(eventType string) *FestivalTemplate {
	for _, t := range s.Templates() {
		if t.EventType == eventType {
			return t
		}
	}
	return nil
}

func (s *Store) Gifts(userID int64) []*Gift {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*Gift{}
	for _, g := range s.gifts {
		if userID == 0 || g.UserID == userID {
			cp := *g
			out = append(out, &cp)
		}
	}
	return out
}

func (s *Store) MarkGiftRead(userID, giftID int64) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	g, ok := s.gifts[giftID]
	if !ok || g.UserID != userID {
		return ErrNotFound
	}
	g.Read = true
	return nil
}

// ---- 安全词 / 系统设置 ----

func (s *Store) SafetyWords() []*SafetyWord {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := []*SafetyWord{}
	for _, w := range s.safetyWords {
		cp := *w
		out = append(out, &cp)
	}
	return out
}
func (s *Store) SaveSafetyWord(w *SafetyWord) *SafetyWord {
	s.mu.Lock()
	defer s.mu.Unlock()
	if w.ID == 0 {
		s.safetySeq++
		w.ID = s.safetySeq
	}
	cp := *w
	s.safetyWords[w.ID] = &cp
	return &cp
}
func (s *Store) DeleteSafetyWord(id int64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.safetyWords, id)
}
func (s *Store) Settings() SystemSettings {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.settings
}
func (s *Store) SaveSettings(st SystemSettings) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.settings = st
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

func (s *Store) UserLoc(userID int64) *time.Location {
	u, err := s.UserByID(userID)
	if err != nil {
		return time.UTC
	}
	return locOf(u.Timezone)
}
