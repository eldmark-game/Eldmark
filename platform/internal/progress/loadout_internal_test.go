package progress

import (
	"encoding/json"
	"errors"
	"testing"

	"eldmark/platform/internal/gamedata"
	"eldmark/platform/internal/persistence"
)

// S10 (INV-17, abilities.md §3.1 and §5.7) over the parsed section, without a database: the family exists in
// weapon_families and its abilities are at most three, distinct and from that family's pool; changing or dropping a
// family's bar is free out of combat and an empty list is valid.
func TestCheckLoadoutsRule(t *testing.T) {
	rules, err := LoadRules(gamedata.Raw())
	if err != nil {
		t.Fatal(err)
	}
	if len(rules.WeaponFamilies) != 2 || len(rules.familyPools["sword_shield"]) != 3 {
		t.Fatalf("weapon_families: %+v", rules.WeaponFamilies)
	}
	cases := []struct {
		name  string
		body  []loadout
		check string // "" = accepted
	}{
		{"three from the pool", []loadout{{"sword_shield", []string{"shield_rush", "shield_bash", "shield_wall"}}}, ""},
		{"another family", []loadout{{"bow", []string{"bow_evasive_shot", "bow_volley"}}}, ""},
		{"one ability", []loadout{{"bow", []string{"bow_volley"}}}, ""},
		{"empty list", []loadout{{"bow", []string{}}}, ""},
		{"no families", []loadout{}, ""},
		{"unknown family", []loadout{{"hatchet", []string{"chop"}}}, "S10"},
		{"four abilities", []loadout{{"sword_shield", []string{"shield_bash", "shield_rush", "shield_wall",
			"shield_bash"}}}, "S10"},
		{"repeated ability", []loadout{{"sword_shield", []string{"shield_bash", "shield_bash", "shield_wall"}}}, "S10"},
		{"ability of another family", []loadout{{"sword_shield", []string{"shield_bash", "bow_volley",
			"shield_wall"}}}, "S10"},
		{"unknown ability", []loadout{{"bow", []string{"bow_volley", "arrow_rain"}}}, "S10"},
		{"repeated ability beyond three", []loadout{{"bow", []string{"bow_volley", "bow_volley"}}}, "S10"},
	}
	for _, c := range cases {
		a := &apply{s: &Store{rules: rules}, sec: &section{hasLoadouts: true, loadouts: c.body}}
		err := a.checkLoadouts()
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
	a := &apply{s: &Store{rules: rules}, sec: &section{hasLoadouts: false}}
	if err := a.checkLoadouts(); err != nil {
		t.Errorf("a body without loadouts: %v", err)
	}
}

// The shape of loadouts is S1 (section.go): a list of objects with exactly family and abilities, the family and each
// ability with the format of an id and no family repeated; how many and which abilities is S10.
func TestParseLoadoutsShape(t *testing.T) {
	cases := []struct {
		raw    string
		accept bool
	}{
		{`[]`, true},
		{`[{"family":"bow","abilities":["bow_volley"]}]`, true},
		{`[{"family":"bow","abilities":[]}]`, true},
		{`[{"family":"bow","abilities":["bow_volley","bow_volley"]}]`, true},
		{`[{"family":"bow","abilities":["a","b","c","d"]}]`, true},
		{`{}`, false},
		{`null`, false},
		{`[10]`, false},
		{`[{"family":"bow","abilities":["bow_volley"],"slot":1}]`, false},
		{`[{"family":"bow"}]`, false},
		{`[{"abilities":["bow_volley"]}]`, false},
		{`[{"family":"Bow","abilities":["bow_volley"]}]`, false},
		{`[{"family":"","abilities":["bow_volley"]}]`, false},
		{`[{"family":"bow","abilities":"bow_volley"}]`, false},
		{`[{"family":"bow","abilities":null}]`, false},
		{`[{"family":"bow","abilities":["Bow Volley"]}]`, false},
		{`[{"family":"bow","abilities":[1]}]`, false},
		{`[{"family":"bow","abilities":["bow_volley"]},{"family":"bow","abilities":["bow_evasive_shot"]}]`, false},
	}
	for _, c := range cases {
		list, err := parseLoadouts(json.RawMessage(c.raw))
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
