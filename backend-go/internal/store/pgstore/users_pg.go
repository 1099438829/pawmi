package pgstore

import (
	"database/sql"
	"errors"
	"strings"
	"time"

	"pawmi/internal/store"
)

const userCols = `id, COALESCE(phone,''), nickname, COALESCE(birthday,''), timezone, region, points, memory_optin, status, created_at`

func scanUser(s interface{ Scan(dest ...any) error }) (*store.User, error) {
	var u store.User
	if err := s.Scan(&u.ID, &u.Phone, &u.Nickname, &u.Birthday, &u.Timezone, &u.Region,
		&u.Points, &u.MemoryOptIn, &u.Status, &u.CreatedAt); err != nil {
		return nil, err
	}
	return &u, nil
}

func (s *PgStore) queryUser(query string, args ...any) (*store.User, error) {
	u, err := scanUser(s.db.QueryRow(query, args...))
	if errors.Is(err, sql.ErrNoRows) {
		return nil, store.ErrNotFound
	}
	return u, err
}

func (s *PgStore) LoginOrCreate(phone, nickname, tz, region string) *store.User {
	if tz == "" {
		tz = "Asia/Shanghai"
	}
	if region == "" {
		region = "CN"
	}
	tx, err := s.db.Begin()
	if err != nil {
		// 兜底：按手机号查已有用户
		u, _ := s.queryUser(`SELECT `+userCols+` FROM users WHERE phone=$1`, phone)
		return u
	}
	defer tx.Rollback()

	var id int64
	inserted := true
	err = tx.QueryRow(`INSERT INTO users(phone,nickname,timezone,region) VALUES($1,$2,$3,$4)
		ON CONFLICT(phone) DO NOTHING RETURNING id`, phone, nickname, tz, region).Scan(&id)
	if errors.Is(err, sql.ErrNoRows) {
		inserted = false
		err = tx.QueryRow(`SELECT id FROM users WHERE phone=$1`, phone).Scan(&id)
	}
	if err != nil {
		return nil
	}
	if inserted {
		_, _ = tx.Exec(`INSERT INTO festival_subscriptions(user_id) VALUES($1) ON CONFLICT(user_id) DO NOTHING`, id)
	}
	if err := tx.Commit(); err != nil {
		return nil
	}
	u, _ := s.UserByID(id)
	return u
}

func (s *PgStore) UserByID(id int64) (*store.User, error) {
	return s.queryUser(`SELECT `+userCols+` FROM users WHERE id=$1`, id)
}

func nullStr(v string) sql.NullString { return sql.NullString{String: v, Valid: v != ""} }

func (s *PgStore) UpdateUser(id int64, fn func(*store.User)) (*store.User, error) {
	u, err := s.UserByID(id)
	if err != nil {
		return nil, err
	}
	fn(u)
	_, err = s.db.Exec(`UPDATE users SET nickname=$2, birthday=$3, timezone=$4, region=$5,
		points=$6, memory_optin=$7, status=$8 WHERE id=$1`,
		id, u.Nickname, nullStr(u.Birthday), u.Timezone, u.Region, u.Points, u.MemoryOptIn, u.Status)
	if err != nil {
		return nil, err
	}
	return s.UserByID(id)
}

func (s *PgStore) AllUsers() []*store.User {
	rows, err := s.db.Query(`SELECT ` + userCols + ` FROM users ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.User{}
	for rows.Next() {
		if u, err := scanUser(rows); err == nil {
			out = append(out, u)
		}
	}
	return out
}

func (s *PgStore) UserLoc(userID int64) *time.Location {
	u, err := s.UserByID(userID)
	if err != nil {
		return time.UTC
	}
	return locOf(u.Timezone)
}

// adjustPoints 事务内调账：锁用户行 -> 查幂等 -> 校验余额 -> 更新余额 -> 写流水。
// insufficient/duplicate 作为 error 返回供上层区分语义。
func (s *PgStore) adjustPoints(userID int64, delta int, bizType, bizID, idemKey string) error {
	tx, err := s.db.Begin()
	if err != nil {
		return err
	}
	defer tx.Rollback()

	var balance int
	if err := tx.QueryRow(`SELECT points FROM users WHERE id=$1 FOR UPDATE`, userID).Scan(&balance); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return store.ErrNotFound
		}
		return err
	}
	if idemKey != "" {
		var exists bool
		_ = tx.QueryRow(`SELECT EXISTS(SELECT 1 FROM points_ledger WHERE idempotency_key=$1)`, idemKey).Scan(&exists)
		if exists {
			return store.ErrDuplicate
		}
	}
	newBalance := balance + delta
	if newBalance < 0 {
		return store.ErrInsufficient
	}
	if _, err := tx.Exec(`UPDATE users SET points=$2 WHERE id=$1`, userID, newBalance); err != nil {
		return err
	}
	var idemArg any
	if idemKey != "" {
		idemArg = idemKey
	}
	if _, err := tx.Exec(`INSERT INTO points_ledger(user_id,delta,balance_after,biz_type,biz_id,idempotency_key)
		VALUES($1,$2,$3,$4,$5,$6)`, userID, delta, newBalance, bizType, bizID, idemArg); err != nil {
		if strings.Contains(err.Error(), "duplicate key") || strings.Contains(err.Error(), "unique") {
			return store.ErrDuplicate
		}
		return err
	}
	return tx.Commit()
}

func (s *PgStore) Award(userID int64, delta int, bizType, bizID, idemKey string) error {
	return s.adjustPoints(userID, delta, bizType, bizID, idemKey)
}

func (s *PgStore) TryDeduct(userID int64, amount int, bizType, bizID, idemKey string) (bool, error) {
	err := s.adjustPoints(userID, -amount, bizType, bizID, idemKey)
	if err == nil {
		return true, nil
	}
	if errors.Is(err, store.ErrInsufficient) || errors.Is(err, store.ErrDuplicate) {
		return false, nil
	}
	if errors.Is(err, store.ErrNotFound) {
		return false, err
	}
	return false, err
}

const ledgerCols = `id, user_id, delta, balance_after, biz_type, biz_id, idempotency_key, remark, created_at`

func scanLedger(s interface{ Scan(dest ...any) error }) (*store.Ledger, error) {
	var l store.Ledger
	var idem sql.NullString
	if err := s.Scan(&l.ID, &l.UserID, &l.Delta, &l.BalanceAfter, &l.BizType, &l.BizID, &idem, &l.Remark, &l.CreatedAt); err != nil {
		return nil, err
	}
	l.IdempotencyKey = idem.String
	return &l, nil
}

func (s *PgStore) Ledgers(userID int64) []*store.Ledger {
	q := `SELECT ` + ledgerCols + ` FROM points_ledger`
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
	out := []*store.Ledger{}
	for rows.Next() {
		if l, err := scanLedger(rows); err == nil {
			out = append(out, l)
		}
	}
	return out
}

func (s *PgStore) TodayPointsByBiz(userID int64, bizType string, loc *time.Location) int {
	if loc == nil {
		loc = time.UTC
	}
	now := time.Now().In(loc)
	start := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, loc)
	end := start.AddDate(0, 0, 1)
	var sum sql.NullInt64
	_ = s.db.QueryRow(`SELECT COALESCE(SUM(delta),0) FROM points_ledger
		WHERE user_id=$1 AND biz_type=$2 AND delta>0 AND created_at >= $3 AND created_at < $4`,
		userID, bizType, start, end).Scan(&sum)
	return int(sum.Int64)
}

const ruleCols = `rule_code, name, points_value, daily_limit, enabled`

func scanRule(s interface{ Scan(dest ...any) error }) (*store.PointRule, error) {
	var r store.PointRule
	if err := s.Scan(&r.Code, &r.Name, &r.Points, &r.DailyLimit, &r.Enabled); err != nil {
		return nil, err
	}
	return &r, nil
}

func (s *PgStore) Rule(code string) *store.PointRule {
	r, err := scanRule(s.db.QueryRow(`SELECT `+ruleCols+` FROM point_rules WHERE rule_code=$1 AND enabled`, code))
	if err != nil {
		return nil
	}
	return r
}

func (s *PgStore) AllRules() []*store.PointRule {
	rows, err := s.db.Query(`SELECT ` + ruleCols + ` FROM point_rules ORDER BY rule_code`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.PointRule{}
	for rows.Next() {
		if r, err := scanRule(rows); err == nil {
			out = append(out, r)
		}
	}
	return out
}

func (s *PgStore) SaveRule(code string, points, dailyLimit int) {
	_, _ = s.db.Exec(`UPDATE point_rules SET points_value=$2, daily_limit=$3 WHERE rule_code=$1`, code, points, dailyLimit)
}
