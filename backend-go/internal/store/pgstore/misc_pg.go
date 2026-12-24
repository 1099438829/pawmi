package pgstore

import "pawmi/internal/store"

func scanSafetyWord(s interface{ Scan(dest ...any) error }) (*store.SafetyWord, error) {
	var w store.SafetyWord
	if err := s.Scan(&w.ID, &w.Word, &w.Level, &w.Replacement, &w.Enabled); err != nil {
		return nil, err
	}
	return &w, nil
}

func (s *PgStore) SafetyWords() []*store.SafetyWord {
	rows, err := s.db.Query(`SELECT id,word,level,replacement,enabled FROM safety_words ORDER BY id`)
	if err != nil {
		return nil
	}
	defer rows.Close()
	out := []*store.SafetyWord{}
	for rows.Next() {
		if w, err := scanSafetyWord(rows); err == nil {
			out = append(out, w)
		}
	}
	return out
}

func (s *PgStore) SaveSafetyWord(w *store.SafetyWord) *store.SafetyWord {
	if w.ID > 0 {
		res, err := s.db.Exec(`UPDATE safety_words SET word=$2,level=$3,replacement=$4,enabled=$5 WHERE id=$1`,
			w.ID, w.Word, w.Level, w.Replacement, w.Enabled)
		if err == nil {
			if n, _ := res.RowsAffected(); n > 0 {
				cp := *w
				return &cp
			}
		}
	}
	_ = s.db.QueryRow(`INSERT INTO safety_words(word,level,replacement,enabled) VALUES($1,$2,$3,$4) RETURNING id`,
		w.Word, w.Level, w.Replacement, w.Enabled).Scan(&w.ID)
	cp := *w
	return &cp
}

func (s *PgStore) DeleteSafetyWord(id int64) {
	_, _ = s.db.Exec(`DELETE FROM safety_words WHERE id=$1`, id)
}

func (s *PgStore) Settings() store.SystemSettings {
	var st store.SystemSettings
	err := s.db.QueryRow(`SELECT disclaimer,crisis_hotline_hk,crisis_hotline_cn,crisis_hotline_other,push_birthday_template
		FROM system_settings WHERE id=1`).
		Scan(&st.Disclaimer, &st.CrisisHotlineHK, &st.CrisisHotlineCN, &st.CrisisHotlineOther, &st.PushBirthday)
	if err != nil {
		return store.SystemSettings{}
	}
	return st
}

func (s *PgStore) SaveSettings(st store.SystemSettings) {
	_, _ = s.db.Exec(`INSERT INTO system_settings(id,disclaimer,crisis_hotline_hk,crisis_hotline_cn,crisis_hotline_other,push_birthday_template)
		VALUES(1,$1,$2,$3,$4,$5)
		ON CONFLICT(id) DO UPDATE SET disclaimer=EXCLUDED.disclaimer, crisis_hotline_hk=EXCLUDED.crisis_hotline_hk,
		crisis_hotline_cn=EXCLUDED.crisis_hotline_cn, crisis_hotline_other=EXCLUDED.crisis_hotline_other,
		push_birthday_template=EXCLUDED.push_birthday_template`,
		st.Disclaimer, st.CrisisHotlineHK, st.CrisisHotlineCN, st.CrisisHotlineOther, st.PushBirthday)
}
