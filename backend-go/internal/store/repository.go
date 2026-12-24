package store

import "time"

// Repository 是存储层契约：内存实现（New，脚手架/测试默认）与 PostgreSQL 实现
// （internal/store/pgstore，DATABASE_URL 存在时启用）必须同时满足。
// httpapi 只依赖本接口，替换存储 = 换实现，不改 handler。
type Repository interface {
	// 用户
	LoginOrCreate(phone, nickname, tz, region string) *User
	UserByID(id int64) (*User, error)
	UpdateUser(id int64, fn func(*User)) (*User, error)
	AllUsers() []*User
	UserLoc(userID int64) *time.Location

	// 积分账本
	Award(userID int64, delta int, bizType, bizID, idemKey string) error
	TryDeduct(userID int64, amount int, bizType, bizID, idemKey string) (bool, error)
	Ledgers(userID int64) []*Ledger
	TodayPointsByBiz(userID int64, bizType string, loc *time.Location) int
	Rule(code string) *PointRule
	AllRules() []*PointRule
	SaveRule(code string, points, dailyLimit int)

	// 宠物
	CreatePet(p *Pet) *Pet
	PetOfUser(userID int64) (*Pet, error)
	UpdatePet(petID int64, fn func(*Pet)) (*Pet, error)
	AllPets() []*Pet

	// 人设 / AI 配置
	Personas(species string) []*Persona
	PersonaByCode(code string) (*Persona, error)
	SavePersona(p *Persona) *Persona
	DefaultPersona(species string) *Persona
	Models() []*AIModel
	SaveModel(m *AIModel) *AIModel
	Configs() []*AIConfig
	SaveConfig(c *AIConfig) *AIConfig
	DefaultConfig() *AIConfig

	// 商店 / 背包
	Items(onSaleOnly bool, now time.Time) []*ShopItem
	ItemByID(id int64) (*ShopItem, error)
	SaveItem(it *ShopItem) *ShopItem
	Owns(userID, itemID int64) bool
	GrantItem(userID, itemID int64)
	Inventory(userID int64) []*ShopItem

	// 对话 / 记忆
	ConversationFor(userID, petID int64) *Conversation
	AppendMessage(convID int64, role, content string, flagged, crisis bool) *Message
	AllConversations() []*Conversation
	FlaggedMessages() []Message
	AddMemory(m *Memory) *Memory
	Memories(userID int64) []*Memory
	DeleteMemory(userID, id int64) error

	// 纪念日 / 订阅 / 节日
	AddAnniversary(a *Anniversary) *Anniversary
	Anniversaries(userID int64) []*Anniversary
	UpdateAnniversary(userID, id int64, fn func(*Anniversary)) (*Anniversary, error)
	DeleteAnniversary(userID, id int64) error
	Subscription(userID int64) *Subscription
	SaveSubscription(sub *Subscription)
	Holidays(region string) []*Holiday
	SaveHoliday(h *Holiday) *Holiday
	Templates() []*FestivalTemplate
	SaveTemplate(t *FestivalTemplate) *FestivalTemplate
	TemplateFor(eventType string) *FestivalTemplate
	Gifts(userID int64) []*Gift
	MarkGiftRead(userID, giftID int64) error
	ScanFestivals() []*Gift
	SetGiftBlessing(giftID int64, text string)

	// 安全 / 系统
	SafetyWords() []*SafetyWord
	SaveSafetyWord(w *SafetyWord) *SafetyWord
	DeleteSafetyWord(id int64)
	Settings() SystemSettings
	SaveSettings(st SystemSettings)
}

// 编译期断言：内存实现满足契约（PG 实现在 pgstore 子包另行断言）。
var _ Repository = (*Store)(nil)
