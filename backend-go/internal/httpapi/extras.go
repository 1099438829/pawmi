package httpapi

// 扩展接口：AI 宠物照片 / 语音转写与合成 / 订阅套餐与下单。
// 供应商实现见 internal/imaging、internal/voice、internal/billing；
// 未配置真实 Key 时返回 available=false，客户端自动回退演示流程（海报图/字幕/演示收银台）。

import (
	"io"
	"net/http"

	"github.com/gin-gonic/gin"

	"pawmi/internal/billing"
	"pawmi/internal/imaging"
)

// handleGeneratePhoto POST /api/v1/photos/generate {species, persona_code, scene}
// 生成一张宠物照片（AI 生图）；供应商未配置时 available=false，客户端用海报兜底。
func (s *Server) handleGeneratePhoto(c *gin.Context, _ int64) {
	var req struct {
		Species     string `json:"species"`
		PersonaCode string `json:"persona_code"`
		Scene       string `json:"scene"`
	}
	_ = c.ShouldBindJSON(&req)
	if req.Species == "" {
		req.Species = "cat"
	}
	if req.Scene == "" {
		req.Scene = "daily"
	}
	prompt := imaging.BuildPrompt(req.Species, req.PersonaCode, req.Scene)
	url, err := s.imaging.Generate(c.Request.Context(), prompt)
	if err != nil {
		c.JSON(http.StatusOK, gin.H{"available": false, "url": "", "prompt": prompt})
		return
	}
	c.JSON(http.StatusOK, gin.H{"available": true, "url": url, "prompt": prompt})
}

// handleTranscribe POST /api/v1/voice/transcribe（multipart 字段名 audio）
// 语音转写：录音字节 → 文字；未配置 STT 时 available=false。
func (s *Server) handleTranscribe(c *gin.Context, _ int64) {
	file, header, err := c.Request.FormFile("audio")
	if err != nil {
		fail(c, http.StatusBadRequest, "audio file required")
		return
	}
	defer file.Close()
	data, err := io.ReadAll(file)
	if err != nil {
		fail(c, http.StatusBadRequest, "read audio failed")
		return
	}
	text, err := s.voices.Transcribe(c.Request.Context(), data, header.Filename, header.Header.Get("Content-Type"))
	if err != nil {
		c.JSON(http.StatusOK, gin.H{"available": false, "text": ""})
		return
	}
	c.JSON(http.StatusOK, gin.H{"available": true, "text": text})
}

// handleSynthesize POST /api/v1/voice/tts {text}
// 文字合成语音：直接返回音频字节；未配置 TTS 时返回 available=false 的 JSON。
func (s *Server) handleSynthesize(c *gin.Context, _ int64) {
	var req struct {
		Text string `json:"text"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.Text == "" {
		fail(c, http.StatusBadRequest, "text required")
		return
	}
	audio, mimeType, err := s.voices.Synthesize(c.Request.Context(), req.Text)
	if err != nil {
		c.JSON(http.StatusOK, gin.H{"available": false})
		return
	}
	c.Data(http.StatusOK, mimeType, audio)
}

// handlePlans GET /api/v1/membership/plans —— 订阅套餐目录（公开读，与 Flutter planTiers 对应）。
func (s *Server) handlePlans(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{"plans": billing.Plans()})
}

// handleCreateOrder POST /api/v1/membership/orders {plan_code}
// 创建订阅订单并返回收银台地址（默认 mock 演示收银台；正式版接微信/支付宝/Stripe）。
func (s *Server) handleCreateOrder(c *gin.Context, _ int64) {
	var req struct {
		PlanCode string `json:"plan_code"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.PlanCode == "" {
		fail(c, http.StatusBadRequest, "plan_code required")
		return
	}
	plan, ok := billing.PlanByCode(req.PlanCode)
	if !ok {
		fail(c, http.StatusBadRequest, "unknown plan")
		return
	}
	if plan.PriceYuan == 0 {
		c.JSON(http.StatusOK, gin.H{
			"order_id": "", "pay_url": "", "provider": s.billing.ProviderName(),
			"plan_code": plan.Code, "amount_yuan": 0, "note": "free plan, no checkout needed",
		})
		return
	}
	orderID, payURL, err := s.billing.CreateOrder(c.Request.Context(), plan.Code)
	if err != nil {
		fail(c, http.StatusBadGateway, "create order failed")
		return
	}
	c.JSON(http.StatusOK, gin.H{
		"order_id": orderID, "pay_url": payURL, "provider": s.billing.ProviderName(),
		"plan_code": plan.Code, "amount_yuan": plan.PriceYuan,
	})
}
