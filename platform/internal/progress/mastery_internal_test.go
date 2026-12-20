package progress

import (
	"encoding/json"
	"errors"
	"testing"

	"eldmark/platform/internal/gamedata"
	"eldmark/platform/internal/persistence"
)

// S10 (INV-15, advancement.md §13.4) over the parsed section and the stored rows, without a database: the cases the
// shared fixtures (save_cases.json, read by TestApplyFixtures and TestApplyMasteries against PostgreSQL) do not
// reach: a family that disappears from the body, an empty list and the exception with a REVERSAL or with a GM whose
// command is not mastery_set.
func TestCheckMasteriesRule(t *testing.T) {
	rules, err := LoadRules(gamedata.Raw())
	if err != nil {
		t.Fatal(err)
	}
	if rules.MasteryCurve.Total != 21110 {
		t.Fatalf("mastery_curve.total = %d", rules.MasteryCurve.Total)
	}
	stored := map[string]int64{"bow": 1310, "sword_shield": 5580}
	gm := int64(rules.kinds.gm)
	reversal := int64(rules.kinds.reversal)
	both := []mastery{{"bow", 1310}, {"sword_shield", 5580}}
	cases := []struct {
		name   string
		body   []mastery
		ops    []op
		detail map[int64]*gmDetail
		check  string // "" = accepted
	}{
		{"the same XP", both, nil, nil, ""},
		{"more XP", []mastery{{"bow", 1400}, {"sword_shield", 5580}}, nil, nil, ""},
		{"a family that was not there", append(append([]mastery{}, both...), mastery{"hatchet", 10}), nil, nil, ""},
		{"the total of the curve", []mastery{{"bow", 21110}, {"sword_shield", 5580}}, nil, nil, ""},
		{"less XP", []mastery{{"bow", 100}, {"sword_shield", 5580}}, nil, nil, "S10"},
		{"a family that disappears", []mastery{{"sword_shield", 5580}}, nil, nil, "S10"},
		{"none left", []mastery{}, nil, nil, "S10"},
		{"negative", []mastery{{"bow", -1}, {"sword_shield", 5580}}, nil, nil, "S10"},
		{"above the curve", []mastery{{"bow", 21111}, {"sword_shield", 5580}}, nil, nil, "S10"},
		{"less XP with a GM mastery_set", []mastery{{"bow", 100}, {"sword_shield", 5580}},
			[]op{{opID: 5, kind: gm}}, map[int64]*gmDetail{5: {command: "mastery_set"}}, ""},
		{"a family that disappears with a GM mastery_set", []mastery{{"sword_shield", 5580}},
			[]op{{opID: 5, kind: gm}}, map[int64]*gmDetail{5: {command: "mastery_set"}}, ""},
		{"less XP with another GM command", []mastery{{"bow", 100}, {"sword_shield", 5580}},
			[]op{{opID: 5, kind: gm}}, map[int64]*gmDetail{5: {command: "level_set"}}, "S10"},
		{"less XP with a REVERSAL", []mastery{{"bow", 100}, {"sword_shield", 5580}},
			[]op{{opID: 6, kind: reversal}}, nil, ""},
	}
	for _, c := range cases {
		a := &apply{s: &Store{rules: rules}, sec: &section{hasMasteries: true, masteries: c.body, ops: c.ops},
			db: &state{masteries: stored}, gm: c.detail}
		err := a.checkMasteries()
		var invalid *persistence.InvalidSaveError
		switch {
		case c.check == "" && err != nil:
			t.Errorf("%s: %v", c.name, err)
		case c.check != "" && !errors.As(err, &invalid):
			t.Errorf("%s: accepted, expected %s", c.name, c.check)
		case c.check != "" && invalid.Check != c.check:
			t.Errorf("%s: %s (%s), expected %s", c.name, invalid.Check, invalid.Detail, c.check)
		}
	}
	// A body without the key leaves the stored rows alone, whatever they are.
	a := &apply{s: &Store{rules: rules}, sec: &section{hasMasteries: false}, db: &state{masteries: stored},
		gm: map[int64]*gmDetail{}}
	if err := a.checkMasteries(); err != nil {
		t.Errorf("a body without masteries: %v", err)
	}
}

// The shape of masteries is S1 (section.go): a list of objects with exactly family and xp, the family with the
// format of an id and no family repeated.
func TestParseMasteriesShape(t *testing.T) {
	cases := []struct {
		raw    string
		accept bool
	}{
		{`[{"family":"bow","xp":10}]`, true},
		{`[{"family":"bow","xp":10},{"family":"sword_shield","xp":0}]`, true},
		{`[]`, true},
		{`{}`, false},
		{`null`, false},
		{`[10]`, false},
		{`[{"family":"bow","xp":10,"level":1}]`, false},
		{`[{"family":"bow"}]`, false},
		{`[{"xp":10}]`, false},
		{`[{"family":"Bow","xp":1}]`, false},
		{`[{"family":"","xp":1}]`, false},
		{`[{"family":"bow","xp":1.5}]`, false},
		{`[{"family":"bow","xp":"1"}]`, false},
		{`[{"family":"bow","xp":1},{"family":"bow","xp":2}]`, false},
	}
	for _, c := range cases {
		list, err := parseMasteries(json.RawMessage(c.raw))
		var invalid *persistence.InvalidSaveError
		if c.accept && err != nil {
			t.Errorf("%s: %v", c.raw, err)
		}
		if !c.accept && (!errors.As(err, &invalid) || invalid.Check != "S1") {
			t.Errorf("%s: accepted (%v), expected S1", c.raw, err)
		}
		if c.accept && len(list) == 0 && c.raw != `[]` {
			t.Errorf("%s: nothing read", c.raw)
		}
	}
}
