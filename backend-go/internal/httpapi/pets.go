package httpapi

import (
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"

	"pawmi/internal/llm"
	"pawmi/internal/store"
)

type speciesInfo struct {
	Code           string `json:"code"`
	Name           string `json:"name"`
	DefaultPersona string `json:"default_persona"`
}

// 宠物物种目录（Flutter 领养 Part 1/3 使用；真实模型资源由 CDN 下发，脚手架用海报兜底）
func (s *Server) handleSpecies(c *gin.Context) {
	out := []speciesInfo{
		{Code: "cat", Name: "小猫咪", DefaultPersona: "cat_clingy"},
		{Code: "dog", Name: "小狗", DefaultPersona: "dog_lively"},
		{Code: "rabbit", Name: "小兔子", DefaultPersona: "rabbit_calm"},
		{Code: "hamster", Name: "小仓鼠", DefaultPersona: "hamster_foodie"},
		{Code: "fox", Name: "小狐狸", DefaultPersona: "fox_clever"},
		{Code: "penguin", Name: "小企鹅", DefaultPersona: "penguin_waddle"},
		{Code: "panda", Name: "小熊猫", DefaultPersona: "panda_sleepy"},
		{Code: "axolotl", Name: "美西螈", DefaultPersona: "axolotl_heal"},
	}
	c.JSON(http.StatusOK, gin.H{"species": out})
}

func (s *Server) handlePersonas(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"personas": s.store.Personas(c.Query("species"))})
}

type adoptAnniv struct {
	Type      string `json:"type"`
	Name      string `json:"name"`
	MonthDay  string `json:"month_day"`
	EventDate string `json:"event_date"`
}

type adoptReq struct {
	Species       string       `json:"species"`
	PersonaCode   string       `json:"persona_code"`
	PetName       string       `json:"pet_name"`
	OwnerNickname string       `json:"owner_nickname"`
	Birthday      string       `json:"birthday"`
	Timezone      string       `json:"timezone"`
	Region        string       `json:"region"`
	Anniversaries []adoptAnniv `json:"anniversaries"`
	ComfortStyle  []string     `json:"comfort_style"`
}

func (s *Server) handleAdopt(c *gin.Context, userID int64) {
	var req adoptReq
	if err := c.ShouldBindJSON(&req); err != nil || req.Species == "" || req.PetName == "" {
		fail(c, 400, "species and pet_name required")
		return
	}
	if _, err := s.store.PetOfUser(userID); err == nil {
		fail(c, http.StatusConflict, "pet already exists")
		return
	}
	personaCode := req.PersonaCode
	persona, err := s.store.PersonaByCode(personaCode)
	if err != nil || !persona.Enabled {
		if def := s.store.DefaultPersona(req.Species); def != nil {
			persona = def
			personaCode = def.Code
		} else {
			fail(c, 400, "persona not found")
			return
		}
	}
	loc := s.store.UserLoc(userID)
	if req.Timezone != "" {
		loc2 := req.Timezone
		_, _ = s.store.UpdateUser(userID, func(u *store.User) { u.Timezone = loc2 })
		loc = s.store.UserLoc(userID)
	}
	adoptedMD := time.Now().In(loc).Format("01-02")
	owner := req.OwnerNickname
	if owner == "" {
		owner = "小主人"
	}
	pet := s.store.CreatePet(&store.Pet{
		UserID: userID, Species: req.Species, Name: req.PetName, PersonaCode: personaCode,
		OwnerNickname: owner, AdoptedDate: adoptedMD, Background: "bluehour",
	})

	// 结构化记忆种子
	u, _ := s.store.UserByID(userID)
	_ = u
	if req.Birthday != "" {
		bd := normalizeMonthDay(req.Birthday)
		s.store.AddAnniversary(&store.Anniversary{UserID: userID, Type: "birthday", Name: "我的生日", MonthDay: bd, RepeatRule: "yearly", FestivalEnabled: true, UnitPrice: 300})
		_, _ = s.store.UpdateUser(userID, func(x *store.User) { x.Birthday = bd })
	}
	s.store.AddAnniversary(&store.Anniversary{UserID: userID, Type: "adoption", Name: "领养纪念日", MonthDay: adoptedMD, RepeatRule: "yearly", FestivalEnabled: true, UnitPrice: 200})
	for _, a := range req.Anniversaries {
		md := a.MonthDay
		if md == "" {
			md = normalizeMonthDay(a.EventDate)
		}
		if a.Name != "" && md != "" {
			s.store.AddAnniversary(&store.Anniversary{UserID: userID, Type: "custom", Name: a.Name, MonthDay: md, RepeatRule: "yearly", FestivalEnabled: true, UnitPrice: 200})
			if rule := s.store.Rule("anniversary_created"); rule != nil {
				_ = s.store.Award(userID, rule.Points, "anniversary_created", a.Name, fmt.Sprintf("anniv:%d:%s", userID, a.Name))
			}
		}
	}
	if len(req.ComfortStyle) > 0 {
		s.store.AddMemory(&store.Memory{UserID: userID, PetID: pet.ID, Type: "preference",
			Content: fmt.Sprintf("难过时希望被这样陪伴：%v", req.ComfortStyle), Importance: 4})
	}

	greeting := persona.Fallback
	if def := s.store.DefaultConfig(); def != nil {
		_ = def
	}
	// 欢迎积分（新用户登录已发 welcome_bonus 时此处幂等跳过；老用户直接领养也补发一次）
	pointsGranted := 0
	if rule := s.store.Rule("welcome_bonus"); rule != nil {
		if err := s.store.Award(userID, rule.Points, "welcome_bonus", "", fmt.Sprintf("welcome:%d", userID)); err == nil {
			pointsGranted = rule.Points
		}
	}
	c.JSON(http.StatusOK, gin.H{
		"pet": pet, "persona": persona, "points_granted": pointsGranted, "greeting": greeting,
	})
}

func (s *Server) handleMyPet(c *gin.Context, userID int64) {
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		c.JSON(http.StatusOK, gin.H{"pet": nil})
		return
	}
	persona, _ := s.store.PersonaByCode(pet.PersonaCode)
	c.JSON(http.StatusOK, gin.H{"pet": pet, "persona": persona})
}

func (s *Server) handlePatchPersona(c *gin.Context, userID int64) {
	var req struct {
		PersonaCode string `json:"persona_code"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		fail(c, 400, "bad json")
		return
	}
	persona, err := s.store.PersonaByCode(req.PersonaCode)
	if err != nil || !persona.Enabled {
		fail(c, 400, "persona not available")
		return
	}
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		fail(c, 404, "no pet")
		return
	}
	updated, _ := s.store.UpdatePet(pet.ID, func(p *store.Pet) { p.PersonaCode = req.PersonaCode })
	c.JSON(http.StatusOK, gin.H{"pet": updated, "persona": persona})
}

func (s *Server) handlePatchPetName(c *gin.Context, userID int64) {
	var req struct {
		Name string `json:"name"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Name == "" {
		fail(c, 400, "name required")
		return
	}
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		fail(c, 404, "no pet")
		return
	}
	updated, _ := s.store.UpdatePet(pet.ID, func(p *store.Pet) { p.Name = req.Name })
	c.JSON(http.StatusOK, updated)
}

func (s *Server) handlePatchOutfit(c *gin.Context, userID int64) {
	var req struct {
		Slot   string `json:"slot"`
		ItemID int64  `json:"item_id"` // 0=脱下
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Slot == "" {
		fail(c, 400, "slot required")
		return
	}
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		fail(c, 404, "no pet")
		return
	}
	earned := 0
	if req.ItemID > 0 {
		if !s.store.Owns(userID, req.ItemID) {
			fail(c, http.StatusForbidden, "item not owned")
			return
		}
		// 首次穿戴新单品奖励（幂等键）
		if pet.Outfit == nil || pet.Outfit[req.Slot] != req.ItemID {
			if rule := s.store.Rule("outfit_change"); rule != nil {
				loc := s.store.UserLoc(userID)
				if s.store.TodayPointsByBiz(userID, "outfit_change", loc) < rule.DailyLimit {
					if err := s.store.Award(userID, rule.Points, "outfit_change", fmt.Sprintf("%d:%d", userID, req.ItemID),
						fmt.Sprintf("outfit:%d:%d:%s", userID, req.ItemID, time.Now().In(loc).Format("2006-01-02"))); err == nil {
						earned = rule.Points
					}
				}
			}
		}
	}
	updated, _ := s.store.UpdatePet(pet.ID, func(p *store.Pet) {
		if req.ItemID == 0 {
			delete(p.Outfit, req.Slot)
		} else {
			p.Outfit[req.Slot] = req.ItemID
		}
	})
	c.JSON(http.StatusOK, gin.H{"pet": updated, "points_earned": earned})
}

func (s *Server) handlePatchBackground(c *gin.Context, userID int64) {
	var req struct {
		Background string `json:"background"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Background == "" {
		fail(c, 400, "background required")
		return
	}
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		fail(c, 404, "no pet")
		return
	}
	updated, _ := s.store.UpdatePet(pet.ID, func(p *store.Pet) { p.Background = req.Background })
	c.JSON(http.StatusOK, updated)
}

var interactLines = map[string][]string{
	"cat_clingy":     {"蹭蹭……就一下，再一下嘛", "摸摸头，好不好？", "哎呀——好开心！"},
	"cat_cool":       {"……（轻轻靠过来）", "嗯。摸一下，就一下。"},
	"dog_lively":     {"嘿嘿！看见你啦，今天也要开心哦！", "尾巴摇到停不下来啦！"},
	"rabbit_calm":    {"嗯？我在听哦。", "（微微歪头）继续说吧。"},
	"hamster_foodie": {"哎呀——陪我吃口瓜子再聊嘛", "唔……脸颊鼓起来啦。"},
}

func (s *Server) handleInteract(c *gin.Context, userID int64) {
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		fail(c, 404, "no pet")
		return
	}
	lines := interactLines[pet.PersonaCode]
	if len(lines) == 0 {
		lines = []string{"蹭蹭……"}
	}
	line := lines[int(time.Now().UnixNano())%len(lines)]
	earned := 0
	if rule := s.store.Rule("pet_interact"); rule != nil {
		// 客户端负责 30s 冷却展示；服务端以日上限 + 请求幂等键中的秒级时间桶防刷
		loc := s.store.UserLoc(userID)
		if s.store.TodayPointsByBiz(userID, "pet_interact", loc) < rule.DailyLimit {
			bucket := time.Now().Unix() / 30
			key := fmt.Sprintf("interact:%d:%d", userID, bucket)
			if err := s.store.Award(userID, rule.Points, "pet_interact", key, key); err == nil {
				earned = rule.Points
			}
		}
	}
	_, _ = s.store.UpdatePet(pet.ID, func(p *store.Pet) { p.Interactions++ })
	c.JSON(http.StatusOK, gin.H{"line": line, "points_earned": earned, "clip": clipFor(pet.PersonaCode)})
}

func clipFor(personaCode string) string {
	switch personaCode {
	case "cat_cool":
		return "interact_tilt"
	case "dog_lively":
		return "interact_wag"
	case "rabbit_calm":
		return "interact_tilt"
	case "hamster_foodie":
		return "interact_roll"
	default:
		return "interact_nuzzle"
	}
}

func (s *Server) handleMood(c *gin.Context, userID int64) {
	var req struct {
		Mood string `json:"mood"`
	}
	_ = c.ShouldBindJSON(&req)
	loc := s.store.UserLoc(userID)
	today := time.Now().In(loc).Format("2006-01-02")
	earned := 0
	if rule := s.store.Rule("daily_mood"); rule != nil {
		if err := s.store.Award(userID, rule.Points, "daily_mood", today, fmt.Sprintf("mood:%d:%s", userID, today)); err == nil {
			earned = rule.Points
		}
	}
	if req.Mood != "" {
		if pet, err := s.store.PetOfUser(userID); err == nil {
			s.store.AddMemory(&store.Memory{UserID: userID, PetID: pet.ID, Type: "emotion", Content: "今日心情：" + req.Mood, Importance: 2})
		}
	}
	c.JSON(http.StatusOK, gin.H{"points_earned": earned})
}

var _ = llm.MockReply
