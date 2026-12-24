package httpapi

import (
	"fmt"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"

	"pawmi/internal/store"
)

type loginReq struct {
	Phone    string `json:"phone"`
	Code     string `json:"code"` // 脚手架不校验验证码，生产接短信服务校验
	Nickname string `json:"nickname"`
	Timezone string `json:"timezone"`
	Region   string `json:"region"`
}

func (s *Server) handleLogin(c *gin.Context) {
	var req loginReq
	if err := c.ShouldBindJSON(&req); err != nil || req.Phone == "" {
		fail(c, http.StatusBadRequest, "phone required")
		return
	}
	isNew := false
	if _, err := s.findUserByPhone(req.Phone); err != nil {
		isNew = true
	}
	u := s.store.LoginOrCreate(req.Phone, req.Nickname, req.Timezone, req.Region)
	if isNew {
		if rule := s.store.Rule("welcome_bonus"); rule != nil {
			_ = s.store.Award(u.ID, rule.Points, "welcome_bonus", "", fmt.Sprintf("welcome:%d", u.ID))
		} else {
			_ = s.store.Award(u.ID, 300, "welcome_bonus", "", fmt.Sprintf("welcome:%d", u.ID))
		}
		u, _ = s.store.UserByID(u.ID)
	}
	// 每日登录积分（幂等键按用户时区日期）
	loc := s.store.UserLoc(u.ID)
	today := time.Now().In(loc).Format("2006-01-02")
	loginEarned := 0
	if rule := s.store.Rule("daily_login"); rule != nil {
		if err := s.store.Award(u.ID, rule.Points, "daily_login", today, fmt.Sprintf("daily_login:%d:%s", u.ID, today)); err == nil {
			loginEarned = rule.Points
			u, _ = s.store.UserByID(u.ID)
		}
	}
	c.JSON(http.StatusOK, gin.H{
		"token": s.userToken(u.ID), "is_new": isNew, "login_points_earned": loginEarned,
		"user": memberJSON(u),
	})
}

func (s *Server) findUserByPhone(phone string) (*store.User, error) {
	for _, u := range s.store.AllUsers() {
		if u.Phone == phone {
			return u, nil
		}
	}
	return nil, store.ErrNotFound
}

func (s *Server) handleMe(c *gin.Context, userID int64) {
	u, err := s.store.UserByID(userID)
	if err != nil {
		fail(c, 404, "user not found")
		return
	}
	c.JSON(http.StatusOK, memberJSON(u))
}

type patchMeReq struct {
	Nickname *string `json:"nickname"`
	Birthday *string `json:"birthday"` // YYYY-MM-DD 或 MM-DD
	Timezone *string `json:"timezone"`
	Region   *string `json:"region"`
}

func (s *Server) handlePatchMe(c *gin.Context, userID int64) {
	var req patchMeReq
	if err := c.ShouldBindJSON(&req); err != nil {
		fail(c, 400, "bad json")
		return
	}
	var bd string
	u, err := s.store.UpdateUser(userID, func(u *store.User) {
		if req.Nickname != nil {
			u.Nickname = *req.Nickname
		}
		if req.Birthday != nil {
			bd = normalizeMonthDay(*req.Birthday)
			u.Birthday = bd
		}
		if req.Timezone != nil {
			u.Timezone = *req.Timezone
		}
		if req.Region != nil {
			u.Region = *req.Region
		}
	})
	if err != nil {
		fail(c, 404, "user not found")
		return
	}
	// 同步生日纪念日（birthday 类型全局一条）
	if req.Birthday != nil {
		found := false
		for _, a := range s.store.Anniversaries(userID) {
			if a.Type == "birthday" {
				found = true
				_, _ = s.store.UpdateAnniversary(userID, a.ID, func(x *store.Anniversary) { x.MonthDay = bd })
			}
		}
		if !found && bd != "" {
			s.store.AddAnniversary(&store.Anniversary{UserID: userID, Type: "birthday", Name: "我的生日", MonthDay: bd, RepeatRule: "yearly", FestivalEnabled: true, UnitPrice: 300})
		}
	}
	c.JSON(http.StatusOK, memberJSON(u))
}

func (s *Server) handleMemoryOptIn(c *gin.Context, userID int64) {
	var req struct {
		MemoryOptIn bool `json:"memory_optin"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		fail(c, 400, "bad json")
		return
	}
	u, _ := s.store.UpdateUser(userID, func(u *store.User) { u.MemoryOptIn = req.MemoryOptIn })
	c.JSON(http.StatusOK, memberJSON(u))
}

// ---- 记忆 ----

func (s *Server) handleMemories(c *gin.Context, userID int64) {
	c.JSON(http.StatusOK, gin.H{"memories": s.store.Memories(userID)})
}

func (s *Server) handleCreateMemory(c *gin.Context, userID int64) {
	var req struct {
		Type       string `json:"type"`
		Content    string `json:"content"`
		Importance int    `json:"importance"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Content == "" {
		fail(c, 400, "content required")
		return
	}
	pet, _ := s.store.PetOfUser(userID)
	var petID int64
	if pet != nil {
		petID = pet.ID
	}
	m := s.store.AddMemory(&store.Memory{UserID: userID, PetID: petID, Type: req.Type, Content: req.Content, Importance: req.Importance})
	c.JSON(http.StatusOK, m)
}

func (s *Server) handleDeleteMemory(c *gin.Context, userID int64) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	if err := s.store.DeleteMemory(userID, id); err != nil {
		fail(c, 404, "memory not found")
		return
	}
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

// ---- 纪念日 ----

func (s *Server) handleAnniversaries(c *gin.Context, userID int64) {
	c.JSON(http.StatusOK, gin.H{"anniversaries": s.store.Anniversaries(userID)})
}

type anniversaryReq struct {
	Type            string `json:"type"`
	Name            string `json:"name"`
	MonthDay        string `json:"month_day"`
	EventDate       string `json:"event_date"` // 兼容前端传 YYYY-MM-DD
	RepeatRule      string `json:"repeat_rule"`
	FestivalEnabled *bool  `json:"festival_enabled"`
	UnitPrice       int    `json:"unit_price"`
}

func (s *Server) handleCreateAnniversary(c *gin.Context, userID int64) {
	var req anniversaryReq
	if err := c.ShouldBindJSON(&req); err != nil || req.Name == "" {
		fail(c, 400, "name required")
		return
	}
	md := req.MonthDay
	if md == "" {
		md = normalizeMonthDay(req.EventDate)
	}
	enabled := true
	if req.FestivalEnabled != nil {
		enabled = *req.FestivalEnabled
	}
	typ := req.Type
	if typ == "" {
		typ = "custom"
	}
	price := req.UnitPrice
	if price == 0 {
		price = 200
	}
	a := s.store.AddAnniversary(&store.Anniversary{
		UserID: userID, Type: typ, Name: req.Name, MonthDay: md,
		RepeatRule: "yearly", FestivalEnabled: enabled, UnitPrice: price,
	})
	if req.RepeatRule != "" {
		a, _ = s.store.UpdateAnniversary(userID, a.ID, func(x *store.Anniversary) { x.RepeatRule = req.RepeatRule })
	}
	// 录入纪念日奖励积分（每条一次，上限由规则总和控制）
	earned := 0
	if rule := s.store.Rule("anniversary_created"); rule != nil {
		loc := s.store.UserLoc(userID)
		if s.store.TodayPointsByBiz(userID, "anniversary_created", loc) < rule.DailyLimit {
			if err := s.store.Award(userID, rule.Points, "anniversary_created", strconv.FormatInt(a.ID, 10), fmt.Sprintf("anniv:%d", a.ID)); err == nil {
				earned = rule.Points
			}
		}
	}
	c.JSON(http.StatusOK, gin.H{"anniversary": a, "points_earned": earned})
}

func (s *Server) handlePatchAnniversary(c *gin.Context, userID int64) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	var req anniversaryReq
	if err := c.ShouldBindJSON(&req); err != nil {
		fail(c, 400, "bad json")
		return
	}
	a, err := s.store.UpdateAnniversary(userID, id, func(x *store.Anniversary) {
		if req.Name != "" {
			x.Name = req.Name
		}
		if req.MonthDay != "" {
			x.MonthDay = normalizeMonthDay(req.MonthDay)
		} else if req.EventDate != "" {
			x.MonthDay = normalizeMonthDay(req.EventDate)
		}
		if req.RepeatRule != "" {
			x.RepeatRule = req.RepeatRule
		}
		if req.FestivalEnabled != nil {
			x.FestivalEnabled = *req.FestivalEnabled
		}
		if req.UnitPrice > 0 {
			x.UnitPrice = req.UnitPrice
		}
	})
	if err != nil {
		fail(c, 404, "anniversary not found")
		return
	}
	c.JSON(http.StatusOK, a)
}

func (s *Server) handleDeleteAnniversary(c *gin.Context, userID int64) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	if err := s.store.DeleteAnniversary(userID, id); err != nil {
		fail(c, 404, "anniversary not found")
		return
	}
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

// ---- 节日订阅 / 礼物 ----

func (s *Server) handleSubscription(c *gin.Context, userID int64) {
	c.JSON(http.StatusOK, s.store.Subscription(userID))
}

func (s *Server) handleSaveSubscription(c *gin.Context, userID int64) {
	var sub store.Subscription
	if err := c.ShouldBindJSON(&sub); err != nil {
		fail(c, 400, "bad json")
		return
	}
	sub.UserID = userID
	if sub.BirthdayPrice == 0 {
		sub.BirthdayPrice = 300
	}
	if sub.AnniversaryPrice == 0 {
		sub.AnniversaryPrice = 200
	}
	if sub.HolidayPrice == 0 {
		sub.HolidayPrice = 150
	}
	s.store.SaveSubscription(&sub)
	c.JSON(http.StatusOK, &sub)
}

func (s *Server) handleGifts(c *gin.Context, userID int64) {
	c.JSON(http.StatusOK, gin.H{"gifts": s.store.Gifts(userID)})
}

func (s *Server) handleTodayGifts(c *gin.Context, userID int64) {
	loc := s.store.UserLoc(userID)
	today := time.Now().In(loc).Format("2006-01-02")
	out := []*store.Gift{}
	for _, g := range s.store.Gifts(userID) {
		if g.EventDate == today && !g.Read {
			out = append(out, g)
		}
	}
	c.JSON(http.StatusOK, gin.H{"gifts": out})
}

func (s *Server) handleReadGift(c *gin.Context, userID int64) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	if err := s.store.MarkGiftRead(userID, id); err != nil {
		fail(c, 404, "gift not found")
		return
	}
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

// ---- 积分 ----

func (s *Server) handleLedger(c *gin.Context, userID int64) {
	c.JSON(http.StatusOK, gin.H{"ledger": s.store.Ledgers(userID)})
}

func (s *Server) handleTodayProgress(c *gin.Context, userID int64) {
	loc := s.store.UserLoc(userID)
	rulePts := func(code string, def int) (int, int) {
		if r := s.store.Rule(code); r != nil {
			return r.Points, r.DailyLimit
		}
		return def, 0
	}
	_, chatLimit := rulePts("chat_message", 2)
	_, interactLimit := rulePts("pet_interact", 1)
	_, loginLimit := rulePts("daily_login", 20)
	_, moodLimit := rulePts("daily_mood", 10)
	c.JSON(http.StatusOK, gin.H{
		"date":           time.Now().In(loc).Format("2006-01-02"),
		"daily_login":    s.store.TodayPointsByBiz(userID, "daily_login", loc),
		"daily_login_limit": loginLimit,
		"chat_points":    s.store.TodayPointsByBiz(userID, "chat_message", loc),
		"chat_limit":     chatLimit,
		"interact_points": s.store.TodayPointsByBiz(userID, "pet_interact", loc),
		"interact_limit": interactLimit,
		"mood_points":    s.store.TodayPointsByBiz(userID, "daily_mood", loc),
		"mood_limit":     moodLimit,
	})
}
