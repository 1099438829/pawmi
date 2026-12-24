package store

import (
	"testing"
	"time"
)

// 验证节日引擎核心不变量（docs/04）:
//  1. 生日当天只生成一份礼物、只扣一次费（幂等）
//  2. 余额不足时降级为普通祝福且不扣费
//  3. 未开启开关时不触发
func setupFestivalUser(t *testing.T, points int, sub Subscription) (*Store, *User, *Pet) {
	t.Helper()
	s := New()
	u := s.LoginOrCreate("13800000000", "测试用户", "Asia/Shanghai", "CN")
	// 今日（上海时区）的 MM-DD 作为生日
	md := time.Now().In(locOf("Asia/Shanghai")).Format("01-02")
	_, _ = s.UpdateUser(u.ID, func(x *User) {
		x.Birthday = md
		x.Points = points
	})
	pet := s.CreatePet(&Pet{UserID: u.ID, Species: "cat", Name: "团团", PersonaCode: "cat_clingy", OwnerNickname: "小主人", AdoptedDate: "08-14"})
	s.AddAnniversary(&Anniversary{UserID: u.ID, Type: "birthday", Name: "我的生日", MonthDay: md, RepeatRule: "yearly", FestivalEnabled: true, UnitPrice: 300})
	sub.UserID = u.ID
	s.SaveSubscription(&sub)
	return s, u, pet
}

func TestFestivalBirthdayChargedOnce(t *testing.T) {
	s, u, _ := setupFestivalUser(t, 800, Subscription{BirthdayEnabled: true, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150})
	created := s.ScanFestivals()
	if len(created) != 1 {
		t.Fatalf("want 1 created gift, got %d", len(created))
	}
	g := created[0]
	if !g.Charged || g.GiftAssetCode != "cake_strawberry" {
		t.Fatalf("want charged cake gift, got %+v", g)
	}
	after, _ := s.UserByID(u.ID)
	if after.Points != 500 {
		t.Fatalf("want 500 points after 300 deduction, got %d", after.Points)
	}
	// 幂等：再次扫描不应新建、不应再扣
	created2 := s.ScanFestivals()
	if len(created2) != 0 {
		t.Fatalf("idempotency broken: second scan created %d", len(created2))
	}
	after2, _ := s.UserByID(u.ID)
	if after2.Points != 500 {
		t.Fatalf("idempotency broken: points changed to %d", after2.Points)
	}
}

func TestFestivalInsufficientBalanceDowngrades(t *testing.T) {
	s, u, _ := setupFestivalUser(t, 100, Subscription{BirthdayEnabled: true, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150})
	created := s.ScanFestivals()
	if len(created) != 1 {
		t.Fatalf("want 1 downgraded gift, got %d", len(created))
	}
	if created[0].Charged || created[0].GiftAssetCode != "none" {
		t.Fatalf("want downgraded none gift, got %+v", created[0])
	}
	after, _ := s.UserByID(u.ID)
	if after.Points != 100 {
		t.Fatalf("points must not change when insufficient, got %d", after.Points)
	}
}

func TestFestivalDisabledNoTrigger(t *testing.T) {
	s, _, _ := setupFestivalUser(t, 800, Subscription{BirthdayEnabled: false, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150})
	if created := s.ScanFestivals(); len(created) != 0 {
		t.Fatalf("disabled subscription must not trigger, got %d", len(created))
	}
}

func TestPointsIdempotency(t *testing.T) {
	s := New()
	u := s.LoginOrCreate("13900000000", "", "Asia/Shanghai", "CN")
	if err := s.Award(u.ID, 10, "chat_message", "1", "chat:1"); err != nil {
		t.Fatal(err)
	}
	if err := s.Award(u.ID, 10, "chat_message", "1", "chat:1"); err == nil {
		t.Fatal("expected duplicate error")
	}
	after, _ := s.UserByID(u.ID)
	if after.Points != 10 {
		t.Fatalf("want 10, got %d", after.Points)
	}
}
