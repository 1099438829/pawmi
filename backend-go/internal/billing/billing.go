// Package billing 是订阅套餐与支付供应商接口层（付费订阅套餐页的后端）。
//
// 套餐配置（Plans）与 Flutter 端 planTiers 保持一致；正式上线时把权益价目表
// 落到 admin 后台配置表（docs/03 的 membership_plans），接口保持不变。
// 支付下单走 PaymentProvider：默认 Mock（演示收银台）；正式接入微信支付/支付宝/Stripe
// 时在本包新增实现并在 FromEnv 按 BILLING_PROVIDER 切换，回调验签接口保持一致。
package billing

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"os"
)

// Plan 一个订阅档位。
type Plan struct {
	Code        string   `json:"code"`
	Name        string   `json:"name"`
	Tagline     string   `json:"tagline"`
	PriceYuan   int      `json:"price_yuan"`
	Period      string   `json:"period"` // month
	PointsBonus int      `json:"points_bonus"`
	Perks       []string `json:"perks"`
	Highlight   bool     `json:"highlight"`
}

// Plans 套餐目录（与 Flutter planTiers 一一对应）。
func Plans() []Plan {
	return []Plan{
		{
			Code: "free", Name: "免费陪伴", Tagline: "日常聊天与互动", PriceYuan: 0, Period: "month", PointsBonus: 0,
			Perks: []string{"AI 聊天与长期记忆", "每日登录与聊天积分", "生日/纪念日提醒", "节日惊喜包原价"},
		},
		{
			Code: "silver", Name: "银铃会员", Tagline: "给它多一点仪式感", PriceYuan: 18, Period: "month", PointsBonus: 500,
			Perks: []string{"每月 +500 积分", "节日惊喜包 8 折", "专属会员头饰", "AR 滤镜抢先用"},
		},
		{
			Code: "star", Name: "星夜会员", Tagline: "最完整的陪伴体验", PriceYuan: 38, Period: "month", PointsBonus: 1500,
			Perks: []string{"每月 +1500 积分", "节日惊喜包 6 折", "每月赠一件专属装扮", "优先体验新品种与新功能", "AR 滤镜抢先用"},
			Highlight: true,
		},
	}
}

// PlanByCode 按 code 查套餐。
func PlanByCode(code string) (Plan, bool) {
	for _, p := range Plans() {
		if p.Code == code {
			return p, true
		}
	}
	return Plan{}, false
}

// PaymentProvider 是支付供应商接口（下单 → 收银台 → 回调验签开通）。
type PaymentProvider interface {
	// CreateOrder 创建订单，返回订单号与收银台地址（正式版为微信/支付宝/Stripe 的支付链接）。
	CreateOrder(ctx context.Context, planCode string) (orderID, payURL string, err error)
	ProviderName() string
}

// MockPaymentProvider 演示收银台：生成 mock 订单号与 mock:// 收银台地址，不产生真实扣款。
type MockPaymentProvider struct{}

func (MockPaymentProvider) ProviderName() string { return "mock" }

func (MockPaymentProvider) CreateOrder(_ context.Context, planCode string) (string, string, error) {
	raw := make([]byte, 8)
	_, _ = rand.Read(raw)
	id := fmt.Sprintf("mock_%s_%s", planCode, hex.EncodeToString(raw))
	return id, "mock://checkout/" + id, nil
}

// FromEnv 按 BILLING_PROVIDER 选择供应商（默认 mock；wechat/alipay/stripe 在此扩展）。
func FromEnv() PaymentProvider {
	switch os.Getenv("BILLING_PROVIDER") {
	default: // mock 及未知值回退演示收银台
		return MockPaymentProvider{}
	}
}
