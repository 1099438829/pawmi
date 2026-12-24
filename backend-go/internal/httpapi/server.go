// Package httpapi 是 Pawmi 的 HTTP 层（Gin）：用户端 API + 管理端 API。
// 路由与字段契约见 docs/03-后台字段表与接口清单.md。
package httpapi

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"net/http"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"

	"pawmi/internal/billing"
	"pawmi/internal/imaging"
	"pawmi/internal/llm"
	"pawmi/internal/store"
	"pawmi/internal/voice"
)

type Server struct {
	store   store.Repository
	llm     *llm.Client
	secret  string
	imaging imaging.Provider
	voices  voice.Provider
	billing billing.PaymentProvider
}

func NewServer(st store.Repository, client *llm.Client) *Server {
	secret := os.Getenv("JWT_SECRET")
	if secret == "" {
		secret = "pawmi-dev-secret-change-me"
	}
	return &Server{
		store: st, llm: client, secret: secret,
		imaging: imaging.FromEnv(), voices: voice.FromEnv(), billing: billing.FromEnv(),
	}
}

// ---- 极简 HMAC Token（脚手架：subject.过期时间.签名；生产可换 JWT 库）----

func (s *Server) sign(subject string) string {
	exp := time.Now().Add(30 * 24 * time.Hour).Unix()
	payload := subject + "." + strconv.FormatInt(exp, 10)
	mac := hmac.New(sha256.New, []byte(s.secret))
	mac.Write([]byte(payload))
	sig := hex.EncodeToString(mac.Sum(nil))
	return base64.RawURLEncoding.EncodeToString([]byte(payload)) + "." + sig
}

func (s *Server) verify(token string) (string, bool) {
	parts := strings.Split(token, ".")
	if len(parts) != 2 {
		return "", false
	}
	raw, err := base64.RawURLEncoding.DecodeString(parts[0])
	if err != nil {
		return "", false
	}
	payload := string(raw)
	mac := hmac.New(sha256.New, []byte(s.secret))
	mac.Write([]byte(payload))
	if !hmac.Equal([]byte(hex.EncodeToString(mac.Sum(nil))), []byte(parts[1])) {
		return "", false
	}
	idx := strings.LastIndex(payload, ".")
	if idx < 0 {
		return "", false
	}
	exp, _ := strconv.ParseInt(payload[idx+1:], 10, 64)
	if time.Now().Unix() > exp {
		return "", false
	}
	return payload[:idx], true
}

func (s *Server) userToken(userID int64) string { return s.sign("u:" + strconv.FormatInt(userID, 10)) }
func (s *Server) adminToken() string          { return s.sign("admin:1") }

func (s *Server) authUser(c *gin.Context) (int64, bool) {
	h := c.GetHeader("Authorization")
	if !strings.HasPrefix(h, "Bearer ") {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "missing token"})
		return 0, false
	}
	sub, ok := s.verify(strings.TrimPrefix(h, "Bearer "))
	if !ok || !strings.HasPrefix(sub, "u:") {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid token"})
		return 0, false
	}
	id, err := strconv.ParseInt(strings.TrimPrefix(sub, "u:"), 10, 64)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid token"})
		return 0, false
	}
	return id, true
}

func (s *Server) authAdmin(c *gin.Context) bool {
	h := c.GetHeader("Authorization")
	if !strings.HasPrefix(h, "Bearer ") {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "missing admin token"})
		return false
	}
	sub, ok := s.verify(strings.TrimPrefix(h, "Bearer "))
	if !ok || !strings.HasPrefix(sub, "admin:") {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid admin token"})
		return false
	}
	return true
}

func fail(c *gin.Context, code int, msg string) {
	c.JSON(code, gin.H{"error": msg})
}

func memberJSON(u *store.User) gin.H {
	return gin.H{
		"id": u.ID, "phone": u.Phone, "nickname": u.Nickname, "birthday": u.Birthday,
		"timezone": u.Timezone, "region": u.Region, "points": u.Points,
		"memory_optin": u.MemoryOptIn, "status": u.Status, "created_at": u.CreatedAt,
	}
}

func Router(s *Server) *gin.Engine {
	gin.SetMode(os.Getenv("GIN_MODE"))
	r := gin.New()
	r.Use(gin.Logger(), gin.Recovery(), cors())
	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"status": "ok", "llm_mock": s.llm.MockEnabled(), "imaging_mock": !s.imaging.Available(), "voice_mock": !s.voices.Available(), "time": time.Now().Format(time.RFC3339)})
	})

	// 用户端（与 Flutter api_client.dart 一一对应）
	v1 := r.Group("/api/v1")
	v1.POST("/auth/login", s.handleLogin)
	v1.GET("/personas", s.handlePersonas)
	v1.GET("/pets/species", s.handleSpecies)
	v1.GET("/users/me", s.guard(s.handleMe))
	v1.PATCH("/users/me", s.guard(s.handlePatchMe))
	v1.POST("/pets/adopt", s.guard(s.handleAdopt))
	v1.GET("/pets/me", s.guard(s.handleMyPet))
	v1.PATCH("/pets/me/persona", s.guard(s.handlePatchPersona))
	v1.PATCH("/pets/me/name", s.guard(s.handlePatchPetName))
	v1.PATCH("/pets/me/outfit", s.guard(s.handlePatchOutfit))
	v1.PUT("/pets/me/background", s.guard(s.handlePatchBackground))
	v1.POST("/pets/me/interact", s.guard(s.handleInteract))
	v1.POST("/pets/me/mood", s.guard(s.handleMood))
	v1.POST("/chat/messages", s.guard(s.handleChat))
	v1.GET("/conversations/me", s.guard(s.handleMyConversation))
	v1.GET("/memories", s.guard(s.handleMemories))
	v1.POST("/memories", s.guard(s.handleCreateMemory))
	v1.DELETE("/memories/:id", s.guard(s.handleDeleteMemory))
	v1.PATCH("/users/me/memory-optin", s.guard(s.handleMemoryOptIn))
	v1.GET("/shop/items", s.guard(s.handleShopItems))
	v1.POST("/shop/buy", s.guard(s.handleBuy))
	v1.GET("/inventory", s.guard(s.handleInventory))
	v1.GET("/points/today-progress", s.guard(s.handleTodayProgress))
	v1.GET("/points/ledger", s.guard(s.handleLedger))
	v1.GET("/anniversaries", s.guard(s.handleAnniversaries))
	v1.POST("/anniversaries", s.guard(s.handleCreateAnniversary))
	v1.PATCH("/anniversaries/:id", s.guard(s.handlePatchAnniversary))
	v1.DELETE("/anniversaries/:id", s.guard(s.handleDeleteAnniversary))
	v1.GET("/festival/subscription", s.guard(s.handleSubscription))
	v1.PUT("/festival/subscription", s.guard(s.handleSaveSubscription))
	v1.GET("/gifts", s.guard(s.handleGifts))
	v1.GET("/gifts/today", s.guard(s.handleTodayGifts))
	v1.POST("/gifts/:id/read", s.guard(s.handleReadGift))
	v1.POST("/photos/generate", s.guard(s.handleGeneratePhoto))
	v1.POST("/voice/transcribe", s.guard(s.handleTranscribe))
	v1.POST("/voice/tts", s.guard(s.handleSynthesize))
	v1.GET("/membership/plans", s.handlePlans)
	v1.POST("/membership/orders", s.guard(s.handleCreateOrder))

	// 管理端（与 Vue3 admin-web 一一对应）
	adm := r.Group("/api/v1/admin")
	adm.POST("/login", s.handleAdminLogin)
	adm.GET("/dashboard", s.guardAdmin(s.handleDashboard))
	adm.GET("/personas", s.guardAdmin(s.handleAdminPersonas))
	adm.POST("/personas", s.guardAdmin(s.handleAdminSavePersona))
	adm.PUT("/personas/:code", s.guardAdmin(s.handleAdminSavePersona))
	adm.DELETE("/personas/:code", s.guardAdmin(s.handleAdminDisablePersona))
	adm.POST("/personas/import", s.guardAdmin(s.handleImportPersonas))
	adm.POST("/personas/:code/test-chat", s.guardAdmin(s.handleTestChat))
	adm.GET("/ai-models", s.guardAdmin(s.handleAdminModels))
	adm.POST("/ai-models", s.guardAdmin(s.handleAdminSaveModel))
	adm.GET("/ai-configs", s.guardAdmin(s.handleAdminConfigs))
	adm.POST("/ai-configs", s.guardAdmin(s.handleAdminSaveConfig))
	adm.GET("/safety-words", s.guardAdmin(s.handleAdminSafetyWords))
	adm.POST("/safety-words", s.guardAdmin(s.handleAdminSaveSafetyWord))
	adm.DELETE("/safety-words/:id", s.guardAdmin(s.handleAdminDeleteSafetyWord))
	adm.GET("/messages/flagged", s.guardAdmin(s.handleAdminFlagged))
	adm.GET("/shop-items", s.guardAdmin(s.handleAdminItems))
	adm.POST("/shop-items", s.guardAdmin(s.handleAdminSaveItem))
	adm.PUT("/shop-items/:id", s.guardAdmin(s.handleAdminSaveItem))
	adm.DELETE("/shop-items/:id", s.guardAdmin(s.handleAdminDeleteItem))
	adm.GET("/festival-templates", s.guardAdmin(s.handleAdminTemplates))
	adm.POST("/festival-templates", s.guardAdmin(s.handleAdminSaveTemplate))
	adm.GET("/holiday-calendar", s.guardAdmin(s.handleAdminHolidays))
	adm.POST("/holiday-calendar", s.guardAdmin(s.handleAdminSaveHoliday))
	adm.POST("/holiday-calendar/import", s.guardAdmin(s.handleImportHolidays))
	adm.POST("/festival/scan", s.guardAdmin(s.handleFestivalScan))
	adm.GET("/users", s.guardAdmin(s.handleAdminUsers))
	adm.PATCH("/users/:id/status", s.guardAdmin(s.handleAdminUserStatus))
	adm.GET("/points/ledger", s.guardAdmin(s.handleAdminLedger))
	adm.GET("/point-rules", s.guardAdmin(s.handleAdminRules))
	adm.PUT("/point-rules/:code", s.guardAdmin(s.handleAdminSaveRule))
	adm.GET("/conversations", s.guardAdmin(s.handleAdminConversations))
	adm.GET("/system-settings", s.guardAdmin(s.handleAdminSettings))
	adm.PUT("/system-settings", s.guardAdmin(s.handleAdminSaveSettings))
	return r
}

// guard 是用户端鉴权中间件（通过后把 user_id 放进上下文再调用 handler）。
func (s *Server) guard(h func(c *gin.Context, userID int64)) gin.HandlerFunc {
	return func(c *gin.Context) {
		uid, ok := s.authUser(c)
		if !ok {
			return
		}
		if u, err := s.store.UserByID(uid); err == nil && u.Status == "banned" {
			fail(c, http.StatusForbidden, "account banned")
			return
		}
		c.Set("user_id", uid)
		h(c, uid)
	}
}

func (s *Server) guardAdmin(h gin.HandlerFunc) gin.HandlerFunc {
	return func(c *gin.Context) {
		if s.authAdmin(c) {
			h(c)
		}
	}
}

func cors() gin.HandlerFunc {
	return func(c *gin.Context) {
		c.Writer.Header().Set("Access-Control-Allow-Origin", "*")
		c.Writer.Header().Set("Access-Control-Allow-Methods", "GET,POST,PUT,PATCH,DELETE,OPTIONS")
		c.Writer.Header().Set("Access-Control-Allow-Headers", "Content-Type,Authorization")
		if c.Request.Method == http.MethodOptions {
			c.AbortWithStatus(http.StatusNoContent)
			return
		}
		c.Next()
	}
}

func normalizeMonthDay(v string) string {
	if len(v) == 10 {
		return v[5:] // 1998-12-25 -> 12-25
	}
	return v
}
