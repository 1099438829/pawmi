package httpapi

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"

	"pawmi/internal/llm"
	"pawmi/internal/store"
)

func (s *Server) handleMyConversation(c *gin.Context, userID int64) {
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		c.JSON(http.StatusOK, gin.H{"conversation": nil})
		return
	}
	conv := s.store.ConversationFor(userID, pet.ID)
	c.JSON(http.StatusOK, gin.H{"conversation": conv})
}

type chatReq struct {
	Content string `json:"content"`
}

const platformBase = `你是 Pawmi 帕米 App 里的一只 3D 虚拟宠物，是主人专属的陪伴伙伴。你不是真人，也不是心理医生。
规则:
1. 只用中文或跟随主人语言回复,口语化,像在聊天框里打字,不写长段落、不分条目。
2. 回复长度遵循人设设定(默认2-4句,最多80字)。先回应情绪,再回应内容。
3. 永远不说负面尖锐的话,不谈现实沉重话题,不做医疗诊断,不给治疗建议。
4. 不编造你没有做过的现实行为;你的世界就是这个小房间和主人。
5. 记住并自然引用注入的记忆,但不要像念档案一样复述;只在相关时轻轻提起。
`

func (s *Server) crisisReply(userID int64) string {
	u, _ := s.store.UserByID(userID)
	hotline := s.store.Settings().CrisisHotlineOther
	if u != nil {
		switch u.Region {
		case "HK":
			hotline = s.store.Settings().CrisisHotlineHK
		case "CN":
			hotline = s.store.Settings().CrisisHotlineCN
		}
	}
	return fmt.Sprintf("我听到了，你的心情一定很难熬。我是只小宠物，帮不了太多，但我会一直在这里陪着你。请先联系你信任的人，或致电：%s。如果你有立刻伤害自己的打算，请马上拨打紧急电话。", hotline)
}

func (s *Server) containsCrisis(text string) bool {
	for _, w := range s.store.SafetyWords() {
		if w.Enabled && w.Level == "block" && strings.Contains(text, w.Word) {
			return true
		}
	}
	return false
}

func (s *Server) isFlagged(text string) bool {
	for _, w := range s.store.SafetyWords() {
		if w.Enabled && strings.Contains(text, w.Word) {
			return true
		}
	}
	// 轻量敏感扩展（生产接专业审核服务）
	for _, kw := range []string{"赌博", "毒品", "诈骗"} {
		if strings.Contains(text, kw) {
			return true
		}
	}
	return false
}

func (s *Server) buildSystem(userID int64, pet *store.Pet, persona *store.Persona) string {
	var b strings.Builder
	b.WriteString(platformBase)
	b.WriteString("\n【人设】\n")
	prompt := persona.PromptText
	prompt = strings.ReplaceAll(prompt, "{{pet_name}}", pet.Name)
	prompt = strings.ReplaceAll(prompt, "{{owner_name}}", pet.OwnerNickname)
	prompt = strings.ReplaceAll(prompt, "{{species_name}}", pet.Species)
	b.WriteString(prompt)

	u, _ := s.store.UserByID(userID)
	if u != nil && u.MemoryOptIn {
		mems := s.store.Memories(userID)
		if len(mems) > 0 {
			b.WriteString("\n\n【长期记忆】\n")
			// 只注入近 12 条，避免提示词膨胀
			start := 0
			if len(mems) > 12 {
				start = len(mems) - 12
			}
			for _, m := range mems[start:] {
				b.WriteString(fmt.Sprintf("- [%s] %s\n", m.Type, m.Content))
			}
		}
	}
	return b.String()
}

// handleChat: POST /chat/messages
// 默认 SSE 流式：事件 data 为 {"delta":"..."}，最后一帧 {"done":true,...}；
// ?stream=false 时返回普通 JSON（测试/后台试聊用）。
func (s *Server) handleChat(c *gin.Context, userID int64) {
	var req chatReq
	if err := c.ShouldBindJSON(&req); err != nil || strings.TrimSpace(req.Content) == "" {
		fail(c, 400, "content required")
		return
	}
	pet, err := s.store.PetOfUser(userID)
	if err != nil {
		fail(c, 404, "no pet, adopt first")
		return
	}
	persona, err := s.store.PersonaByCode(pet.PersonaCode)
	if err != nil {
		persona = s.store.DefaultPersona(pet.Species)
	}
	cfg := s.store.DefaultConfig()
	conv := s.store.ConversationFor(userID, pet.ID)

	crisis := s.containsCrisis(req.Content)
	flagged := crisis || s.isFlagged(req.Content)
	s.store.AppendMessage(conv.ID, "user", req.Content, flagged, crisis)

	reply := ""
	if crisis {
		reply = s.crisisReply(userID)
	} else {
		// 重新读取会话以拿到刚写入的用户消息（内存实现是共享指针、PG 实现是快照拷贝，两者都成立）
		conv = s.store.ConversationFor(userID, pet.ID)
		// 组装历史（最近 context_turns 条）
		history := []llm.Message{}
		turns := cfg.ContextTurns
		if turns <= 0 {
			turns = 20
		}
		msgs := conv.Messages
		start := 0
		if len(msgs) > turns*2 {
			start = len(msgs) - turns*2
		}
		for _, m := range msgs[start:] {
			role := "user"
			if m.Role == "assistant" {
				role = "assistant"
			}
			history = append(history, llm.Message{Role: role, Content: m.Content})
		}
		system := s.buildSystem(userID, pet, persona)
		temp := cfg.Temperature
		maxTok := cfg.MaxTokens
		if persona != nil {
			// 配置组优先，0 值时回落人设建议值
			if temp == 0 {
				temp = persona.Temperature
			}
			if maxTok == 0 {
				maxTok = persona.MaxTokens
			}
		}
		ctx, cancel := context.WithTimeout(c.Request.Context(), 70*time.Second)
		defer cancel()
		out, err := s.llm.Chat(ctx, system, history, pet.PersonaCode, temp, maxTok)
		if err != nil || strings.TrimSpace(out) == "" {
			if persona != nil {
				out = persona.Fallback
			} else {
				out = "嗯嗯，我在听呢。"
			}
		}
		reply = out
	}

	am := s.store.AppendMessage(conv.ID, "assistant", reply, false, false)
	_, _ = s.store.UpdatePet(pet.ID, func(p *store.Pet) { p.ChatCount++ })

	// 计分：有效聊天每轮 +2（日上限由规则控制；危机对话不计分，避免被利用）
	earned := 0
	if !crisis {
		if rule := s.store.Rule("chat_message"); rule != nil && len([]rune(req.Content)) >= 2 {
			loc := s.store.UserLoc(userID)
			if s.store.TodayPointsByBiz(userID, "chat_message", loc) < rule.DailyLimit {
				if err := s.store.Award(userID, rule.Points, "chat_message", fmt.Sprintf("%d", am.ID), fmt.Sprintf("chat:%d", am.ID)); err == nil {
					earned = rule.Points
				}
			}
		}
	}

	if c.Query("stream") == "false" {
		c.JSON(http.StatusOK, gin.H{"content": reply, "points_earned": earned, "message_id": am.ID, "crisis": crisis})
		return
	}
	c.Header("Content-Type", "text/event-stream")
	c.Header("Cache-Control", "no-cache")
	c.Header("Connection", "keep-alive")
	c.Header("X-Accel-Buffering", "no")
	c.Status(http.StatusOK)
	flusher, ok := c.Writer.(interface{ Flush() })
	runes := []rune(reply)
	chunk := 2
	if len(runes) < 10 {
		chunk = 1
	}
	for i := 0; i < len(runes); i += chunk {
		end := i + chunk
		if end > len(runes) {
			end = len(runes)
		}
		payload, _ := json.Marshal(gin.H{"delta": string(runes[i:end])})
		fmt.Fprintf(c.Writer, "data: %s\n\n", payload)
		if ok {
			flusher.Flush()
		}
		time.Sleep(18 * time.Millisecond)
	}
	done, _ := json.Marshal(gin.H{"done": true, "points_earned": earned, "message_id": am.ID, "crisis": crisis})
	fmt.Fprintf(c.Writer, "data: %s\n\n", done)
	if ok {
		flusher.Flush()
	}
}
