// Package imaging 是宠物照片的 AI 生图接口层（对标 Replika「角色发照片」）。
// 默认 Mock（未配置 Key 时 available=false，客户端回退物种海报）；
// 配置 IMAGE_API_KEY（或复用 LLM_API_KEY）后走 OpenAI-compatible 生图端点。
package imaging

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"os"
	"strings"
	"time"
)

// ErrUnavailable 表示未配置真实生图供应商。
var ErrUnavailable = errors.New("image provider unavailable")

// Provider 是生图供应商接口；接入新供应商（Gemini Imagen / 火山即梦等）实现此接口即可。
type Provider interface {
	Generate(ctx context.Context, prompt string) (string, error) // 返回图片 URL（远程或 data URI）
	Available() bool
}

// MockProvider 未配置 Key 时的占位实现。
type MockProvider struct{}

func (MockProvider) Available() bool { return false }
func (MockProvider) Generate(_ context.Context, _ string) (string, error) {
	return "", ErrUnavailable
}

// CompatProvider 走 OpenAI-compatible 的 /images/generations 端点
// （OpenAI gpt-image-1/dall-e-3，或 Gemini 的 OpenAI 兼容端点）。
type CompatProvider struct {
	BaseURL string
	APIKey  string
	Model   string
	HTTP    *http.Client
}

func FromEnv() Provider {
	key := os.Getenv("IMAGE_API_KEY")
	if key == "" {
		key = os.Getenv("LLM_API_KEY")
	}
	if key == "" {
		return MockProvider{}
	}
	base := os.Getenv("IMAGE_BASE_URL")
	if base == "" {
		base = os.Getenv("LLM_BASE_URL")
	}
	if base == "" {
		base = "https://api.openai.com/v1"
	}
	model := os.Getenv("IMAGE_MODEL")
	if model == "" {
		model = "gpt-image-1"
	}
	return &CompatProvider{
		BaseURL: strings.TrimRight(base, "/"),
		APIKey:  key,
		Model:   model,
		HTTP:    &http.Client{Timeout: 120 * time.Second},
	}
}

func (p *CompatProvider) Available() bool { return p.APIKey != "" }

func (p *CompatProvider) Generate(ctx context.Context, prompt string) (string, error) {
	if !p.Available() {
		return "", ErrUnavailable
	}
	body, _ := json.Marshal(map[string]any{
		"model": p.Model, "prompt": prompt, "size": "1024x1024", "n": 1,
	})
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, p.BaseURL+"/images/generations", bytes.NewReader(body))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+p.APIKey)
	resp, err := p.HTTP.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("image provider status %d", resp.StatusCode)
	}
	var out struct {
		Data []struct {
			URL           string `json:"url"`
			B64JSON       string `json:"b64_json"`
			RevisedPrompt string `json:"revised_prompt"`
		} `json:"data"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", err
	}
	if len(out.Data) == 0 {
		return "", fmt.Errorf("image provider empty data")
	}
	if out.Data[0].URL != "" {
		return out.Data[0].URL, nil
	}
	if out.Data[0].B64JSON != "" {
		return "data:image/png;base64," + out.Data[0].B64JSON, nil
	}
	return "", fmt.Errorf("image provider returned no url")
}

// speciesHints 物种的英文生图描述（提示词模板，正式版可按品种在后台配置）。
var speciesHints = map[string]string{
	"cat":     "a cute chubby kitten",
	"dog":     "a cheerful little puppy",
	"rabbit":  "a fluffy bunny",
	"hamster": "a round hamster with full cheek pouches",
}

// sceneHints 场景提示（与客户端附件菜单的场景一一对应）。
var sceneHints = map[string]string{
	"daily": "in a cozy sunlit room, sitting by the window",
	"walk":  "on a spring outing with petals drifting in the air",
	"sleep": "curled up asleep on a soft cushion, peaceful nap",
	"cake":  "presenting a small strawberry cake, celebratory mood",
	"night": "under warm string lights at dusk, cozy night atmosphere",
}

// personaHints 人设语气（表情/动作倾向）。
var personaHints = map[string]string{
	"cat_cool":       ", aloof and quiet expression, looking away slightly",
	"dog_lively":     ", energetic wagging tail, big happy smile",
	"rabbit_calm":    ", gentle calm expression, holding a small flower",
	"hamster_foodie": ", holding a sunflower seed, stuffed cheeks",
	defaultPersona: ", clingy and affectionate, nuzzling toward the camera",
}

const defaultPersona = ""

// BuildPrompt 组装生图提示词（物种 + 人设 + 场景）。
func BuildPrompt(species, personaCode, scene string) string {
	sp, ok := speciesHints[species]
	if !ok {
		sp = "a cute virtual pet"
	}
	hint, ok := sceneHints[scene]
	if !ok {
		hint = sceneHints["daily"]
	}
	persona, ok := personaHints[personaCode]
	if !ok {
		persona = personaHints[defaultPersona]
	}
	return fmt.Sprintf(
		"Adorable 3D Pixar-style render of %s%s, %s, soft warm lighting, healing cozy atmosphere, high quality, centered composition",
		sp, persona, hint,
	)
}
