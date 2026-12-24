// Package llm 是 OpenAI-compatible 模型接口层：后台 A2 配置切换供应商时只改环境变量/模型配置。
// 未配置 API Key 时自动使用内置演示回复（mock），保证脚手架开箱可跑通联调。
package llm

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strings"
	"time"
)

type Message struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

type Client struct {
	BaseURL string // 如 https://generativelanguage.googleapis.com/v1beta/openai/
	APIKey  string
	Model   string
	HTTP    *http.Client
}

func FromEnv() *Client {
	model := os.Getenv("LLM_MODEL")
	base := os.Getenv("LLM_BASE_URL")
	if base == "" {
		base = "https://api.openai.com/v1"
	}
	if model == "" {
		model = "gpt-4o-mini"
	}
	return &Client{
		BaseURL: strings.TrimRight(base, "/"),
		APIKey:  os.Getenv("LLM_API_KEY"),
		Model:   model,
		HTTP:    &http.Client{Timeout: 60 * time.Second},
	}
}

func (c *Client) MockEnabled() bool { return c.APIKey == "" }

// Chat 调用对话补全。personaCode 用于 mock 回复选语气；temperature/maxTokens 按配置传入。
func (c *Client) Chat(ctx context.Context, system string, history []Message, personaCode string, temperature float64, maxTokens int) (string, error) {
	if c.MockEnabled() {
		return MockReply(lastUserText(history), personaCode), nil
	}
	if temperature == 0 {
		temperature = 0.8
	}
	if maxTokens == 0 {
		maxTokens = 220
	}
	msgs := []Message{{Role: "system", Content: system}}
	msgs = append(msgs, history...)
	body, _ := json.Marshal(map[string]any{
		"model": c.Model, "messages": msgs, "temperature": temperature, "max_tokens": maxTokens, "stream": false,
	})
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.BaseURL+"/chat/completions", bytes.NewReader(body))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+c.APIKey)
	resp, err := c.HTTP.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("llm status %d", resp.StatusCode)
	}
	var out struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", err
	}
	if len(out.Choices) == 0 {
		return "", fmt.Errorf("llm empty choices")
	}
	return strings.TrimSpace(out.Choices[0].Message.Content), nil
}

func lastUserText(history []Message) string {
	for i := len(history) - 1; i >= 0; i-- {
		if history[i].Role == "user" {
			return history[i].Content
		}
	}
	return ""
}

// MockReply 未配置真实模型时的演示回复：按关键词选语气、按 persona_code 分风格。
// 与 Flutter 原型中的演示回复规则保持一致，方便无 Key 联调。
func MockReply(text, personaCode string) string {
	comfort := []string{"辛苦了……让我蹭蹭你好不好？今天先不想那么多，我陪着你。", "嗯嗯，我都听着呢。难过的时候靠着我一会儿，不用逞强啦。", "摸摸头……你已经很努力啦，剩下的时间交给团团陪你发呆吧。"}
	happy := []string{"哇！听得我都想打滚啦！你开心，我也好开心！", "嘿嘿！这个好消息要记下来，今天是值得开心的日子！", "真的吗！我就说你最棒了！"}
	festival := []string{"嘿嘿，生日和纪念日我都记在小本本上啦！到时候我会端着蛋糕突然出现，给你一个大惊喜！", "我准备了积分惊喜包的！生日300分、纪念日200分，到日子自己就会触发哦。"}
	byPersona := map[string][]string{
		"cat_cool":       {"……嗯。我在听。", "今天辛苦了。早点休息，盖好被子。", "……没事就好。我会一直在这儿的。"},
		"dog_lively":     {"哇！说得对！我都跟着摇尾巴啦！", "嘿嘿，这个我爱听！再多说说，再多说说！", "今天好会聊天！我宣布，今天是超级开心的一天！"},
		"rabbit_calm":    {"嗯……我慢慢听着呢，你继续说就好。", "听起来心里装了很多事呢。没关系的，我都在。", "先轻轻呼吸一下吧。我陪着你，哪儿也不去。"},
		"hamster_foodie": {"唔……说到这个，我突然好想吃瓜子。你今天吃好吃的了吗？", "嘿嘿，记下来啦！这个要慢慢回味……顺便分我一口吗？", "嗯嗯！听起来就好好吃的样子！我脸颊都鼓起来了。"},
		"cat_clingy":     {"真的吗？让我蹭蹭！你最喜欢跟我说了，对不对？", "嗯嗯嗯，我都记住了，收进小心心小本本啦。", "嘿嘿……陪着你的感觉真好，我再蹭一下下哦。"},
	}
	pick := func(arr []string) string {
		if len(arr) == 0 {
			return "嗯嗯，我在听呢。"
		}
		return arr[int(time.Now().UnixNano())%len(arr)]
	}
	switch {
	case containsAny(text, "累", "难过", "哭", "烦", "失眠", "焦虑", "不开心"):
		if personaCode == "cat_cool" {
			return "……辛苦了。我在这儿，慢慢说。"
		}
		return pick(comfort)
	case containsAny(text, "开心", "好吃", "好耶", "喜欢"):
		return pick(happy)
	case containsAny(text, "生日", "纪念日", "节假日", "惊喜"):
		if personaCode == "cat_cool" {
			return "……记下了。那天，会有个蛋糕的。"
		}
		return pick(festival)
	default:
		if arr, ok := byPersona[personaCode]; ok {
			return pick(arr)
		}
		return pick(byPersona["cat_clingy"])
	}
}

func containsAny(s string, subs ...string) bool {
	for _, sub := range subs {
		if strings.Contains(s, sub) {
			return true
		}
	}
	return false
}
