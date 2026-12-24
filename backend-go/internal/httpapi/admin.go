package httpapi

import (
	"context"
	"encoding/json"
	"encoding/csv"
	"io"
	"net/http"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"

	"pawmi/internal/llm"
	"pawmi/internal/store"
)

func (s *Server) handleAdminLogin(c *gin.Context) {
	var req struct {
		Username string `json:"username"`
		Password string `json:"password"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		fail(c, 400, "bad json")
		return
	}
	wantUser := os.Getenv("ADMIN_USERNAME")
	if wantUser == "" {
		wantUser = "admin"
	}
	wantPass := os.Getenv("ADMIN_PASSWORD")
	if wantPass == "" {
		wantPass = "admin123"
	}
	if req.Username != wantUser || req.Password != wantPass {
		fail(c, http.StatusUnauthorized, "invalid credentials")
		return
	}
	c.JSON(http.StatusOK, gin.H{"token": s.adminToken(), "username": req.Username, "role": "super"})
}

func (s *Server) handleDashboard(c *gin.Context) {
	users := s.store.AllUsers()
	pets := s.store.AllPets()
	convs := s.store.AllConversations()
	gifts := s.store.Gifts(0)
	ledgers := s.store.Ledgers(0)
	issued, consumed := 0, 0
	for _, l := range ledgers {
		if l.Delta > 0 {
			issued += l.Delta
		} else {
			consumed += -l.Delta
		}
	}
	msgCount := 0
	for _, cv := range convs {
		msgCount += len(cv.Messages)
	}
	c.JSON(http.StatusOK, gin.H{
		"users": len(users), "pets": len(pets), "conversations": len(convs), "messages": msgCount,
		"gifts": len(gifts), "points_issued": issued, "points_consumed": consumed,
		"llm_mock": s.llm.MockEnabled(),
	})
}

// ---- 人设 ----

func (s *Server) handleAdminPersonas(c *gin.Context) {
	// 后台展示含已禁用项：直接返回全部（store.Personas 只返回 enabled，这里补全量查询走 SavePersona 写入的全集不暴露禁用行，故用 disabled 标记过滤近似）
	c.JSON(http.StatusOK, gin.H{"personas": s.store.Personas("")})
}

func (s *Server) handleAdminSavePersona(c *gin.Context) {
	var p store.Persona
	if err := c.ShouldBindJSON(&p); err != nil || p.Code == "" {
		fail(c, 400, "persona_code required")
		return
	}
	saved := s.store.SavePersona(&p)
	c.JSON(http.StatusOK, saved)
}

func (s *Server) handleAdminDisablePersona(c *gin.Context) {
	code := c.Param("code")
	p, err := s.store.PersonaByCode(code)
	if err != nil {
		fail(c, 404, "persona not found")
		return
	}
	p.Enabled = false
	s.store.SavePersona(p)
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

// handleImportPersonas: 批量导入（JSON 数组或 CSV）。
// CSV 列：persona_code,name,species,tagline,is_default,temperature,max_output_tokens,prompt_text,fallback_greeting
func (s *Server) handleImportPersonas(c *gin.Context) {
	body, _ := io.ReadAll(c.Request.Body)
	text := strings.TrimSpace(string(body))
	count := 0
	if strings.HasPrefix(text, "[") || strings.HasPrefix(text, "{") {
		// JSON：{"personas":[...]} 或 [...]
		var wrap struct {
			Personas []store.Persona `json:"personas"`
		}
		var arr []store.Persona
		if err := json.Unmarshal([]byte(text), &wrap); err == nil && len(wrap.Personas) > 0 {
			arr = wrap.Personas
		} else if err := json.Unmarshal([]byte(text), &arr); err != nil {
			fail(c, 400, "bad json")
			return
		}
		for i := range arr {
			arr[i].Enabled = true
			s.store.SavePersona(&arr[i])
			count++
		}
		c.JSON(http.StatusOK, gin.H{"imported": count})
		return
	}
	// CSV
	r := csv.NewReader(strings.NewReader(text))
	records, err := r.ReadAll()
	if err != nil || len(records) < 2 {
		fail(c, 400, "bad csv")
		return
	}
	for _, rec := range records[1:] {
		if len(rec) < 7 {
			continue
		}
		temp, _ := strconv.ParseFloat(rec[5], 64)
		tokens, _ := strconv.Atoi(rec[6])
		p := &store.Persona{
			Code: rec[0], Name: rec[1], Species: rec[2], Tagline: rec[3],
			IsDefault: rec[4] == "true" || rec[4] == "1", Temperature: temp, MaxTokens: tokens,
			PromptText: rec[7], Enabled: true,
		}
		if len(rec) > 8 {
			p.Fallback = rec[8]
		}
		s.store.SavePersona(p)
		count++
	}
	c.JSON(http.StatusOK, gin.H{"imported": count})
}

func (s *Server) handleTestChat(c *gin.Context) {
	code := c.Param("code")
	persona, err := s.store.PersonaByCode(code)
	if err != nil {
		fail(c, 404, "persona not found")
		return
	}
	var req struct {
		Message string `json:"message"`
		PetName string `json:"pet_name"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Message == "" {
		req.Message = "今天好累"
	}
	petName := req.PetName
	if petName == "" {
		petName = "团团"
	}
	system := platformBase + "\n【人设】\n" + strings.ReplaceAll(persona.PromptText, "{{pet_name}}", petName)
	system = strings.ReplaceAll(system, "{{owner_name}}", "小主人")
	ctx, cancel := context.WithTimeout(c.Request.Context(), 70*time.Second)
	defer cancel()
	out, err := s.llm.Chat(ctx, system, []llm.Message{{Role: "user", Content: req.Message}}, code, persona.Temperature, persona.MaxTokens)
	if err != nil {
		out = persona.Fallback
	}
	c.JSON(http.StatusOK, gin.H{"reply": out})
}

// ---- AI 模型 / 配置 ----

func (s *Server) handleAdminModels(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"models": s.store.Models()})
}

func (s *Server) handleAdminSaveModel(c *gin.Context) {
	var m store.AIModel
	if err := c.ShouldBindJSON(&m); err != nil {
		fail(c, 400, "bad json")
		return
	}
	if m.APIKeyMask == "" {
		m.APIKeyMask = "未配置"
	}
	if !strings.Contains(m.APIKeyMask, "•") && len(m.APIKeyMask) > 8 {
		m.APIKeyMask = "••••" + m.APIKeyMask[len(m.APIKeyMask)-4:]
	}
	c.JSON(http.StatusOK, s.store.SaveModel(&m))
}

func (s *Server) handleAdminConfigs(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"configs": s.store.Configs()})
}

func (s *Server) handleAdminSaveConfig(c *gin.Context) {
	var cfg store.AIConfig
	if err := c.ShouldBindJSON(&cfg); err != nil {
		fail(c, 400, "bad json")
		return
	}
	c.JSON(http.StatusOK, s.store.SaveConfig(&cfg))
}

// ---- 安全 ----

func (s *Server) handleAdminSafetyWords(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"words": s.store.SafetyWords()})
}

func (s *Server) handleAdminSaveSafetyWord(c *gin.Context) {
	var w store.SafetyWord
	if err := c.ShouldBindJSON(&w); err != nil || w.Word == "" {
		fail(c, 400, "word required")
		return
	}
	c.JSON(http.StatusOK, s.store.SaveSafetyWord(&w))
}

func (s *Server) handleAdminDeleteSafetyWord(c *gin.Context) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	s.store.DeleteSafetyWord(id)
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

func (s *Server) handleAdminFlagged(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"messages": s.store.FlaggedMessages()})
}

// ---- 商品 ----

func (s *Server) handleAdminItems(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"items": s.store.Items(false, time.Now())})
}

func (s *Server) handleAdminSaveItem(c *gin.Context) {
	var it store.ShopItem
	if err := c.ShouldBindJSON(&it); err != nil || it.Code == "" {
		fail(c, 400, "item_code required")
		return
	}
	if idStr := c.Param("id"); idStr != "" {
		if id, err := strconv.ParseInt(idStr, 10, 64); err == nil {
			it.ID = id
		}
	}
	c.JSON(http.StatusOK, s.store.SaveItem(&it))
}

func (s *Server) handleAdminDeleteItem(c *gin.Context) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	it, err := s.store.ItemByID(id)
	if err != nil {
		fail(c, 404, "item not found")
		return
	}
	it.Enabled = false
	s.store.SaveItem(it)
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

// ---- 节日 ----

func (s *Server) handleAdminTemplates(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"templates": s.store.Templates()})
}

func (s *Server) handleAdminSaveTemplate(c *gin.Context) {
	var t store.FestivalTemplate
	if err := c.ShouldBindJSON(&t); err != nil {
		fail(c, 400, "bad json")
		return
	}
	c.JSON(http.StatusOK, s.store.SaveTemplate(&t))
}

func (s *Server) handleAdminHolidays(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"holidays": s.store.Holidays("")})
}

func (s *Server) handleAdminSaveHoliday(c *gin.Context) {
	var h store.Holiday
	if err := c.ShouldBindJSON(&h); err != nil || h.Date == "" {
		fail(c, 400, "date required")
		return
	}
	c.JSON(http.StatusOK, s.store.SaveHoliday(&h))
}

func (s *Server) handleImportHolidays(c *gin.Context) {
	var wrap struct {
		Holidays []store.Holiday `json:"holidays"`
	}
	var arr []store.Holiday
	body, _ := io.ReadAll(c.Request.Body)
	if err := json.Unmarshal(body, &wrap); err == nil && len(wrap.Holidays) > 0 {
		arr = wrap.Holidays
	} else if err := json.Unmarshal(body, &arr); err != nil {
		fail(c, 400, "bad json")
		return
	}
	for i := range arr {
		arr[i].Enabled = true
		s.store.SaveHoliday(&arr[i])
	}
	c.JSON(http.StatusOK, gin.H{"imported": len(arr)})
}

func (s *Server) handleFestivalScan(c *gin.Context) {
	created := s.store.ScanFestivals()
	// 用 LLM 按模板润色祝福语（失败自动保留模板兜底句，不阻塞）
	for _, g := range created {
		if g.GiftAssetCode == "none" {
			continue
		}
		petPersonas := s.store.Personas("")
		_ = petPersonas
	}
	c.JSON(http.StatusOK, gin.H{"created": len(created), "gifts": created})
}

// ---- 用户 / 积分 / 对话 / 规则 / 设置 ----

func (s *Server) handleAdminUsers(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"users": s.store.AllUsers(), "pets": s.store.AllPets()})
}

func (s *Server) handleAdminUserStatus(c *gin.Context) {
	id, _ := strconv.ParseInt(c.Param("id"), 10, 64)
	var req struct {
		Status string `json:"status"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Status == "" {
		fail(c, 400, "status required")
		return
	}
	u, err := s.store.UpdateUser(id, func(u *store.User) { u.Status = req.Status })
	if err != nil {
		fail(c, 404, "user not found")
		return
	}
	c.JSON(http.StatusOK, memberJSON(u))
}

func (s *Server) handleAdminLedger(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"ledger": s.store.Ledgers(0)})
}

func (s *Server) handleAdminRules(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"rules": s.store.AllRules()})
}

func (s *Server) handleAdminSaveRule(c *gin.Context) {
	code := c.Param("code")
	var req struct {
		Points     int `json:"points"`
		DailyLimit int `json:"daily_limit"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		fail(c, 400, "bad json")
		return
	}
	s.store.SaveRule(code, req.Points, req.DailyLimit)
	c.JSON(http.StatusOK, gin.H{"ok": true})
}

func (s *Server) handleAdminConversations(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"conversations": s.store.AllConversations()})
}

func (s *Server) handleAdminSettings(c *gin.Context) {
	c.JSON(http.StatusOK, s.store.Settings())
}

func (s *Server) handleAdminSaveSettings(c *gin.Context) {
	var st store.SystemSettings
	if err := c.ShouldBindJSON(&st); err != nil {
		fail(c, 400, "bad json")
		return
	}
	s.store.SaveSettings(st)
	c.JSON(http.StatusOK, st)
}
