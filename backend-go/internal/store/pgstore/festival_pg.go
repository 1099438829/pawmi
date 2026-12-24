package pgstore

import (
	"database/sql"
	"errors"
	"fmt"
	"strings"
	"time"

	"pawmi/internal/store"
)

// ---- 纪念日 ----

const annivCols = `id, user_id, type, name, month_day, repeat_rule, festival_enabled, unit_price`

func scanAnniv(s interface{ Scan(dest ...any) error }) (*store.Anniversary, error) {
	var a store.Anniversary
	if err := s.Scan(&a.ID, &a.UserID, &a.Type, &a.Name, &a.MonthDay, &a.RepeatRule, &a.FestivalEnabled, &a.UnitPrice); err != nil {
		return nil, err
	}
	return &a, nil
}

func (s *PgStore) AddAnniversary(a *store.Anniversary) *store.Anniversary {
	_ = s.db.QueryRow(`INSERT INTO anniversaries(user_id,type,name,month_day,repeat_rule,festival_enabled,unit_price)
		VALUES($1,$2,$3,$4,$5,$6,$7) RETURNING id`,
		a.UserID, a.Type, a.Name, a.MonthDay, a.RepeatRule, a.FestivalEnabled, a.UnitPrice).Scan(&a.ID)
	cp := *a
	return &cp
}

func (s *PgStore) Anniversaries(userID int64) []*store.Anniversary {
	rows, err := s.db.Query(`SELECT `+annivCols+` FROM anniversaries WHERE user_id=$1 ORDER BY id`, userID)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Anniversary{}
	for rows.Next() {
		if a, err := scanAnniv(rows); err == nil {
			out = append(out, a)
		}
	}
	return out
}

func (s *PgStore) UpdateAnniversary(userID, id int64, fn func(*store.Anniversary)) (*store.Anniversary, error) {
	a, err := scanAnniv(s.db.QueryRow(`SELECT `+annivCols+` FROM anniversaries WHERE id=$1 AND user_id=$2`, id, userID))
	if errors.Is(err, sql.ErrNoRows) {
		return nil, store.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	fn(a)
	_, err = s.db.Exec(`UPDATE anniversaries SET type=$3,name=$4,month_day=$5,repeat_rule=$6,festival_enabled=$7,unit_price=$8
		WHERE id=$1 AND user_id=$2`, id, userID, a.Type, a.Name, a.MonthDay, a.RepeatRule, a.FestivalEnabled, a.UnitPrice)
	if err != nil {
		return nil, err
	}
	return a, nil
}

func (s *PgStore) DeleteAnniversary(userID, id int64) error {
	res, err := s.db.Exec(`DELETE FROM anniversaries WHERE id=$1 AND user_id=$2`, id, userID)
	if err != nil {
		return err
	}
	n, _ := res.RowsAffected()
	if n == 0 {
		return store.ErrNotFound
	}
	return nil
}

// ---- 订阅 ----

const subCols = `user_id, birthday_enabled, anniversary_enabled, holiday_enabled, birthday_price, anniversary_price, holiday_price`

func scanSub(s interface{ Scan(dest ...any) error }) (*store.Subscription, error) {
	var sub store.Subscription
	if err := s.Scan(&sub.UserID, &sub.BirthdayEnabled, &sub.AnniversaryEnabled, &sub.HolidayEnabled,
		&sub.BirthdayPrice, &sub.AnniversaryPrice, &sub.HolidayPrice); err != nil {
		return nil, err
	}
	return &sub, nil
}

func (s *PgStore) Subscription(userID int64) *store.Subscription {
	sub, err := scanSub(s.db.QueryRow(`SELECT `+subCols+` FROM festival_subscriptions WHERE user_id=$1`, userID))
	if err != nil {
		return &store.Subscription{UserID: userID, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150}
	}
	return sub
}

func (s *PgStore) SaveSubscription(sub *store.Subscription) {
	_, _ = s.db.Exec(`INSERT INTO festival_subscriptions(user_id,birthday_enabled,anniversary_enabled,holiday_enabled,birthday_price,anniversary_price,holiday_price)
		VALUES($1,$2,$3,$4,$5,$6,$7)
		ON CONFLICT(user_id) DO UPDATE SET birthday_enabled=EXCLUDED.birthday_enabled,
		anniversary_enabled=EXCLUDED.anniversary_enabled, holiday_enabled=EXCLUDED.holiday_enabled,
		birthday_price=EXCLUDED.birthday_price, anniversary_price=EXCLUDED.anniversary_price, holiday_price=EXCLUDED.holiday_price`,
		sub.UserID, sub.BirthdayEnabled, sub.AnniversaryEnabled, sub.HolidayEnabled, sub.BirthdayPrice, sub.AnniversaryPrice, sub.HolidayPrice)
}

// ---- 节假日 / 模板 ----

func scanHoliday(s interface{ Scan(dest ...any) error }) (*store.Holiday, error) {
	var h store.Holiday
	var d time.Time
	if err := s.Scan(&h.ID, &h.Region, &d, &h.Name, &h.Enabled); err != nil {
		return nil, err
	}
	h.Date = d.Format("2006-01-02")
	return &h, nil
}

func (s *PgStore) Holidays(region string) []*store.Holiday {
	rows, err := s.db.Query(`SELECT id,region,date,name,enabled FROM holiday_calendar
		WHERE enabled AND ($1='' OR region=$1) ORDER BY date, region`, region)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Holiday{}
	for rows.Next() {
		if h, err := scanHoliday(rows); err == nil {
			out = append(out, h)
		}
	}
	return out
}

func (s *PgStore) SaveHoliday(h *store.Holiday) *store.Holiday {
	_ = s.db.QueryRow(`INSERT INTO holiday_calendar(region,date,name,enabled) VALUES($1,$2,$3,$4)
		ON CONFLICT(region,date) DO UPDATE SET name=EXCLUDED.name, enabled=EXCLUDED.enabled RETURNING id`,
		h.Region, h.Date, h.Name, h.Enabled).Scan(&h.ID)
	cp := *h
	return &cp
}

const tplCols = `id, event_type, holiday_name, gift_asset_code, price_points, prompt_append, fallback_text`

func scanTemplate(s interface{ Scan(dest ...any) error }) (*store.FestivalTemplate, error) {
	var t store.FestivalTemplate
	if err := s.Scan(&t.ID, &t.EventType, &t.HolidayName, &t.GiftAssetCode, &t.Price, &t.PromptAppend, &t.Fallback); err != nil {
		return nil, err
	}
	return &t, nil
}

func (s *PgStore) Templates() []*store.FestivalTemplate {
	rows, err := s.db.Query(`SELECT ` + tplCols + ` FROM festival_templates ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.FestivalTemplate{}
	for rows.Next() {
		if t, err := scanTemplate(rows); err == nil {
			out = append(out, t)
		}
	}
	return out
}

func (s *PgStore) SaveTemplate(t *store.FestivalTemplate) *store.FestivalTemplate {
	if t.ID > 0 {
		res, err := s.db.Exec(`UPDATE festival_templates SET event_type=$2,holiday_name=$3,gift_asset_code=$4,
			price_points=$5,prompt_append=$6,fallback_text=$7 WHERE id=$1`,
			t.ID, t.EventType, t.HolidayName, t.GiftAssetCode, t.Price, t.PromptAppend, t.Fallback)
		if err == nil {
			if n, _ := res.RowsAffected(); n > 0 {
				cp := *t
				return &cp
			}
		}
	}
	_ = s.db.QueryRow(`INSERT INTO festival_templates(event_type,holiday_name,gift_asset_code,price_points,prompt_append,fallback_text)
		VALUES($1,$2,$3,$4,$5,$6) RETURNING id`,
		t.EventType, t.HolidayName, t.GiftAssetCode, t.Price, t.PromptAppend, t.Fallback).Scan(&t.ID)
	cp := *t
	return &cp
}

func (s *PgStore) TemplateFor(eventType string) *store.FestivalTemplate {
	t, err := scanTemplate(s.db.QueryRow(`SELECT `+tplCols+` FROM festival_templates WHERE event_type=$1 ORDER BY id LIMIT 1`, eventType))
	if err != nil {
		return nil
	}
	return t
}

// ---- 礼物 ----

const giftCols = `id, event_key, user_id, pet_id, event_type, event_date, gift_asset_code, blessing_text, charged, push_status, is_read, created_at`

func scanGift(s interface{ Scan(dest ...any) error }) (*store.Gift, error) {
	var g store.Gift
	var d time.Time
	if err := s.Scan(&g.ID, &g.EventKey, &g.UserID, &g.PetID, &g.EventType, &d, &g.GiftAssetCode,
		&g.BlessingText, &g.Charged, &g.PushStatus, &g.Read, &g.CreatedAt); err != nil {
		return nil, err
	}
	g.EventDate = d.Format("2006-01-02")
	return &g, nil
}

func (s *PgStore) Gifts(userID int64) []*store.Gift {
	q := `SELECT ` + giftCols + ` FROM gift_instances`
	args := []any{}
	if userID != 0 {
		q += ` WHERE user_id=$1`
		args = append(args, userID)
	}
	q += ` ORDER BY id`
	rows, err := s.db.Query(q, args...)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.Gift{}
	for rows.Next() {
		if g, err := scanGift(rows); err == nil {
			out = append(out, g)
		}
	}
	return out
}

func (s *PgStore) MarkGiftRead(userID, giftID int64) error {
	res, err := s.db.Exec(`UPDATE gift_instances SET is_read=TRUE WHERE id=$1 AND user_id=$2`, giftID, userID)
	if err != nil {
		return err
	}
	n, _ := res.RowsAffected()
	if n == 0 {
		return store.ErrNotFound
	}
	return nil
}

func (s *PgStore) SetGiftBlessing(giftID int64, text string) {
	if text == "" {
		return
	}
	_, _ = s.db.Exec(`UPDATE gift_instances SET blessing_text=$2 WHERE id=$1`, giftID, text)
}

// ---- 节日扫描（PG 版，与内存版 store/festival.go 同规则）----

type pgEvent struct {
	typ     string
	name    string
	price   int
	asset   string
	bless   string
	isTpl   bool
}

func isLeapYear(y int) bool { return y%4 == 0 && (y%100 != 0 || y%400 == 0) }

func (s *PgStore) collectEvents(u *store.User, annivs []*store.Anniversary, sub *store.Subscription, holidays []*store.Holiday, templates []*store.FestivalTemplate, today string) []pgEvent {
	tplFor := func(eventType string) *store.FestivalTemplate {
		for _, t := range templates {
			if t.EventType == eventType {
				return t
			}
		}
		return nil
	}
	md := today[5:]
	year := time.Now().In(locOf(u.Timezone)).Year()
	events := []pgEvent{}

	if sub.BirthdayEnabled {
		bd := u.Birthday
		for _, a := range annivs {
			if a.Type == "birthday" {
				bd = a.MonthDay
			}
		}
		hit := bd != "" && bd == md
		if !hit && strings.HasPrefix(bd, "02-29") && md == "03-01" && !isLeapYear(year) {
			hit = true
		}
		if hit {
			ev := pgEvent{typ: "birthday", price: sub.BirthdayPrice}
			if tpl := tplFor("birthday"); tpl != nil {
				ev.asset, ev.bless, ev.isTpl = tpl.GiftAssetCode, tpl.Fallback, true
			}
			events = append(events, ev)
		}
	}
	if sub.AnniversaryEnabled {
		for _, a := range annivs {
			if a.Type == "birthday" || !a.FestivalEnabled || a.MonthDay != md {
				continue
			}
			price := a.UnitPrice
			if price == 0 {
				price = sub.AnniversaryPrice
			}
			ev := pgEvent{typ: "anniversary", name: a.Name, price: price}
			if tpl := tplFor("anniversary"); tpl != nil {
				ev.asset, ev.bless, ev.isTpl = tpl.GiftAssetCode, tpl.Fallback, true
			}
			events = append(events, ev)
		}
	}
	if sub.HolidayEnabled {
		for _, h := range holidays {
			if h.Region == u.Region && h.Date == today {
				ev := pgEvent{typ: "holiday", name: h.Name, price: sub.HolidayPrice}
				if tpl := tplFor("holiday"); tpl != nil {
					ev.asset, ev.bless, ev.isTpl = tpl.GiftAssetCode, tpl.Fallback, true
				}
				events = append(events, ev)
			}
		}
	}
	return events
}

func (s *PgStore) ScanFestivals() []*store.Gift {
	users := s.AllUsers()
	if len(users) == 0 {
		return nil
	}
	pets := s.AllPets()
	petByUser := map[int64]*store.Pet{}
	for _, p := range pets {
		if _, ok := petByUser[p.UserID]; !ok {
			petByUser[p.UserID] = p
		}
	}
	holidays := s.Holidays("")
	templates := s.Templates()

	created := []*store.Gift{}
	for _, u := range users {
		pet, ok := petByUser[u.ID]
		if !ok {
			continue
		}
		sub := s.Subscription(u.ID)
		annivs := s.Anniversaries(u.ID)
		today := time.Now().In(locOf(u.Timezone)).Format("2006-01-02")

		for _, ev := range s.collectEvents(u, annivs, sub, holidays, templates, today) {
			key := fmt.Sprintf("%d:%d:%s:%s", u.ID, pet.ID, ev.typ, today)
			blessing := ev.bless
			if blessing == "" {
				blessing = "节日快乐呀，我一直陪着你。"
			}
			blessing = strings.ReplaceAll(blessing, "{{pet_name}}", pet.Name)
			blessing = strings.ReplaceAll(blessing, "{{owner_name}}", pet.OwnerNickname)

			// 先占位插入（event_key 唯一约束保证幂等），再在同一事务里尝试扣费并回写礼物形态
			tx, err := s.db.Begin()
			if err != nil {
				continue
			}
			var giftID int64
			err = tx.QueryRow(`INSERT INTO gift_instances
				(event_key,user_id,pet_id,event_type,event_date,gift_asset_code,blessing_text,charged,push_status)
				VALUES($1,$2,$3,$4,$5,$6,$7,FALSE,'pending')
				ON CONFLICT(event_key) DO NOTHING RETURNING id`,
				key, u.ID, pet.ID, ev.typ, today, ev.asset, blessing).Scan(&giftID)
			if err != nil {
				tx.Rollback()
				continue // ErrNoRows = 已生成过，幂等跳过
			}
			charged := false
			asset := ev.asset
			if ev.price > 0 {
				var balance int
				if err := tx.QueryRow(`SELECT points FROM users WHERE id=$1 FOR UPDATE`, u.ID).Scan(&balance); err == nil && balance >= ev.price {
					newBal := balance - ev.price
					if _, err := tx.Exec(`UPDATE users SET points=$2 WHERE id=$1`, u.ID, newBal); err == nil {
						if _, err := tx.Exec(`INSERT INTO points_ledger(user_id,delta,balance_after,biz_type,biz_id,idempotency_key,remark)
							VALUES($1,$2,$3,$4,$5,$6,$7)`,
							u.ID, -ev.price, newBal, "festival_"+ev.typ, key, "festival:"+key, ev.name); err == nil {
							charged = true
							_, _ = tx.Exec(`UPDATE gift_instances SET charged=TRUE WHERE id=$1`, giftID)
						}
					}
				}
			}
			if !charged {
				asset = "none"
				_, _ = tx.Exec(`UPDATE gift_instances SET gift_asset_code='none' WHERE id=$1`, giftID)
			}
			if err := tx.Commit(); err != nil {
				continue
			}
			created = append(created, &store.Gift{
				ID: giftID, EventKey: key, UserID: u.ID, PetID: pet.ID, EventType: ev.typ,
				EventDate: today, GiftAssetCode: asset, BlessingText: blessing,
				Charged: charged, PushStatus: "pending",
			})
		}
	}
	return created
}
