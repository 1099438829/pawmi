// Package voice 是真人语音通话的语音服务接口层：
//   - 转写（ASR）：客户端录音 → 本包 Transcribe → 文字进 LLM 对话链路
//   - 合成（TTS）：宠物回复文字 → 本包 Synthesize → 音频回客户端播放
//
// 默认 Mock（未配置 Key 时 available=false）；配置 VOICE_API_KEY（或复用 LLM_API_KEY）
// 后走 OpenAI-compatible 的 /audio/transcriptions 与 /audio/speech 端点
// （Whisper / TTS；Gemini 语音模型同理实现 Provider 接口即可替换）。
package voice

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"os"
	"strings"
	"time"
)

// ErrUnavailable 表示未配置真实语音供应商。
var ErrUnavailable = errors.New("voice provider unavailable")

// Provider 是语音供应商接口；接入新供应商（火山/讯飞/Gemini Live 等）实现此接口即可。
type Provider interface {
	// Transcribe 把录音字节转成文字。
	Transcribe(ctx context.Context, audio []byte, filename, mime string) (string, error)
	// Synthesize 把文字合成语音，返回音频字节与 MIME 类型。
	Synthesize(ctx context.Context, text string) ([]byte, string, error)
	Available() bool
}

// MockProvider 未配置 Key 时的占位实现（客户端通话界面走演示字幕流程）。
type MockProvider struct{}

func (MockProvider) Available() bool { return false }
func (MockProvider) Transcribe(_ context.Context, _ []byte, _, _ string) (string, error) {
	return "", ErrUnavailable
}
func (MockProvider) Synthesize(_ context.Context, _ string) ([]byte, string, error) {
	return nil, "", ErrUnavailable
}

// CompatProvider 走 OpenAI-compatible 语音端点。
type CompatProvider struct {
	BaseURL  string
	APIKey   string
	STTModel string
	TTSModel string
	TTSVoice string
	HTTP     *http.Client
}

func FromEnv() Provider {
	key := os.Getenv("VOICE_API_KEY")
	if key == "" {
		key = os.Getenv("LLM_API_KEY")
	}
	if key == "" {
		return MockProvider{}
	}
	base := os.Getenv("VOICE_BASE_URL")
	if base == "" {
		base = os.Getenv("LLM_BASE_URL")
	}
	if base == "" {
		base = "https://api.openai.com/v1"
	}
	stt := os.Getenv("STT_MODEL")
	if stt == "" {
		stt = "whisper-1"
	}
	tts := os.Getenv("TTS_MODEL")
	if tts == "" {
		tts = "tts-1"
	}
	v := os.Getenv("TTS_VOICE")
	if v == "" {
		v = "alloy"
	}
	return &CompatProvider{
		BaseURL: strings.TrimRight(base, "/"), APIKey: key,
		STTModel: stt, TTSModel: tts, TTSVoice: v,
		HTTP: &http.Client{Timeout: 120 * time.Second},
	}
}

func (p *CompatProvider) Available() bool { return p.APIKey != "" }

func (p *CompatProvider) Transcribe(ctx context.Context, audio []byte, filename, _ string) (string, error) {
	if !p.Available() {
		return "", ErrUnavailable
	}
	if filename == "" {
		filename = "audio.webm"
	}
	var buf bytes.Buffer
	mw := multipart.NewWriter(&buf)
	part, err := mw.CreateFormFile("file", filename)
	if err != nil {
		return "", err
	}
	if _, err := part.Write(audio); err != nil {
		return "", err
	}
	_ = mw.WriteField("model", p.STTModel)
	_ = mw.Close()

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, p.BaseURL+"/audio/transcriptions", &buf)
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", mw.FormDataContentType())
	req.Header.Set("Authorization", "Bearer "+p.APIKey)
	resp, err := p.HTTP.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("stt provider status %d", resp.StatusCode)
	}
	var out struct {
		Text string `json:"text"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", err
	}
	return strings.TrimSpace(out.Text), nil
}

func (p *CompatProvider) Synthesize(ctx context.Context, text string) ([]byte, string, error) {
	if !p.Available() {
		return nil, "", ErrUnavailable
	}
	body, _ := json.Marshal(map[string]any{
		"model": p.TTSModel, "input": text, "voice": p.TTSVoice,
	})
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, p.BaseURL+"/audio/speech", bytes.NewReader(body))
	if err != nil {
		return nil, "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+p.APIKey)
	resp, err := p.HTTP.Do(req)
	if err != nil {
		return nil, "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, "", fmt.Errorf("tts provider status %d", resp.StatusCode)
	}
	audio, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, "", err
	}
	mimeType := resp.Header.Get("Content-Type")
	if mimeType == "" {
		mimeType = "audio/mpeg"
	}
	return audio, mimeType, nil
}
