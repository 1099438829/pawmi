package pgstore

import (
	"fmt"
	"os"
	"testing"
	"time"

	"pawmi/internal/store"
)

// PG 集成测试：需先准备空数据库并设置 PAWMI_TEST_DATABASE_URL，未设置时跳过。
// 例：PAWMI_TEST_DATABASE_URL=postgres://pawmi:pawmi@127.0.0.1:55432/pawmi_test?sslmode=disable go test ./internal/store/pgstore/ -run PG -v
func TestPGIntegration(t *testing.T) {
	dsn := os.Getenv("PAWMI_TEST_DATABASE_URL")
	if dsn == "" {
		t.Skip("PAWMI_TEST_DATABASE_URL not set, skip PG integration test")
	}
	s, err := Open(dsn)
	if err != nil {
		t.Fatalf("open: %v", err)
	}
	defer s.Close()

	// 种子应就绪（5 套人设等）
	if got := len(s.Personas("cat")); got < 2 {
		t.Fatalf("seeded cat personas want >=2, got %d", got)
	}

	phone := fmt.Sprintf("139%08d", time.Now().UnixNano()%100000000)
	u := s.LoginOrCreate(phone, "PG测试用户", "Asia/Shanghai", "CN")
	if u == nil || u.ID == 0 {
		t.Fatal("login or create failed")
	}

	// 积分幂等：同 key 只发一次
	if err := s.Award(u.ID, 500, "chat_message", "pgtest1", fmt.Sprintf("pgtest:%s", phone)); err != nil {
		t.Fatalf("award: %v", err)
	}
	if err := s.Award(u.ID, 500, "chat_message", "pgtest1", fmt.Sprintf("pgtest:%s", phone)); err == nil {
		t.Fatal("expected duplicate idempotency error")
	}
	afterAward, _ := s.UserByID(u.ID)
	if afterAward.Points != 500 {
		t.Fatalf("want 500 points, got %d", afterAward.Points)
	}

	// 领养 + 生日设为今天（上海时区）+ 开启生日惊喜
	pet := s.CreatePet(&store.Pet{UserID: u.ID, Species: "cat", Name: "团团", PersonaCode: "cat_clingy", OwnerNickname: "小主人", AdoptedDate: "08-14", Background: "bluehour"})
	if pet.ID == 0 {
		t.Fatal("create pet failed")
	}
	md := time.Now().In(locOf("Asia/Shanghai")).Format("01-02")
	if _, err := s.UpdateUser(u.ID, func(x *store.User) { x.Birthday = md }); err != nil {
		t.Fatalf("update birthday: %v", err)
	}
	s.AddAnniversary(&store.Anniversary{UserID: u.ID, Type: "birthday", Name: "我的生日", MonthDay: md, RepeatRule: "yearly", FestivalEnabled: true, UnitPrice: 300})
	s.SaveSubscription(&store.Subscription{UserID: u.ID, BirthdayEnabled: true, BirthdayPrice: 300, AnniversaryPrice: 200, HolidayPrice: 150})

	// 扫描：应恰好生成 1 份生日礼物并扣 300；再次扫描幂等
	created := s.ScanFestivals()
	birthdayCreated := 0
	for _, g := range created {
		if g.EventType == "birthday" {
			birthdayCreated++
			if !g.Charged || g.GiftAssetCode != "cake_strawberry" {
				t.Fatalf("want charged cake gift, got %+v", g)
			}
		}
	}
	if birthdayCreated != 1 {
		t.Fatalf("want 1 birthday gift created, got %d (all created=%d)", birthdayCreated, len(created))
	}
	afterScan, _ := s.UserByID(u.ID)
	if afterScan.Points != 200 {
		t.Fatalf("want 200 points after birthday charge, got %d", afterScan.Points)
	}
	if again := s.ScanFestivals(); len(again) != 0 {
		t.Fatalf("second scan must be idempotent, created %d", len(again))
	}
	afterSecond, _ := s.UserByID(u.ID)
	if afterSecond.Points != 200 {
		t.Fatalf("points changed after second scan: %d", afterSecond.Points)
	}

	// 迁移/种子幂等：二次 Open 不应重复种子
	s2, err := Open(dsn)
	if err != nil {
		t.Fatalf("second open: %v", err)
	}
	defer s2.Close()
	if got := len(s2.Personas("cat")); got < 2 {
		t.Fatalf("after reopen personas missing: %d", got)
	}
	if u2, _ := s2.UserByID(u.ID); u2 == nil || u2.Points != 200 {
		t.Fatalf("persistence across reopen failed: %+v", u2)
	}
	giftsToday := 0
	for _, g := range s2.Gifts(u.ID) {
		if g.EventType == "birthday" {
			giftsToday++
		}
	}
	if giftsToday != 1 {
		t.Fatalf("want exactly 1 persisted birthday gift, got %d", giftsToday)
	}
}
