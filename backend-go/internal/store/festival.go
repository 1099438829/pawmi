package store

import (
	"fmt"
	"strings"
	"time"
)

// 节日惊喜扫描引擎（规则见 docs/04-积分与节日触发逻辑.md）。
// 由 main 中 ticker 每小时调用 ScanFestivals 一次；也可通过管理端手动触发排查。
// 幂等核心：event_key = "{user}:{pet}:{type}:{date}" 在 gifts 中唯一，重复扫描不重复扣费。

type festivalEvent struct {
	Type      string // birthday / anniversary / holiday
	Name      string // holiday_name 或 anniversary_name
	Price     int
	Template  *FestivalTemplate
	Blessing  string
	GiftAsset string
}

func isLeap(y int) bool { return y%4 == 0 && (y%100 != 0 || y%400 == 0) }

func (s *Store) collectEventsLocked(u *User, pet *Pet, today string) []festivalEvent {
	sub := s.subs[u.ID]
	if sub == nil {
		sub = &Subscription{BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150}
	}
	_events := []festivalEvent{}
	md := today[5:] // MM-DD
	parsed, _ := time.Parse("2006-01-02", today)
	year := parsed.Year()

	// templateForLocked: 已持写锁时使用，避免 RWMutex 重入死锁
	templateForLocked := func(eventType string) *FestivalTemplate {
		for _, t := range s.templates {
			if t.EventType == eventType {
				cp := *t
				return &cp
			}
		}
		return nil
	}

	annMap := map[string]*Anniversary{}
	for _, a := range s.annivs {
		if a.UserID == u.ID {
			annMap[a.Type] = a
		}
	}
	push := func(ev festivalEvent) { _events = append(_events, ev) }

	// 生日（2-29 非闰年默认 03-01 触发）
	if sub.BirthdayEnabled {
		bd := u.Birthday
		if b, ok := annMap["birthday"]; ok {
			bd = b.MonthDay
		}
		hit := bd != "" && bd == md
		if !hit && strings.HasPrefix(bd, "02-29") && md == "03-01" && !isLeap(year) {
			hit = true
		}
		if hit {
			tpl := templateForLocked("birthday")
			ev := festivalEvent{Type: "birthday", Price: sub.BirthdayPrice, Template: tpl}
			if tpl != nil {
				ev.GiftAsset = tpl.GiftAssetCode
				ev.Blessing = tpl.Fallback
			}
			push(ev)
		}
	}

	// 纪念日（adoption / custom，按各自 FestivalEnabled 与订阅开关）
	if sub.AnniversaryEnabled {
		for _, a := range s.annivs {
			if a.UserID != u.ID || a.Type == "birthday" || !a.FestivalEnabled {
				continue
			}
			if a.MonthDay == md {
				tpl := templateForLocked("anniversary")
				ev := festivalEvent{Type: "anniversary", Name: a.Name, Price: a.UnitPrice, Template: tpl}
				if ev.Price == 0 {
					ev.Price = sub.AnniversaryPrice
				}
				if tpl != nil {
					ev.GiftAsset = tpl.GiftAssetCode
					ev.Blessing = tpl.Fallback
				}
				push(ev)
			}
		}
	}

	// 节假日（按用户 region 查 holiday_calendar，代码不硬编码调休）
	if sub.HolidayEnabled {
		for _, h := range s.holidays {
			if h.Enabled && h.Region == u.Region && h.Date == today {
				tpl := templateForLocked("holiday")
				ev := festivalEvent{Type: "holiday", Name: h.Name, Price: sub.HolidayPrice, Template: tpl}
				if tpl != nil {
					ev.GiftAsset = tpl.GiftAssetCode
					ev.Blessing = tpl.Fallback
				}
				push(ev)
			}
		}
	}
	return _events
}

// ScanFestivals 对全部用户按各自时区扫描今日事件，返回本次新建的礼物实例（供上层做 LLM 祝福润色/推送）。
func (s *Store) ScanFestivals() []*Gift {
	s.mu.Lock()
	defer s.mu.Unlock()

	created := []*Gift{}
	for _, u := range s.users {
		petID, ok := s.petByUser[u.ID]
		if !ok {
			continue
		}
		pet := s.pets[petID]
		today := time.Now().In(locOf(u.Timezone)).Format("2006-01-02")

		// 注意：collectEventsLocked 在已持锁下调用，不能再调会重复加锁的导出方法
		for _, ev := range s.collectEventsLocked(u, pet, today) {
			key := fmt.Sprintf("%d:%d:%s:%s", u.ID, pet.ID, ev.Type, today)
			if _, exists := s.giftByKey[key]; exists {
				continue // 幂等：重复扫描跳过，不重复扣费
			}
			price := ev.Price
			charged := false
			if price > 0 && u.Points >= price {
				if err := s.addLedgerLocked(u, -price, "festival_"+ev.Type, key, "festival:"+key, ev.Name); err == nil {
					charged = true
				}
			}
			asset := ev.GiftAsset
			if !charged {
				asset = "none" // 余额不足降级为普通祝福（提前3天提醒在 App 侧/推送侧实现）
			}
			blessing := ev.Blessing
			if blessing == "" {
				blessing = "节日快乐呀，我一直陪着你。"
			}
			blessing = strings.ReplaceAll(blessing, "{{pet_name}}", pet.Name)
			blessing = strings.ReplaceAll(blessing, "{{owner_name}}", pet.OwnerNickname)

			s.giftSeq++
			g := &Gift{
				ID: s.giftSeq, EventKey: key, UserID: u.ID, PetID: pet.ID,
				EventType: ev.Type, EventDate: today, GiftAssetCode: asset,
				BlessingText: blessing, Charged: charged, PushStatus: "pending", CreatedAt: time.Now(),
			}
			s.gifts[g.ID] = g
			s.giftByKey[key] = g.ID
			cp := *g
			created = append(created, &cp)
		}
	}
	return created
}

// SetGiftBlessing 供上层在扫描后用 LLM 润色祝福语时回写。
func (s *Store) SetGiftBlessing(giftID int64, text string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if g, ok := s.gifts[giftID]; ok && text != "" {
		g.BlessingText = text
	}
}
